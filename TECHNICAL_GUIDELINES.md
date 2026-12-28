# Technical guidelines

## Versions

- Flutter 3.50.4 for everyone, on Web and Android. `flutter_scene` needs 3.47.6 or newer.
- Java 17 or newer for Android.

## Dependencies

| Package | Why | When |
| --- | --- | --- |
| `flutter_scene` `0.25.1` (exact, no `^`) | 3D | Phase 1 |
| `vector_math` | 3D maths, already used by Flutter | Phase 1 |
| `hive_ce` and `hive_ce_flutter` | Maintained successor of `hive_flutter` | Phase 1, with a test that old designs still open |
| `flutter_svg` | Icons of the library, uploaded SVG files | Phase 3 |
| `qr` | Finds the squares of a QR code; we draw them | Phase 3 |
| `gal` | Puts pictures in the gallery on Android and iOS. Browsers download instead | Phase 4 |

The fonts for designs are in `assets/fonts/text/`. A new font goes there, in `LICENSES.md` and in
`lib/core/text_fonts.dart`. Do not bring back `google_fonts`: its list of 1,500 fonts made the web
app's code a third larger. `device_preview` and `flutter_lints` have newer major versions; update
them in one separate change. Before adding
anything: is it maintained, does it run on Web and Android, can 50 lines of ours do it?

## Code layout

New code goes beside the current folders. The old editor stays until its products have models.

```
lib/studio/
  model/      DesignDocument, elements, history        plain Dart, no widgets
  surface/    garment mesh, picking, print painting    plain Dart and dart:ui
  render/     ProductRenderer, scene_renderer.dart     the only place that imports flutter_scene
  catalog/    product definitions and loading
  library/    shapes drawn in code, icons, search
  ui/         studio page, tool panels, view buttons
assets/catalog/products.json
assets/library/icons.json    made by tool/library/icons.py
assets/models/<product>_<style>.glb    one model for each style
```

`ProductRenderer` is small on purpose, so the engine can be exchanged:

```dart
abstract interface class ProductRenderer {
  Future<void> load(Garment garment);       // throws when the device has no 3D
  Future<void> setPrint(ui.Image print, {required bool isFinal});
  Future<void> setFabric(Fabric fabric, Fabric rib, Color color);
  void setCamera(StudioCamera camera);
  Future<ui.Image> capture(StudioCamera camera, Size size);
  Widget build(BuildContext context);
  void dispose();
}
```

## Project format

```json
{
  "schema": 1,
  "id": "…", "name": "…", "createdAt": "…", "updatedAt": "…",
  "product": {"id": "tshirt", "style": "slim", "modelVersion": 1,
              "color": "#E9E6DF", "fabric": "cotton", "size": "M"},
  "elements": [
    {
      "id": "…", "type": "text", "name": "Title",
      "anchor": {"part": "front", "position": [0, 0.12, 0.27], "normal": [0, 0, 1], "turn": 0.0},
      "width": 0.30, "opacity": 1, "visible": true, "locked": false, "print": "fabric",
      "text": {"value": "Hello", "font": "Bitter", "color": "#1E454E", "align": "center"}
    }
  ]
}
```

- `style` and `size` can be missing. No style means the first one, no size means not chosen.
- Positions and widths are in metres, in the model's own space. List order is layer order.
- Types in schema 1: `text`, `image`, `shape`, `icon`, `drawing`, `qr`. Images point to stored files by the
  hash of their bytes, so the same photo is kept once.
- Optional since Phase 3: `group` (elements with the same value move together) and `effects`.
  Both are left out when they are not used, so older designs stay as they were.
- `asset` of a shape or an icon is `library:<id>`, or in older designs a picture's path. Ids and
  those pictures must stay.
- Never change the meaning of a field. Raise `schema` and write a converter with a test.
- When the shape of a model changes, raise its `modelVersion` in the catalog. Opening an older
  design, or changing the style, moves each anchor to the nearest point on the same part
  (`Garment.adopt`).
- The current saved pictures stay in the box `designs` and are shown as "Picture only".

## Storage, history and export

