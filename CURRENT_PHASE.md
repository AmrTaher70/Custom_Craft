# Current phase

**Phase 9: final testing and performance, and 3D models for the last five products**
Approval: the owner asked for the new phase, and with that approved Phase 8 (commit `8e3dae6`), on
29 December 2026.
Updated: 29 December 2026

## Completed

- The main flows of the brief tried in the finished web app, in Chromium at 390 x 844, 820 x 1180 and
  1440 x 900, and the main flows in the Android app on an emulator
- Found and fixed:
  - 300 saved designs took 12 seconds to appear, now about 2. Their pictures also take less memory
  - Guests in the Android app were asked to log in on every start
  - Designs from the 2D editor were all named "Design". They now get the name of their product
  - Screen readers did not find the Feedback button, and the text field had no name
- The Android app has its own ID, `com.customcraft.app`, and takes a signing key. See `ANDROID_RELEASE.md`

- Asked for by the owner on 29 December 2026: the women's T-shirt and long sleeve, the baby T-shirt and
  bodysuit, and the phone cover have real 3D models. All nine products are 3D now
  - Small products start with smaller prints, finer seams and a smaller page to draw on
  - The phone cover has a finish, matte or glossy, instead of a fabric
  - Designs that were made in 2D still open as the pictures they are. The 2D editor stays for devices
    without 3D and for products that only have photos

## Waiting for the owner

- Approval of Phase 9
- A try on a real mid-range Android phone and an iPhone. It is the one test of the brief that cannot be
  done here
- The signing key, before the first release in the store
- Accounts and designs in the account (Phase 5) stay off until there is a server for them, see
  `SERVER_DESIGNS.md`
- Real measurements for the size guide, and the sizes of the baby clothes. They have none yet
- Which phones the cover is for. The model is no particular phone

## Checked

- 228 automated tests of the app and 17 of the server
- Web, phone size: all nine products, styles, colors, text, photos (JPEG, transparent PNG, SVG), library,
  drawing, QR code, an AI picture, border and shadow, layers (rename, lock, hide), history, undo and redo,
  turning, pinch zoom, all sides, export, saving, reopening after a reload, copies, names and deleting
- Web, tablet and computer size: product page, text, turning, moving, saving
- Android 11 emulator: introduction, guest, product page, 3D view, library, turning, undo and redo, saving,
  export of two pictures of 1725 x 2048 with a transparent background, closing and continuing the design.
  The fix for guests came after that and has only an automated test
- Memory of the web app stays level while editing without a break: 268 changes of style in 5 minutes, 72
  changes of color, 34 times opening the same design. The browser's page stayed at about 360 MB. The full
  30 minutes were not run
- A first visit to the team link at 1.8 Mbit/s: the app after 13 s. Later visits: 1 s
- Feedback sent from the team link arrived in the database

## Not checked

- Real phones: speed, Safari on iPhone, a trackpad, scanning a QR code from real cloth
- Grouping, crop, masks, patterns and background removal by hand in this phase. The automated tests
  and earlier phases cover them
- Text, photos, AI and drawing on Android in this phase. They share their code with the web app
- Firefox, `preview.bat` on Windows with a real Cloudflare link, many people using the AI at once
- Any real server for accounts

## Known limits

- Without a server that keeps designs, a guest's designs that were added to an account are there
  twice on the device: for the guest and for the account
- Designs that were added and then changed as a guest again are not offered a second time. They are
  still there for the guest
- Changes from another device arrive when the app is opened, after own changes, or with "Sync now"
- Empty folders stay on the device
- The history starts anew when another design is opened
- Changes of the last second can be lost if a browser is closed at once
- Designs from the 2D editor are one picture: they can be named, sorted and put in folders, but not
  edited again or exported from other sides
- Without the AI server, background removal works for plain backgrounds only
- **The size guide has no numbers.** They must be measured on real products
- The fabrics are looks. The print shop decides what it can offer
- Caps and mugs are not there yet
- In the emulator (no graphics card) a changed print can take 25 seconds. The newest
  Android emulator crashes with the 3D engine; use 36.1.9
- A text or shape in the same color as the product cannot be seen after the product's color changes. The
  design keeps it, and "Edit" gives it another color

## Next actions

1. The owner and the team try the app on real phones and send what they notice with "Feedback"
2. Fix what they find
3. The owner decides about the server for accounts and the release in the store

Steps are described in `IMPLEMENTATION_PHASES.md`.

## Approvals

The commit is the state to go back to.

| Phase | Approved | Date | Commit |
| --- | --- | --- | --- |
| 0 | Yes, with `flutter_scene` | 27 December 2026 | |
| 1 | Yes | 28 December 2026 | `a595487` |
| 2 | Yes | 28 December 2026 | `b65f526` |
| 3 | Yes | 28 December 2026 | `80395ec` |
| 4 | Yes, with the user experience pass | 28 December 2026 | `00cb06e` |
| 5 | Yes, the app side; syncing waits for a server | 28 December 2026 | `3b81ed2` |
| 6 | Yes, with the word to go on with Phase 7 | 28 December 2026 | `7796bf2` |
| 7 | Yes | 29 December 2026 | `1f348fd` |
| 8 | Yes, with the word to start Phase 9 | 29 December 2026 | `8e3dae6` |
