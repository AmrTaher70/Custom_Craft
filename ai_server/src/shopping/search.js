import { Refusal } from '../refusal.js';
import { shopify } from './shopify.js';

/**
 * Where products come from. A provider has
 *   id, name
 *   isSetUp(env)        whether it can be asked
 *   search(wish, env)   gives {items, next}, best match first
 * and turns its own answers into the items that are described below. Nothing
 * else knows about a provider, so another one only has to be added here.
 */
const PROVIDERS = [shopify];

const PAGE = 24;
/** Shopify's rules let prices and stock be kept for 10 minutes. */
const KEPT_FOR = 10 * 60 * 1000;
const MOST_KEPT = 60;
const kept = new Map();

/**
 * `sent`:
 *   words       what to look for, at most 200 letters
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
 * Gives {items, next, sources, checkedAt}. An item:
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
  const asked = providers.filter(
    (provider) => provider.isSetUp(env) && (!places || places[provider.id]),
  );
  if (!asked.length) throw new Refusal(503, 'no_shops');

  const found = await withAllowance(async () => {
    const answers = await Promise.allSettled(
      asked.map((provider) =>
        provider.search({ ...wish, next: places?.[provider.id], limit: PAGE }, env),
      ),
    );
    if (answers.every(({ status }) => status === 'rejected')) {
      const isBusy = answers.some(({ reason }) => reason.isBusy);
      for (const { reason } of answers) console.error(reason.message);
      if (isBusy) throw new Refusal(503, 'shops_busy');
      throw new Error('No shop answered');
    }
    return answers;
  });

  const next = {};
  const sources = asked.map(({ id, name }, i) => {
    const { status, value, reason } = found[i];
    if (status === 'rejected') console.error(id, reason.message);
    else if (value.next) next[id] = value.next;
    return { id, name, hasFailed: status === 'rejected' };
  });
  const answer = {
    items: inTurn(found.map(({ value }) => value?.items ?? []))
      .filter((item) => isWanted(item, wish))
      .map(({ about, ...item }) => item),
    next: Object.keys(next).length ? btoa(JSON.stringify(next)) : null,
    sources,
    checkedAt: new Date().toISOString(),
  };
  // Half an answer is not worth keeping.
  if (!sources.some(({ hasFailed }) => hasFailed)) {
    if (kept.size >= MOST_KEPT) kept.delete(kept.keys().next().value);
    kept.set(key, answer);
  }
  return answer;
}

/** The best of each provider, then the second best of each, and so on. */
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
  if (
    !words ||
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
      next = JSON.parse(atob(text(sent.next, 8000)));
    } catch {
      throw bad();
    }
  }
  return {
    words,
    picture,
    country,
    currency,
    kind: kind.filter((name) => /[\p{L}\p{N}]/u.test(name)),
    color: text(sent.color, 20),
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
