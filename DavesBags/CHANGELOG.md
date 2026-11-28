# Changelog

## 1.0.0 (2026-11-27) — Initial Release & Hardening
- **Per-Character Bank Cache**: Upgraded bank snapshots to save per character (`Name-Realm`) so alts no longer overwrite each other's cached bank contents.
- **Cross-Version Bank Detection**: Dynamically resolves bank containers across Classic Era (`-1, 5..10`), TBC/Wrath/Cata/MoP (`-1, 5..11`), Dragonflight/TWW (`-1, 6..12`), and Retail Character Bank Tabs.
- **Per-Bag Parent Frames & Combat Safety**: Parented item buttons to per-bag container frames (fixing Classic Era bag slot resolution) and added `InCombatLockdown()` guards around frame/slot updates.
- **Window Position Persistence**: Dragged bag window position is now saved and restored across reloads.
- **Toggle Debounce**: Added a 50ms debounce to prevent double-toggling when clicking the Blizzard Backpack button.
- **API & Quality Border Fixes**: Added `C_Item` / legacy fallbacks for item quality border colors, `GetItemInfo`, and `Enum.ItemQuality`.
- **Release Packaging**: Added `README.md`, `LICENSE` (MIT), `CHANGELOG.md`, and updated `.toc` metadata for CurseForge.

## 0.2.0 (2026-11-26) — HUD Bar, Equipped Bag Drawer & Resizable Grid
- **On-Screen Bag Status HUD Bar**: Added a movable, scalable (`0.6x`–`2.0x` via corner grip or `Shift+MouseWheel`) horizontal HUD bar displaying free bag slots, ammo count, class reagents, and custom pinned items (drag any item onto the bar to pin; right-click to unpin).
- **Equipped Bag Slots Drawer**: Added a pop-out header drawer to view equipped bags with slot counts and drag/drop to swap or unequip bags.
- **Resizable Window & Dynamic Reflow**: Added a corner resize grip with saved window dimensions, scrollable content area, and responsive 2-column category reflow.
- **New Slash Commands**: Added `/dbags widget` and `/dbags widget reset`.
- **Expanded Suite Shortcuts**: Added optional footer integration for `DavesAggro` and `DavesTackleBox`.

## 0.1.0 (2026-11-18) — First Build
- **Unified Bag Window**: Single-window bag replacement with instant suppression of default Blizzard bag frames.
- **Category & Slot Views**: Automatic grouping into Soulbound Equipment, Equipment (BoE), Consumables, Trade Goods, Quest, Junk, Miscellaneous, Ammo / Quiver, Reagent Bag, and Empty Slots, plus a compact Slot View.
- **Bank Snapshot Cache**: Automatic bank caching when visiting a banker so you can view bank contents from anywhere.
- **Junk Management**: One-click **Sell Junk** at vendors and **Trash Grays** with confirmation popup from the Actions dropdown.
- **Footer Dock & Tooltips**: Live gold/silver/copper display, one-click **Sort Bags**, optional Dave's AddOns suite shortcuts (`DavesNotes`, `DavesGather`, `DavesQuests`, `DavesMobileFrames`, `DavesMobileMenu`, `DavesWallet`), Alt+Right-Click export to `DavesNotes`, and item tooltip integration with `DavesQuests` and `DavesGather`.
- **Slash Commands**: Added `/dbags` and `/davesbags` (`category`, `slots`, `reset`, `help`).
