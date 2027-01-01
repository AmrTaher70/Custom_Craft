# Master plan

Custom Craft becomes a 3D product customisation app: pick a blank product, design
on a real 3D model of it, save the editable project, export pictures. One Flutter
code base serves Web and Android. The name and the logo stay.

| File | Use it for |
| --- | --- |
| `MASTER_PLAN.md` | What we are building, the decisions and the risks |
| `IMPLEMENTATION_PHASES.md` | Tasks and finish line of each phase |
| `TECHNICAL_GUIDELINES.md` | How to build it: data, code layout, checks, preview |
| `CURRENT_PHASE.md` | Where the work is now |

## Rules that do not change

1. A phase starts only after the owner approves the previous one.
2. Every product in the studio is a real 3D model. No pictures standing in for 3D.
3. No control ships without working behaviour, and no product measurement is made up.
4. Working features are not removed without a written reason and approval.
5. The app works without an account. Existing saved designs are never deleted by an update.
6. No key, password or private address goes into the app or this public repository.
7. Nothing is called done until it ran on Web and Android. What was not tested is listed.

## What exists today (December 2026, commit `59e0e1a`)

About 5,300 lines of Dart, Provider for state, Flutter's Navigator for pages.

| Area | State | Plan |
| --- | --- | --- |
| Splash and introduction | Works | Keep |
| Product list, 8 products | Works; name plus front and back picture in code | Keep the products, move to a catalog file |
| Text, 18 fonts, colour, alignment | Works; one text per design | Keep the tool, allow many |
| Shapes (32), icons (33), colour | Works; one of each; PNG files | Keep, allow many, redraw as SVG later |
| Photos from the device | Works; one shown at a time | Keep, allow many |
| AI image | Needs a key inside the app, so it is off by default | Keep the screen, move the call to a server |
| Product colour | Works, tints the picture | Keep, apply to the 3D fabric |
| Move, resize, remove layers | Works; no rotation; fixed order | Replace with surface placement and a layer list |
| Front and back | Both show the same layers in the same place | Replaced by the 3D model |
| Saving | Stores a finished picture of one side; cannot be edited later | Store the project; keep old pictures viewable |
| PNG download | Web only | Extend to Android |
| Google Lens, Bing, Shein, print shop links | Work as links; nothing is sent | Keep. Since Phase 10 the first three are under "Search elsewhere" on the page with similar products |
| Accounts, profile picture, passwords | Work against a stand-in server; real server not reached | Keep; see risk 5 |
| Guest use | Works | Keep |

Removed earlier and worth knowing (Git history before `fc940d3`):

- The server had lists of items, shapes and icons (`Item/GetItems` with name, picture
  and colour, `Shape/GetShapes`, `Icon/GetIcons`). The app had already stopped using
  them. They could feed the catalog in Phase 7.
- The old similarity screen had a Search button that did nothing. No similarity logic was lost.
- The email code screen was not connected to a check. Phase 5 needs a new one.
- None of the removed packages is needed for this plan.

## Decisions

### 1. 3D engine: `flutter_scene`, behind our own interface

| Option (version on 2026-12-27) | Web and Android | Live textures, picking, export | Main problem | Verdict |
| --- | --- | --- | --- | --- |
| **`flutter_scene` 0.25.1** | Both, same Dart code; WebGL2 on web | All built in | Before 1.0, and built on Flutter GPU, which Flutter calls an early preview | **Chosen** |
| three.js 0.188 in an embedded web page | Both: page element on web, WebView on Android | All available, very mature | Second language, message bridge, touch and memory shared with a WebView | **Fallback** |
| Babylon.js 9.40, PlayCanvas 2.25 | As three.js | As three.js | Same bridge, larger engines | Not needed |
| `thermion_flutter` 0.8.0 (Filament) | Android yes; web documented, but pub.dev does not list it | Good materials | Small user base, web less proven, arm64 only on Android | Rejected |
| `three_js` 0.3.1 (Dart port) | Both | Partial | Own known-issues list includes broken environment lighting and Android crashes | Rejected |
| `model_viewer_plus`, `flutter_3d_controller` | Both | Viewers; no control over placing designs | Cannot do the core job | Rejected |

The choice was tested, not only read about; see "Proof" below. Limits we accept:

- Releases can break our code (0.25 changed the coordinate system). Pin the exact version
  and upgrade only as its own task with before and after screenshots.
- Android phones without Vulkan use OpenGL ES, a less used path. Test one.
- The Android setting `EnableFlutterGPU` is required. iOS needs its own; it is out of scope.

