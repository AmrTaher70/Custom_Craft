# Current phase

**Phase 2: home and product experience**
Approval: Phase 1 approved on 28 December 2026. Phase 2 is built and waits for the owner's review.
Updated: 28 December 2026

## Completed

- One look for the whole app: Gabarito type, teal colours, white cards, plain light pages
- Home: welcome, Create new design, Continue your design, My designs, categories, products
- My Designs page with everything that was saved
- Product page before the studio: the 3D model with style, colour, fabric and size
- Seven new 3D models: slim, oversized and long sleeve T-shirt, zip-up and oversized hoodie,
  and the sweatshirt, which is a new product. The pullover hoodie got better sleeves
- Product tool in the studio: change style, fabric or size later, prints stay on the cloth
- Size guide with a comparison of the fits. Its numbers are marked as placeholders
- Home, products, the product page and the studio use the whole width of a large window
- A question before a design that was not saved is thrown away

## Checked

- 84 automated tests
- Web in Chromium at 390 x 844 with touch and at 1280 x 800 with the mouse
- Android 11 in an emulator: a design from Phase 1 opened, changed style, was saved and survived a
  restart; a new zip-up hoodie

## Not checked yet

- Speed on a real phone. The target is 30 frames a second while turning; below it, one round
  of improvements, then the three.js fallback
- Safari on iPhone, Firefox, a trackpad
- The Cloudflare link itself; it needs the owner's PC. The script was tried with a stand-in
- AI pictures, which stay off until a server holds the key

## Known limits

- **The size guide has no numbers.** They must be measured on real products
- The fabrics are looks. The print shop decides what it can offer
- Caps, tote bags and mugs are not there yet. Women's, baby, bag and cover products stay 2D
- In the emulator (no graphics card) a changed print appears after about 5 seconds
- Unsaved work is lost when the app closes. Automatic saving is part of Phase 4
- The newest Android emulator crashes with the 3D engine; use 36.1.9

## Next actions

1. The owner reviews Phase 2, on an Android phone as well
2. Fix what the review finds, and add measurements when there are any
3. Start Phase 3 only after approval

Steps are described in `IMPLEMENTATION_PHASES.md`.

## Approvals

The commit is the state to go back to.

| Phase | Approved | Date | Commit |
| --- | --- | --- | --- |
| 0 | Yes, with `flutter_scene` | 27 December 2026 | |
| 1 | Yes | 28 December 2026 | `a595487` |
| 2 | Yes | 28 December 2026 | `b65f526` |
| 3 | No | | |
