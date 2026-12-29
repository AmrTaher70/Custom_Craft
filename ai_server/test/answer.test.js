import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { DatabaseSync } from 'node:sqlite';
import { beforeEach, test } from 'node:test';

import { answer } from '../src/answer.js';
import { countUse } from '../src/count_use.js';

const PNG = new Uint8Array([0x89, 0x50, 0x4e, 0x47, 1, 2, 3]);
const OURS = 'https://app.example';

let env, calls, guard, given, feedback;

beforeEach(() => {
  calls = [];
  given = 0;
  guard = async () => ({ response: { safe: true } });
  feedback = new DatabaseSync(':memory:');
  feedback.exec(readFileSync(new URL('../feedback.sql', import.meta.url), 'utf8'));
  const db = new DatabaseSync(':memory:');
  db.exec(`CREATE TABLE uses (day TEXT, kind TEXT, person TEXT, count INTEGER,
    PRIMARY KEY (day, kind, person))`);
  const sql = {
    exec: (query, ...values) => {
      const rows = db.prepare(query).all(...values);
      return { toArray: () => rows };
    },
  };
  env = {
    WEB_APPS: `${OURS} https://other.example`,
    PICTURES_PER_PERSON: 2,
    PICTURES_FOR_ALL: 3,
    CUTOUTS_PER_PERSON: 2,
    CUTOUTS_FOR_ALL: 3,
    FEEDBACK_PER_PERSON: 2,
    FEEDBACK_FOR_ALL: 3,
    FEEDBACK: {
      prepare: (query) => ({
        bind: (...values) => ({
          run: async () => feedback.prepare(query).run(...values),
        }),
      }),
    },
    ALLOWANCE: {
      idFromName: (name) => name,
      get: () => ({
        take: async (use) => countUse(sql, use),
        giveBack: async () => given++,
      }),
    },
    AI: {
      run: async (model, input) => {
        calls.push([model, input]);
        if (model.includes('guard')) return guard();
        if (model.includes('mistral')) return { response: ' a red cat\n' };
        return { image: btoa('picture') };
      },
    },
    IMAGES: {
      input: () => ({
        transform: (options) => {
          calls.push(['transform', options]);
          return {
            output: async () => ({ response: () => new Response('cutout') }),
          };
        },
      }),
    },
  };
});

const post = (path, body, { person = '1.1.1.1', origin = OURS } = {}) =>
  answer(
    new Request(`https://ai.example${path}`, {
      method: 'POST',
      body,
      headers: {
        'CF-Connecting-IP': person,
        ...(origin && { Origin: origin }),
      },
    }),
    env,
  );
const draw = (prompt, options) =>
  post('/pictures', JSON.stringify({ prompt }), options);
const refused = async (response, status, code) => {
  assert.equal(response.status, status);
  assert.deepEqual(await response.json(), { code });
};

test('draws a picture', async () => {
  const response = await draw(' a red cat ');
  assert.equal(response.status, 200);
  assert.equal(response.headers.get('Content-Type'), 'image/jpeg');
  assert.equal(response.headers.get('Access-Control-Allow-Origin'), OURS);
  assert.equal(await response.text(), 'picture');
  assert.equal(calls.at(-1)[1].prompt, 'a red cat');
});

test('translates Arabic before it is checked and drawn', async () => {
  await draw('قطة حمراء');
  assert.deepEqual(
    calls.map(([model]) => model.split('/').at(-1)),
    ['mistral-small-3.1-24b-instruct', 'llama-guard-3-8b', 'flux-1-schnell'],
  );
  assert.match(calls[1][1].messages[0].content, /a red cat/);
  assert.equal(calls[2][1].prompt, 'a red cat');
});

test('refuses harmful prompts, in both forms of the answer', async () => {
  guard = async () => ({ response: { safe: false, categories: ['S1'] } });
  await refused(await draw('something bad'), 422, 'prompt_refused');
  guard = async () => ({ response: 'unsafe\nS1' });
  await refused(await draw('something bad'), 422, 'prompt_refused');
  assert.ok(!calls.some(([model]) => model.includes('flux')));
  assert.equal(given, 0);
});

test('draws nothing when the prompt cannot be checked', async () => {
  guard = async () => ({});
  await refused(await draw('a cat'), 422, 'prompt_refused');
  guard = async () => Promise.reject(new Error('down'));
  await refused(await draw('a cat'), 502, 'ai_failed');
  assert.equal(given, 1);
});

