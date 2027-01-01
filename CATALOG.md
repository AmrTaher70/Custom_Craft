# The product catalog

`assets/catalog/products.json` says what people can design on. The app has no code for a named
product, so a new one needs files and an entry here, nothing else. An admin panel can later write the
same file.

## Add a product

1. Make the model and check it against the list in `TECHNICAL_GUIDELINES.md`. Put it in
   `assets/models/`, and where it comes from in `assets/models/LICENSES.md`.
   `tool/models/garments.py`, `tote.py` and, for hard things, `cover.py` show how the present ones are made.
2. Add it to `products` in the catalog. The bag is a short example.
3. Make its pictures with `tool/models/product_pictures.dart`. The top of that file says how.
4. Run `flutter test test/studio/catalog_test.dart`. It names what is missing or wrong, and it
   prints the right `extent`.

A product without a model can be added too. It then needs `photos` and opens in the 2D editor.

## Fields

**The catalog**

| Field | Meaning |
| --- | --- |
| `schema` | 1. It goes up when older apps could no longer read the file. They then keep what they have |
| `featured` | The product on top of Home |
| `categories` | `id` and `name`, in the order of the buttons |
| `fabrics` | Looks that products share: `texture` is the start of two file names, `_normal.webp` and `_print.png`. `shine` is for hard materials, 0 to 1; leave it out for cloth |
| `rib` | The cloth of collars and cuffs |

**A product**

| Field | Meaning |
| --- | --- |
| `id` | Never change it. Saved designs point to it |
| `name`, `category` | |
| `hidden` | `true`: no new designs, old ones still open. Do this instead of deleting a product |
| `picture` | For lists. Without it, the picture of the first style |
| `photos` | `front` and `back` for the 2D editor, and how bright the cloth is in them, 0 to 255. Optional with a model |
| `styles` | The variants. See below |
| `fabrics`, `colors` | The first one is the start of a new design. With one fabric there is nothing to choose |
| `fabricTitle` | What the choice of `fabrics` is called, such as `Finish`. Without it: Fabric |
| `printScale` | How large new prints are, compared with those on a T-shirt for adults: 0.6 for baby clothes. Without it: 1 |
| `sizes` | Leave it out for a product that comes in one size |
| `measures` | What the size guide lists, such as `{"width": "Width"}`. Without it: width, length and sleeve |
| `sides` | Sides with a button and a picture: `front`, `left`, `back`, `right`. Without it: all four |
| `export` | `sides` that are chosen at first, and `height` in pixels: 1024, 2048 or 4096 |
| `shopping` | How online shops name it: `words` to search for, `titles` of which one is in the title of every such product, and `gender`, `female` or `male`, if it is made for one. Without it, the name |
| `pictureColor` | The color in its own pictures. Only the tool reads it |

**A style**

| Field | Meaning |
| --- | --- |
| `id`, `name`, `note` | Never change the `id` |
| `fit` | Styles with the same fit have the same width in the size guide. Without it, the name |
| `model`, `modelVersion` | Raise the version when the shape changes. Prints of old designs then move onto it |
| `extent` | Width, height and depth of the model in metres |
| `picture` | The one that stands in while the model loads has the same name with `_entrance` |
| `chestHeight`, `chestSide` | Where new prints go, in metres from the middle |
| `overlays` | Parts on top of others, such as `{"pocket": "front"}`. Prints continue across both |
| `measurements` | Centimetres for each size, `{"M": {"width": 0}}`. Leave it out until somebody has measured the real product |

People can print on every part of the model that has a UV map. Parts without one, such as cords,
cannot be printed on.

## New products without an update of the app

Build the app with the address of a folder on a server:

```sh
flutter build apk --release --dart-define=CATALOG_URL=https://example.com/shop/
```

It must hold `assets/catalog/products.json` and every file that the app did not come with, in the same
folders as here. The app starts with the products it knows, asks the server in the background, and
shows new ones at once. They stay on the device, so they also work without a connection.

- Only HTTPS. The files must allow requests from other sites (CORS) when the app runs in a browser.
- A changed file needs a new name. The app never downloads the same name twice.
- A catalog with a mistake is ignored, and the app keeps the last good one.
- The team link is such a server: `https://amrtaher70.github.io/Custom_Craft/assets/`. An Android app
  built with it gets every product that is merged.
- Only the owner of the server can change products. There is nothing secret in the catalog.
