# Current phase

**Phase 5: guest use and accounts**
Approval: Phase 4 approved on 28 December 2026. The app side of Phase 5 is built and waits for the
owner's review. It cannot be switched on before there is a server for it.
Updated: 28 December 2026

## Completed

- Designs follow the account to other devices: changes, names, folders and deletions, both ways.
  Everything still works without a connection and is sent later
- A design that was changed on two devices is kept twice, so no work is overwritten
- Guests lose nothing by logging in: designs made before are offered on Home, with "Add them" or
  "Not now". The originals are only deleted once the server has confirmed every one
- Profile says where the designs are, when they were last synced, and what to do about a problem
- A stand-in server for tests and for trying it on one computer, `tool/stand_in`
- `SERVER_DESIGNS.md` says exactly what the real server must offer

## Waiting for the server

- Accounts in the shared preview and designs in the account stay off. The current server address
  has no HTTPS, and nobody has confirmed that it can store designs
- The owner decides: extend the current server, or choose a new service. Then a security review

## Checked

- 173 automated tests. Among them: a connection lost at every step of the way, two devices with
  different changes, a deletion against a change, a user who logs out in the middle, a full device
- Web in Chromium, two browsers with the stand-in server: a guest's design, log in, add it, open and
  change it in the other browser, and the change back in the first
- Android 11 in an emulator, installed over the Phase 4 app: a design from the browser arrived, the
  guest's design from before was offered, added and sent, and both were there after a restart

## Not checked yet

- Any real server
- Hundreds of designs in one account, and slow connections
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
- Background removal works for plain backgrounds only. More needs an AI service, in Phase 6
- **The size guide has no numbers.** They must be measured on real products
- The fabrics are looks. The print shop decides what it can offer
- Caps, tote bags and mugs are not there yet. Women's, baby, bag and cover products stay 2D
- In the emulator (no graphics card) a changed print can take 25 seconds. The newest
  Android emulator crashes with the 3D engine; use 36.1.9

## Next actions

1. The owner decides about the server
2. Connect it, review its security, and try it with real accounts
3. Start Phase 6 only after approval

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
