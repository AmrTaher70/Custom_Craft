import assert from 'node:assert/strict';
import { afterEach, beforeEach, test } from 'node:test';

import { compareProducts } from '../src/shopping/compare.js';
import { describeDesign } from '../src/shopping/look.js';
import { findProducts, thumbOf } from '../src/shopping/search.js';

const now = (make) => make();
const PNG = 'iVBORw0K';
const look = {
  subject: 'dragon',
  style: 'vintage',
  colors: 'red and cream',
  letters: '',
  lettering: '',
  pattern: '',
  searches: ['red dragon', 'vintage dragon'],
};
const sent = (names, more) => ({
  look,
  whole: PNG,
  artwork: PNG,
  product: 'hoodie',
  cloth: 'Black',
  products: names.map((id) => ({
    id,
    picture: `https://cdn.shopify.com/${id}.jpg?v=1`,
  })),
  ...more,
});

/** What the judge thinks of each product, by its name. */
let marks;
let asked;
const realFetch = globalThis.fetch;
beforeEach(() => {
  asked = { photos: [], judged: [] };
  globalThis.fetch = async (url) => {
    asked.photos.push(url);
    const name = new URL(url).pathname.slice(1, -4);
    return name === 'gone'
      ? new Response(null, { status: 404 })
      : new Response(Buffer.from(`\xff\xd8\xff${name}`, 'latin1'));
  };
});
afterEach(() => (globalThis.fetch = realFetch));
const nameOf = (url) =>
  Buffer.from(url.split(',')[1], 'base64').toString('latin1').slice(3);

const env = {
  AI: {
    run: async (model, input) => {
      if (model.includes('embedding')) {
        assert.ok(input.messages.length <= 32);
        return {
          data: input.messages.map(([{ content }]) => {
            const url = content[0].image_url.url;
            // Each name has its own direction.
            const names = (asked.names ??= []);
            const name = url.includes('png') ? '' : nameOf(url);
            if (!names.includes(name)) names.push(name);
            const turn = names.indexOf(name) / 7;
            return { embedding: [Math.cos(turn), Math.sin(turn)] };
          }),
        };
      }
      assert.ok(Object.keys(input.questions).length <= 64);
      const names = input.images.slice(2).map(nameOf);
      asked.judged.push(...names);
      return {
        answers: Object.fromEntries(
          Object.keys(input.questions).map((key) => {
            const [part, i] = key.split('.');
            return [key, { score: marks(names[i])[part] }];
          }),
        ),
      };
    },
  },
};
const alike = { colors: 2.2, subject: 2, style: 1.9, cloth: 1.8, overall: 2 };
const compare = (sent) => compareProducts(sent, env, now, thumbOf);

test('leaves out what does not look like the design', async () => {
  const all = {
    good: alike,
    better: { ...alike, overall: 2.6 },
    // The right subject in other colors, and the right colors on nothing.
    blue: { ...alike, colors: 0.3 },
    plain: { ...alike, subject: 0.1, overall: 0.4 },
    near: { colors: 1, subject: 1.4, style: 1.4, cloth: 0.5, overall: 1.2 },
  };
  marks = (name) => all[name];
  const found = await compare(sent(['good', 'blue', 'plain', 'near', 'better', 'gone']));
  assert.equal(found.compared, 5);
  assert.deepEqual(
    found.matches.map(({ id, isStrong }) => [id, isStrong]),
    [['better', true], ['good', true], ['near', false]],
  );
  assert.deepEqual(found.matches[0].reasons, [
    'Similar red and cream print',
    'Similar motif: dragon',
    'Related vintage style',
  ]);
  assert.ok(asked.photos.every((url) => url.includes('width=256')));
});

test('gives only reasons that the photo bears out', async () => {
  marks = () => ({ colors: 1.4, subject: 2.2, style: 1.2, cloth: 1.9, overall: 1.5 });
  const { matches } = await compare(sent(['a']));
  assert.deepEqual(matches[0].reasons, ['Similar motif: dragon', 'Same black base']);
});

