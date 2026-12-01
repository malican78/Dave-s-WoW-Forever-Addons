# Changelog

## 1.2.1 (2026-12-01) — Toggleable HUD Ammo Tracking
- **Per-Character HUD Ammo Toggle**: HUD bar ammo tracking is now opt-in (off by default) and saved per character so Hunters can keep it enabled while non-ammo classes stay clutter-free.
- **Easy Toggle**: Toggle anytime from **Actions v → Track Ammo on HUD** or via `/dbags ammo`.

## 1.2.0 (2026-11-29) — Farming Goals Tracker, Unified Item Menu & HUD Fix
- **Dedicated Farming Goals Window**: Added a movable **Farming Goals** tracker (**Actions v → Farming Goals** or `/dbags goals`) that monitors live progress across **both Bags and Cached Bank** with progress bars and hover breakdowns.
- **Goal-Reached Alerts**: Reaching a farming target plays WoW's Quest Complete sound, flashes an on-screen **"Farming Goal Reached!"** toast banner, and prints a chat confirmation. Drag & drop items directly onto the tracker or click any row to edit goals.
- **Unified Alt+Right-Click Item Menu**: Consolidated all per-item actions into one **Alt+Right-Click** menu on any bag or cached bank item: assign Custom Categories, `+ New Category...`, Reset Category, **Set Farming Goal...**, **Pin/Unpin to HUD Bar**, and **Send to Dave's Notes**.

## 1.1.0 (2026-11-28) — Custom Categories, Opacity Slider & Ammo Fix
- **Custom Categories**: Create and delete your own custom item categories via **Actions v → Manage Categories...** (displayed at the top of Category View and saved account-wide).
- **Adjustable Background Opacity**: Added a `0%`–`100%` Background Opacity slider to the **Actions** menu with a solid dark backing layer so `100%` is fully opaque and `0%` is completely transparent (saved across sessions).
- **Fixed Overflow Ammo Categorization**: `Ammo / Quiver` now strictly shows slots from your equipped Quiver / Ammo Pouch, while any overflow ammo sitting in regular bags appears in a separate `Ammo (Normal Bags)` section.

## 1.0.0
- Initial release of Dave's Bags.
- Unified single-window bag replacement with Category View and Slot View.
- Per-character Bank Cache snapshot on visiting a banker.
- Equipped Bag Slots pop-out drawer.
- One-click Sell Junk at vendors and Trash Grays with confirmation popup.
- Movable, scalable on-screen HUD bar with free slots, class reagents, and custom pinned items.
- Optional footer shortcuts and tooltip integrations for Dave's AddOns suite.
