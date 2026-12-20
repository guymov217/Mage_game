// node tools/playtest_win/playtest_compare_test.mjs
// Exercise the standalone page in memory. No sample file or browser storage.
import { readFileSync } from 'node:fs';
import { strict as assert } from 'node:assert';
import { runInNewContext } from 'node:vm';

const html = readFileSync(new URL('Compare_Ordan.html', import.meta.url), 'utf8');
const js = html.split('<script>')[1].split('</script>')[0];
function page(storage = new Map()) {
  const element = () => ({
    children: [],
    append(child) { this.children.push(child) },
    replaceChildren() { this.children = [] }
  });
  const ids = new Map();
  const document = {
    createElement: element,
    getElementById(id) {
      if (!ids.has(id)) ids.set(id, element());
      return ids.get(id);
    }
  };
  const localStorage = {
    setItem: (k,v) => storage.set(k,v),
    getItem: k => storage.get(k),
    removeItem: k => storage.delete(k)
  };
  return runInNewContext(js + '\n({rows,answers,merge,refresh,persist,archive,answer,review,get})',
    {document, localStorage});
}

const game = (id, role) => {
  const score = [0,2];
  const casting = (key) => ({
    casts: 2, clean: 2, backfires: 0, fizzled: 0, refused: 0, cancelled: 0,
    readings: 2, accuracy_sum: 1.4, pairs: {[key]: {uses: 2, contacts: 1, blocked: 0, missed: 1}}
  });
  return {
    game: 'Ordan', version: 1, role, session: String(id), finished: true, score, winner: 1,
    added_rtt_ms: 0, snapshots: 100, trace_seen: [true,true], ward_hits: [0,1],
    evidence: {schema: 1, source: 'network', arena: 'courtyard'},
    ...(role === 'host' ? {casting: [1,2].map(() => [casting('fire+water'), casting('water+fire')])} : {}),
    rounds: [1,2].map(round => ({
      round, duration_s: 90, score: [0,round], lost: [10,2], winner: 1, cause: 'time'
    }))
  };
};
const feedback = {humans: true, players: [
  {level: 'experienced', visibility: 3, difficulty: 1, again: 'no'},
  {level: 'beginner', visibility: 5, difficulty: 3, again: 'yes'}
]};
const storage = new Map();
const p = page(storage);
const stats = () => p.review(p.rows());
for (const id of [1,2,3,4,5,6,7,8]) {
  const host = game(id, 'host'), guest = game(id, 'guest');
  if (id === 1) { host.unused = 'private'; guest.note = 'private' }
  if (id === 2) { host.evidence.source = 'simulation'; guest.evidence.source = 'simulation' }
  if (id === 3) { delete host.evidence; delete guest.evidence }
  if (id === 4) guest.rounds[0].duration_s = 72;
  if (id === 5) guest.finished = false;
  if (id === 6) host.bot_tier = 2;
  if (id === 7) p.merge(game(id,'bot'));
  else p.merge(host);
  if (id !== 1) p.merge(guest);
  if (id === 8) p.merge({...host, winner: 0});
}
assert.equal(stats().ready, 0);
p.merge(game(1,'guest'));
p.merge(game(1,'host'));
assert.equal(stats().ready, 1);
assert.equal(stats().matches, 0);
for (let i=1;i<=8;i++) p.answers.set(String(i), p.answer(feedback));
p.refresh();
const s = stats();
assert.equal(s.matches, 1);
assert.equal(s.novice.wins, 2);
assert.equal(s.novice.rounds, 2);
assert.equal(s.pairs['fire+water'].picks, 2);
assert.equal(s.pairs['fire+water'].uses, 4);
assert.equal(s.pairs['fire+water'].wins, 0);
assert.equal(s.pairs['water+fire'].wins, 2);
assert.equal(s.pairs['water+fire'].pick_rate, 0.5);
assert.equal(s.feedback.visibility.length, 2);
p.persist();
assert.ok(!JSON.stringify(p.archive()).includes('private'));
const reload = page(storage);
assert.equal(reload.review(reload.rows()).matches, 1);
const restored = page();
restored.merge(JSON.parse(JSON.stringify(p.archive())));
assert.equal(restored.review(restored.rows()).matches, 1);
for (let i=9;i<=27;i++){
  p.merge(game(i,'host'));
  p.merge(game(i,'guest'));
  p.answers.set(String(i),p.answer(feedback));
}
assert.equal(stats().matches, 20);
assert.equal(stats().novice.rounds, 40);
assert.throws(()=>p.merge({...game(100,'guest'), winner: 99}));
assert.throws(()=>p.merge({...game(100,'host'), score: ['bad',0]}));
console.log('Playtest comparison checks passed (in-memory fixtures only).');
