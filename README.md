# ZT-MiniDock

A lightweight, zero-dependency World of Warcraft Classic Era (WoW Forever) addon that consolidates minimap addon icons into a single neat minimap button and popup panel.

## Features
- **Single Minimap Button**: Left-click to toggle the consolidated icon panel; right-click to open settings; drag to move around the minimap ring.
- **Horizontal & Vertical Layouts**: Toggle between Horizontal (default) and Vertical layouts.
- **Dynamic Grid & Spacing**: Automatically sizes the panel and adjusts spacing based on the number of consolidated addons.
- **Per-Addon Filtering & Auto-Select**: Choose which addons to consolidate and which to keep on the minimap, with an option to auto-consolidate newly detected addons.

## Installation
1. Copy the `ZT-MiniDock` folder into your WoW Classic Era AddOns directory:
   `World of Warcraft\_forever_\Interface\AddOns\ZT-MiniDock`
2. Restart WoW or type `/reload` in-game.

## Slash Commands
- `/ztc` or `/ztconsolidate` — Open settings
- `/ztc toggle` — Toggle the consolidated icon panel
- `/ztc rescan` — Rescan the minimap for newly loaded addon icons
