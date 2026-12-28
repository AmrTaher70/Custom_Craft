# Notes for Claude

## Screens and visual design

Use the Impeccable skill in `.claude/skills/impeccable` for UI and UX work. Start with
`/impeccable critique`, `audit` or `polish` and a screen, for example
`/impeccable polish lib/features/home/home_screen.dart`.

This is a Flutter app, so parts of the skill do not apply:

- Use it as platform `adaptive`. It finds that out itself and loads `ios.md` and `android.md`.
  For `audit` and `adapt`, read the `.native.md` version.
- Skip `live`, `generate`, `detect`, `measure` and the hooks. They read HTML and CSS, and Flutter
  draws on a canvas.
- Read CSS advice as its Flutter counterpart: tokens belong in `lib/core/theme.dart`, `rem` and `px`
  become logical pixels that follow the text scale, `prefers-reduced-motion` becomes
  `MediaQuery.disableAnimationsOf`, breakpoints become `LayoutBuilder`.
- Take screenshots from the Android emulator, and from the web build at 390 x 844, which is how the
  owner reviews. The skill says never to use a browser; here the web app is a real target.
- Its review agents are not installed. Use the files in `reference/degraded/` instead.

The owner's rules come before the skill's taste: keep the name, the logo and working features, use
English only, and follow `MASTER_PLAN.md` and `CURRENT_PHASE.md`.

The skill is version 4.13.21 from https://github.com/pbakaus/impeccable, commit `4216d6b`, unchanged
except for the added `LICENSE` and `NOTICE.md`. On first use it downloads its own program from that
project's GitHub releases and checks it against `scripts/engine-checksums.txt`. Usage reports, update
checks and hooks are switched off in `.impeccable/config.json`.
