import assert from 'node:assert/strict';
import { test } from 'node:test';

import { backfillCost } from './backfill-cost.mjs';

const step = (input, cost) => ({ type: 'step_finish', part: { tokens: { input, output: 1, cache: { read: 0, write: 0 } }, cost } });
const result = promptTokens => ({ sessionId: 's1', usage: { promptTokens } });

test('the cost of the raw log is written when its prompt tokens match the result', () => {
  const r = backfillCost(result(30), [step(10, 0.001), step(20, 0.002)]);

  assert.equal(r.usage.cost, 0.003);
  assert.equal(r.usage.costSource, 'raw-log');
});

test('a raw log whose prompt tokens differ is refused', () => {
  assert.throws(() => backfillCost(result(31), [step(10, 0.001), step(20, 0.002)]), /prompt tokens 30 in the raw log, 31 in the result/);
});

test('a result that already has a cost is left alone', () => {
  const r = { sessionId: 's1', usage: { promptTokens: 10, cost: 0.5 } };

  assert.equal(backfillCost(r, [step(10, 0.001)]), r);
});
