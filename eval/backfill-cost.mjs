#!/usr/bin/env node
// Results written before 2026-11-29 have no usage.cost. The OpenCode JSON log of each run (oc-isolated.sh keeps it in
// ~/hydra-eval/raw on the eval server) has the cost OpenRouter billed per step, keyed by the result's sessionId.
// Usage: node eval/backfill-cost.mjs <raw log dir> <result dir>...
import { readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';

import { sumUsage } from './adapters/opencode.mjs';

export function backfillCost(result, events) {
  if (typeof result.usage?.cost === 'number') return result;
  const usage = sumUsage(events);
  if (usage.promptTokens !== result.usage?.promptTokens) {
    throw new Error(`${result.sessionId}: prompt tokens ${usage.promptTokens} in the raw log, ${result.usage?.promptTokens} in the result`);
  }
  return { ...result, usage: { ...result.usage, cost: usage.cost, costSource: 'raw-log' } };
}

const parse = text => text.split('\n').filter(Boolean).flatMap(line => { try { return [JSON.parse(line)]; } catch { return []; } });

function main([rawDir, ...dirs]) {
  const logs = {};
  for (const f of readdirSync(rawDir).filter(f => f.endsWith('.jsonl'))) {
    const events = parse(readFileSync(join(rawDir, f), 'utf-8'));
    const id = events.find(ev => ev.sessionID)?.sessionID;
    if (id) logs[id] = events;
  }

  for (const dir of dirs) {
    let filled = 0, missing = 0, refused = 0;
    for (const f of readdirSync(dir).filter(f => /^T.*\.json$|^P.*\.json$/.test(f))) {
      const path = join(dir, f);
      const result = JSON.parse(readFileSync(path, 'utf-8'));
      if (typeof result.usage?.cost === 'number') continue;
      if (!logs[result.sessionId]) { missing++; continue; }
      try {
        writeFileSync(path, JSON.stringify(backfillCost(result, logs[result.sessionId]), null, 2));
        filled++;
      } catch (err) {
        console.error(`${f}: ${err.message}`);
        refused++;
      }
    }
    console.log(`${dir}: ${filled} filled, ${missing} without a raw log, ${refused} refused`);
  }
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) main(process.argv.slice(2));
