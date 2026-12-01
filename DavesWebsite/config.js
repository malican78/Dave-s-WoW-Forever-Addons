// =============================================================
// Dave's AddOns — Site Configuration
// Edit your PayPal link, GitHub link, and CurseForge URLs here!
// Leave curseforgeUrl as "" for any addon not uploaded yet.
// =============================================================

window.DAVES_SITE = {
  // Replace with your real PayPal.me or PayPal Donate link:
  paypalUrl: "https://www.paypal.me/YOURNAME",
  githubUrl: "https://github.com/YOURNAME",

  // Short Tavern Noticeboard updates (newest first)
  news: [
    {
      date: "Dec 1, 2026",
      title: "Dave's Map v1.0.0 — Diablo-Style Map Overlay",
      body: "Released Dave's Map with a click-through Diablo-style center-screen overlay, Shift+Hover pin tooltips, auto-fade in combat, and windowed World Map opacity/scale controls."
    },
    {
      date: "Dec 1, 2026",
      title: "Dave's Bags v1.2.1 & Dave's Mobile Frames v1.0.0",
      body: "Added Farming Goals (counts bags + cached bank with a completion chime), unified Alt+Right-Click item menu, toggleable HUD ammo, and movable Collections/World Map in Mobile Frames."
    },
    {
      date: "Nov 29, 2026",
      title: "Dave's Quests & Dave's Aggro Updates",
      body: "Added 5,100+ Classic zone quests with World Map filters and hover level ranges to Dave's Quests, plus a movable party/raid threat meter to Dave's Aggro."
    }
  ],

  // Add your CurseForge URLs as you publish each addon.
  // Quality colors: "epic", "rare", "uncommon", "common"
  addons: [
    {
      id: "DavesBags",
      name: "Dave's Bags",
      version: "1.2.1",
      category: "Bags & Inventory",
      quality: "epic",
      icon: "images/DavesBags-Icon.jpg",
      slash: "/dbags",
      curseforgeUrl: "", // Paste CurseForge URL here when ready
      summary: "One clean bag window with auto-categories, custom categories, per-character bank cache, a farming goals tracker (bags + bank), junk selling, and an optional HUD bar.",
      highlights: [
        "Auto-sorts into Equipment, Consumables, Trade Goods, Quest, Junk, Quiver, and custom categories",
        "Alt+Right-Click any item to assign categories, set a farming goal, pin to HUD, or send to Dave's Notes",
        "Dedicated Farming Goals window with progress bars and Quest Complete sound alert"
      ]
    },
    {
      id: "DavesMap",
      name: "Dave's Map",
      version: "1.0.0",
      category: "Map & Minimap",
      quality: "epic",
      icon: "images/DavesMap-Icon.jpg",
      slash: "/dmap",
      curseforgeUrl: "",
      summary: "Diablo-style transparent, click-through live map overlay that pans under your character arrow, plus opacity, scale, and fade-while-moving controls for the World Map.",
      highlights: [
        "100% click-through overlay with live explored areas and smooth auto-fade in combat",
        "Hold Shift + Hover over any Quest, Gather, Fishing, or Party pin for full tooltips",
        "Unlock & drag anywhere on screen (/dmap move) with Zoom, Size, and Opacity sliders"
      ]
    },
    {
      id: "DavesNotes",
      name: "Dave's Notes",
      version: "1.1.0",
      category: "Utilities",
      quality: "rare",
      icon: "images/DavesNotes-Icon.jpg",
      slash: "/dnotes",
      curseforgeUrl: "",
      summary: "A dark 2-pane in-game notebook with pop-out sticky windows, one-click crafting reagent capture, AH shopping lists, and a draggable minimap icon.",
      highlights: [
        "Pop out any note into a movable, resizable window that stays synced as you type",
        "Adds '+ To Notes' to crafting windows (Shift+Click for missing reagents only)",
        "Exports [AH] shopping lists straight into Dave's Auctioner"
      ]
    },
    {
      id: "DavesTackleBox",
      name: "Dave's Tackle Box",
      version: "1.0.0",
      category: "Professions",
      quality: "rare",
      icon: "images/DavesTackleBox-Icon.jpg",
      slash: "/dtackle",
      curseforgeUrl: "",
      summary: "Fishing spot & catch-rate logger with map pins, a floating 1-click pole/weapon & lure bar, and right-click anywhere to reel in.",
      highlights: [
        "Logs catches by location and fish with drop-rate percentages and map/minimap pins",
        "Mini bar swaps your best pole and saved weapons, casts Fishing, and applies your best lure",
        "Right-click anywhere while channeling Fishing to reel in via Blizzard's Soft-Target Interact"
      ]
    },
    {
      id: "DavesMobileFrames",
      name: "Dave's Mobile Frames",
      version: "1.0.0",
      category: "Interface",
      quality: "uncommon",
      icon: "images/DavesMobileFrames-Icon.jpg",
      slash: "/dmfreset",
      curseforgeUrl: "",
      summary: "Lets you drag default Blizzard windows (Character, Spellbook, Collections, Quest Log, Merchant, Mail, Bank, World Map, etc.) and remembers where you put them.",
      highlights: [
        "Covers 30+ standard and load-on-demand Blizzard frames across Classic, Forever, and Retail",
        "Combat-safe and never writes custom fields onto Blizzard frames",
        "Type /dmfreset anytime to snap everything back to defaults"
      ]
    },
    {
      id: "DavesQuests",
      name: "Dave's Quests",
      version: "1.0.0",
      category: "Quests & Leveling",
      quality: "epic",
      icon: "",
      slash: "/dquests",
      curseforgeUrl: "",
      summary: "Clean quest tracker with pinned/dungeon sections, World Map zone level ranges on hover, and 5,100+ Classic zone quest pins with level & completion filters.",
      highlights: [
        "World Map 'Quests v' menu hides completed, gray, active, and too-high-level quests",
        "Hover any zone on Kalimdor or Eastern Kingdoms to see its color-coded level range",
        "Native transparent tracker style, clickable quest item buttons, and Dave's Notes export"
      ]
    },
    {
      id: "DavesGather",
      name: "Dave's Gather",
      version: "1.0.0",
      category: "Professions",
      quality: "rare",
      icon: "",
      slash: "/dgather",
      curseforgeUrl: "",
      summary: "Automatically logs herbs, ore, leather, cloth/tailoring drops, fishing, and mob sources with World Map and Minimap pins.",
      highlights: [
        "Tracks which mobs dropped or skinned each item and shows them on hover",
        "Dedicated Tailoring / Cloth, Herbalism, Mining, Skinning, and Fishing pin filters",
        "Left-Click pins to set a waypoint; Right-Click to send the spot to Dave's Notes"
      ]
    },
    {
      id: "DavesAggro",
      name: "Dave's Aggro",
      version: "1.0.0",
      category: "Combat",
      quality: "rare",
      icon: "",
      slash: "/daggro",
      curseforgeUrl: "",
      summary: "Blizzard-safe threat alerts for you and your pet, plus a movable live threat meter that expands automatically for party and raid threat.",
      highlights: [
        "Screen-edge glow, center aura arcs, unit frame glows, alert banner, and optional sound",
        "Movable Threat Meter shows class-colored party/raid bars with your row highlighted",
        "Built-in '/daggro test' preview so you can tune colors and position out of combat"
      ]
    },
    {
      id: "DavesAuctioner",
      name: "Dave's Auctioner",
      version: "1.0.0",
      category: "Auction & Economy",
      quality: "rare",
      icon: "",
      slash: "/da",
      curseforgeUrl: "",
      summary: "Adds a Rapid Sell grid, Undercut Checker, Shopping Lists, and AH-vs-Vendor price tooltips right inside the Auction House.",
      highlights: [
        "Rapid Sell auto-undercuts by 1c and advances through your bag queue",
        "Undercut tab scans live lows and gives you a 1-click Cancel Next Undercut button",
        "Imports shopping lists directly from Dave's Notes"
      ]
    },
    {
      id: "DavesWallet",
      name: "Dave's Wallet",
      version: "1.0.0",
      category: "Auction & Economy",
      quality: "uncommon",
      icon: "",
      slash: "/dw",
      curseforgeUrl: "",
      summary: "Compact gold HUD tracking live session profit/loss by source (Vendor, AH, Mail, Trade, Repair, Travel) with a daily history bar graph.",
      highlights: [
        "Saves up to 100 days of per-character session history",
        "Pop-out bar graph shows gold/hr, top income/expense sources, best day, and biggest loss",
        "Zero configuration — just drag the bar where you want it"
      ]
    },
    {
      id: "DavesSpellCheck",
      name: "Dave's SpellCheck",
      version: "1.0.0",
      category: "Chat",
      quality: "uncommon",
      icon: "",
      slash: "/dspell",
      curseforgeUrl: "",
      summary: "Real-time chat auto-correct and floating spelling suggestion bar with a built-in WoW slang, zone, and dungeon whitelist.",
      highlights: [
        "Fixes common typos and contractions as you type without touching /commands or item links",
        "250+ WoW slang & dungeon terms whitelisted so 'lfg', 'oom', and 'brd' never get flagged",
        "Add your own custom fixes and ignored words in-game"
      ]
    },
    {
      id: "DavesMobileMenu",
      name: "Dave's Mobile Menu",
      version: "1.0.0",
      category: "Interface",
      quality: "uncommon",
      icon: "",
      slash: "/dmenu",
      curseforgeUrl: "",
      summary: "A small movable launcher dock that automatically picks up any Dave's AddOns you have installed.",
      highlights: [
        "Horizontal, vertical, or single-icon hover-expand mode",
        "Right-click the dock anytime to change layout or reset position",
        "Completely optional — every Dave's addon works standalone without it"
      ]
    }
  ]
};
