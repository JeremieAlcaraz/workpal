# WorkPal

A native macOS command palette for your own workflows. Press a hotkey (or hold Space), type a few letters, and run a **recipe**: a small JSON file that chains shell commands, HTTP calls, URLs to open and notifications.

![WorkPal demo: open the palette, fuzzy-search recipes, fill inline inputs](docs/demo.gif)

Built with Swift and AppKit, local-first, no account, no cloud. Think of it as a tiny, hackable Raycast where every action is a file you own.

## Features

- **Instant palette**: a floating, non-activating `NSPanel` that opens on a global hotkey (`⌘⌥Space` by default) or a double tap of Right Shift.
- **Space-hold "which-key" mode**: hold Space to get a keyboard-driven menu of shortcuts, Vim-leader style.
- **Fuzzy search** over recipe titles, keywords and tags, with full keyboard navigation.
- **Recipes as JSON**: drop files into `~/.config/workpal/recipes.d/` (XDG paths are respected).
- **Step engine**: `local.shell`, `local.http`, `local.open` and `local.notify` steps, run in sequence with a structured result per step.
- **Arguments**: recipes can ask for inputs (`string`, `number`, `boolean`, `choice`, `date` with a calendar picker) right inside the palette, then inject them through templates such as `{{name}}`, `{{urlencode:name}}` or `{{query:name:?q=}}`.
- **Tested**: 45 tests with Swift Testing (search engine, validator, template renderer, runner, keyboard layout).

## Quick start

Requirements: macOS 14+, Swift 5.9+ (Xcode command line tools) and [`just`](https://github.com/casey/just).

```bash
git clone https://github.com/JeremieAlcaraz/workpal.git && cd workpal
just build                      # release build + WorkPal.app
mkdir -p ~/.config/workpal/recipes.d && cp recipes/*.json ~/.config/workpal/recipes.d/
just open                       # then press ⌘⌥Space
```

WorkPal runs as an accessory app (no Dock icon). It needs the **Accessibility** permission for the global keyboard features. `just install` adds a LaunchAgent so it starts at login (it expects the app in `/Applications`).

## A recipe

```json
{
  "id": "dev.quick-check",
  "title": "Quick Check",
  "keywords": ["quick", "check", "build"],
  "tags": ["dev"],
  "enabled": true,
  "steps": [
    { "run": "local.shell", "cmd": ["swift", "build"] },
    { "run": "local.notify", "title": "Quick Check", "body": "Build completed" }
  ]
}
```

With arguments:

```json
{
  "id": "web.search",
  "title": "Search the web",
  "inputs": [
    { "name": "q", "type": "string", "required": true, "options": [] }
  ],
  "steps": [{ "run": "local.open", "target": "https://duckduckgo.com/?q={{urlencode:q}}" }]
}
```

More examples live in [`recipes/`](recipes/) and the full contract in [`docs/recipes-mvp-spec.md`](docs/recipes-mvp-spec.md).

## Optional config

`~/.config/workpal/config.json` changes how the palette opens:

```json
{
  "paletteTrigger": { "mode": "doubleRightShift", "doubleTapWindowMs": 500 },
  "hotkey": { "enabled": true, "modifiers": ["cmd", "alt"], "key": "space" }
}
```

## Development

| Command | What it does |
|---|---|
| `just dev` | debug build |
| `just run` | run the debug build |
| `just test` | run the test suite |
| `just build` | release build and `WorkPal.app` bundle |
| `just clean` | remove build artifacts |

The code is split by feature: `App` (lifecycle, hotkeys), `CommandPalette`, `Input` (event tap, Space hold), `Search`, `Recipes` (models, store, validator), `Engine` (step executors, templates), `Display` (list, table and gallery layouts) and `UI` (theme, fields). Architecture notes are in [`docs/`](docs/).

The demo GIF is scripted and reproducible: `scripts/demo/build-driver.sh` once, then `scripts/demo/record.sh` (replays `scenario.json` on a clean backdrop with a neutral config, recorded by [OpenScreen](https://getopenscreen.com/)) and `scripts/demo/export-gif.sh` (gifski).

## Status

A personal daily tool, in active use but early: the recipe format may still change.

## License

[MIT](LICENSE)
