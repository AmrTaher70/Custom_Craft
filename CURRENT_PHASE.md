# Current phase

**Phase 10: find similar products online**
Asked for by the owner on 1 January 2027, together with printing services (Phase 11).
Updated: 1 January 2027

## Completed

- Services for products and print shops compared, in `SHOPPING_AND_PRINTING.md`
- Country and city, from a list or from the device's position after the person allows it. Kept on the
  device, for guests too
- "Find similar products online" on the finished design: real products from Shopify shops, with price,
  stock, delivery and a link to the shop. Filters for likeness, color, kind of product, delivery, country of
  the shop, stock, price and shop
- Saving, export, editing and the print shops on Instagram stay as they were. Google Lens, Shein and Bing
  moved to "Search elsewhere" on the new page

## Waiting for the owner

- Approval of Phase 10. Phase 11 starts after it
- **The live server does not have the search yet.** A merge alone does not update it. Until it is updated,
  the page in the live app says that the search is not available
- A free Shopify key before launch, steps in `ai_server/README.md`. Without it all users share a small
  public allowance with other apps
- The country to start with. Egypt is assumed
- Still open from Phase 9: a try on real phones, the signing key for the store, a server for accounts, real
  measurements, sizes of the baby clothes, and which phones the cover is for. The measurements are also
  needed for print files with centimetres

## Checked

- Automated tests of the app and the server
- Real searches in Shopify's catalog for T-shirts, hoodies, sweatshirts, women's tops and baby T-shirts with
  delivery to Egypt: 8 to 10 of 10 results were the right kind of product
- Web, 390 x 844 and 1280 wide, as a guest: design, save, position in Cairo, real results with photos, more
  results, filters, link to a shop
- Android 11 emulator, as a guest: design, save, permission for the position, real results, filters, link to
  a shop
- The AI model with a real design picture: "teal heart", "minimalist"

## Not checked

- The search on the live server. The checks above used the server's code on the test machine, with the
  AI's answer filled in
- Product photos on Android, and the shops' own pages: the test machine may not open them
- Searches for the baby bodysuit, bag and phone cover: the public allowance was used up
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
- Some shops answer in their own currency. The app shows it as it is and does not convert

## Next actions

1. The owner looks at Phase 10 and approves it or asks for changes
2. The server is updated and the search is checked on the team link
3. Phase 11: printing services and print files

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
