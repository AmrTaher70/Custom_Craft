import { Refusal } from '../refusal.js';
import { readLook } from './look.js';
import { shopify } from './shopify.js';

/**
 * Where products come from. A provider has
 *   id, name
 *   isSetUp(env)        whether it can be asked
 *   search(wish, env)   gives {items, next}, best match first
 *   thumbOf(picture)    a small version of a photo that it gave, or null
 * and turns its own answers into the items that are described below. Nothing
 * else knows about a provider, so another one only has to be added here.
 */
const PROVIDERS = [shopify];

/** For a photo of any provider. Other addresses are never opened. */
export const thumbOf = (picture) =>
  PROVIDERS.map((provider) => provider.thumbOf(picture)).find(Boolean) ?? null;

const PAGE = 24;
/** Shopify's rules let prices and stock be kept for 10 minutes. */
const KEPT_FOR = 10 * 60 * 1000;
const MOST_KEPT = 60;
const kept = new Map();

/**
 * `sent`:
 *   words       what to look for, at most 200 letters
 *   look        what the design looks like, from look.js. Without words, several
 *               searches are made of it, with `product` and `cloth`, the names
 *               of the product and its color
 *   kind        names of the product; without one of them a result is left out
 *   picture     the design as a base64 JPEG or PNG, for the closest look
 *   country     two letters, where it should be sent
 *   currency    three letters
 *   color       the color of the product in one word
 *   gender      "male" or "female"
 *   minPrice, maxPrice   in `currency`
 *   shipsHere   only products that the shop sends to `country`
 *   isLocal     only shops in `country`
 *   inStock     only what can be bought now
 *   next        from the last answer, for more
 *
 * Gives {items, next, sources, checkedAt}. With a look, the items are only
 * candidates: compare.js says which of them resemble the design. An item:
 *   source, id, title, description, picture, url, seller
 *   price, currency, isFrom   isFrom: other variants cost more
 *   isAvailable               null when the shop does not say
 *   shipsTo                   the country, if the shop confirmed it, or null
 *   shipping                  {price, currency} of the cheapest way, or null
 *   isSponsored               somebody paid for its place
 */
export async function findProducts(
  sent,
  env,
  withAllowance,
  providers = PROVIDERS,
) {
  const wish = readWish(sent);
  const key = await keyOf(sent);
  const old = kept.get(key);
  if (old && Date.now() - Date.parse(old.checkedAt) < KEPT_FOR) return old;

  const places = wish.next;
  // Every way of searching, at every provider that has not come to its end.
  const jobs = providers
    .filter((provider) => provider.isSetUp(env))
    .flatMap((provider) =>
      wish.ways.map((way, i) => ({ provider, way, place: places?.[provider.id]?.[i] })),
    )
    .filter(({ place }) => !places || place);
  if (!jobs.length) throw new Refusal(503, 'no_shops');

  const found = await withAllowance(async () => {
    const answers = await Promise.allSettled(
      jobs.map(({ provider, way, place }) =>
        provider.search({ ...wish, ...way, next: place, limit: PAGE }, env),
      ),
    );
    for (const { reason } of answers) if (reason) console.error(reason.message);
    if (answers.every(({ status }) => status === 'rejected')) {
      const isBusy = answers.some(({ reason }) => reason.isBusy);
      if (isBusy) throw new Refusal(503, 'shops_busy');
      throw new Error('No shop answered');
    }
    return answers;
  });

  const next = {};
  const sources = [...new Set(jobs.map(({ provider }) => provider))].map(
    ({ id, name }) => {
      const own = found.filter((_, i) => jobs[i].provider.id === id);
      const ends = own.map(({ value }) => value?.next ?? null);
      if (ends.some(Boolean)) next[id] = ends;
      return {
        id,
        name,
        hasFailed: own.every(({ status }) => status === 'rejected'),
      };
    },
  );
  const known = new Set();
  const answer = {
    items: inTurn(found.map(({ value }) => value?.items ?? []))
      .filter((item) => isWanted(item, wish) && isNew(item, known))
      .map(({ about, ...item }) => item),
    next: Object.keys(next).length ? btoa(JSON.stringify(next)) : null,
    sources,
    checkedAt: new Date().toISOString(),
  };
  // Half an answer is not worth keeping.
  if (found.every(({ status }) => status === 'fulfilled')) {
    if (kept.size >= MOST_KEPT) kept.delete(kept.keys().next().value);
    kept.set(key, answer);
  }
  return answer;
}

/** Several searches find the same product. */
function isNew({ source, id }, known) {
  if (id == null) return true;
  const key = `${source} ${id}`;
  return !known.has(key) && known.add(key);
}

