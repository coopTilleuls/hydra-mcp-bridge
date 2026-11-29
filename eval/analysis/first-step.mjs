// First-step prompt tokens (system prompt + tool definitions + user message) and steps per run, per model, size and
// condition, read off the scaling runs. Probes measure the same first step; this covers F, which never had probes.
import { readFileSync, readdirSync, existsSync } from 'node:fs';
import { join } from 'node:path';

const root = process.argv[2];
const SCALING = ['T1.1', 'T1.3', 'T2.1', 'T2.4', 'T4.1'];
const OPS = { 0: 19, 10: 69, 40: 219, 100: 519 };
const dirs = [
  ['0', 'grid-final'], ['0', 'night/f-grid'], ['0', 'gs2/grid'],
  ...['10', '40', '100'].flatMap(n => [[n, `scaling-fresh/n${n}`], [n, `gs2/scaling/n${n}`], [n, `night/f-scaling/n${n}`], [n, `scaling/n${n}`]]),
];
const median = a => { const s = [...a].sort((x, y) => x - y); return s[Math.floor(s.length / 2)]; };

const cell = {};
for (const [n, dir] of dirs) {
  const d = join(root, dir);
  if (!existsSync(d)) continue;
  for (const f of readdirSync(d).filter(f => /^T.*\.json$/.test(f))) {
    const r = JSON.parse(readFileSync(join(d, f), 'utf-8'));
    if (!SCALING.includes(r.taskId) || !r.usage?.stepPromptTokens?.length) continue;
    const model = ['luna', 'gemini', 'deepseek'].find(m => r.modelSlug.includes(m));
    const cond = dir.startsWith('gs2') && r.condition === 'GS' ? 'GS2' : r.condition;
    if (dir === 'grid-final' && cond === 'GS') continue;
    if (dir.startsWith('scaling/') && (model === 'luna' && ['G', 'GS'].includes(cond) || cond === 'GS')) continue;
    if (dir.startsWith('scaling-fresh') && cond === 'GS') continue;
    (((cell[model] ??= {})[cond] ??= {})[n] ??= []).push(r.usage.stepPromptTokens);
  }
}

for (const [model, conds] of Object.entries(cell)) {
  console.log(model);
  for (const [cond, sizes] of Object.entries(conds).sort()) {
    const ns = ['0', '10', '40', '100'].filter(n => sizes[n]);
    const first = ns.map(n => median(sizes[n].map(s => s[0])));
    const steps = ns.map(n => (sizes[n].reduce((a, s) => a + s.length, 0) / sizes[n].length).toFixed(1));
    const slope = ns.length > 1 ? ((first.at(-1) - first[0]) / (OPS[ns.at(-1)] - OPS[ns[0]])).toFixed(1) : '';
    console.log('  ', cond.padEnd(4), `first step ${first.join(' → ')}`, `tokens/op ${slope}`, `steps ${steps.join(' → ')}`);
  }
}
