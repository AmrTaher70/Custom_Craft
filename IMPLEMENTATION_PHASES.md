# Implementation phases

Each phase ends with: checks pass, a working preview link, a short report, the owner's
approval. Some work is pulled forward because Phase 1 depends on it: the team preview
(from Phase 8), the project format (from Phase 4) and the catalog format (from Phase 7).

Size compares phases with each other: S, M, L, XL.

## Phase 0: audit and foundation (S)

Done when the owner approves the report and these four documents.

## Phase 1: 3D studio prototype, T-shirt and hoodie (XL)

Work in this order. Steps 1 to 3 remove the biggest risks first.

1. **Models.** Build the T-shirt and the hoodie. Check each against the model
   checklist. Record licences. Show the owner both before building on them.
2. **Engine on a real phone.** Add `flutter_scene`, load the T-shirt, turn it on the web
   and on a real Android phone. Measure. Decide here if the fallback is needed.
3. **Team preview.** `tool/preview.dart` and `preview.bat`, preview banner, feedback button.
4. **Design data.** `DesignDocument`, elements, JSON in both directions, tests.
5. **Surface engine.** Picking, print painting, tests on seams, back faces and layer order.
6. **Studio page.** Turn, zoom, move the view, reset; Front, Back, Left, Right buttons; tap to
   select; drag, resize and turn an element; drag on empty product turns the product.
7. **Tools.** Connect the existing text, photo, colour, shape and icon tools to the new data,
   with more than one element of each kind.
8. **Fabric.** Product colour; cotton for the T-shirt, fleece for the hoodie, polyester where
   it applies; flat print and fabric print.
9. **Save and reopen** a project on the device. Old saved pictures still open.
10. Bundle the 18 fonts.

The other six products keep the current 2D editor, marked "2D", until they get a model.

Done when:

- [ ] Both products are real 3D models and turn through 360 degrees
- [ ] Prints on front, back, side and sleeve stay in place while turning, checked by screenshots from 8 angles
- [ ] A print across a side seam has no visible break
- [ ] Text and images can be added, moved, resized, turned and removed
- [ ] Turning the product never moves an element, and the reverse
- [ ] Touch works in a phone browser, mouse and trackpad on a computer
- [ ] At least 30 frames a second while turning on the owner's Android phone
- [ ] Save, close, reopen gives the same design
- [ ] The preview link works on a phone that is not on the owner's network

## Phase 2: home and product experience (L)

- Design system first: colours, type, spacing, buttons, cards; one page to review before the rest.
- Dashboard: Create New Design, recent designs, My Designs, categories.
- Product page before the studio: 3D preview, style, colour, size, fabric.
- Changing product options later keeps the design.
- Size guide with real centimetres from the owner; otherwise labelled "Placeholder".
- Next products one at a time, only with a checked model.

Done when a new user can reach the studio, and a returning user their last design, in two taps.

## Phase 3: professional tools (XL)

Ship in four parts, each reviewable:

1. Layer list: rename, reorder, hide, lock, group, duplicate.
2. Element controls: opacity, flip, align, crop, border, shadow, snapping and guides.
3. Library and colour: SVG shapes and icons, search, HEX, saved colours, gradients, colours from a photo.
4. Creative: drawing, patterns, QR code, filters, masks, background removal, and a projection
   that follows curved surfaces.

Background removal runs on the device and is made for plain backgrounds, which costs nothing.
Cutting out people needs an AI service, so it moved to Phase 6. The owner can decide otherwise.

## Phase 4: projects, history, export (L)

- Undo and redo for every change, product options included.
- Gallery: search, filter, sort, folders, rename, duplicate, delete.
- PNG export from the 3D view at up to 4096 pixels: front, back, sides, transparent or plain
  background; saved to the gallery on Android.

Done when a project with 20 elements survives save, restart, edit, undo and export.

## Phase 5: accounts and sync (L)

The app side is built. It cannot be switched on until the server has HTTPS, passed a security
review, and has a way to store projects. The server code is not in this repository, so the owner has to give
access to it or choose a new one.

- Cloud projects, sync, several devices.
- Guest projects are copied into the account and removed from the device only after the
  server confirms every one.

## Phase 6: AI images (M)

- Cut people and things out of any photo, with an AI service on the server.
- A small server function holds the key, limits use per person and checks prompts.
- Cloudflare Workers AI replaces Stability AI: no key, and the free plan stops instead of charging.
- Interfaces only for later similarity search: image in, matching products out.

## Phase 7: product system (M)

- Complete the catalog: variants, sizes, export settings, load it from a server.
- Test: add a new product with files only and no change to Dart code.

## Phase 8: stable team preview (S)

- A form for feedback, and a check of every build before it is shared.
- `preview.bat` watches its link. `PREVIEW.md` explains both links.
- Named Cloudflare Tunnel once the owner has a domain in Cloudflare.
- Always-on hosting that does not depend on the owner's PC: prepared early, on GitHub Pages, at the
  owner's request.

## Phase 9: final testing and performance (M)

- Every flow on Web and Android, on a real mid-range phone.
- Memory after 30 minutes of editing, start time on mobile data, long lists of projects.
- Own Android application ID and signing key, see `ANDROID_RELEASE.md`.

## Phase 10: find similar products online (M)

- Compare services for products and print shops, see `SHOPPING_AND_PRINTING.md`.
- The person's country and city, by list or position, kept on the device.
- Real products that look like the design, with filters and links to the shops.

Done when a guest gets real products for a design on Web and Android, and can limit them to a country.

## Phase 11: printing services and print files (L)

- Print businesses near the person, with what is confirmed and what is not.
- Printing advice, and files for a print shop beside the normal export.
- The owner's redesign of both discovery features, see `DISCOVERY_REDESIGN.md`.

Done when a design with several printed sides gives correct files, and the businesses' phone numbers, maps
and links were tried. It needs real measurements for centimetres.

Testing happens in every phase. Phase 9 was the full pass over the first nine.
