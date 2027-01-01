# Current phase

**Phase 11: printing services and print files**
Asked for by the owner on 1 January 2027, started after the approval of Phase 10 the same day.
Updated: 1 January 2027

## Completed

- "Find printing services near me" on the finished design: real businesses around the chosen city or the
  device's position, in 15 countries, with call, directions, website and social page. What no shop has
  confirmed is listed as not confirmed. The Instagram print shops moved to this page
- Printing advice from the design, the fabric and the amount
- "Prepare my print files": one flat, see-through file for each printed area, drawn from the editable design,
  with its size, warnings and a print sheet. The normal export is unchanged
- The search for similar products is on the live server and was checked on the team link

## Waiting for the owner

- Approval of Phase 11
- Real measurements of the print areas. Until then the widths come from the 3D model and say so
- Facts that shops confirmed, see "When a shop confirms something" in `SHOPPING_AND_PRINTING.md`
- A free Shopify key before launch, steps in `ai_server/README.md`. Without it all users share a small
  public allowance with other apps
- The country to start with. Egypt is assumed
- Still open from Phase 9: a try on real phones, the signing key for the store, a server for accounts, sizes
  of the baby clothes, and which phones the cover is for

## Checked

- 268 automated tests, among them exact sizes, see-through backgrounds, several areas, sleeves and pockets
- Web, 390 x 844, as a guest: design on front and back, position in Cairo, real shops, shop page, directions
  link, advice, three saved files. The files were opened: right pixels, 300 dots per inch, see-through. The
  list also at 1280 wide
- Android 11 emulator, as a guest: the same with one printed side. Files in the gallery, "Call" opens the
  phone app, directions open the browser
- The team link: similar products for a design, with delivery to Egypt, from the live server

## Not checked

- Whether the shops still exist, and whether their phone numbers are right. They come from a public map
- A real print from the files
- What Google Maps shows for a shop: the test machine may not open it
- WhatsApp with a real shop: none has confirmed a number
- iPhone, real phones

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
- The lists of print shops have some wrong entries and no hours, ratings, prices or ways of printing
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
