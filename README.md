# EnchantBro

A World of Warcraft addon for TBC Classic Anniversary that automates the enchanting service workflow. It monitors trade chat for enchant requests, auto-invites and auto-responds to customers, tracks work orders, and logs tip income.

## Features

### Chat Scanning & Matching
- Scans Trade chat (and optionally General, LFG, Say, Yell) for enchant requests
- Exact and fuzzy matching (Damerau-Levenshtein distance) to catch typos
- Positive/negative indicator filtering to distinguish buyers from sellers
- Generic enchanter request detection ("LF enchanter")
- Per-player response cooldown to avoid spamming
- False positive flagging with automatic negative keyword learning

### Auto-Respond & Auto-Invite
- Whispers matched players with a configurable response template
- Supports multiple response variants (semicolon-separated) for random selection
- Configurable response delay range to appear natural
- Auto-invites matched players to party
- Whisper-triggered invites ("inv", "invite me", etc.)

### Work Orders
- Tracks enchants requested by each customer
- Auto-opens work order panel when a trade window opens
- Creates empty work orders for new trade partners
- Secure cast buttons for one-click enchanting from the panel
- Material summary per work order
- Raid target icon auto-marking for party members

### Dashboard & Statistics
- Tips summary by time period (1h, 24h, 7d, all-time)
- Per-enchant tip breakdown with bar chart
- Match frequency by enchant, day, and hour
- Session history tracking (start/end, matches, completions, tips)
- Persistent tip aggregates that survive completion log pruning

### Completion Tracking
- Automatic detection of enchant casts during trade
- Tip recording from trade window money
- Editable tip amounts with aggregate sync
- Up to 5000 completion entries retained

### Other
- Minimap button with color-coded enabled/disabled state
- Enchant scanner that reads your profession window
- Configurable per-enchant match phrases
- Ignore list for players
- `/eb` slash command for quick access

## Installation

Copy the `EnchantBro` folder into your WoW addons directory:
```
World of Warcraft/_anniversary_/Interface/AddOns/EnchantBro
```

## Usage

1. Open your Enchanting profession window once so EnchantBro can scan your enchants
2. Type `/eb` to open the configuration panel
3. Enable/disable individual enchants and customize match phrases
4. Toggle auto-invite and auto-respond in Settings
5. Use `/eb work` to open the Work Order panel

## Slash Commands

- `/eb` or `/enchantbro` - Open main config panel
- `/eb scan` - Re-scan enchanting profession
- `/eb toggle` - Toggle master enable/disable
- `/eb invite` - Toggle auto-invite
- `/eb respond` - Toggle auto-respond
- `/eb work` - Toggle work order panel

## File Structure

| File | Purpose |
|------|---------|
| `Core.lua` | Addon initialization, defaults, session tracking |
| `Scanner.lua` | Profession window scanning, data migration |
| `Matcher.lua` | Chat message matching, fuzzy matching, cooldowns |
| `Actions.lua` | Auto-respond whispers, auto-invite |
| `Tracker.lua` | Trade window tracking, completion recording |
| `WorkOrder.lua` | Work order management, panel UI, raid icons |
| `GUI.lua` | Main config panel (Settings, Enchants, Dashboard, Log, Players tabs) |
| `TBC_Phrases.lua` | Default match phrases for TBC enchants |
| `TBC_Materials.lua` | Material data for TBC enchants |

## Author

Robert Battaglia
