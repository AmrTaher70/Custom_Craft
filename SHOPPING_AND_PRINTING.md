# Finding similar products and printing services

Two features that start from a finished design. They share the person's place and nothing else, so each
can be changed, switched off or replaced alone.

| Feature | State |
| --- | --- |
| Find Similar Products Online | Built in Phase 10, with Shopify's Global Catalog |
| Find Printing Services, and Prepare My Print Files | Built in Phase 11, with shops' own websites and Overture Maps Places |

Facts about the services were read on 1 January 2027, on the pages linked here. Prices and rules change:
read them again before signing up.

## Similar products: what was compared

No service covers all shops.

| Service | Finds by picture | Egypt | Access and price | Verdict |
| --- | --- | --- | --- | --- |
| [Shopify Global Catalog](https://shopify.dev/docs/agents/catalog/global-catalog) | Yes, together with words | Yes: "ships to" filter, and shops from Egypt with prices in EGP | Free. Works without a key for trying out, a free key is needed for real use | **Built in and tested** |
| [eBay Browse API](https://developer.ebay.com/api-docs/buy/buy-requirements.html) | US, UK, Germany and Australia only | No Egyptian eBay. Has a filter for the country of delivery | Application, review and contract before real use | Good second source |
| [Amazon Creators API](https://affiliate-program.amazon.com/creatorsapi/docs/en-us/onboarding/register-for-creators-api) | No, words only | Yes, amazon.eg is on its list | Needs an accepted Associates account with qualified sales | Good later, once there are sales |
| AliExpress affiliate API | Not confirmed | Not confirmed | Application with company details | Possible later |
| [Etsy API](https://www.etsy.com/legal/api) | No | Not confirmed | Etsy must approve the app | Possible later |
| Algolia Looking Similar | In your own catalog only | Does not matter | Paid by use | Not suited: does not find other shops' products |
| [Ximilar](https://www.ximilar.com/pricing/) | In your own catalog only | Does not matter | Free for 1,000 pictures, then from $69 a month | Not suited, same reason |
| Shopsense | Not confirmed | Not confirmed | Made for media companies, no open sign-up found | Not suited |
| Google Lens results through resellers such as SerpApi | Yes | Yes | Paid | Avoid: [Google is suing SerpApi](https://blog.google/technology/safety-security/serpapi-lawsuit/) for scraping |
| Jumia, Noon | No | Yes | No official open product API found | Ask them for a partnership |

### Shopify's rules that the code keeps

- Prices and stock are kept for 10 minutes at most. Nothing is stored in a database.
- Links open the shop as Shopify gave them. Pictures are shown only with the shop's own product.
- Results are not collected or saved as an own catalog.

**Before launch** the owner has to make a free key. Without it, all users share a small public allowance
with other apps, and a busy moment answers "The shops are busy". Steps: `ai_server/README.md`.

## How it works

```
App                                     Worker (ai_server)                     Outside
SavedDesignScreen
  DesignSubject
  SimilarProductsScreen
    DesignLook: print alone, its measured colors
    ShopSearch ── both pictures, colors ► /shop/look     names subject, style,  ► Workers AI
                                                         letters, 4 searches
               ── look, country, filters ► /shop/search  5 to 6 searches        ► Shopify
    photo_colors: measures each photo ◄──────────────────────────────────────────  shops' photos
               ── photos left over ─────► /shop/compare  looks at each photo    ► Workers AI
    only strong matches are shown, each with its reasons
```

- **The print is read apart from the product.** The picture of a whole T-shirt is mostly T-shirt, so the
  app draws the print alone and measures its colors (`design_look.dart`). The AI gets both pictures and
  the measured colors, and is asked about the print.
- **Retrieval is only the first step.** Several searches give up to 42 photos to look at. Their order
  and the shops' words decide nothing.
- **Every photo is checked before it is shown.** First the app measures the colors of the print in the
  photo (`photo_colors.dart`) and drops what has other colors or no print. Then the Worker
  (`compare.js`) sorts the rest by likeness, drops copies, and asks an AI that judges pictures
  four questions about each of the 24 nearest: colors, subject, style, and whether a shopper would
  say that it looks like the design. A strong match needs enough in all of them.
- **Why both.** The AI alone called a turquoise dragon similar to a red and cream one. Measuring alone
  does not know a dragon from a skull.
- **The limits are not guesses.** They were set with the designs in `tool/similar_cases` and
  products that were judged by eye.
- **Few or none is fine.** Nothing is added to fill the page. Without a strong match the app says "We
  couldn't find strong visual matches right now." and the person can broaden the search: to loose
  matches, marked as such, then to other kinds of products, then to a search by words, which says that
  nothing was compared.
- **A new source** is one file with the shape of `ai_server/src/shopping/shopify.js`, added to the list
  `providers`. The app does not change. One source failing does not stop the others.
- **No key in the app.** Keys are secrets of the Worker.
- **Limits** per person and for everybody are in `ai_server/wrangler.jsonc`: `LOOKS_*`, `SEARCHES_*` and `COMPARISONS_*`.

### What the app says, and what it does not

- There is no percentage of similarity. Each match says what it has in common with the design, and only
  what was found in its photo. Colors are named as they are in the photo.
- "Shipping not verified" stands on a product unless the shop confirmed delivery to the
  chosen country. Shopify knows countries, not cities, so the city is not used for shipping.
- Each result shows its shop, and the page shows when prices were checked. The shop's page is what counts.
- Paid places would be marked. Shopify's results have none at the moment, and no affiliate links are used.
- Buying happens in the shop. There is no checkout in the app.

### The person's place

Chosen from a list (`assets/places/places.json`, made by `tool/places/places.mjs`) or found with the
device after the person taps "Use my location" and allows it. The position only picks the nearest city,
on the device. It is not sent or kept; the country goes with a search. Guests have their own choice, and
every account on the device has one. It moves between devices once accounts have a server.

### The search on the screen

`lib/features/shopping/similar_search.dart` does the work and says in which of five steps it is: preparing the
picture, understanding it, searching, comparing the photos, loading the first ones. The scene only draws that step, so a step is on
the screen exactly as long as it runs. Cancelling leaves the search at once, and a late answer is ignored. The
photos of the first products fly into the gallery when they have loaded, or after five seconds without them.

## Printing services: what was compared

| Source | In Egypt | Price | May be stored | Verdict |
| --- | --- | --- | --- | --- |
| [Overture Maps Places](https://docs.overturemaps.org/guides/places/) | 1,589 printing businesses; 1,537 with a phone, 1,548 with a social page, 591 with a website | Free, no key | Yes, with [attribution](https://docs.overturemaps.org/attribution/) | **Built in** |
| [Google Places API](https://developers.google.com/maps/billing-and-pricing/pricing) | Yes, with hours and ratings | 1,000 searches a month free, then $35 for 1,000. Needs a billing account | No, except IDs | Good addition if the owner opens a billing account |
| OpenStreetMap | Not counted | Free | Yes, share-alike | Possible addition |
| Printful, Printify, Gelato | No production in Egypt found | Price per order | | Not local; possible later for other countries |

Limits of the Overture data, so that the feature does not promise more than it knows:

- It contains duplicates and wrong entries, for example dealers of copy machines. `print_shops.py` takes out
  what its words give away. 716 of the 1,589 in Egypt are left. Some wrong ones will still be there.
- It has no opening hours, ratings, prices, smallest orders or printing methods. Those stay under "Ask the
  shop" until the shop or the owner confirms them.
- Some businesses stand in the middle of their city because the map knows only the city. Where several with
  different addresses share one point, the app shows "Place not exact" instead of a distance.
- Its category "T-shirt printer" is often wrong, so the name of a shop is the better hint.
- A phone number is not a WhatsApp number. A WhatsApp button needs a confirmed number.

Shops in the app's lists: Egypt 716, Emirates 412, Morocco 292, Tunisia 216, Jordan 211, Iraq 190,
Algeria 186, Lebanon 180, Saudi Arabia 123, Qatar 73, Palestine 51, Bahrain 41, Kuwait 35, Oman 35, Libya 30.

## Printing services: how it works

Shops come from several sources, which `PrintShopDirectory` puts together. The first one that knows a shop wins,
and one that fails does not stop the others.

| Source | What it knows | Where |
| --- | --- | --- |
| `ServerShops` | A list on a server, in the form of `websites.json`. Shops then change without a new version of the app. Off until the app is built with `--dart-define=PRINT_SHOPS_URL=https://...` | your server |
| `WebsiteShops` | Shops that say on their own website what they print, with the page and the day | `assets/print_shops/websites.json` |
| `OvertureShops` | Businesses on a public map. Nobody has checked what they print | `assets/print_shops/<country>.json` |

A new source is one class with the shape of `PrintShopSource`, added to `PrintShopDirectory.standard`. No page
changes.

- Shops with facts come first. They are left out when they do not say that they print the person's product, or
  cannot reach the person. Then they are sorted by: the chosen way of printing, the amount, distance, a price for
  the product, WhatsApp. Nobody can pay for a place.
- Shops of the map follow under their own heading, marked as not checked.
- `assets/print_shops/<country>.json` comes with the app and is loaded when that country is chosen. Distances
  are worked out on the device, so nobody learns where the person is. No server and no key are needed.
- A new month of data or a new country: `tool/print_shops/print_shops.py` says how.
- Google Places could be a source through the server. Google's rules do not allow keeping its data, so it could
  not become a file like these.
- "Around you" draws shops in their true direction and distance, without streets. Directions open Google Maps.
- Distances start at the device's position right after "Use my location", and else at the middle of the
  chosen city. The page says which.
- Hours and reviews are a link to a Google Maps search, because the app has none of its own.
- There is no "Request a quote": no shop takes requests through the app yet.

### How shops with facts are chosen

Read on 1 January 2027 on the shops' own websites: 9 in Egypt and 3 in the Emirates. A shop is taken when its
website is its own, says that it prints people's own pictures on a product of this app, and gives a way to reach
it. Nothing is filled in that the page does not say. `zinkprint.co`, `zaahe.com`, `buny.store` and
`alameer-adv.com` could not be read from the work machine and are left out. There are no photos or ratings of
shops: none of them allowed the use of its pictures, and ratings belong to Google. The shop's page links to them.

To add one, put it into `websites.json` under its country. Products are `tshirt`, `long_sleeve`, `hoodie`,
`sweatshirt`, `baby`, `bag`, `phone_cover`. `at` is the place, `rough` says that it is only the area, and
`isOnline` that nobody can walk in. `facts` are as below, with `source`, the page that says it. Facts should be
read again every few months, and `checkedOn` changed.

### When a shop of the map confirms something

Put it into `assets/print_shops/confirmed.json` under the shop's `id`. Only what the shop has said itself, with
the day. Everything except `checkedOn` can be left out, and then stays under "Ask the shop".

```json
{
  "the shop's id": {
    "checkedOn": "2027-01-15",
    "products": ["tshirt", "hoodie"],
    "methods": ["dtf", "dtg", "screen", "sublimation", "embroidery", "vinyl", "heat", "uv"],
    "whatsApp": "+20 ...",
    "hours": "...",
    "minPieces": 1,
    "prices": {"tshirt": "..."},
    "delivery": "...",
    "deliversTo": ["EG"],
    "turnaround": "...",
    "requirements": {
      "minDpi": 300,
      "maxWidthCm": 35,
      "maxHeightCm": 45,
      "fileType": "PNG",
      "colorProfile": "...",
      "bleedMm": 0,
      "notes": "..."
    }
  }
}
```

### Printing advice

General rules in `lib/features/printing/print_advice.dart`, from the design's colors, photos, size and fabric,
and the amount that the person chooses. Ways that do not suit the product or its fabric are not shown. The
pictures of the ways are the person's own artwork, drawn with the look of each (`method_picture.dart`). The
page calls them illustrations, and says that the shop decides.

## Print files

`lib/studio/surface/print_files.dart` draws the editable design again on the flat pieces of the 3D model: one
PNG for each printed piece, with a see-through background and without folds or shading. The normal export
stays as it is.

- **Size.** The width is filled in from the 3D model, marked as not measured, and can be changed. The size is
  also written into the file. Default: 300 dots per inch, at most 4096 pixels on the longer side.
- **Warnings** for blurry photos, missing photos, seams, pockets, the edge of the cloth, see-through parts, and
  a shop's largest print.
- **Print sheet**: product, style, size, fabric, color, and for each file the place, size and warnings.
- Without a shop's requirements the files are called "general-purpose", and never "ready for production".
  A shop's wishes for file type, color profile and bleed are shown, but not carried out: the app makes PNG
  in sRGB without bleed.
- **No SVG or PDF.** Photos, shadows and handwriting would be pictures inside them anyway, and no shop has
  asked for one yet.

**Still needed:** real measurements of the print areas, to fill in true widths.

## Shapes for later

Not built. Ideas for when shops take part, so that today's parts fit in:

| Thing | Holds |
| --- | --- |
| Request | Design, shop `id`, amount for each size, wishes, print files, country and city |
| Offer | Request, price and currency, time it takes, valid until |
| Order | Accepted offer, contact, state |
| State | Sent, offered, accepted, printing, ready, delivered, cancelled |

They need accounts on a server and shops that agreed to take part. No marketplace and no payment yet.
