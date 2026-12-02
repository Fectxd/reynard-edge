<img width="128" height="128" src="browser/Reynard/Resources/Assets.xcassets/AppIcon.appiconset/icon.png" alt="Reynard Edge logo" />

# Reynard Edge

Edge-style UI for [Reynard](https://github.com/minh-ton/reynard-browser), a Gecko (Firefox) based browser for iPadOS/iOS. TrollStore builds.

Reynard runs **Gecko**, the engine behind Firefox, instead of Apple's WebKit, and supports Firefox add-ons, Enhanced Tracking Protection and DNS over HTTPS. Reynard Edge keeps all of that and reworks the interface after Microsoft Edge, with extra features aimed at iPad use.

## Download

Get the latest `.tipa` from [Releases](https://github.com/Fectxd/reynard-edge/releases) and install it with **TrollStore**.

Each release is built from the `edge-ui` branch on top of a pinned upstream Reynard version; the release title shows the upstream and Firefox versions.

## What's different from Reynard

**Interface**
- Flat Edge-style tab strip with separators, long-press tab menu (duplicate, close others / left / right) and drag to reorder
- Wide layout: back / forward on the left of the address bar; downloads (while active), share, favorite, tabs and the ⋯ menu on the right
- Edge ⋯ overflow menu: favorites, history, downloads, settings, appearance, translate, QR code, find in page, per-site font size, developer panel, open local files
- Library side panel (favorites / history / downloads) that sits beside the page
- No tab open/close animations, flat opaque chrome

**Start page**
- Pages for favorites, frequently visited, recently closed and a news feed (can be switched off)
- Weather chip, wallpaper with automatic light/dark text, layout that adapts to window width

**Features**
- Full pdf.js viewer with annotations; saving keeps your edits
- Saved-logins bar above the keyboard and a password manager
- **Certificate manager** (Settings → Privacy → 证书管理器): import `.p12` / `.pfx` client certificates; sites that require certificate login get a matching one automatically
- Developer panel (Eruda) for any page
- Open local HTML / PDF files from the Files app
- Fixes for Chinese IME input in the address bar, Apple Pencil crashes and app-link pages (e.g. `twitter://`) that showed "unknown protocol"

## How this repository works

- `main` mirrors upstream [minh-ton/reynard-browser](https://github.com/minh-ton/reynard-browser).
- `edge-ui` holds the Edge changes. They are also kept as a patch (`tools/edge-ui/edge-ui.patch`, plus Edge-only engine patches in `patches/zz-edge-ui/`), and CI replays that patch onto upstream before every build, so it stays a clean layer over upstream.
- Builds run in GitHub Actions (`Edge UI Build (Fork)`). A finished engine build is cached, so app-only changes build in under an hour; an engine change (or a new Firefox version) takes several hours and may need one "Re-run jobs".

## Credits

All the hard work on the browser itself is [Minh Ton](https://github.com/minh-ton)'s [Reynard](https://github.com/minh-ton/reynard-browser) and Mozilla's Gecko. This project only adds the Edge-style layer on top.

## License

Same as Reynard: [GNU General Public License v3.0](LICENSE), except the `patches` directory (modifications to the Gecko engine), which is under the [Mozilla Public License 2.0](LICENSE.firefox).
