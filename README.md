# claude-crew

> **A note before you read on:** this was meant to be bigger. My day-to-day setup is Agent Board, a local board where agents pick up tasks, work in git worktrees and hand changes back for my review. It holds a lot of sensitive data from real projects that I don't want to share, and separating it out cleanly would take a good deal of time. So I'm sending this condensed version: the core of the same architecture (skills, agents, hooks and the task card) as a self-contained repo you can run.

> **In 30 seconds:** a minimal, test-driven "team" of AI agents for Claude Code: a planner, a builder, a reviewer and a verifier. One command takes a change from task to verified diff. Tests come first, and a script proves they fail without the change. The commit stays in human hands. It also carries Next.js + Supabase + Vercel knowledge distilled from bugs that reached production. The whole thing is 17 files in `.claude/`, plus tests in `tests/` and two real, unedited runs in [`examples/`](examples/).

**4 skills, 4 agents and 2 hooks (plus 56 tests) take a code change test-first from task to verified diff in Claude Code.**
One command, `/ship <task>`. At the end a human gets a diff with evidence and makes the commit.

```mermaid
flowchart LR
    U([/ship task]) --> P[planner<br/>opus · criteria + tests to write first]
    P -->|.crew/task.md| B[builder<br/>sonnet · red → green → refactor]
    B --> X{red.sh<br/>new tests fail<br/>without the change?}
    X -->|no · counts as a round| B
    X -->|yes| R[reviewer<br/>opus · fresh context · read-only git]
    R -->|CHANGES · max 2 rounds| B
    R -->|APPROVE| V[verifier<br/>sonnet · does not edit code]
    V -->|SHIP + evidence table| H([human: diff → commit])
```

## Architecture: one layer, one job

| Layer | Answers | Where | Why |
|---|---|---|---|
| **Skill** | *How* to do it | `.claude/skills/` | A reusable process, loaded only when needed. `review` and `verify` also work outside `/ship` |
| **Agent** | *Who* does it | `.claude/agents/` | Each agent has its own tools, model and context. Skills are injected at startup (`skills:`), so the agent does not have to "remember" to load them |
| **Hook** | What must *never* happen | `.claude/hooks/` | Deterministic code, not a prompt: a model can ignore an instruction, but not `exit 2`. A safety net for mistakes, not a sandbox (limits below) |
| **Card** | What was *agreed* | `.crew/<task>.md` | The only channel between agents. Each one appends only its own section. State lives in a file, not in conversation history |

Agents never talk to each other. They pass the card along (acceptance criteria, plan, build notes, review result, evidence), and the orchestrator hands over only its path. That keeps every agent's context small and independent.

## Contents

| Item | Role | Tools | Limit enforced in code |
|---|---|---|---|
| `skills/ship` | orchestrator, started only by a human (`disable-model-invocation`) | – | step order, the red check and the 2-round limit |
| `skills/review` | checklist, severity levels, binary verdict | – | – |
| `skills/verify` | every criterion proven by a command | – | – |
| `skills/stack` | Next.js 16 + Supabase + Vercel: 10 rules from real incidents plus review checklist items; code patterns in `references/` | – | preloaded into builder and reviewer |
| `agents/planner` | task → card with criteria | Read, Grep, Glob, Write, Edit | hook: writes only `.crew/*.md` |
| `agents/builder` | implements one card | Read, Grep, Glob, Edit, Write, Bash | global hook |
| `agents/reviewer` | fresh-eyes review | Read, Grep, Glob, Bash, Edit | hook: Bash limited to `git diff/log/show…`, writes only the card |
| `agents/verifier` | evidence and the SHIP verdict | Read, Grep, Glob, Bash, Edit | hook: writes only the card; a diff fingerprint before and after catches any code change |
| `hooks/guard.sh` | for everyone | – | commit, push, `reset --hard`, `rm -rf /`, `.env`, private keys, environment dumps; blocks everything if `jq` is missing |
| `hooks/scope.sh` | per agent, wired from frontmatter | – | `card` and `readonly` modes |
| `skills/ship/red.sh` | red check in a throwaway worktree at HEAD: the suite must pass as is, then fail once the new tests are copied in | – | tests that pass without the change send the round back; the working tree is never touched |
| `skills/ship/fingerprint.sh` | fingerprint of working-tree changes (excluding `.crew/`) | – | a script that is executed, never loaded into context |
| `settings.json` | second layer | – | `deny` rules for commit, push and secrets |

## Design decisions

- **The smallest set that can be defended.** Each item has a reason to exist that no other item covers. Anthropic recommends starting with the simplest setup, and multi-agent systems burn many times more tokens. Hence 4 roles, not 40.
- **The reviewer never sees the builder's reasoning.** It judges the card and the diff the way an outsider would, with no attachment to code it "didn't write".
- **The verifier does not change code, and that is checked.** It needs Bash to run tests, so a tool list alone is not enough. The orchestrator fingerprints the diff before and after verification, and any difference means NO-SHIP. "Could not run" never counts as PASS.
- **Test-driven, and checked in code.** The planner maps every criterion to a test that fails today. The builder writes those tests first, sees them fail for the right reason, then writes the least code to pass and refactors. Then `red.sh` copies only the new tests onto the unchanged code and runs the suite, after checking that the suite passes there without them. If it still passes, the tests prove nothing, and the round goes back to the builder. A failure the script cannot attribute (command missing, suite already red) is reported as "cannot judge", never as red. "I wrote a test" is not enough; it has to fail without the change.
- **The planner writes only cards.** Planning cannot quietly turn into implementation.
- **A bounded loop.** At most 2 rounds of changes, then a human decides. Agents do not circle forever on your token budget.
- **Defence in depth.** The limits do not depend on the model's goodwill:
  1. the agent's tool list;
  2. `deny` rules;
  3. the global hook;
  4. the agent's own scope hook.
