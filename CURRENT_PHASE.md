# Current phase

**Phase 7: product system**
Approval: the owner approved Phase 6 and asked for Phase 7 on 28 December 2026. Phase 8 waits for
approval.
Updated: 28 December 2026

## Completed

- One catalog file for all nine products: categories, photos, variants, sizes, measures, sides, export
  settings, colors and fabrics. The code no longer names a product. `CATALOG.md` explains the format
- New products from a server without an update of the app. They stay on the device, and a catalog with
  a mistake is ignored. It is off until the app is built with `CATALOG_URL`
- Products can be hidden. Old designs on them still open
- The test of the phase: the bag got a 3D model with new files only. The camera was changed for it, so
  that tall, narrow products stay in the view while they turn
- `test/studio/catalog_test.dart` checks every product, for people who add one

## Waiting for the owner

- Approval of Phase 7, after a try on the team link
- Accounts and designs in the account (Phase 5) stay off until there is a server for them, see
  `SERVER_DESIGNS.md`

## Checked

- 212 automated tests of the app and 14 of the server
- The server in Cloudflare's own local runtime with an invented AI, and the web app in Chromium at
  390 x 844 against it: draw from an Arabic description, remove its background, cut out a photo,
  reach the daily limit
- The real AI: pictures from English and Arabic took 2 to 7 seconds, and a lion and a man in a
  street were cut out cleanly
- Speed on a line of 8 Mbit/s, in Chromium without a graphics card, before and after the second
  round: later visits start in 0.8 s instead of about 4.5 s, a product shows its picture at once and
  its model after 0.6 s instead of 1.8 s, another style after 0.1 to 0.2 s instead of 0.7 to 0.8 s,
  the studio after 0.4 s instead of 0.9 s
- A first visit on a slow line of 1.8 Mbit/s: the logo and how far the download is after 0.2 s
  instead of an empty page, and the app after 13 s instead of 17 s. The opening animation of 2.8 s
  follows, as Amr asked on 29 December 2026. Later visits skip it
- Later visits without a connection, and changing from a stored version to a newer one
- Safari's engine (WebKitGTK on Linux): start, Home, product page, styles, stored app. It could not
  draw the 3D view there, which needs a feature that this Linux build lacks
- The bag in Chromium at 390 x 844: from Home to the 3D view, text on it, both sides, export
- Colors of the T-shirt, hoodies and sweatshirt measured against the picked color

## Not checked yet

- The AI with many people at once, and photos from real phones
- Any real server for accounts
- Hundreds of designs in one account, and slow connections
- The speed with a real graphics card or phone. It was measured in Chromium without one
- From before: speed on a real phone, Safari on iPhone, Firefox, a trackpad, very large exports on
  a real phone, scanning a QR code from real cloth, the Cloudflare link on the owner's PC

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
- Caps and mugs are not there yet. Women's, baby and cover products stay 2D
- In the emulator (no graphics card) a changed print can take 25 seconds. The newest
  Android emulator crashes with the 3D engine; use 36.1.9

## Next actions

1. The team tries the bag on the team link
2. The owner decides about the server for accounts
3. Start Phase 8 only after approval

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
