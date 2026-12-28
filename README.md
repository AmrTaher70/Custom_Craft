# Custom Craft

A Flutter app for designing your own clothes and accessories. Pick a blank
product, add text, shapes, icons, photos or AI images, then save the picture and
take it to a print shop.

## Run it

Needs Flutter 3.47.6 or newer (tested with 3.50.4). The Android build also needs Java 17
or newer.

```sh
flutter pub get
flutter run -d chrome
```

For an Android phone:

```sh
flutter build apk
```

Settings can be passed with `--dart-define=NAME=value`:

| Name | Use |
| --- | --- |
| `API_BASE_URL` | Address of the backend, ending in `/api` |
| `AI_URL` | Address of the AI server, see `ai_server/README.md`. Without it the app has no AI |

## Check it

```sh
dart format lib test
flutter analyze
flutter test
```

## Share a preview

The newest version on `master` is at https://amrtaher70.github.io/Custom_Craft/ for anyone with the
link, once GitHub Pages is switched on: Settings, Pages, Source: "GitHub Actions". Every merge
updates it after a few minutes, see `.github/workflows/preview.yml`. To take it down, choose
"Unpublish site" on the same page.

To show work that is not merged yet, use a temporary public link from a Windows PC:

1. Once: install Flutter, then run `winget install --id Cloudflare.cloudflared`.
2. Double-click `preview.bat` and wait for the `Public` address.
3. Press `R` to rebuild after a change, `Q` to stop. The link changes on every start and works
   only while the window is open.

Anyone with the link can open it. `preview.bat --allowed-mail name@example.com` limits it to
listed people. `preview.bat --local` makes no link. A Cloudflare tunnel of your own, with a fixed address:
`preview.bat --tunnel NAME --address https://preview.example.com`.

## Where things are

| Folder | Contents |
| --- | --- |
| `lib/core` | Colours, image paths, settings, form checks and navigation |
| `lib/models` | The design being edited, the saved designs and the products |
| `lib/services` | Backend, login session, image generator and storage on the device |
| `lib/widgets` | Pieces shared by several pages |
| `lib/studio` | The 3D studio: saved designs, print painting, 3D drawing, catalog and its pages |
| `ai_server` | The small server that draws pictures and cuts out photos |
| `tool` | The preview script, and the scripts that make the 3D models and fabrics |
| `lib/features` | The pages, grouped by what they are for |