- **A human is the gate.** Commit and push are blocked by the hook and the `deny` rules; a human does them after reading the diff.
- **Honest limits.** Regex hooks catch the mistakes of a well-meaning agent, but they will not stop a deliberate bypass (for example a command assembled in a variable). Known gaps are `gap` rows in the tests: they pass through today, and the test reports it the moment one gets closed. Hard isolation means a container or a sandbox.
- **Model by role.** Opus thinks (plan, review); Sonnet executes (code, evidence).

## Stack knowledge: `skills/stack`

The skill has 3 levels of detail, so it never floods the context:
- **Skill description:** one sentence the model always sees.
- **`SKILL.md`:** 10 rules that builder and reviewer get at startup. Each one exists because of a real bug, for example:
  - Supabase's API silently caps results at 1000 rows by default;
  - a cron using a cookie-based client runs as anon and "succeeds" while doing nothing;
  - a `startsWith('/')` check lets a redirect to `/\evil.com` through;
  - Vercel functions reject bodies over 4.5 MB.
- **`references/`:** `nextjs.md`, `supabase.md` and `vercel.md` with ready-to-use code (the four Supabase clients, revoking default privileges, SECURITY DEFINER with `search_path`, `safeNext`, cron authorization). The agent reads only the file its task touches.

The knowledge comes from several production apps on this stack. Project names and client data were removed.

## Usage

```bash
cp -r .claude /path/to/your/project/     # hooks need jq
cd /path/to/your/project && claude
> /ship Polish letters vanish from slugs
```

The task card is created in `.crew/`. Agents can also be called on their own: `@agent-reviewer` reviews any diff.

## Tests

```bash
npm test
```

- `tests/guard.test.sh`: 26 cases for the global hook (18 blocks, 8 false alarms that must pass through) and 4 documented gaps.
- `tests/scope.test.sh`: 19 cases for the scope hook (path traversal, command chaining, newlines, substitution, `--output`).
- `tests/red.test.sh`: 11 cases for the red check on throwaway git repos: a real red, a test that passes without the change, code with no test, an untracked or nested test file, `.crew/` ignored, and the three "cannot judge" cases (missing command, suite already red, no commits). They also check that the working tree is untouched and the temporary worktree is removed.
- `tests/lint-config.mjs`: config consistency:
  - names match their files;
  - explicit tool lists;
  - no nested agents;
  - referenced skills and hooks exist;
  - every agent that writes, except the builder, has a scope hook;
  - every script in `/ship` exists, and the red check is in the flow.
- `demo/`: a small module with a real bug, on which the crew shows the full cycle.

## Real runs

[`examples/polish-slugs/`](examples/polish-slugs/) records one `/ship` on `demo/` with unedited artefacts. The task: "Polish letters vanish from slugs".

| | |
|---|---|
| Card | [card.md](examples/polish-slugs/card.md): 5 criteria, each mapped to a test with the reason it fails today, a plan with risks, then Red, Green, Refactor, red check, review and evidence |
| Red | the builder wrote 4 tests first: 4 failed for the right reason (e.g. `za-g-l-ja` instead of `zazolc-gesla-jazn`), 2 old ones passed |
| Red check | `red.sh` copied the new tests onto the unchanged code: 4 failed, so they prove the change. **OK** |
| Change | [change.diff](examples/polish-slugs/change.diff): `demo/slug.js` +18, `demo/slug.test.js` +23 (4 new tests, existing ones untouched) |
| Review | APPROVE in round 1. The reviewer also caught the builder's notes claiming `\u` escapes that are not in the diff: it judges the diff, not the story |
| Verify | 5/5 PASS, each criterion through its test plus a direct call; fingerprint unchanged; verdict **SHIP** |
| Hand-off | [handoff.md](examples/polish-slugs/handoff.md): diff and table for the human; nothing was committed |
| Cost | [run.json](examples/polish-slugs/run.json): 17 orchestrator turns, 195 s, $0.97 (Opus + Sonnet) |

**Second run: [`examples/slug-length/`](examples/slug-length/)**, recorded before the crew went test-first. The task: "cap slugs at 60 characters without cutting words".
- **The planner stopped instead of guessing.** The requirements conflict when the first word is longer than 60 characters. The planner recorded it as an open question with a recommendation, and the orchestrator asked the human before building ([handoff.md](examples/slug-length/handoff.md), turn 1).
- **After the answer "a" the cycle carried on.** The choice went into the card as a new criterion, AC5. Then: build, APPROVE in round 1, 5/5 PASS, SHIP. $1.37 in total ([run.json](examples/slug-length/run.json)).
- **A deviation was reported, not hidden.** The answer arrived through `claude -p --resume`, which is a new process, and the skill's `allowed-tools` grant no longer applied there. So the orchestrator compared `git diff` and `git status` by hand and said so in the hand-off. Within one interactive session the script is pre-approved (confirmed by a separate test).

To reproduce: clone the repo, run `claude` in it and type `/ship` with the same task.
