// Mean cost per run on the 5 scaling tasks, per model, API size and condition. Deepseek is repriced at the list fitted
// on its stable price window (cost-fit.mjs reprice), since its billed price moved during the runs.
import { readFileSync, readdirSync, existsSync } from 'node:fs';
import { join } from 'node:path';

const root = process.argv[2];
const SCALING = ['T1.1', 'T1.3', 'T2.1', 'T2.4', 'T4.1'];
const DEEPSEEK = [0.051e-6, 0.018e-6, 0.567e-6];
const dirs = [
  ['0', 'grid-final'], ['0', 'night/f-grid'], ['0', 'gs2/grid'],
  ...['10', '40', '100'].flatMap(n => [[n, `scaling-fresh/n${n}`], [n, `gs2/scaling/n${n}`], [n, `night/f-scaling/n${n}`], [n, `scaling/n${n}`]]),
];

const cell = {};
for (const [n, dir] of dirs) {
  const d = join(root, dir);
  if (!existsSync(d)) continue;
  for (const f of readdirSync(d).filter(f => /^T.*\.json$/.test(f))) {
    const r = JSON.parse(readFileSync(join(d, f), 'utf-8'));
    if (!SCALING.includes(r.taskId) || typeof r.usage?.cost !== 'number') continue;
    const model = ['luna', 'gemini', 'deepseek'].find(m => r.modelSlug.includes(m));
    const u = r.usage;
    const cost = model === 'deepseek'
      ? DEEPSEEK[0] * ((u.inputTokens || 0) + (u.cacheCreationTokens || 0)) + DEEPSEEK[1] * (u.cacheReadTokens || 0) + DEEPSEEK[2] * (u.outputTokens || 0)
      : u.cost;
    const cond = dir.startsWith('gs2') && r.condition === 'GS' ? 'GS2' : r.condition;
    if (dir === 'grid-final' && cond === 'GS') continue;
    // luna's G and GS before the cache fix are stale, scaling-fresh replaces them; old GS lacks the list-all fallback.
    if (dir.startsWith('scaling/') && (model === 'luna' && ['G', 'GS'].includes(cond) || cond === 'GS')) continue;
    if (dir.startsWith('scaling-fresh') && cond === 'GS') continue;
    ((cell[model] ??= {})[n] ??= {})[cond] ??= [];
    cell[model][n][cond].push(cost);
  }
}

for (const [model, sizes] of Object.entries(cell)) {
  console.log(model);
  for (const n of ['0', '10', '40', '100']) {
    if (!sizes[n]) continue;
    const parts = Object.entries(sizes[n]).sort().map(([c, v]) => `${c} ${(1000 * v.reduce((s, x) => s + x, 0) / v.length).toFixed(2)} (${v.length})`);
    console.log('  N=' + n.padEnd(4), parts.join('  '));
  }
}