/**
 * The searches for a look. Real designs showed what finds the most: the words of
 * the AI within the color of the cloth, the same with the picture, and the plain
 * colors and pattern in any color of cloth.
 */
function waysFor(look, { product = '', cloth, picture, color }) {
  const named = (words) => `${words} ${product}`.trim().slice(0, 200);
  const plain = [look.colors, look.pattern || look.subject, 'print'];
  const ways = [
    ...look.searches.map((words) => ({ words: named(words), color: cloth })),
    { words: named(plain.filter(Boolean).join(' ')), color },
  ].map((way) => ({ ...way, picture: undefined }));
  if (picture && ways.length) ways.push({ ...ways[0], picture });
  return ways;
}

/** The best of each search, then the second best of each, and so on. */
function inTurn(lists) {
  const longest = Math.max(...lists.map((list) => list.length));
  return Array.from({ length: longest }, (_, i) =>
    lists.flatMap((list) => list[i] ?? []),
  ).flat();
}

/** Providers may overlook a filter, so what can be checked here is. */
function isWanted(item, wish) {
  if (!item.title || !item.url || item.price == null) return false;
  if (wish.inStock && item.isAvailable === false) return false;
  if (item.currency === wish.currency) {
    if (wish.minPrice != null && item.price < wish.minPrice) return false;
    if (wish.maxPrice != null && item.price > wish.maxPrice) return false;
  }
  if (wish.shipsHere && item.shipsTo !== wish.country) return false;
  const text = `${item.title} ${item.about ?? ''}`;
  return !wish.kind.length || wish.kind.some((name) => asPattern(name).test(text));
}

/** "t-shirt" also finds "T Shirts" and "tshirt", but "tee" does not find "steel". */
function asPattern(name) {
  const parts = name.match(/[\p{L}\p{N}]+/gu) ?? [];
  return new RegExp(
    `(?<![\\p{L}\\p{N}])${parts.join('[^\\p{L}\\p{N}]*')}(e?s)?(?![\\p{L}\\p{N}])`,
    'iu',
  );
}

function readWish(sent) {
  const bad = () => new Refusal(400, 'no_search');
  if (typeof sent !== 'object' || !sent) throw bad();
  const text = (value, longest) => {
    if (value == null) return undefined;
    if (typeof value !== 'string' || value.length > longest) throw bad();
    return value.trim() || undefined;
  };
  const price = (value) => {
    if (value == null) return undefined;
    if (!Number.isFinite(value) || value < 0) throw bad();
    return value;
  };
  const words = text(sent.words, 200);
  const picture = text(sent.picture, 1.4 * 1024 * 1024);
  const country = text(sent.country, 2);
  const currency = text(sent.currency, 3);
  const kind = sent.kind ?? [];
  const look = sent.look == null ? undefined : readLook(sent.look);
  const product = text(sent.product, 40);
  const cloth = text(sent.cloth, 20);
  if (
    !(words || look?.searches.length) ||
    !/^[A-Z]{2}$/.test(country ?? '') ||
    !/^[A-Z]{3}$/.test(currency ?? '') ||
    (picture && !/^(\/9j\/|iVBOR)[A-Za-z0-9+/]+=*$/.test(picture)) ||
    !Array.isArray(kind) ||
    kind.length > 12 ||
    !kind.every((name) => typeof name === 'string' && name.length <= 40)
  ) {
    throw bad();
  }
  let next;
  if (sent.next != null) {
    try {
      next = JSON.parse(atob(text(sent.next, 20000)));
    } catch {
      throw bad();
    }
  }
  const color = text(sent.color, 20);
  return {
    ways:
      words && look
        ? [{ words, color }, { words, color: cloth }, { words, color, picture }]
        : words
          ? [{ words, color, picture }]
          : waysFor(look, { product, cloth, picture, color }),
    country,
    currency,
    kind: kind.filter((name) => /[\p{L}\p{N}]/u.test(name)),
    gender: ['male', 'female'].includes(sent.gender) ? sent.gender : undefined,
    minPrice: price(sent.minPrice),
    maxPrice: price(sent.maxPrice),
    shipsHere: sent.shipsHere === true,
    isLocal: sent.isLocal === true,
    inStock: sent.inStock !== false,
    next,
  };
}

async function keyOf(sent) {
  const hash = await crypto.subtle.digest(
    'SHA-256',
    new TextEncoder().encode(JSON.stringify(sent)),
  );
  return btoa(String.fromCharCode(...new Uint8Array(hash)));
}
