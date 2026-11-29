// Least squares cost = a*uncachedInput + b*cacheRead + c*output (no intercept), per model, over every N=0 run.
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';

const root = process.argv[2];
const sets = [['A', 'night/a-fixed', 'a'], ['B', 'grid-final', 'b'], ['F', 'night/f-grid', 'f'], ['G', 'grid-final', 'g'], ['GS2', 'gs2/grid', 'gs']];

function solve3(A, y) {
  const n = 3, M = Array.from({ length: n }, () => Array(n).fill(0)), v = Array(n).fill(0);
  for (let r = 0; r < A.length; r++) for (let i = 0; i < n; i++) { v[i] += A[r][i] * y[r]; for (let j = 0; j < n; j++) M[i][j] += A[r][i] * A[r][j]; }
  for (let i = 0; i < n; i++) {
    const p = M[i][i];
    for (let j = i; j < n; j++) M[i][j] /= p; v[i] /= p;
    for (let k = 0; k < n; k++) if (k !== i) { const f = M[k][i]; for (let j = i; j < n; j++) M[k][j] -= f * M[i][j]; v[k] -= f * v[i]; }
  }
  return v;
}

for (const m of ['luna', 'gemini', 'deepseek']) {
  const rows = [];
  for (const [label, dir, c] of sets) {
    const d = join(root, dir);
    for (const f of readdirSync(d).filter(f => new RegExp(`^T.*_${c}_.*${m}.*\\.json$`).test(f))) {
      const u = JSON.parse(readFileSync(join(d, f), 'utf-8')).usage;
      rows.push({ label, x: [(u.inputTokens || 0) + (u.cacheCreationTokens || 0), u.cacheReadTokens || 0, u.outputTokens || 0], y: u.cost });
    }
  }
  const [a, b, c] = solve3(rows.map(r => r.x), rows.map(r => r.y));
  const pred = r => a * r.x[0] + b * r.x[1] + c * r.x[2];
  const mean = rows.reduce((s, r) => s + r.y, 0) / rows.length;
  const ssr = rows.reduce((s, r) => s + (r.y - pred(r)) ** 2, 0), sst = rows.reduce((s, r) => s + (r.y - mean) ** 2, 0);
  console.log(m, `$/M uncached ${(a * 1e6).toFixed(3)} cacheRead ${(b * 1e6).toFixed(3)} output ${(c * 1e6).toFixed(3)} R2 ${(1 - ssr / sst).toFixed(3)}`);
  for (const [label] of sets) {
    const g = rows.filter(r => r.label === label);
    const actual = g.reduce((s, r) => s + r.y, 0), fitted = g.reduce((s, r) => s + pred(r), 0);
    console.log('  ', label.padEnd(4), `actual/fitted ${(actual / fitted).toFixed(2)}`);
  }
}

// Per-run deepseek price ratio against the luna-style list price fitted on non-B runs, by UTC hour of the run.
if (process.argv[3] === 'hours') {
  const runs = [];
  for (const [label, dir, c] of sets) {
    const d = join(root, dir);
    for (const f of readdirSync(d).filter(f => new RegExp(`^T.*_${c}_.*deepseek.*\\.json$`).test(f))) {
      const r = JSON.parse(readFileSync(join(d, f), 'utf-8'));
      const u = r.usage;
      runs.push({ label, t: r.timestamp, x: [(u.inputTokens || 0) + (u.cacheCreationTokens || 0), u.cacheReadTokens || 0, u.outputTokens || 0], y: u.cost });
    }
  }
  const fitOn = runs.filter(r => r.label !== 'B');
  const [a, b, c] = solve3(fitOn.map(r => r.x), fitOn.map(r => r.y));
  const byKey = {};
  for (const r of runs) {
    const key = `${r.t.slice(0, 10)} ${r.t.slice(11, 13)}h ${r.label}`;
    (byKey[key] ??= []).push(r.y / (a * r.x[0] + b * r.x[1] + c * r.x[2]));
  }
  for (const [k, v] of Object.entries(byKey).sort()) console.log(k.padEnd(20), `n ${String(v.length).padStart(2)}`, `ratio ${(v.reduce((s, x) => s + x, 0) / v.length).toFixed(2)}`);
}

// Deepseek repriced: price list fitted on the runs from a stable price window (A, F, GS2), applied to every condition.
if (process.argv[3] === 'reprice') {
  const runs = [];
  for (const [label, dir, c] of sets) {
    const d = join(root, dir);
    for (const f of readdirSync(d).filter(f => new RegExp(`^T.*_${c}_.*deepseek.*\\.json$`).test(f))) {
      const u = JSON.parse(readFileSync(join(d, f), 'utf-8')).usage;
      runs.push({ label, x: [(u.inputTokens || 0) + (u.cacheCreationTokens || 0), u.cacheReadTokens || 0, u.outputTokens || 0], y: u.cost });
    }
  }
  const fitOn = runs.filter(r => ['A', 'F', 'GS2'].includes(r.label));
  const [a, b, c] = solve3(fitOn.map(r => r.x), fitOn.map(r => r.y));
  const avg = fitOn.reduce((s, r) => s + r.y, 0) / fitOn.length;
  const pred = r => a * r.x[0] + b * r.x[1] + c * r.x[2];
  const r2 = 1 - fitOn.reduce((s, r) => s + (r.y - pred(r)) ** 2, 0) / fitOn.reduce((s, r) => s + (r.y - avg) ** 2, 0);
  console.log(`$/M uncached ${(a * 1e6).toFixed(3)} cacheRead ${(b * 1e6).toFixed(3)} output ${(c * 1e6).toFixed(3)} R2 ${r2.toFixed(3)}`);
  for (const [label] of sets) {
    const g = runs.filter(r => r.label === label);
    console.log(label.padEnd(4), `repriced $${(g.reduce((s, r) => s + pred(r), 0) / g.length).toFixed(5)}/run`);
  }
}
