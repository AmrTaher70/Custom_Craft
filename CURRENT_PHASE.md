# Current phase

**Phase 1: 3D studio prototype, T-shirt and hoodie**
Approval: Phase 0 approved with `flutter_scene`. Phase 1 is built and waits for the owner's review.
Updated: 27 December 2026

## Completed

- T-shirt and hoodie as real 3D models, made for this app from sewing patterns
- Studio: turn, zoom, move the view, reset; Front, Left, Back, Right; mouse and touch
- Text, photos, shapes and icons on the fabric, several of each; move, resize, turn, reorder,
  copy, remove. Prints follow folds and seams
- Product colours; cotton, polyester and fleece looks; flat prints and prints in the fabric
- Save, close, reopen and continue; pictures saved by the old version still open
- The 18 text fonts are part of the app
- Team preview: `preview.bat`, preview mark, Feedback button

## Checked

- 68 automated tests
- Web in Chromium at 390 x 844 with touch and at 1280 x 800 with the mouse
- Android 11 in an emulator: T-shirt, a shape, moving and turning, saving, restart, hoodie

## Not checked yet

- Speed on a real phone. The target is 30 frames a second while turning; below it, one round
  of improvements, then the three.js fallback
- Safari on iPhone, Firefox, a trackpad
- The Cloudflare link itself; it needs the owner's PC. The script was tried with a stand-in
- AI pictures, which stay off until a server holds the key

## Known limits

- In the emulator (no graphics card) a changed print appears after about 5 seconds. Check this
  on a real phone together with the speed
- Unsaved work is kept while the app is open, and lost when it is closed or another product
  is started. Automatic saving is part of Phase 4
- The newest Android emulator crashes with the 3D engine; use 36.1.9
- Model shapes are not real product measurements

## Next actions

1. The owner reviews Phase 1, on an Android phone as well
2. Fix what the review finds
3. Start Phase 2 only after approval

Steps are described in `IMPLEMENTATION_PHASES.md`, Phase 1.

## Approvals

| Phase | Approved | Date |
| --- | --- | --- |
| 0 | Yes, with `flutter_scene` | 27 December 2026 |
| 1 | No | |
