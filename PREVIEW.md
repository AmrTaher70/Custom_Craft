# Showing the app to the team

There are two links. Both are for reviews, and both open a build that says "Preview for the team, not
finished".

| | Team link | Link from your PC |
| --- | --- | --- |
| Address | https://amrtaher70.github.io/Custom_Craft/ | A new one on every start |
| Shows | What is merged into `master` | What is on your PC now |
| Works | Always | While the PC is on and the window is open |
| Start it | Nothing to do. A merge is online after about 10 minutes | Double-click `preview.bat` |

Nobody needs an account. Designs stay in the browser they were made in.

## The link from your PC

Once: install Flutter, then run this in a terminal:

```
winget install --id Cloudflare.cloudflared
```

Then double-click `preview.bat`. It builds the app, checks the build, serves it on this PC only, and
opens a Cloudflare Quick Tunnel to it. Wait for `Status:  online` and share the `Public` address.

| Key | What it does |
| --- | --- |
| `R` | Builds again after a change. The link stays the same |
| `S` | Shows both addresses and whether the link works |
| `L` | Opens a link again after the tunnel closed |
| `Q` | Stops the server and the link |

The window also says when the link stops answering and when it is back.

- **It needs** the PC on and awake, the window open, and the internet connection. When one of them
  stops, the link stops.
- **The address is temporary.** After `Q`, or when the tunnel closes, start again and share the new one.
- Cloudflare offers Quick Tunnels for testing: at most 200 requests at the same time, and no promise
  that they stay up.

Options, for example `preview.bat --local`:

| Option | |
| --- | --- |
| `--local` | Only on this PC, no link |
| `--allowed-mail name@example.com` | Only this person can open the link. Can be repeated |
| `--skip-build` | Shares the last build again |
| `--port 9000` | Another local port. The AI tools and feedback then work through the link only |

## A fixed address from your PC

This is a named tunnel. It needs a domain in your Cloudflare account, which there is not yet. With
one:

1. `cloudflared tunnel login`, and choose the domain in the browser.
2. `cloudflared tunnel create custom-craft`
3. `cloudflared tunnel route dns custom-craft preview.your-domain.com`
4. Add `https://preview.your-domain.com` to `WEB_APPS` in `ai_server/wrangler.jsonc` and update the
   server, see `ai_server/README.md`. Otherwise the AI tools and feedback do not answer there.
5. `preview.bat --tunnel custom-craft --address https://preview.your-domain.com`

To choose who may open it, add the address in Cloudflare under **Zero Trust**, **Access**. Step 2 writes
a file with a secret into `.cloudflared` in your user folder. Never put it into this project.

The PC still has to be on.

## Feedback

"Feedback" at the top of every page opens a short form: what kind of problem, and what happened. The
app adds its version, the kind of device and the screen size. If the server does not answer, people can
send the same words as an email.

To read it, open **Storage & databases**, **D1**, `custom-craft-feedback` in the Cloudflare dashboard,
then the table `feedback`. Or run this in `ai_server`:

```
npx wrangler d1 execute custom-craft-feedback --remote --command "SELECT sent, kind, message, about FROM feedback ORDER BY id DESC LIMIT 50"
```

It holds no names or addresses, unless somebody writes them.

## What keeps it safe

- Only the finished web build is shared, never the project folder.
- A build has no keys. The AI server uses none, and the address of the server for accounts is left out.
- `tool/check_web.dart` stops a build with a key, a file of settings or that address in it. Both links
  use it. It finds common mistakes, so still never put a secret into the app.
- There is no customer data, no admin page and no database in a preview.
- Search engines are asked not to list either link.
- Anyone who gets a link can open it, except with `--allowed-mail` or Cloudflare Access.

## Taking it down

- Team link: https://github.com/AmrTaher70/Custom_Craft/settings/pages, "Unpublish site". The next merge puts
  it online again, unless the workflow "Team preview" is switched off under **Actions**.
- Link from your PC: `Q`, or close the window.

GitHub does not allow Pages as the home of an online shop, so the launch needs other hosting.
