# AI server

A small Cloudflare Worker that draws pictures, cuts out photos and keeps the
team's feedback for the app. It uses Cloudflare's
own models, so there is no key to keep.

| Request | Answer |
| --- | --- |
| `POST /pictures` with `{"prompt": "..."}`, English or Arabic, at most 500 letters | A JPEG |
| `POST /cutouts` with a JPEG, PNG or WebP of at most 10 MB | A PNG without its background |
| `POST /feedback` with `{"kind": "bug", "message": "...", "about": "..."}`, at most 2,000 letters | `{}` |
| `POST /shop/look` with JSON, see `src/shopping/look.js`. Older apps send a picture alone | What the print shows, its style, and searches for it |
| `POST /shop/search` with JSON, see `src/shopping/search.js` | Products of real shops |
| `POST /shop/compare` with JSON, see `src/shopping/compare.js` | Which products look like the design, and why |

Anything else is refused with `{"code": "..."}`; the app has the words for each code in
`lib/services/ai_service.dart`.

- **Limits for each day**, in `wrangler.jsonc`: 15 pictures and 30 cut-outs a person, 130 and 160
  for everybody. Feedback: 30 messages a person, 300 for everybody.
  Shops: 30 looks, 150 searches and 10 comparisons a person, 200, 3,000 and 25 for everybody.
- **The free plan** gives 10,000 units of AI a day for everything together, and 5,000 cut-outs a month. A
  picture takes about 70 units and a comparison up to 300. After that it answers with errors, never with a
  bill, as long as the account stays on the free plan. After a day with far too much use, the next day
  started without any units.
- **Harmful descriptions** are refused by a safety model before anything is drawn. If it does not
  answer, nothing is drawn.
- **Private:** photos and descriptions are neither stored nor logged. People are counted by a
  scrambled form of their internet address that changes every day.
- **Feedback is stored** in the D1 database `custom-craft-feedback`: the message, the time, the app and
  screen, and the name of the browser. Nothing says who sent it. `PREVIEW.md` explains how to read it.
- **Not protected:** without accounts, anybody who knows the address can use it up to the limits.

## Products of real shops

`src/shopping/` finds products that look like a design. `search.js` asks every provider at the same
time, checks what it can about their answers and mixes them fairly. `shopify.js` is the first
provider: Shopify's Global Catalog, which searches by words and picture and knows which shops deliver
to a country. Another provider is one more file with `id`, `name`, `isSetUp` and `search`, added to
`PROVIDERS`. `SHOPPING_AND_PRINTING.md` compares them.

Without a key, Shopify puts everybody who has none in one queue, which is fine for the team but not for
the launch. For a key: open https://dev.shopify.com/dashboard, create an Agent Identity under
**Agents**, and store it here. It is then never in the app or in this repository:

```sh
npx wrangler secret put SHOPIFY_CLIENT_ID
npx wrangler secret put SHOPIFY_CLIENT_SECRET
```

Shopify's rules: no collecting of products, prices kept for 10 minutes at most, links unchanged.

## Where it is

https://custom-craft-ai.custom-craft.workers.dev, in the owner's Cloudflare account since 28 December
2026. The address is in `AI_URL` in `.github/workflows/preview.yml`. It is no secret.

A merge does not update it. Run `npx wrangler login` and `npx wrangler deploy` in this folder, or let
Cloudflare do it after every merge: in **Workers & Pages**, open `custom-craft-ai`, then **Settings**,
**Builds**, connect this repository and set the root directory to `ai_server`.

A web app at another address has to be added to `WEB_APPS` in `wrangler.jsonc`, with spaces between
addresses. `*` stands for one part of a name, as in the quick links of `preview.bat`. Stay on the free plan to be sure that nothing costs money.

## Work on it

```sh
npm install
npm test
npm run stand-in   # The same server with an invented AI, on http://127.0.0.1:8150
```

Then build the app with `--dart-define=AI_URL=http://127.0.0.1:8150` and serve it on port 8139,
because the stand-in only answers that page.

Models: `flux-1-schnell` for pictures, `mistral-small-3.1` for Arabic, `llama-guard-3-8b` for safety, and
BiRefNet inside Cloudflare Images for photos. Prices: https://developers.cloudflare.com/workers-ai/platform/pricing/
and https://developers.cloudflare.com/images/pricing/.
