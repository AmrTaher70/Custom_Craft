# Current phase

**Phase 11: printing services and print files**
Asked for by the owner on 1 January 2027, started after the approval of Phase 10 the same day.
Updated: 1 January 2027

After the first version the owner asked for a redesign of both discovery features the same day, and for other
print shops than the three that were set. Plan: `DISCOVERY_REDESIGN.md`. State before it: commit `5474f03`.

## Completed

- The finished design is shown in 3D with three separate actions: similar products, printing services, export
- Similar products: the design, the search with its real steps, the change to real products, a gallery. It can
  be cancelled, and the change can be skipped
- Printing: a tour of the printed places, the ways of printing that suit the design on its own artwork, and
  the people who can make it, as a list or around the person. "Prepare print files" is part of it
- The three Instagram shops are gone. Shops now come from sources that can be added to: 12 shops with facts from
  their own websites (Egypt and the Emirates), the public map for 15 countries, and a list on a server
- Files for a print shop: one flat, see-through file for each printed area, with a print sheet. The normal
  export is unchanged
- The search for similar products is on the live server and was checked on the team link in Phase 10

## Waiting for the owner

- Approval of Phase 11 with the redesign
- Real measurements of the print areas. Until then the widths come from the 3D model and say so
- Facts that shops confirmed, see "When a shop confirms something" in `SHOPPING_AND_PRINTING.md`
- A free Shopify key before launch, steps in `ai_server/README.md`. Without it all users share a small
  public allowance with other apps
- The country to start with. Egypt is assumed
- Still open from Phase 9: a try on real phones, the signing key for the store, a server for accounts, sizes
  of the baby clothes, and which phones the cover is for

## Checked

- 278 automated tests, among them: each step of the search is shown only while it runs, cancelling, late answers,
  failures, several sources of shops, and pages with large text and without movement
- Web as a guest, 390 x 844 and 1280 x 800: a real search with products that deliver to Egypt, cancelling, a lost
  connection and trying again, the printing tour and skipping it, position in Cairo, list and "Around you", a
  shop's page, two saved print files, export. WhatsApp and website buttons open the right address
- Android 11 emulator as a guest, with a design that an earlier version had saved: the finished design, a real
  search, the printing tour, the list of shops, a shop's page, "Call" opens the phone app with the number, and
  both print files in the gallery. The shops' photos do not load there, because of the test machine's network

## Not checked

- The WhatsApp numbers, prices and times with the shops themselves. They are what the websites said on the day
- Whether the shops of the map still exist
- A real print from the files
- iPhone and real phones, and so the smoothness of the animation on a real mid-range phone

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
- Shopify knows delivery for a country, not for a city
- The lists of the map have some wrong entries and no hours, ratings, prices or ways of printing
- No photos or ratings of print shops, see `SHOPPING_AND_PRINTING.md`
- Designs from the 2D editor have no print files, because they are one picture
- Some shops answer in their own currency. The app shows it as it is and does not convert

## Next actions

1. The owner looks at Phase 11 and approves it or asks for changes
2. A print shop tries the files, and its requirements are filled in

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
| 9 | Merged at the owner's word; new features were asked for after it | 29 December 2026 | `c7dc136` |
| 10 | Yes, with the word to start printing services | 1 January 2027 | `b56b12b` |
