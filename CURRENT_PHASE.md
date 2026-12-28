# Current phase

**Phase 3: professional 3D design tools**
Approval: Phase 2 approved on 28 December 2026. Phase 3 is built and waits for the owner's review.
Updated: 28 December 2026

## Completed

- Library with 59 own shapes, decorations and graphics and 1,055 icons, all sharp at any size:
  categories, search, and a preview on the product's colour before adding
- Layers panel: rename, reorder, hide, lock, duplicate, group and delete. All of it is saved
- Groups move, turn, grow, copy and line up as one
- Adjust panel, one page at a time: alignment, opacity, flip, order, print look; border, shadow
  and gradient; crop, shapes, filters, light and colour for photos; repeating patterns
- Drawing by hand, which can be continued later
- QR codes, with a warning when the colours are too alike for phones
- Removing a plain background from a photo, on the device, and bringing it back
- SVG files can be uploaded as well as photos
- Colour picker with palettes, saved colours, HEX, a mixer and colours from a photo
- Snapping to the middle, to other elements and to straight angles, with guide lines; a grid of
  2.5 cm on the cloth, which is never part of a saved picture
- The product moves up when a low panel opens, so all of it stays in view

## Checked

- 108 automated tests
- Web in Chromium at 390 x 844 with touch: every new tool, then save, reload and reopen
- Web at 1280 x 800 with the mouse: library, element bar, duplicate, save
- Android 11 in an emulator: library, layers, border, gradient and drawing; the saved design came
  back complete after closing the app
- The picture of a QR code was read by a QR reader

## Not checked yet

- Speed on a real phone. The target is 30 frames a second while turning; below it, one round
  of improvements, then the three.js fallback
- Safari on iPhone, Firefox, a trackpad
- Photos, SVG files, QR codes and patterns on Android. They were only tried on the web
- A design from Phase 2 opened by the new Android app. The automated tests cover the old format
- Scanning a QR code from real cloth
- The Cloudflare link itself; it needs the owner's PC. The script was tried with a stand-in
- AI pictures, which stay off until a server holds the key

## Known limits

- Background removal works for plain backgrounds, not for a person in front of a street. That
  needs an AI service on a server and belongs to Phase 6
- Elements of a group that are on another side of the product stay there when the group moves
- One element is at most 60 cm wide, patterns included
- There is no undo yet, apart from the last line in a drawing. It is part of Phase 4
- **The size guide has no numbers.** They must be measured on real products
- The fabrics are looks. The print shop decides what it can offer
- Caps, tote bags and mugs are not there yet. Women's, baby, bag and cover products stay 2D
- Unsaved work is lost when the app closes. Automatic saving is part of Phase 4
- In the emulator (no graphics card) a changed print can take 25 seconds. The newest
  Android emulator crashes with the 3D engine; use 36.1.9

## Next actions

1. The owner reviews Phase 3, on an Android phone as well
2. Fix what the review finds
3. Start Phase 4 only after approval

Steps are described in `IMPLEMENTATION_PHASES.md`.

## Approvals

The commit is the state to go back to.

| Phase | Approved | Date | Commit |
| --- | --- | --- | --- |
| 0 | Yes, with `flutter_scene` | 27 December 2026 | |
| 1 | Yes | 28 December 2026 | `a595487` |
| 2 | Yes | 28 December 2026 | `b65f526` |
| 3 | No | | |
