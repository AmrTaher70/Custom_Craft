import assert from 'node:assert/strict';
import { afterEach, beforeEach, test } from 'node:test';

import { describeLook } from '../src/shopping/look.js';
import { findProducts } from '../src/shopping/search.js';
import { shopify } from '../src/shopping/shopify.js';

const now = (make) => make();
let count = 0;
/** Different words each time, because answers are kept for a while. */
const wish = (more) => ({
  words: `black t-shirt ${count++}`,
  country: 'EG',
  currency: 'EGP',
  kind: ['t-shirt', 'tee'],
  shipsHere: true,
  ...more,
});
const item = (title, more) => ({
  title,
  url: 'https://shop.example/1',
  price: 100,
  currency: 'EGP',
  isAvailable: true,
  shipsTo: 'EG',
  ...more,
});
const provider = (id, search) => ({ id, name: id, isSetUp: () => true, search });
const titles = ({ items }) => items.map(({ title }) => title);
const refused = (promise, code) =>
  assert.rejects(promise, (error) => error.code === code);

test('leaves out what does not fit, whatever the provider says', async () => {
  const shop = provider('a', async () => ({
    items: [
      item('Black T Shirts'),
      item('Cat Tee'),
      item('Steel bottle'),
      item('Black mug'),
      item('T-shirt, sold out', { isAvailable: false }),
      item('T-shirt, not sent here', { shipsTo: null }),
      item('T-shirt, too much', { price: 900 }),
      item('T-shirt, other money', { price: 900, currency: 'USD' }),
      item('T-shirt without a price', { price: null }),
    ],
  }));
  const found = await findProducts(wish({ maxPrice: 500 }), {}, now, [shop]);
  assert.deepEqual(titles(found), [
    'Black T Shirts',
    'Cat Tee',
    'T-shirt, other money',
  ]);
  const all = await findProducts(
    wish({ shipsHere: false, inStock: false, kind: [] }),
    {},
    now,
    [shop],
  );
  assert.equal(all.items.length, 8);
  assert.ok(Date.now() - Date.parse(all.checkedAt) < 5000);
});

test('mixes providers fairly, and goes on without one that fails', async () => {
  const good = (id) =>
    provider(id, async ({ next }) => ({
      items: [item(`tee ${id}1 ${next ?? ''}`), item(`tee ${id}2`)],
      next: id === 'a' && !next ? 'page2' : null,
    }));
  const bad = provider('c', async () => {
    throw new Error('down');
  });
  const search = wish();
  const found = await findProducts(search, {}, now, [good('a'), good('b'), bad]);
  assert.deepEqual(titles(found), ['tee a1 ', 'tee b1 ', 'tee a2', 'tee b2']);
  assert.deepEqual(
    found.sources.map(({ hasFailed }) => hasFailed),
    [false, false, true],
  );
  const more = await findProducts({ ...search, next: found.next }, {}, now, [
    good('a'),
    good('b'),
  ]);
  assert.deepEqual(titles(more), ['tee a1 page2', 'tee a2']);
  assert.equal(more.next, null);
});

test('says when no shop answers', async () => {
  const bad = (isBusy) =>
    provider('a', async () => {
      throw Object.assign(new Error('down'), { isBusy });
    });
  await assert.rejects(findProducts(wish(), {}, now, [bad(false)]), /No shop/);
  await refused(findProducts(wish(), {}, now, [bad(true)]), 'shops_busy');
  await refused(findProducts(wish(), {}, now, []), 'no_shops');
});

test('keeps an answer for a short time', async () => {
  let asked = 0;
  const shop = provider('a', async () => {
    asked++;
    return { items: [] };
  });
  const search = wish();
  await findProducts(search, {}, now, [shop]);
  await findProducts(search, {}, now, [shop]);
  assert.equal(asked, 1);
});

test('refuses a search that makes no sense', async () => {
  for (const wrong of [
    null,
    wish({ words: ' ' }),
    wish({ words: 'x'.repeat(201) }),
    wish({ country: 'Egypt' }),
    wish({ currency: undefined }),
    wish({ picture: '<svg>' }),
    wish({ kind: 't-shirt' }),
    wish({ minPrice: -1 }),
    wish({ next: 'nonsense' }),
  ]) {
    await refused(findProducts(wrong, {}, now, []), 'no_search');
  }
});

test('describes a print in a few plain words', async () => {
  let asked;
  const env = {
    AI: {
      run: async (_, input) => {
        asked = input;
        return {
          choices: [
            {
              message: {
                content: JSON.stringify({
                  graphic: 'Retro <b>sunset</b>, with palm trees and a lot more',
                  style: 'none',
                }),
              },
            },
          ],
        };
      },
    },
  };
  assert.deepEqual(await describeLook(new Uint8Array([0x89, 0x50]), env), {
    graphic: 'Retro b sunset b with palm',
    style: '',
  });
  const [, picture] = asked.messages[0].content;
  assert.equal(picture.image_url.url, 'data:image/png;base64,iVA=');
});