**When to switch to three.js:** if, on a mid-range Android phone, the Phase 1 prototype
cannot turn the product at 30 frames a second, crashes, or draws wrongly, and one
focused round of fixing does not solve it. Only the class behind `ProductRenderer`
changes, because the design data, placement and picking are our own Dart code.

### 2. Designs are painted into the fabric texture

Each element stores a point on the surface, the direction it faces, its size and its
turn. Our code projects it onto the triangles around that point and paints them into
one print texture, using the model's UV map. The engine only shows that texture.

- Prints cannot float, and they turn with the product because they are part of it.
- A print can cross a seam, even where the pattern pieces lie apart in the texture.
- Layer order is painting order. Fabric texture and light apply to the print as well.
- Limit: one flat projection stretches when a print wraps far around a curve or a sleeve.
  Phase 1 limits the size where this shows; Phase 3 adds a projection that follows the surface.

### 3. A project is saved as data, not as a picture

One versioned JSON document per project, plus the uploaded images. The format is in
`TECHNICAL_GUIDELINES.md` and is used from Phase 1, so later phases never have to
convert flattened pictures.

### 4. Products are data

A catalog file lists every product, its model, colours, fabrics and sizes. The studio
contains no code for a named product. Phase 1 uses the format; Phase 7 completes it.

### 5. Keep Provider and Navigator

Both are enough. No new state or routing package.

## Proof (throwaway, not in this repository)

A small app was built with `flutter_scene` 0.25.1 on Flutter 3.50.4, using a made-up
shirt-like shape, not a real model.

| Check | Web (Chromium, 390 x 844, touch) | Android 11 emulator (OpenGL ES) |
| --- | --- | --- |
| Shape with light and fabric shading draws | Yes | Yes, same picture |
| Prints on chest, back, side and sleeve | Chest, back and side seen; sleeve partly | Chest and side seen; sleeve partly |
| A test grid across the side seam, with the back piece upside down in the texture | No break | No break |
| One-finger drag turns the product, prints stay attached | Yes | Yes |
| Dragging a print moves it on the surface | Yes | Not tried |
| Colour change and pinch zoom | Yes | Not tried |

Painting four prints took 0.3 to 0.5 seconds on the web and 13 to 16 seconds on the emulator
for the first paint. Both ran without a graphics chip, and the emulator without processor
support, so these numbers say nothing about real speed. That is the open question for Phase 1.

The current Android emulator (37.3.10) crashed twice shortly after the 3D view opened. The
engine has an open issue with the same signs on 37.1.11 (flutter_scene issue 314) and tests on
emulator 36.1.9. On 36.1.9 the app ran. Use that version until the issue is closed. A crash on
a real phone has neither been seen nor ruled out.

Not tested: a real phone, Safari, a Vulkan phone, a real garment model, the three.js fallback.

## Risks

| # | Risk | Where | What we do |
| --- | --- | --- | --- |
| 1 | The engine breaks or stalls | Both | Exact version, our own interface, three.js fallback with a written trigger |
| 2 | No suitable free hoodie model | Both | See "3D models"; decide in the first task of Phase 1 |
| 3 | Too slow on real phones; only software graphics were available here | Android most | Measure on a real phone in Phase 1, smaller texture while dragging, 30k triangle limit |
| 4 | Browser drops the graphics context when memory is low | Mobile web | Limits on texture size and photo size; test recovery |
| 5 | The account server is not ready for real users | Both | Guest only in previews; server work is a condition for Phase 5 |
| 6 | An HTTPS page cannot call an HTTP server | Web | Accounts stay off in the preview until the server has HTTPS |
| 7 | Fonts were downloaded while the app ran | Both | Done: the 18 fonts are bundled |
| 8 | Safari on iPhone was not tested | Web | Open the preview on an iPhone during Phase 1 review |
| 9 | Flutter is moving `material.dart` to a separate package (45 notices today) | Both | Works now; move in one separate change |

## 3D models

Every outside model gets a line in `assets/models/LICENSES.md`: source, author, licence,
date, changes. Rules:

- Accept CC0 first, then CC BY with credit. Refuse "non-commercial" and "editorial".
- This repository is public. A bought model usually may not be published as a file, so
  a bought one would have to live outside the repository.
- The T-shirt and hoodie are our own, made from sewing patterns by `tool/models/garments.py`.
  No free hoodie passed the checks in `TECHNICAL_GUIDELINES.md`.

## Not in this cycle

Product search and buying, an admin panel, the iPhone app, payment.
