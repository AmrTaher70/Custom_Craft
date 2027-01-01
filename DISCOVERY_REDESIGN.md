# Discovery redesign: plan

Asked for by the owner on 1 January 2027, after the first version of Phase 11. Checkpoint before it: commit
`5474f03`. "Create it. Discover it. Make it real."

## What was there

| Part | Before | Now |
| --- | --- | --- |
| Finished design | A picture, one button and three rows | The design in 3D with three separate actions: similar products, printing, export |
| Similar products | A note, a spinner, a grid of cards | Four scenes: your creation, the search, the change to real things, a gallery |
| Printing | A list with chips, like a directory | A journey: printed surfaces, artwork, ways of printing, people who print |
| Print shops | Three preset Instagram shops, and a public map | No preset shops. Sources that are put together: shops' own websites, the public map, a server |
| Print files | Third action on the finished design | Inside the printing journey only. Export stays as it was |

Kept as they are: Shopify search and its server, filters, place, print files, export, guest mode.

## Ideas that hold it together

- **Thread.** The app already sews its rings on the first screens. Here threads run from the design to what is
  found. There are no other particles or glows.
- **From dark to light.** The design waits in a dark studio. When real products arrive, the light goes on.
- **The design is the hero.** It is the real 3D model with the real print. Nothing is a stand-in, and the
  printing methods are shown on the person's own artwork.

## Rules for the animation

- A step is shown while that step really runs, and ends when it ends. Steps are in `SimilarSearch`, the scene
  only draws them.
- Everything that only looks nice can be skipped, and a search can be cancelled.
- With "reduce motion" switched on, the scenes change without movement.
- Flutter's own animations and `CustomPainter`. Rive and Lottie play finished films, which cannot show the
  person's own design, and add downloads. Shaders were left out: they would have to work the same in
  browsers and on old phones, for an effect that lines and pictures reach too.

## Providers

See `SHOPPING_AND_PRINTING.md`. A fact about a shop always says where it is from: the shop itself, its own
website with the day, or a public map.
