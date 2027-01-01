# Custom Craft

Design your own clothes and accessories on your phone or in the browser. Pick a
product, put your ideas on it, turn it around in 3D, and see how it will look
before you pay anyone to print it.

**[Try it in your browser](https://amrtaher70.github.io/Custom_Craft/)**. This is a
preview of an app that is still being built.

![The home page, an AI picture described in Arabic, the picture on a 3D T-shirt, and the finished design](docs/screens.jpg)

## The idea

Many people have an idea for a shirt or a gift but no way to show it to anyone.
Design programs take time to learn, and it is hard to explain a picture in your
head to a print shop.

Custom Craft puts the idea on the product itself. You build the design with a few
taps, and you end up with pictures that a print shop can understand at a glance.

## Why it is useful

- **No design skills needed.** You choose, drag and resize, and you can undo.
- **See it before you buy it.** Turn the product around and try colors, cuts and
  fabrics at no cost.
- **Easy to explain.** Pictures from every side show the shop what you want.
- **Good for gifts and groups.** Make something personal for a friend, a baby, a
  team or an event.
- **English and Arabic designs.** There are fonts for both, and the AI understands
  both. The app's own menus are in English.
- **No account needed.** You can start designing straight away.

## How it works

1. **Pick a product.** T-shirts, hoodies, a sweatshirt, women's tops, baby clothes, a bag
   and a phone cover all open in the 3D studio. Some have several cuts and fabrics.
2. **Decorate it** with the tools below.
3. **Keep it.** 3D designs are saved on your device while you work. You can name your
   designs, put them in folders and return to 3D designs later.
4. **Export pictures** of a 3D design from the sides you choose, to your gallery or
   downloads, with or without a background.
5. **Print it or find something like it.** "Find similar products online" looks for real
   products in online shops and can show only those that deliver to your country. You buy
   in the shop itself. Google Lens, Shein and Bing open as links; you upload the picture
   there yourself. "Find printing services near me" lists print businesses around your
   city in 15 countries, with phone, directions and pages. They come from a public map, so
   ask the shop what it can do.
6. **Prepare print files.** One flat, see-through picture for each printed area, and a sheet
   with sizes and places for the print shop.

| Tool in the 3D studio | What it does |
| --- | --- |
| Product | Changes the cut, fabric and size |
| Text | Adds your words, with 18 English and 14 Arabic fonts |
| Photos | Adds your own pictures, with filters, cropping and background removal |
| Library | Adds shapes, decorations, graphics and more than 1,000 icons |
| Draw | Lets you draw by hand |
| QR | Adds a QR code |
| Color | Changes the color of the product |
| AI | Draws a picture from a description in English or Arabic |

Anything you add can also be layered, grouped, turned, given a border or shadow, or
repeated as a pattern.

## Good to know

- Devices that cannot show 3D get a simpler 2D editor. It has fewer tools, and its designs are saved as one picture that cannot
  be edited again later.
- AI has a daily limit for each person and for everybody together.
- The preview has no accounts yet, so designs stay on the device they were made on.
- Fabrics show a look. The print shop decides what it can offer. The size guide has no
  measurements yet.
- The Android app has been run on an emulator, not yet on a real phone. The iPhone app
  has not been built or tested.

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

The newest version on `master` is at https://amrtaher70.github.io/Custom_Craft/ for anyone with the link.
To show work that is not merged yet, double-click `preview.bat` on a Windows PC. `PREVIEW.md` explains
both, their limits, and where the team's feedback arrives.

## Where things are

| Folder | Contents |
| --- | --- |
| `lib/core` | Colours, image paths, settings, form checks and navigation |
| `lib/models` | The design being edited, the saved designs and the products |
| `lib/services` | Backend calls, login session, AI and storage on the device |
| `lib/widgets` | Pieces shared by several pages |
| `lib/studio` | The 3D studio: saved designs, print painting, 3D drawing, catalog and its pages |
| `ai_server` | The small server that draws pictures and cuts out photos |
| `tool` | The preview script, and the scripts that make the 3D models and fabrics |
| `lib/features` | The pages, grouped by what they are for |