test('shows the same photo once, and judges only the nearest', async () => {
  marks = () => alike;
  const names = Array.from({ length: 50 }, (_, i) => i.toString(36));
  const found = await compare(sent(names));
  assert.equal(found.compared, 42);
  assert.ok(asked.judged.length <= 24);
  const twice = sent(['a', 'b']);
  twice.products[1].picture = twice.products[0].picture;
  assert.equal((await compare(twice)).matches.length, 1);
});

test('opens photos of the shops only, and refuses nonsense', async () => {
  marks = () => alike;
  for (const address of [
    'https://elsewhere.example/a.jpg',
    'http://cdn.shopify.com/a.jpg',
    'https://cdn.shopify.com.example/a.jpg',
    'a.jpg',
  ]) {
    assert.equal(thumbOf(address), null);
  }
  const refuse = (more) =>
    assert.rejects(compare(sent(['a'], more)), ({ code }) => code === 'no_search');
  await refuse({ look: null });
  await refuse({ whole: '<svg>' });
  await refuse({ products: 'a' });
  await refuse({ products: [{ id: 'a' }] });
  assert.deepEqual(asked.photos, []);
});

test('describes the print apart from the product', async () => {
  let input;
  const answer = { ...look, extra: 1, searches: [...look.searches, 'Red dragon!', '', 'x'] };
  const found = await describeDesign(
    {
      whole: PNG,
      artwork: PNG,
      product: 'hoodie',
      cloth: 'Black',
      colors: [{ hex: '#E2332F', share: 0.45 }],
    },
    {
      AI: {
        run: async (_, sent) => {
          input = sent;
          return { choices: [{ message: { content: JSON.stringify(answer) } }] };
        },
      },
    },
  );
  assert.equal(found.extra, undefined);
  assert.equal(found.searches.length, 4);
  const [question, ...pictures] = input.messages[0].content;
  assert.match(question.text, /Cloth: Black\..*#E2332F 45%/s);
  assert.equal(pictures.length, 2);
});

test('searches in several ways for a look, without repeating products', async () => {
  const ways = [];
  const shop = {
    id: 'a',
    name: 'a',
    isSetUp: () => true,
    search: async (wish) => {
      ways.push(wish);
      if (wish.words.startsWith('vintage')) throw new Error('down');
      return {
        items: [1, 2].map((id) => ({
          source: 'a',
          id,
          title: 'Dragon hoodie',
          url: 'https://shop.example',
          price: 1,
          currency: 'EGP',
        })),
        next: wish.picture ? null : `after ${wish.next ?? ''}`,
      };
    },
  };
  const wish = {
    look,
    product: 'hoodie',
    cloth: 'Black',
    picture: PNG,
    country: 'EG',
    currency: 'EGP',
    kind: ['hoodie'],
  };
  const found = await findProducts(wish, {}, now, [shop]);
  assert.equal(found.items.length, 2);
  assert.equal(found.sources[0].hasFailed, false);
  assert.deepEqual(
    ways.map(({ words, color, picture }) => [words, color, Boolean(picture)]),
    [
      ['red dragon hoodie', 'Black', false],
      ['vintage dragon hoodie', 'Black', false],
      ['red and cream dragon print hoodie', undefined, false],
      ['red dragon hoodie', 'Black', true],
    ],
  );
  ways.length = 0;
  await findProducts({ ...wish, next: found.next }, {}, now, [shop]);
  // Not the one that failed, and not the one that has come to its end.
  assert.deepEqual(ways.map(({ next }) => next), ['after ', 'after ']);
  ways.length = 0;
  await findProducts({ ...wish, words: 'blue dragon' }, {}, now, [shop]);
  assert.deepEqual(
    ways.map(({ words, color, picture }) => [words, color, Boolean(picture)]),
    [
      ['blue dragon', undefined, false],
      ['blue dragon', 'Black', false],
      ['blue dragon', undefined, true],
    ],
  );
});
