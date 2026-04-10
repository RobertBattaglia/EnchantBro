# CLAUDE.md

## Project Overview

EnchantBro is a WoW TBC Classic Anniversary addon written in Lua. It automates the enchanting service workflow: scanning trade chat, matching requests, auto-inviting/responding, tracking work orders, and logging tips.

## Git & Versioning

- The git repo is **this directory** (`EnchantBro/`), not the parent `wow_addons/` folder
- **Version bumps**: Increment the **patch** version (e.g. 1.0.33 -> 1.0.34) in `Core.lua` (`EnchantBro.version`) for each change
- **Commits**: Create a commit for each logical change with a message prefixed by the version (e.g. `v1.0.34: Description`)
- **Tags**: Create a git tag matching the version on each commit (e.g. `git tag v1.0.34`)
- **Deployment**: Do NOT deploy to the WoW addons folder — the user handles that themselves
- GPG signing is enabled globally; do not skip it

## Architecture

All files are loaded via `EnchantBro.toc` in this order:
1. `Core.lua` — Global `EnchantBro` table, defaults, DB init, session tracking
2. `TBC_Phrases.lua` — Default match phrases per enchant
3. `TBC_Materials.lua` — Material requirements per enchant
4. `Scanner.lua` — Scans the profession window, populates `EnchantBroDB.enchants`
5. `Matcher.lua` — Chat matching engine (exact + fuzzy), cooldowns, indicator filtering
6. `Actions.lua` — Auto-respond (whisper) and auto-invite logic
7. `Tracker.lua` — Trade window event handling, completion recording, tip tracking
8. `WorkOrder.lua` — Work order data model, panel UI, raid icon management
9. `GUI.lua` — Main config panel with tabs (Settings, Enchants, Dashboard, Log, Players)

## Key Data

- `EnchantBroDB` (SavedVariablesPerCharacter) — All persistent data
- `EnchantBroDB.completions` — Capped at `MAX_COMPLETIONS` (5000), oldest pruned
- `EnchantBroDB.tipsByEnchant` — Persistent per-enchant tip aggregates (survives pruning)
- `EnchantBroDB.totalTips` — Running total, not recalculated from completions
- Work orders are **ephemeral** (not saved to DB), only live during the session

## Code Conventions

- Private/local functions use `local function Name()`
- Public API uses `EnchantBro.FunctionName()`
- Debug output via `Debug(msg)` (only prints when debug mode is on)
- User-facing output via `Print(msg)` (prefixed with addon name)
- Money values stored in copper (1g = 10000c), displayed via `FormatMoney()`