- Hive boxes: `designs` (pictures), `projects` (JSON), `project_photos`, `design_labels` (given name
  and folder) and `design_folders`. Labels are apart because old designs are only a picture.
- A design may have no picture yet: it is stored while it is made, and the picture follows. Photos
  are written before the project that needs them.
- `StudioModel` changes a design only through `_change`, which adds a step to `History`. Steps are
  whole documents that share everything unchanged, so undo needs no opposite of each change.
  Something that is dragged sets `isHeld`, which makes it one step.
- Undo can change the style of the product. `StudioController.goTo` loads that model first.
- Pictures are drawn in pieces of at most 2048 pixels, for phones with little graphics memory.
  The engine's `maxGpuFramesInFlight` must be 0 meanwhile, or it may repeat the frame before.
  The tests use a stand-in for the engine and cannot see this: look at every exported side.

## Placing and painting a print

1. Picking: a ray from the camera to the garment gives the point and the surface direction.
2. `ClothMap` lays the pattern pieces around that point flat, as if the cloth were on a table.
   Each piece keeps its shape. Neighbours are joined at their seams, and small gaps are bent
   shut. So a print bends with folds and seams but is never stretched by them.
3. The element is a rectangle on that flat cloth, which gives each triangle its picture
   coordinates.
4. Draw those triangles at their UV position with `Canvas.drawVertices` and an `ImageShader`
   that is transparent outside the picture (`TileMode.decal`).
5. Paint elements in list order on top of the fabric colour, then hand over the texture.

This replaced a straight projection, which distorted letters on folds.

Rules: extend pattern pieces by 8 pixels past their edge in the texture, so no line shows at
a seam. Use 1024 pixels while dragging and 2048 when released; confirm both numbers on a
phone. Never start a paint while one is running; keep only the newest request.

## Effects

An effect is a setting, never a change to the photo itself. `applyEffects` makes the picture
that is printed, in this order: crop, colours, flip, mask, border, shadow, repeat.

- `width` is the width without border and shadow, so an element keeps its size when they change.
- Sources and finished pictures are kept apart, so a slider does not decode the photo again.
- `ElementPictures.withEffects` keeps the scale of what is shown when a crop or a pattern
  changes the outline.
- New settings go into `Effects`, with a default that is not written to the file.

## Touch

- One finger that starts on the selected element moves it. Anywhere else it turns the product.
- A tap selects, a tap beside the product deselects. An unselected element is not dragged,
  so turning a fully printed shirt stays possible.
- Two fingers zoom and move the view. With an element selected and both fingers on it, they
  resize and turn it. Mouse: wheel zooms, right button moves the view.
- An element that is being moved snaps to the middle of the product, to other elements on the same
  side and, when it is shown, to the grid. Turning snaps to 45 degrees. It can be switched off.
- Locked elements ignore touch. They are selected from the layers.
- Every gesture also has a button.

## Look

- Colours, distances and text styles come from `lib/core/theme.dart`. No new ones in pages.
- Cards are `AppCard`. Buttons, chips and fields get their look from the theme.
- Pages are a phone-sized column in large windows, unless they are a `WidePage`.
- Animations are short (under 0.3 s) and show what changed. No decoration that moves.

- Tools that change what is on the product open with `openLowTool`, which keeps the product in
  view. Tools that need room open with `openTool`.
- Show the few controls that everybody needs. The rest belongs to a page of the Adjust panel.

## Adding a product or a style

1. Add the shape to `tool/models/garments.py`, make the GLB and go through the model checklist.
2. Add it to `assets/catalog/products.json`; a new product also to `lib/models/product.dart`.
3. Make its pictures with `tool/models/product_pictures.dart`: one for the lists, and one ending in
   `_entrance` that stands in for the model while it loads. `extent` is the model's size in metres.
4. `measurements` stay empty until someone has measured the real product. Then:
   `"measurements": {"M": {"width": 0, "length": 0, "sleeve": 0}}`, in centimetres.

## Model checklist

A model is accepted when all of this is true:

