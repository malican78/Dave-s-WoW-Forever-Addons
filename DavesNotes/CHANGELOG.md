# Changelog

## 1.0.0 (2026-11-28) — Initial Release & Minimap Button
- **Minimap Button**: Added a draggable minimap icon (`DavesNotesMinimapBtn`) — Left-Click to toggle Dave's Notes, Right-Click & Drag to reposition around the minimap rim (position saved across sessions), or `/dnotes minimap` to show/hide.
- **Release Packaging**: Added `README.md`, `LICENSE` (MIT), `CHANGELOG.md`, and updated `.toc` metadata (`X-Category`, multi-version Interface support) for CurseForge.

## 0.2.0 (2026-11-26) — Crafting Window Capture & AH Shopping Lists
- **AH Shopping Lists (`+ AH List`)**: Added `[AH]` tagged shopping list notes with automatic item deduplication and clean one-item-per-line formatting.
- **Send to AH Integration**: Added one-click `Send to AH` button to export shopping list notes directly into Dave's Auctioner.
- **Crafting Window Integration**: Added `+ To Notes` button to Classic (`TradeSkillFrame` / `CraftFrame`) and Retail (`ProfessionsFrame`) crafting windows (Left-Click = all reagents, Shift+Click = missing reagents only), plus **Alt+Click** on any reagent or crafted item icon to add a single item.
- **Suite APIs**: Added public helpers (`DavesNotes_AddItemInfo`, `DavesNotes_AddShoppingLine`, `DavesNotes_GetNotes`, `DavesNotes_ParseShoppingItems`) for optional integration with Dave's Bags, Dave's Quests, Dave's Gather, and Dave's Auctioner.

## 0.1.0 (2026-11-18) — First Build
- **2-Pane Dark Notebook**: Split-pane note list and auto-saving title + multi-line editor with saved window position.
- **Floating Pop-Out Notes**: Detach any note into a movable, resizable floating window with live two-way sync and saved geometry.
- **Slash Commands**: Added `/dnotes` and `/davesnotes` to toggle the notebook window.
