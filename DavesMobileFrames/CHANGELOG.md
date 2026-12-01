# Changelog

## 1.0.0 (2026-12-01) — Initial Release
- **Draggable Blizzard UI Frames**: Drag-and-drop support with persistent position saving for Character, Spellbook, Collections, Friends, Group Finder, Merchant, Mail, Bank, Gossip, Quest, Quest Log, Trade, Flight Map, Loot, DressUp, Macro, Professions, TradeSkill, Craft, Class Trainer, Inspect, Talents, Auction House, Achievements, and Encounter Journal.
- **Movable Windowed World Map**: Zero-flicker position restoration on open and TOPLEFT anchoring so toggling the Quest Log side panel keeps the map in place.
- **Taint-Safe & Combat-Guarded**: Uses local state tracking instead of modifying Blizzard frames and respects `InCombatLockdown()`.
- **Slash Command**: Added `/dmfreset` to reset all saved positions.