- [ ] Licence allows commercial use, changes and publishing the file here; recorded
- [ ] GLB, metres, facing +Z, centred, under 3 MB and 30,000 triangles
- [ ] One UV set without overlaps. Mirrored halves sharing a space would print twice
- [ ] Even UV scale on all parts, and named parts: `front`, `back`, `sleeve_l`, `sleeve_r`, `hood`
- [ ] Fabric is a separate material from cords, zips and labels
- [ ] No baked logo, colour or shadow
- [ ] A numbered test grid looks right from 8 angles

Fabric looks are tiling normal and roughness textures of at most 1024 pixels. A fabric name
in the app must be true for that product; otherwise call it a look, not a specification.

## Colours

The colour that somebody picks is the colour of the product. In 3D the lights add up to 1 on cloth
that faces the camera, tone mapping is linear and the cloth hardly shines. In the 2D pictures the grey
of the cloth is taken out, see `frontGrey` in `product.dart`. Compare with the swatch after a
change to the lights: white, black, dark teal and orange show a mistake first.

## Secrets and private data

- Anything passed with `--dart-define` can be read in the finished app. No keys there.
- AI runs on `ai_server/`, which uses Cloudflare's own models and so has no key at all. The app only
  knows its address, `AI_URL`. It limits what each person and everybody together can use in a day.
- This repository is public. Security findings about the server go to the owner directly.

## Team preview

GitHub Pages keeps `master` online with the same build settings as below, whether or not a PC is
on (`.github/workflows/preview.yml`). It needs no secrets and must not get any. It is for reviews:
GitHub does not allow Pages as the home of an online shop, so the real launch needs other hosting.

`dart run tool/web_cache.dart` has to follow every build that goes online. It lets `web/sw.js` keep
the app in the browser, so later visits start without a download. Files are stored with their hash,
so a new version replaces only what changed, and `index.html` moves people to it when the page
loads. Without that step the app works, but nothing is kept.

`node tool/compress_web.mjs` comes after it. It puts smaller copies of the engine and the app's code
into `br/<version>/`, and the Worker (`ai_server/src/app_file.js`) hands them out. When the Worker does
not answer, the page takes the normal files. A changed Worker has to be uploaded separately.

While the app downloads, `web/index.html` shows the first page of the introduction. Change both
when `intro_screen.dart` changes. Browsers skip the opening animation.

For work that is not merged yet, `tool/preview.dart`, started by double-clicking `preview.bat` on Windows:

1. Build: `flutter build web --release --dart-define=PREVIEW=true --dart-define=API_BASE_URL=`
2. Serve only `build/web` on `127.0.0.1`. Never the project folder.
3. Start `cloudflared tunnel --url http://127.0.0.1:<port>`, read the address from its output.
4. Show the local address, the public address and the state. Keys: `R` rebuild, `Q` stop both.

`PREVIEW=true` shows a "Preview" mark, hides account pages, and adds a Feedback button that
opens an email with the page, app version, browser and screen size filled in.

One-time setup: Flutter, and `winget install --id Cloudflare.cloudflared`.

| | Quick Tunnel (now) | Named Tunnel (later) |
| --- | --- | --- |
| Needs | Nothing else | Cloudflare account and a domain in it |
| Address | New on every start | Always the same |
| Limits | For testing; 200 requests at once; no uptime promise | Made for lasting use |
| Who can open it | Anyone with the link, or only listed emails with `--allowed-mail` | Rules in Cloudflare Access |

Both stop when the PC sleeps, the program closes or the network drops. Start `preview.bat`
again and share the new address. Quick Tunnel facts: https://developers.cloudflare.com/tunnel/get-started/quick-tunnels/

## Checks for every change

```sh
flutter pub get
dart format lib test
flutter analyze
flutter test
flutter build web --release
flutter build apk --release
```

- `flutter analyze` reports 85 notes on 3.50.4 today, all about the Material package move.
  Add no new ones.
- Unit tests: JSON in both directions, painting (compare small pictures), picking, history.
- Browser test at 390 x 844 with touch: add, drag, turn, zoom, save, reopen, with screenshots.
- Frame rates count only from a real device. Software graphics say nothing about speed.
- Report what was not tested.

## Git

One branch and pull request per step of a phase. `CURRENT_PHASE.md` lists the commit of every
approved phase, so there is always a version to go back to.
