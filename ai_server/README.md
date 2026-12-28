# AI server

A small Cloudflare Worker that draws pictures and cuts out photos for the app. It uses Cloudflare's
own models, so there is no key to keep.

| Request | Answer |
| --- | --- |
| `POST /pictures` with `{"prompt": "..."}`, English or Arabic, at most 500 letters | A JPEG |
| `POST /cutouts` with a JPEG, PNG or WebP of at most 10 MB | A PNG without its background |

Anything else is refused with `{"code": "..."}`; the app has the words for each code in
`lib/services/ai_service.dart`.

- **Limits for each day**, in `wrangler.jsonc`: 15 pictures and 30 cut-outs a person, 130 and 160
  for everybody. The free plan gives about 140 pictures a day and 5,000 cut-outs a month. After that
  it answers with errors, never with a bill, as long as the account stays on the free plan.
- **Harmful descriptions** are refused by a safety model before anything is drawn. If it does not
  answer, nothing is drawn.
- **Private:** photos and descriptions are neither stored nor logged. People are counted by a
  scrambled form of their internet address that changes every day.
- **Not protected:** without accounts, anybody who knows the address can use it up to the limits.

## Put it online

1. Make a free account at https://dash.cloudflare.com/sign-up. Stay on the free plan.
2. In **Workers & Pages**, choose **Create application**, then **GitHub**, then this repository.
3. In the build settings set the root directory to `ai_server`, keep the name `custom-craft-ai`, and choose
   **Save and Deploy**.
4. Put the address it shows (`https://custom-craft-ai.….workers.dev`) into `AI_URL` in
   `.github/workflows/preview.yml`. It is no secret.

After that, every merge to `master` updates it. A web app at another address has to be added to
`WEB_APPS` in `wrangler.jsonc`, with spaces between addresses.

## Work on it

```sh
npm install
npm test
npm run stand-in   # The same server with an invented AI, on http://127.0.0.1:8150
```

Then build the app with `--dart-define=AI_URL=http://127.0.0.1:8150` and serve it on port 8139,
because the stand-in only answers that page.

Models: `flux-1-schnell` for pictures, `m2m100` for Arabic, `llama-guard-3-8b` for safety, and
BiRefNet inside Cloudflare Images for photos. Prices: https://developers.cloudflare.com/workers-ai/platform/pricing/
and https://developers.cloudflare.com/images/pricing/.
