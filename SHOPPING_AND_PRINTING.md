# Finding similar products and printing services

Two features that start from a finished design. They share the person's place and nothing else, so each
can be changed, switched off or replaced alone.

| Feature | State |
| --- | --- |
| Find Similar Products Online | Built in Phase 10, with Shopify's Global Catalog |
| Find Printing Services, and Prepare My Print Files | Planned for Phase 11, nothing built yet |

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
App                                   Worker (ai_server)                    Outside
SavedDesignScreen
  DesignSubject  ── picture ───────►  /shop/look     describe the print ──► Workers AI
  SimilarProductsScreen
    LocationModel (country, city)
    ShopSearch   ── words, picture ►  /shop/search   findProducts
                    country, filters                   providers: [shopify] ► Shopify Global Catalog
                 ◄─ ShopPage ───────                   sort in, filter, cache 10 min
```

- **Words and picture together.** The catalog's `shopping` words say what the product is, the design gives
  its main color, and the AI names the print and its style. The picture is compared by Shopify. If the AI
  does not answer, the search goes on without its words.
- **A new source** is one file with the shape of `ai_server/src/shopping/shopify.js`, added to the list
  `providers`. The app does not change. One source failing does not stop the others.
- **No key in the app.** Keys are secrets of the Worker.
- **Limits** per person and for everybody are in `ai_server/wrangler.jsonc`: `LOOKS_*` and `SEARCHES_*`.

### What the app says, and what it does not

- There is no percentage of similarity. Shopify gives no measured score, so results only keep its order.
- "Shipping availability not verified" stands on a product unless the shop confirmed delivery to the
  chosen country. Shopify knows countries, not cities, so the city is not used for shipping.
- Each result shows its shop, and the page shows when prices were checked. The shop's page is what counts.
- Paid places would be marked. Shopify's results have none at the moment, and no affiliate links are used.
- Buying happens in the shop. There is no checkout in the app.

### The person's place

Chosen from a list (`assets/places/places.json`, made by `tool/places/places.mjs`) or found with the
device after the person taps "Use my location" and allows it. The position only picks the nearest city,
on the device. It is not sent or kept; the country goes with a search. Guests have their own choice, and
every account on the device has one. It moves between devices once accounts have a server.

## Printing services: what was compared

| Source | In Egypt | Price | May be stored | Verdict |
| --- | --- | --- | --- | --- |
| [Overture Maps Places](https://docs.overturemaps.org/guides/places/) | 1,589 printing businesses; 1,537 with a phone, 1,548 with a social page, 591 with a website | Free, no key | Yes, with [attribution](https://docs.overturemaps.org/attribution/) | **Recommended start** |
| [Google Places API](https://developers.google.com/maps/billing-and-pricing/pricing) | Yes, with hours and ratings | 1,000 searches a month free, then $35 for 1,000. Needs a billing account | No, except IDs | Good addition if the owner opens a billing account |
| OpenStreetMap | Not counted | Free | Yes, share-alike | Possible addition |
| Printful, Printify, Gelato | No production in Egypt found | Price per order | | Not local; possible later for other countries |

Limits of the Overture data, so that the feature does not promise more than it knows:

- It contains duplicates and wrong entries, for example dealers of copy machines. About 800 of the 1,589
  have a confidence of 0.5 or more, 138 have 0.75 or more. About 91 are marked as T-shirt printers.
- It has no opening hours, ratings, prices, smallest orders or printing methods. Those stay "Not
  confirmed. Ask the shop" until the shop or the owner confirms them.
- A phone number is not a WhatsApp number. A WhatsApp button needs a confirmed number.

Numbers in other countries: Emirates 703, Jordan 394, Iraq 337, Saudi Arabia 269, Qatar 124, Kuwait 75,
Palestine 74, Bahrain 67, Oman 59, Lebanon 14.

## Plan for Phase 11

1. **Find Printing Services Near Me.** Businesses by country, city or position and a chosen distance.
   Call, directions, website and social page where the data has them. What is confirmed and what is not
   looks different. "Request a quote" appears only for a shop that really takes requests.
2. **Printing advice.** Rules from the design itself: number of colors, photos, size, fabric, amount. Always
   with "The print shop has to confirm this".
3. **Prepare My Print Files.** Next to the normal export, which stays as it is. One transparent PNG for each
   printed side, drawn again from the editable design, and a page with product, color, size, sides and
   placement. It warns about photos that are too small.
4. **Requirements of a print shop** as data: file type, size, resolution, bleed, color profile. Without them
   a file is called "general-purpose" and never "ready for production".
5. **Shapes for later**: request, offer, order and its state. No marketplace and no payment.

**Needed for it:** real measurements of the print areas. The 3D models have none, so a file can state its
pixels but not its centimetres until somebody measures the products or the person types in the width.
