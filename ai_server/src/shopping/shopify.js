// Products of the shops that run on Shopify, through its Global Catalog:
// https://shopify.dev/docs/agents/catalog/global-catalog
//
// Its rules, as read on 1 January 2027: links stay exactly as they are, pictures
// are shown from their own address and only with their product, prices are kept
// for 10 minutes at most, and nothing is collected.
const CATALOG = 'https://catalog.shopify.com/api/ucp/mcp';
const TOKENS = 'https://api.shopify.com/auth/access_token';

/** Says what we can do with the answers. Shopify hosts this one for everybody. */
const PROFILE =
  'https://shopify.dev/ucp/agent-profiles/examples/2026-08-25/valid-with-capabilities.json';

let token;

export const shopify = {
  id: 'shopify',
  name: 'Shopify shops',

  // It answers without a key too, but slower when many others ask.
  isSetUp: () => true,

  /** A small version of a photo, or null for a photo from elsewhere. */
  thumbOf(picture) {
    if (!URL.canParse(picture)) return null;
    const url = new URL(picture);
    if (url.protocol !== 'https:' || url.host !== 'cdn.shopify.com') return null;
    url.searchParams.set('width', '256');
    return url.href;
  },

  async search(wish, env) {
    const result = await ask(requestFor(wish, env), env);
    // A country that the catalog did not look at proves nothing.
    const isIgnored = JSON.stringify(result.messages ?? []).includes('ships_to');
    const isConfirmed = wish.shipsHere && !isIgnored;
    return {
      items: (result.products ?? []).map((product) =>
        itemFrom(product, wish.country, isConfirmed),
      ),
      next: result.pagination?.has_next_page ? result.pagination.cursor : null,
    };
  },
};

function requestFor(wish, env) {
  const attributes = [];
  if (wish.color) attributes.push({ name: 'Color', values: [wish.color] });
  if (wish.gender) {
    attributes.push({
      name: 'Target gender',
      values: [wish.gender === 'female' ? 'Female' : 'Male', 'Unisex'],
    });
  }
  const price = {
    ...(wish.minPrice != null && { min: toMinor(wish.minPrice, wish.currency) }),
    ...(wish.maxPrice != null && { max: toMinor(wish.maxPrice, wish.currency) }),
  };
  return {
    meta: { 'ucp-agent': { profile: env.SHOPIFY_PROFILE || PROFILE } },
    catalog: {
      query: wish.words,
      ...(wish.picture && {
        like: [
          {
            image: {
              content_type: wish.picture.startsWith('/9j/')
                ? 'image/jpeg'
                : 'image/png',
              data: wish.picture,
            },
          },
        ],
      }),
      context: { address_country: wish.country, currency: wish.currency },
      filters: {
        available: wish.inStock,
        condition: ['new'],
        ...(wish.shipsHere && { ships_to: { country: wish.country } }),
        ...(wish.isLocal && { ships_from: [{ country: wish.country }] }),
        ...(Object.keys(price).length && { price }),
        ...(attributes.length && { attributes }),
      },
      pagination: { limit: wish.limit, ...(wish.next && { cursor: wish.next }) },
      view: 'compact',
    },
  };
}

async function ask(args, env, isAgain = false) {
  const key = await tokenFor(env);
  const response = await fetch(CATALOG, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Accept: 'application/json, text/event-stream',
      ...(key && { Authorization: `Bearer ${key}` }),
    },
    body: JSON.stringify({
      jsonrpc: '2.0',
      id: 1,
      method: 'tools/call',
      params: { name: 'search_catalog', arguments: args },
    }),
    signal: AbortSignal.timeout(20000),
  });
  if (response.status === 429 && !isAgain) {
    const wait = Number(response.headers.get('Retry-After')) || 1;
    if (wait <= 3) {
      await new Promise((done) => setTimeout(done, wait * 1000));
      return ask(args, env, true);
    }
  }
  if (!response.ok) {
    if (response.status === 401) token = undefined;
    const error = new Error(`Shopify answered ${response.status}`);
    error.isBusy = response.status === 429;
    throw error;
  }
  const { result, error } = await response.json();
  if (error || result?.isError || !result?.structuredContent) {
    throw new Error(`Shopify: ${error?.message ?? 'no products in its answer'}`);
  }
  return result.structuredContent;
}

/** Null without a key. The key stays on this server. */
async function tokenFor(env) {
  if (!env.SHOPIFY_CLIENT_ID || !env.SHOPIFY_CLIENT_SECRET) return null;
  if (token && token.until > Date.now()) return token.value;
  const response = await fetch(TOKENS, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      client_id: env.SHOPIFY_CLIENT_ID,
      client_secret: env.SHOPIFY_CLIENT_SECRET,
      grant_type: 'client_credentials',
    }),
    signal: AbortSignal.timeout(10000),
  });
  if (!response.ok) throw new Error(`Shopify's key was refused: ${response.status}`);
  const { access_token: value } = await response.json();
  token = { value, until: Date.now() + 50 * 60 * 1000 };
  return value;
}

function itemFrom(product, country, isConfirmed) {
  const variant = product.variants?.[0] ?? {};
  const { min, max } = product.price_range ?? {};
  const price = variant.price ?? min;
  // How it would be sent to the country of the search, if the shop says so.
  const shipping = variant.fulfillment?.methods?.find(
    ({ type, availability }) => type === 'shipping' && availability?.available,
  );
  const cost = (shipping?.options ?? [])
    .map(({ total }) => total)
    .filter((total) => total)
    .sort((a, b) => a.amount - b.amount)[0];
  // Some shops refuse a country by asking for something like 99,999 dollars.
  const isRefusal =
    cost && price && cost.currency === price.currency && cost.amount > price.amount * 50;
  return {
    source: 'shopify',
    id: product.id,
    title: product.title,
    description: plain(product.description),
    picture:
      (variant.media ?? product.media)?.find(({ type }) => type === 'image')?.url ??
      null,
    url: variant.url ?? product.url ?? variant.checkout_url,
    seller: variant.seller?.name ?? variant.seller?.domain ?? null,
    price: price ? fromMinor(price.amount, price.currency) : null,
    currency: price?.currency ?? null,
    isFrom: Boolean(max && price && max.amount > price.amount),
    isAvailable: variant.availability?.available ?? null,
    shipsTo: (isConfirmed || shipping) && !isRefusal ? country : null,
    shipping: cost && !isRefusal
      ? { price: fromMinor(cost.amount, cost.currency), currency: cost.currency }
      : null,
    // Titles are often only the name of the picture. This says what it is.
    about: [
      product.handle,
      ...(variant.options ?? []).map(({ label }) => label),
      ...(product.media ?? []).map(({ alt_text: text }) => text),
    ].join(' '),
    // Paid places are only given to apps that asked Shopify for them. We did not.
    isSponsored: false,
  };
}

function plain(description) {
  const text =
    typeof description === 'string'
      ? description
      : description?.plain ?? description?.html ?? '';
  return text.replace(/<!--.*?-->/gs, ' ').replace(/<[^>]*>/g, ' ').replace(/\s+/g, ' ').trim().slice(0, 300);
}

/** Shops count in the smallest coin: 2 places for EGP, 3 for KWD, 0 for JPY. */
const places = (currency) =>
  new Intl.NumberFormat('en', { style: 'currency', currency }).resolvedOptions()
    .maximumFractionDigits;
const toMinor = (price, currency) => Math.round(price * 10 ** places(currency));
const fromMinor = (amount, currency) => amount / 10 ** places(currency);