/** An answer of Shopify's catalog, shortened from a real one. */
const shirt = (more) => ({
  id: 'gid://shopify/p/1',
  title: 'Retro Sunset Palm Tree',
  handle: 'retro-sunset-shirt',
  description: { plain: '<!-- 2199.png --> Soft <b>cotton</b>' },
  media: [{ type: 'image', url: 'https://cdn.example/a.jpg', alt_text: 'Sunset' }],
  price_range: {
    min: { amount: 140400, currency: 'EGP' },
    max: { amount: 150000, currency: 'EGP' },
  },
  variants: [
    {
      url: 'https://shop.example/p?variant=1&_gsid=x',
      price: { amount: 140400, currency: 'EGP' },
      availability: { available: true },
      options: [{ name: 'Style', label: 'Classic T-Shirt' }],
      seller: { name: 'Tee Maniac' },
      fulfillment: {
        methods: [
          {
            type: 'shipping',
            availability: { available: true },
            options: [
              { total: { amount: 90000, currency: 'EGP' } },
              { total: { amount: 80900, currency: 'EGP' } },
            ],
          },
        ],
      },
      ...more,
    },
  ],
});

const realFetch = globalThis.fetch;
let asked;
beforeEach(() => (asked = []));
afterEach(() => (globalThis.fetch = realFetch));
const shopifyAnswers = (...answers) => {
  globalThis.fetch = async (url, { headers, body }) => {
    asked.push({ url, headers, body: JSON.parse(body) });
    const answer = answers.length > 1 ? answers.shift() : answers[0];
    return answer instanceof Response
      ? answer
      : Response.json({ result: { structuredContent: answer } });
  };
};

test('reads what Shopify answers', async () => {
  shopifyAnswers({
    products: [shirt()],
    messages: [],
    pagination: { has_next_page: true, cursor: 'c' },
  });
  const found = await findProducts(
    wish({ picture: 'iVBORw0K', maxPrice: 2000, isLocal: true, color: 'Black' }),
    {},
    now,
    [shopify],
  );
  assert.deepEqual(found.items, [
    {
      source: 'shopify',
      id: 'gid://shopify/p/1',
      title: 'Retro Sunset Palm Tree',
      description: 'Soft cotton',
      picture: 'https://cdn.example/a.jpg',
      url: 'https://shop.example/p?variant=1&_gsid=x',
      seller: 'Tee Maniac',
      price: 1404,
      currency: 'EGP',
      isFrom: true,
      isAvailable: true,
      shipsTo: 'EG',
      shipping: { price: 809, currency: 'EGP' },
      isSponsored: false,
    },
  ]);
  const { catalog } = asked[0].body.params.arguments;
  assert.deepEqual(catalog.filters, {
    available: true,
    condition: ['new'],
    ships_to: { country: 'EG' },
    ships_from: [{ country: 'EG' }],
    price: { max: 200000 },
    attributes: [{ name: 'Color', values: ['Black'] }],
  });
  assert.equal(catalog.like[0].image.content_type, 'image/png');
  assert.equal(asked[0].headers.Authorization, undefined);
});

test('does not promise delivery that nobody confirmed', async () => {
  const search = async (product, messages, more) => {
    shopifyAnswers({ products: [product], messages });
    const { items } = await findProducts(wish(more), {}, now, [shopify]);
    return items.map(({ shipsTo }) => shipsTo);
  };
  const silent = shirt({ fulfillment: undefined });
  const ignored = [{ code: 'filter_ignored', path: '$.filters.ships_to' }];
  assert.deepEqual(await search(silent, []), ['EG']);
  assert.deepEqual(await search(silent, ignored), []);
  assert.deepEqual(await search(silent, [], { shipsHere: false }), [null]);
  const tooMuch = shirt({
    fulfillment: {
      methods: [
        {
          type: 'shipping',
          availability: { available: true },
          options: [{ total: { amount: 9999900, currency: 'EGP' } }],
        },
      ],
    },
  });
  assert.deepEqual(await search(tooMuch, []), []);
});

test('waits once when Shopify is busy, and uses a key if there is one', async () => {
  const env = { SHOPIFY_CLIENT_ID: 'id', SHOPIFY_CLIENT_SECRET: 'secret' };
  shopifyAnswers(
    Response.json({ access_token: 'token' }),
    new Response(null, { status: 429, headers: { 'Retry-After': '0.01' } }),
    { products: [shirt()] },
  );
  const found = await findProducts(wish(), env, now, [shopify]);
  assert.equal(found.items.length, 1);
  assert.equal(asked.length, 3);
  assert.equal(asked[0].body.client_secret, 'secret');
  assert.equal(asked[2].headers.Authorization, 'Bearer token');
});
