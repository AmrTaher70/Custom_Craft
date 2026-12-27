# Custom Craft

A Flutter app for designing your own clothes and accessories. Pick a blank
product, add text, shapes, icons, photos or AI images, then save the picture and
take it to a print shop.

## Run it

The web app needs Flutter 3.19 or newer. The Android build needs a current Flutter
(tested with 3.50.4) and Java 17 or newer.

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
| `STABILITY_API_KEY` | Tries AI images on your own machine. Never use it in a published app, because users can read it there. |

## Check it

```sh
dart format lib test
flutter analyze
flutter test
```

## Where things are

| Folder | Contents |
| --- | --- |
| `lib/core` | Colours, image paths, settings, form checks and navigation |
| `lib/models` | The design being edited, the saved designs and the products |
| `lib/services` | Backend, login session, image generator and storage on the device |
| `lib/widgets` | Pieces shared by several pages |
| `lib/features` | The pages, grouped by what they are for |
