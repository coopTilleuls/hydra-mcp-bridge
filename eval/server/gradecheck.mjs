import { verifyApiState, verifyApiStateChained } from '/home/soyuka/hydra-eval/gateway/eval/run.mjs';
import { TASKS } from '/home/soyuka/hydra-eval/gateway/eval/tasks.mjs';
const g = id => TASKS.find(t => t.id === id).goal;
const grade = id => (g(id).type === 'api_state_chained' ? verifyApiStateChained : verifyApiState)(g(id));
console.log(process.argv[2], 'T2.1', JSON.stringify(grade('T2.1')), 'T4.2', JSON.stringify(grade('T4.2')));
