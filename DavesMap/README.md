# Dave's Map

A lightweight, standalone World Map enhancement and **Diablo II-style live transparent map overlay** for World of Warcraft — with Fade-While-Moving, Combat Auto-Fade, Click-Through Lock, live coordinates, Shift+Hover pin tooltips, and full Dave's AddOns suite integration.

Works **100% standalone** — no libraries or other addons required.

## Features

### Diablo-Style Live Map Overlay
- **Borderless & 100% Click-Through**: Floats transparently over your screen while you play so you can turn your camera, target mobs, and loot right through it.
- **Player-Centered Live Panning**: Smoothly pans your current zone's map tiles (including explored/discovered areas updated live!) beneath a centered rotating Player Arrow.
- **Movable & Customizable**: Unlock and drag the overlay anywhere (`/dmap move` or `Shift + Left-Click` the minimap icon), adjust **Opacity** (`10%`–`85%`), **Zoom** (`1.0x`–`3.0x`), and **Size** (`280px`–`720px`).
- **Auto-Fade in Combat**: Smoothly fades out to invisible when you enter combat and fades right back in when combat ends (toggleable).
- **Shift + Hover Pin Tooltips**: Hold **Shift** and hover any pin on the overlay to inspect Quest Givers & quest lists, Gather nodes & mob drop sources, Fishing spots & top catches, and class-colored Party/Raid members — without breaking click-through!

### Enhanced Windowed World Map
- **Adjustable Transparency & Fade-While-Moving**: Live **Map Opacity** (`15%`–`100%`) and **Moving Opacity** (`10%`–`80%`) sliders via the bottom-left **`Map v`** menu.
- **Movable, Scalable & Click-Through Lock**: Drag the windowed World Map by its title bar (zero flicker, fullscreen mode untouched), scale from `50%`–`120%`, or lock click-through (`/dmap lock`).
- **Live Coordinates**: Displays Player and Cursor `(x, y)` coordinates along the bottom-center of the map.
- **Automatic Dungeon Maps**: On clients with built-in dungeon map art (Retail/Cata/MoP), adds a **`Dungeons v`** browser, auto-switching inside instances, and multi-floor buttons (automatically hidden on Classic Era / Forever clients without built-in dungeon art).

### Minimap Icon & Slash Commands
- **Left-Click Minimap Icon** (`/dmap overlay` or `/dmap d2`) — Toggle the Diablo Map Overlay
- **Shift + Left-Click Minimap Icon** (`/dmap config`) — Open Overlay Settings & Pin Filters
- **Right-Click & Drag Minimap Icon** — Reposition around the minimap rim
- `/dmap` — Toggle the World Map
- `/dmap move` — Unlock/lock moving the Diablo Map Overlay
- `/dmap lock` — Toggle Click-Through Lock on the World Map
- `/dmap minimap` — Show/hide the minimap button
- `/dmap reset` — Reset World Map settings & position

## Optional Dave's AddOns Suite Integration
- **Dave's Quests**: Displays available `!` quest pins on the Diablo Overlay (respecting your quest filters) and keeps the World Map `Quests v` menu and Zone Level banner clear.
- **Dave's Gather**: Displays color-coded Herbalism, Mining, Tailoring/Cloth, Skinning, and Fishing pins on the Diablo Overlay (with mob drop sources on Shift+Hover).
- **Dave's Tackle Box**: Displays logged fishing spots and top catches on the Diablo Overlay.
- **Dave's Mobile Frames**: Automatically defers World Map positioning to Dave's Map with zero conflict.
- **Dave's Mobile Menu**: Automatically registers a quick-launch icon in your floating dock.

## License

MIT License. See `LICENSE` for details.
