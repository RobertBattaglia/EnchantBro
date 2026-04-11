-- EnchantBro: Default TBC enchant phrases
-- This table is used to pre-populate customPhrases when scanning.
-- Only applied to NEW enchants (won't overwrite your edits).

EnchantBro.DEFAULT_PHRASES = {
    -- WEAPON
    ["Enchant Weapon - Mongoose"] = { "goose", "mong", "mongoose weap", "wep mongoose" },
    ["Enchant Weapon - Executioner"] = { "executioner", "exec", "exe" },
    ["Enchant Weapon - Soulfrost"] = { "soulfrost", "soul frost" },
    ["Enchant Weapon - Sunfire"] = { "sunfire", "sun fire" },
    ["Enchant Weapon - Major Spellpower"] = { "40 sp weap", "40 sp weapon", "major sp weap", "maj sp weap" },
    ["Enchant Weapon - Major Intellect"] = { "30 int weap", "30 int weapon", "major int weap" },
    ["Enchant Weapon - Savagery"] = { "savagery", "70 ap weap", "70 ap weapon" },
    ["Enchant Weapon - Potency"] = { "potency", "20 str weap", "20 str weapon" },
    ["Enchant Weapon - Major Healing"] = { "81 heal weap", "81 healing weap", "major heal weap", "maj heal weap" },
    ["Enchant Weapon - Battlemaster"] = { "battlemaster", "bm weap" },
    ["Enchant Weapon - Spellsurge"] = { "spellsurge", "spell surge" },
    ["Enchant Weapon - Deathfrost"] = { "deathfrost", "death frost" },
    ["Enchant Weapon - Major Agility"] = { "35 agi weap", "35 agi weapon", "major agi weap" },
    ["Enchant Weapon - Greater Agility"] = { "20 agi weap", "20 agi weapon" },
    ["Enchant Weapon - Major Striking"] = { "7 dmg weap", "major striking" },

    -- 2H WEAPON
    ["Enchant 2H Weapon - Savagery"] = { "savagery 2h", "70 ap 2h", "2h savagery" },
    ["Enchant 2H Weapon - Major Agility"] = { "35 agi 2h", "major agi 2h", "2h agi" },

    -- CHEST
    ["Enchant Chest - Exceptional Stats"] = { "6 stats", "6 all stats", "6 stats chest", "6 stat", "6stats" },
    ["Enchant Chest - Major Resilience"] = { "15 resil chest", "major resil chest", "chest resil" },
    ["Enchant Chest - Exceptional Health"] = { "150 hp chest", "150 health chest", "150 hp", "150hp chest" },
    ["Enchant Chest - Defense"] = { "15 def chest", "chest def", "def chest" },
    ["Enchant Chest - Major Spirit"] = { "15 spirit chest", "15 spi chest" },
    ["Enchant Chest - Restore Mana Prime"] = { "6 mp5 chest", "chest mp5" },

    -- BRACER / WRIST
    ["Enchant Bracer - Spellpower"] = { "15 sp bracer", "15 sp wrist", "sp bracer", "bracer sp", "wrist sp" },
    ["Enchant Bracer - Superior Healing"] = { "30 heal bracer", "30 healing bracer", "heal bracer", "bracer healing", "30 heal wrist" },
    ["Enchant Bracer - Fortitude"] = { "12 stam bracer", "12 stam wrist", "bracer stam", "wrist stam", "fort bracer" },
    ["Enchant Bracer - Major Defense"] = { "12 def bracer", "bracer def", "def bracer", "12 def wrist" },
    ["Enchant Bracer - Assault"] = { "24 ap bracer", "24 ap wrist", "bracer ap", "wrist ap" },
    ["Enchant Bracer - Brawn"] = { "12 str bracer", "12 str wrist", "bracer str", "wrist str" },
    ["Enchant Bracer - Major Intellect"] = { "12 int bracer", "12 int wrist", "bracer int", "wrist int", "12 int to bracer" },
    ["Enchant Bracer - Stats"] = { "4 stats bracer", "bracer stats", "4 stat bracer", "4 stats wrist" },
    ["Enchant Bracer - Restore Mana Prime"] = { "6 mp5 bracer", "bracer mp5", "wrist mp5" },

    -- GLOVES
    ["Enchant Gloves - Spell Strike"] = { "spell strike", "spellstrike gloves", "15 hit gloves", "hit gloves", "gloves hit" },
    ["Enchant Gloves - Major Spellpower"] = { "20 sp gloves", "major sp gloves", "gloves sp", "glove sp", "20sp gloves" },
    ["Enchant Gloves - Major Healing"] = { "35 heal gloves", "35 healing gloves", "heal gloves", "gloves healing" },
    ["Enchant Gloves - Superior Agility"] = { "15 agi gloves", "gloves agi", "glove agi" },
    ["Enchant Gloves - Major Strength"] = { "15 str gloves", "gloves str", "glove str" },
    ["Enchant Gloves - Assault"] = { "26 ap gloves", "assault gloves", "gloves ap", "glove ap" },
    ["Enchant Gloves - Blasting"] = { "10 crit gloves", "blasting gloves", "gloves crit", "crit gloves" },
    ["Enchant Gloves - Threat"] = { "2% threat gloves", "threat gloves" },

    -- BOOTS
    ["Enchant Boots - Cat's Swiftness"] = { "cats", "cats boots", "cat boots", "cats speed", "cat swiftness" },
    ["Enchant Boots - Boar's Speed"] = { "boars", "boars boots", "boar boots", "boars speed" },
    ["Enchant Boots - Surefooted"] = { "surefooted", "surefoot", "10 hit boots", "hit boots" },
    ["Enchant Boots - Vitality"] = { "vitality", "vitality boots", "boots vitality" },
    ["Enchant Boots - Fortitude"] = { "12 stam boots", "fort boots", "boots stam", "stam boots" },
    ["Enchant Boots - Dexterity"] = { "12 agi boots", "dex boots", "boots agi", "agi boots" },

    -- CLOAK
    ["Enchant Cloak - Subtlety"] = { "subtlety", "subtlety cloak", "sub cloak", "threat cloak" },
    ["Enchant Cloak - Spell Penetration"] = { "20 spell pen cloak", "spell pen cloak", "cloak pen", "20 pen cloak" },
    ["Enchant Cloak - Greater Agility"] = { "12 agi cloak", "cloak agi", "agi cloak" },
    ["Enchant Cloak - Major Armor"] = { "120 armor cloak", "cloak armor", "armor cloak" },
    ["Enchant Cloak - Major Resistance"] = { "7 resist cloak", "cloak resist" },
    ["Enchant Cloak - Stealth"] = { "stealth cloak", "cloak stealth" },

    -- SHIELD
    ["Enchant Shield - Intellect"] = { "12 int shield", "int shield", "shield int" },
    ["Enchant Shield - Major Stamina"] = { "18 stam shield", "stam shield", "shield stam" },
    ["Enchant Shield - Tough Shield"] = { "18 block shield", "tough shield" },
    ["Enchant Shield - Resilience"] = { "12 resil shield", "resil shield", "shield resil" },
    ["Enchant Shield - Shield Block"] = { "shield block", "block rating shield" },

    -- RING (enchanter-only, but people still ask)
    ["Enchant Ring - Spellpower"] = { "12 sp ring", "ring sp", "sp ring" },
    ["Enchant Ring - Healing Power"] = { "20 heal ring", "ring heal", "heal ring" },
    ["Enchant Ring - Stats"] = { "4 stats ring", "ring stats", "stats ring" },
    ["Enchant Ring - Striking"] = { "2 dmg ring", "striking ring" },

    -- VANILLA
    ["Enchant Weapon - Crusader"] = { "crusader", "crusader weap", "wep crusader" },
    ["Enchant Weapon - Fiery Weapon"] = { "fiery", "fiery weap", "fiery weapon" },
    ["Enchant Boots - Minor Speed"] = { "minor speed", "minor run speed", "run speed boots", "speed boots", "speed to boots" },
}