test('refuses empty, odd and long prompts without counting them', async () => {
  for (const body of ['', '{', '{}', '{"prompt":" "}', '{"prompt":5}']) {
    await refused(await post('/pictures', body), 400, 'no_prompt');
  }
  await refused(await draw('x'.repeat(501)), 400, 'prompt_too_long');
  assert.equal((await draw('a cat')).status, 200);
  assert.equal((await draw('a cat')).status, 200);
});

test('limits one person, and everybody together', async () => {
  await draw('a cat');
  await draw('a cat');
  await refused(await draw('a cat'), 429, 'your_limit');
  assert.equal((await draw('a cat', { person: '2.2.2.2' })).status, 200);
  await refused(await draw('a cat', { person: '3.3.3.3' }), 429, 'our_limit');
  assert.equal((await post('/cutouts', PNG)).status, 200);
});

test('cuts out a photo', async () => {
  const response = await post('/cutouts', PNG);
  assert.equal(response.headers.get('Content-Type'), 'image/png');
  assert.equal(await response.text(), 'cutout');
  assert.deepEqual(calls, [['transform', { segment: 'foreground' }]]);
});

test('takes only photos of a sensible size', async () => {
  await refused(await post('/cutouts', '<svg/>'), 415, 'not_a_photo');
  const large = new Uint8Array(10 * 1024 * 1024 + 1);
  await refused(await post('/cutouts', large), 413, 'photo_too_large');
});

test('answers our web app and phones, and no other page', async () => {
  await refused(
    await draw('a cat', { origin: 'https://evil.example' }),
    403,
    'unknown_app',
  );
  assert.equal((await draw('a cat', { origin: null })).status, 200);
});

test('answers the question that browsers ask first', async () => {
  const response = await answer(
    new Request('https://ai.example/pictures', {
      method: 'OPTIONS',
      headers: { Origin: OURS },
    }),
    env,
  );
  assert.equal(response.status, 204);
  assert.equal(
    response.headers.get('Access-Control-Allow-Headers'),
    'Content-Type',
  );
});

test('has no other addresses', async () => {
  await refused(await post('/admin', ''), 404, 'not_found');
  await refused(
    await answer(new Request('https://ai.example/pictures'), env),
    405,
    'not_allowed',
  );
});

const tell = (feedback, options) =>
  post('/feedback', JSON.stringify(feedback), options);

test('keeps feedback without saying who sent it', async () => {
  const response = await tell({
    kind: 'bug',
    message: " It's broken'); DROP TABLE feedback;-- ",
    about: 'x'.repeat(500),
  });
  assert.equal(response.status, 200);
  const [row] = feedback.prepare('SELECT * FROM feedback').all();
  assert.equal(row.kind, 'bug');
  assert.equal(row.message, "It's broken'); DROP TABLE feedback;--");
  assert.equal(row.about.length, 200);
  assert.doesNotMatch(JSON.stringify(row), /1\.1\.1\.1/);
});

test('refuses odd, long and too much feedback', async () => {
  const good = { kind: 'idea', message: 'More hats', about: '' };
  for (const change of [
    { kind: 'spam' }, { kind: undefined }, { message: ' ' }, { message: 5 },
    { about: undefined },
  ]) {
    await refused(await tell({ ...good, ...change }), 400, 'no_feedback');
  }
  await refused(await post('/feedback', 'null'), 400, 'no_feedback');
  const long = 'x'.repeat(2001);
  await refused(
    await tell({ ...good, message: long }), 400, 'feedback_too_long');
  await tell(good);
  await tell(good);
  await refused(await tell(good), 429, 'your_limit');
});

test('a temporary preview link may use it, a lookalike may not', async () => {
  env.WEB_APPS = `${OURS} https://*.preview.example`;
  const from = async (origin) =>
    (await draw('a cat', { origin, person: origin })).status;
  assert.equal(await from('https://blue-cat-7.preview.example'), 200);
  for (const origin of [
    'https://preview.example',
    'https://.preview.example',
    'https://evil.example/.preview.example',
    'https://a.b.preview.example',
    'https://a.preview.example.evil.example',
    'http://a.preview.example',
  ]) {
    assert.equal(await from(origin), 403, origin);
  }
});
