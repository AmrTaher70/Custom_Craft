# Current phase

**Phase 4: project management and editing history**
Approval: Phase 3 approved on 28 December 2026. Phase 4 is built and waits for the owner's review.
Updated: 28 December 2026

## Completed

- Undo, redo and a history list for every change, including the product's style, colour, fabric and
  size. A tap in the list goes to that moment and back. Ctrl+Z, Ctrl+Shift+Z and Ctrl+Y work too.
  A drag is one step. The last 200 steps are kept until another design is opened
- Automatic saving, about a second after the last change, with "Saved" under the title. A new
  picture for My Designs follows after a break of six seconds, and when leaving the studio
- My Designs: search, filter by product, four ways to sort, folders, rename, duplicate, delete
- Export: front, back, left, right and the current view, one file for each or all in one picture;
  see-through, studio or one-colour background; up to 3451 x 4096 pixels. The print is painted
  again with more detail for large pictures. Browsers download the files, Android puts them in the
  gallery
- Pictures now always show the side that was asked for. Before, a picture taken while the graphics
  chip was busy could show the frame before

## User experience pass over the whole app

Made with the Impeccable skill, after the owner asked for it on 28 December 2026. The logo, the
colours, the products and all tools stayed.

- The 2D editor asks before unsaved work is left. Before, another product replaced it silently
- Every page works with the largest text size on a small phone. Log in and the finished design
  used to run off the screen
- The finished design shows the names of the sites and print shops, and Export is its main button
- First visit: Home goes straight to the products, the studio and the drawing page say how to begin
- The text editor shows the text on the colour of the product
- Color buttons have an icon, and the 2D editor can use any color too
- The AI tool says at once when AI is not set up. When it is, it offers ideas to tap
- Forms: password rules are visible before typing, the keyboard's key goes to the next field, and
  password managers can fill them in
- Help and the password pages have the same bar as the other pages. One way of writing titles

## Changed on purpose

- Save in the 3D studio no longer downloads a picture by itself in browsers. That is Export's work
  now, with a choice of sides. The 2D editor still downloads
- The question about unsaved work only appears when the device could not store the design

## Checked

- 153 automated tests, one of them with 20 elements through saving, a restart, changes and undo
- The changed screens of the user experience pass on the web, at 390 x 844 and partly at 1280 x 800.
  Not in the emulator again
- Web in Chromium at 390 x 844 with touch: undo of a style change, reload without saving, reopening,
  duplicate, folders, export of every side at 3451 x 4096 pixels without seams or a lost background
- Android 11 in an emulator, installed over the Phase 3 app: its design opened complete; undo,
  export of two extra large pictures to the gallery, and closing the app without saving

## Not checked yet

- Speed on a real phone. The target is 30 frames a second while turning; below it, one round
  of improvements, then the three.js fallback
- Safari on iPhone, Firefox, a trackpad
- Extra large pictures on a real phone. If they do not fit in memory, the app says so and suggests
  a smaller size
- Photos, SVG files, QR codes and patterns on Android. They were only tried on the web
- Scanning a QR code from real cloth
- The Cloudflare link itself; it needs the owner's PC. The script was tried with a stand-in
- AI pictures, which stay off until a server holds the key

## Known limits

- Designs are kept on the device only. Accounts that carry them to other devices are Phase 5
- The history starts anew when another design is opened
- Changes of the last second can be lost if a browser is closed at once
- Designs from the 2D editor are one picture: they can be named, sorted and put in folders, but not
  edited again or exported from other sides
- Background removal works for plain backgrounds, not for a person in front of a street. That
  needs an AI service on a server and belongs to Phase 6
- Elements of a group that are on another side of the product stay there when the group moves
- One element is at most 60 cm wide, patterns included
- **The size guide has no numbers.** They must be measured on real products
- The fabrics are looks. The print shop decides what it can offer
- Caps, tote bags and mugs are not there yet. Women's, baby, bag and cover products stay 2D
- In the emulator (no graphics card) a changed print can take 25 seconds. The newest
  Android emulator crashes with the 3D engine; use 36.1.9

## Next actions

1. The owner reviews Phase 4, on an Android phone as well
2. Fix what the review finds
3. Start Phase 5 only after approval

Steps are described in `IMPLEMENTATION_PHASES.md`.

## Approvals

The commit is the state to go back to.

| Phase | Approved | Date | Commit |
| --- | --- | --- | --- |
| 0 | Yes, with `flutter_scene` | 27 December 2026 | |
| 1 | Yes | 28 December 2026 | `a595487` |
| 2 | Yes | 28 December 2026 | `b65f526` |
| 3 | Yes | 28 December 2026 | `80395ec` |
| 4 | No | | |
