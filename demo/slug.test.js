import { test } from 'node:test'
import assert from 'node:assert/strict'
import { slugify } from './slug.js'

test('lowercases and joins words with dashes', () => {
  assert.equal(slugify('Hello World'), 'hello-world')
})

test('trims separators at the ends', () => {
  assert.equal(slugify('  --Ship it!--  '), 'ship-it')
})
