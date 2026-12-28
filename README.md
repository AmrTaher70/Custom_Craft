# Custom Craft

Design your own clothes and accessories on your phone or in the browser. Pick a
blank hoodie, shirt, bag or phone cover, decorate it, and see how it will look
before you pay anyone to print it.

![Choosing a product, designing a hoodie, the finished design and the saved designs](docs/screens.jpg)

## The idea

Many people have an idea for a shirt or a gift but no way to show it to anyone.
Design programs take time to learn, and it is hard to explain a picture in your
head to a print shop.

Custom Craft puts the idea on the product itself. You build the design with a few
taps, and you end up with a picture that a print shop can understand at a glance.

## Why it is useful

- **No design skills needed.** You choose, drag and pinch. There is nothing to
  learn first.
- **See it before you buy it.** Try colours and layouts on the product at no cost.
- **Easy to explain.** One picture shows the shop what you want.
- **Good for gifts and groups.** Make something personal for a friend, a baby, a
  team or an event.
- **A next step when you are done.** The app links to print shops, and to sites
  where you can look for similar items.
- **No account needed.** You can start designing straight away.

## How it works

1. **Pick a product:** hoodie, T-shirt, women's T-shirt, women's long sleeve, baby
   T-shirt, baby bodysuit, bag or phone cover.
2. **Decorate it** with the tools below. Drag a layer to move it and pinch to
   resize it.
3. **Save it.** The design is kept on your device, and the web app also downloads
   it as a PNG.
4. **Print it or find something like it.** Open an Instagram print shop, Google
   Lens, Shein or Bing from the finished design. You send or upload the picture
   there yourself.

| Tool | What it does |
| --- | --- |
| Color | Changes the colour of the product |
| Text | Adds your words, with 18 fonts, any colour and alignment |
| Shapes | Adds one of 32 shapes in any colour |
| Icons | Adds one of 33 icons in any colour |
| Photos | Adds a picture from your gallery |
| AI | Draws a picture from a description (needs a Stability AI key, see below) |

## Good to know

- On phones, designs stay inside the app. Saving them to the gallery is not
  available yet, so take a screenshot to share one.
- A saved design is a picture of the side you are looking at, front or back.
- The app has been run in a browser and on an Android emulator. The iPhone build
  has not been tested.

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
| `lib/services` | Backend calls, login session, image generator and storage on the device |
| `lib/widgets` | Pieces shared by several pages |
| `lib/studio` | The 3D studio: saved designs, print painting, 3D drawing, catalog and its pages |
| `ai_server` | The small server that draws pictures and cuts out photos |
| `tool` | The preview script, and the scripts that make the 3D models and fabrics |
| `lib/features` | The pages, grouped by what they are for |
