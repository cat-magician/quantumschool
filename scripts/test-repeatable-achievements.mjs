/** Run against the same isolated PostgreSQL runtime as test-enrollment-achievement.mjs. */
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { randomUUID } from 'node:crypto';
import { PGlite } from '../artifacts/achievements/sql-test-runtime/node_modules/@electric-sql/pglite/dist/index.js';

const schema = await readFile(new URL('../supabase/schema.sql', import.meta.url), 'utf8');
const featureSql = schema.split('-- repeatable-achievements:start')[1].split('-- repeatable-achievements:end')[0];
const db = new PGlite();
const admin = randomUUID(), student = randomUUID(), owner = randomUUID();
const levels = [
  { title: 'Свет', image_url: '/two.png', threshold: 3 },
  { title: 'Звезда', image_url: '/three.png', threshold: 2 },
];
const code = 'photons';
async function login(id) {
  await db.query("SELECT set_config('request.jwt.claim.sub', $1, false)", [id]);
  await db.exec('SET ROLE authenticated');
}
async function grant(recipients, quantity = 1, tiers = levels, requestId = randomUUID(), target = code) {
  return db.query('SELECT public.grant_repeatable_achievement($1,$2,$3,$4,$5,$6,$7,$8,$9)',
    [target, 'Фотоны', 'Описание', '', '/one.png', JSON.stringify(tiers), recipients, quantity, requestId]);
}
async function notices() {
  return (await db.query('SELECT payload FROM public.achievement_level_notices WHERE seen_at IS NULL ORDER BY serial_no')).rows.map((r) => r.payload);
}
try {
  await db.exec(`
    CREATE ROLE anon; CREATE ROLE authenticated; CREATE SCHEMA auth; CREATE SCHEMA private;
    CREATE TABLE auth.users(id uuid PRIMARY KEY);
    CREATE TABLE public.user_profiles(id uuid PRIMARY KEY, role text);
    CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql AS $$ SELECT current_setting('request.jwt.claim.sub')::uuid $$;
    GRANT USAGE ON SCHEMA auth, private TO authenticated;
  `);
  for (const role of ['is_staff','is_superadmin']) {
    await db.exec(schema.match(new RegExp('CREATE OR REPLACE FUNCTION private\\.' + role + '\\(\\)[\\s\\S]*?\\$\\$;'))[0]);
  }
  await db.exec(schema.match(/CREATE TABLE IF NOT EXISTS achievements \([\s\S]*?\n\);/)[0]);
  await db.exec(schema.match(/CREATE TABLE IF NOT EXISTS public\.achievement_definitions \([\s\S]*?\n\);/)[0]);
  await db.exec('ALTER TABLE achievements ADD code text, ADD seen_at timestamptz; CREATE UNIQUE INDEX uq ON achievements(user_id,code)');
  await db.exec(featureSql);
  await db.exec(featureSql);
  for (const [id, role] of [[admin,'admin'],[student,'student'],[owner,'superadmin']]) {
    await db.query('INSERT INTO auth.users VALUES ($1)',[id]);
    await db.query('INSERT INTO user_profiles VALUES ($1,$2)',[id,role]);
  }
  await db.exec("INSERT INTO achievement_definitions(code,title,is_system) VALUES ('system','Системная',true),('old','Старая',false)");
  await db.query("INSERT INTO achievements(user_id,code,title) VALUES ($1,'old','Старая')", [student]);
  await login(student);
  await assert.rejects(grant([student]), /forbidden/);
  await login(admin);
  await assert.rejects(grant([],1,levels,randomUUID(),'system'), /forbidden/);
  await assert.rejects(grant([],1,levels,randomUUID(),'old'), /forbidden/);
  await grant([]);
  const key = randomUUID();
  await grant([student, student], 1, levels, key);
  await grant([student], 1, levels, key);
  await grant([student], 2);
  await grant([student], 4);
  assert.equal((await notices()).length, 0, 'Admin cannot see student notices');
  await login(student);
  const items = await notices();
  assert.deepEqual(items.map((r) => r.level), [1,2,2,3]);
  assert.equal(items.at(-1).source_image, '/two.png');
  assert.equal(items.at(-1).image_url, '/three.png');
  await db.exec('SELECT public.mark_achievements_seen(ARRAY(SELECT id FROM achievement_level_notices))');
  assert.equal((await notices()).length, 0);
  await login(admin);
  await assert.rejects(grant([],1,[levels[0]]), /нельзя удалять уровни/);
  await grant([student], 5);
  await grant([],1,[...levels,{title:'Новый', image_url:'/four.png', threshold:2}]);
  await login(student);
  assert.deepEqual((await notices()).map((r) => r.level), [2,3,4], 'Adding a tier converts existing stock');
  await login(owner);
  await grant([student],2,levels,randomUUID(),'old');
  await db.exec('RESET ROLE');
  const held = await db.query('SELECT code,copies FROM achievements ORDER BY code');
  assert.deepEqual(held.rows,[{code:'old',copies:3},{code,copies:12}]);
  const award = (await db.query('SELECT id FROM achievements WHERE user_id=$1 AND code=$2', [student, code])).rows[0].id;
  async function revoke(expected, qty, request = randomUUID(), id = award, target = code) {
    return (await db.query('SELECT public.revoke_repeatable_copies($1,$2,$3,$4,$5) AS result',
      [target,id,expected,qty,request])).rows[0].result;
  }
  await login(student);
  await assert.rejects(revoke(12,1), /forbidden/);
  await login(admin);
  await assert.rejects(revoke(12,1,randomUUID(),award,'system'), /только у повторяемой/);
  await assert.rejects(revoke(12,13), /количество/);
  const correction = randomUUID();
  assert.equal((await revoke(12,10,correction)).remaining,2);
  assert.equal((await revoke(12,10,correction)).remaining,2);
  await assert.rejects(revoke(12,1), /изменилось/);
  await login(student);
  assert.deepEqual((await notices()).filter((r) => r.title !== 'Свет').map((r) => r.level), []);
  await login(admin);
  await revoke(2,2);
  await grant([student], 1, levels);
  await grant([student], 1, levels);
  await grant([student], 1, levels);
  await db.exec('RESET ROLE');
  const newId = (await db.query('SELECT id FROM achievements WHERE user_id=$1 AND code=$2', [student, code])).rows[0].id;
  await login(admin);
  await revoke(3,1,randomUUID(),newId);
  await login(student);
  assert.deepEqual((await notices()).filter((r) => r.title === 'Фотоны').map((r) => r.quantity), [1,1]);
  await login(admin);
  await revoke(2,2,randomUUID(),newId);
  await grant([student],5,[],randomUUID(),'batch');
  await db.exec('RESET ROLE');
  const batchId = (await db.query("SELECT id FROM achievements WHERE code='batch'")).rows[0].id;
  assert.equal((await db.query('SELECT copies FROM achievements WHERE code=$1',[code])).rows.length,0);
  await login(admin);
  await revoke(5,2,randomUUID(),batchId,'batch');
  await login(student);
  assert.equal((await notices()).at(-1).quantity,3);
  const quickCode = 'quick';
  await login(admin);
  await grant([student], 1, levels, randomUUID(), quickCode);
  await db.exec('RESET ROLE');
  const getTemplate = async () => (await db.query('SELECT * FROM achievement_definitions WHERE code=$1',[quickCode])).rows[0];
  const template = await getTemplate();
  const quickId = (await db.query('SELECT id FROM achievements WHERE code=$1',[quickCode])).rows[0].id;
  async function addOne(requestId = randomUUID(), target = quickCode) {
    return (await db.query('SELECT public.grant_one_achievement_copy($1,$2,$3) AS result',
      [target, quickId, requestId])).rows[0].result;
  }
  await login(student);
  await assert.rejects(addOne(), /forbidden/);
  await login(admin);
  await assert.rejects(addOne(randomUUID(), 'system'), /недоступен/);
  const once = randomUUID();
  assert.equal((await addOne(once)).remaining,2);
  assert.equal((await addOne(once)).remaining,2);
  assert.equal((await addOne()).remaining,3);
  await login(student);
  const quickNotices = (await db.query('SELECT payload FROM achievement_level_notices WHERE code=$1 ORDER BY serial_no',[quickCode])).rows;
  assert.deepEqual(quickNotices.map(r => [r.payload.level,r.payload.quantity]),[[1,1],[1,1],[2,1]]);
  await login(admin);
  await revoke(3,3,randomUUID(),quickId,quickCode);
  await assert.rejects(addOne(), /Получатель изменился/);
  await db.exec('RESET ROLE');
  assert.deepEqual(await getTemplate(),template);
  const editable = 'editable';
  await login(admin);
  const edit = (tiers) => grant([],1,tiers,randomUUID(),editable);
  const setFirst = (threshold) => [{ ...levels[0], threshold }, levels[1]];
  const pending = async () => (await db.query('SELECT payload FROM achievement_level_notices WHERE code=$1 AND seen_at IS NULL ORDER BY serial_no',[editable])).rows.map(r => [r.payload.level,r.payload.quantity,r.payload.threshold]);
  await grant([student],8,levels,randomUUID(),editable);
  await grant([owner],4,levels,randomUUID(),editable);
  await assert.rejects(edit(setFirst(1)), /две копии/);
  await edit(setFirst(5));
  await login(student);
  assert.deepEqual(await pending(),[[2,1,5]]);
  await login(owner);
  assert.deepEqual(await pending(),[]);
  await edit(setFirst(2));
  await edit(setFirst(2));
  await login(student);
  assert.deepEqual(await pending(),[[2,1,2],[2,3,2],[3,2,2]]);
  await login(owner);
  assert.deepEqual(await pending(),[[2,2,2],[3,1,2]]);
  await edit([setFirst(2)[0],{...levels[1],threshold:3}]);
  await login(student);
  assert.deepEqual(await pending(),[[2,1,2],[2,3,2],[3,1,3]]);
  await db.exec('RESET ROLE');
  const stocks = await db.query('SELECT copies FROM achievements WHERE code=$1 ORDER BY copies',[editable]);
  assert.deepEqual(stocks.rows.map(r => r.copies),[4,8]);
  console.log('OK: editable thresholds on issued tiers, multiple holders, cascading recalculation and pending notices');
  console.log('OK: quick grant only affects selected award, merges on third copy, and handles retries');
  console.log('OK: correction, downgrade 3 to 2, stale balances, independent notices, retry and full removal');
  console.log('OK: staff access, unique requests, multi-level grants, retroactive merges, legacy copy, private notices and acknowledgement');
} finally { await db.close(); }
