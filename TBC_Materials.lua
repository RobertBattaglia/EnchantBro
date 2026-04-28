-- EnchantBro: TBC enchant material requirements (verified from wowhead.com/tbc)
-- Used for mat balance tracking: expected vs received per enchant

EnchantBro.ENCHANT_MATERIALS = {
    -- ============ WEAPON ============
    ["Enchant Weapon - Mongoose"] = {
        { name = "Void Crystal", count = 6 },
        { name = "Large Prismatic Shard", count = 10 },
        { name = "Greater Planar Essence", count = 8 },
        { name = "Arcane Dust", count = 40 },
    },
    ["Enchant Weapon - Executioner"] = {
        { name = "Void Crystal", count = 6 },
        { name = "Large Prismatic Shard", count = 10 },
        { name = "Greater Planar Essence", count = 6 },
        { name = "Arcane Dust", count = 30 },
        { name = "Elixir of Major Strength", count = 3 },
    },
    ["Enchant Weapon - Soulfrost"] = {
        { name = "Void Crystal", count = 12 },
        { name = "Large Prismatic Shard", count = 10 },
        { name = "Greater Planar Essence", count = 8 },
        { name = "Primal Water", count = 6 },
        { name = "Primal Shadow", count = 6 },
    },
    ["Enchant Weapon - Sunfire"] = {
        { name = "Void Crystal", count = 12 },
        { name = "Large Prismatic Shard", count = 10 },
        { name = "Greater Planar Essence", count = 8 },
        { name = "Primal Fire", count = 6 },
        { name = "Primal Might", count = 1 },
    },
    ["Enchant Weapon - Major Spellpower"] = {
        { name = "Large Prismatic Shard", count = 8 },
        { name = "Greater Planar Essence", count = 8 },
    },
    ["Enchant Weapon - Major Intellect"] = {
        { name = "Large Prismatic Shard", count = 2 },
        { name = "Greater Planar Essence", count = 10 },
    },
    ["Enchant Weapon - Savagery"] = {
        -- May appear as 1H in some clients; same mats as 2H version
        { name = "Large Prismatic Shard", count = 4 },
        { name = "Arcane Dust", count = 40 },
    },
    ["Enchant Weapon - Potency"] = {
        { name = "Large Prismatic Shard", count = 4 },
        { name = "Greater Planar Essence", count = 5 },
        { name = "Arcane Dust", count = 20 },
    },
    ["Enchant Weapon - Major Healing"] = {
        { name = "Large Prismatic Shard", count = 8 },
        { name = "Primal Water", count = 8 },
        { name = "Primal Life", count = 8 },
    },
    ["Enchant Weapon - Battlemaster"] = {
        { name = "Void Crystal", count = 8 },
        { name = "Large Prismatic Shard", count = 8 },
        { name = "Primal Water", count = 2 },
    },
    ["Enchant Weapon - Spellsurge"] = {
        { name = "Large Prismatic Shard", count = 12 },
        { name = "Greater Planar Essence", count = 10 },
        { name = "Arcane Dust", count = 20 },
    },
    ["Enchant Weapon - Deathfrost"] = {
        { name = "Primal Shadow", count = 2 },
        { name = "Primal Water", count = 2 },
    },
    ["Enchant Weapon - Major Agility"] = {
        -- May appear as 1H in some clients; same mats as 2H version
        { name = "Large Prismatic Shard", count = 8 },
        { name = "Greater Planar Essence", count = 6 },
        { name = "Arcane Dust", count = 20 },
    },
    ["Enchant Weapon - Greater Agility"] = {
        { name = "Arcane Dust", count = 8 },
        { name = "Greater Planar Essence", count = 4 },
        { name = "Large Prismatic Shard", count = 6 },
        { name = "Primal Air", count = 2 },
    },
    ["Enchant Weapon - Major Striking"] = {
        { name = "Large Prismatic Shard", count = 2 },
        { name = "Greater Planar Essence", count = 6 },
        { name = "Arcane Dust", count = 6 },
    },
    ["Enchant Weapon - Crusader"] = {
        { name = "Large Brilliant Shard", count = 4 },
        { name = "Righteous Orb", count = 2 },
    },
    ["Enchant Weapon - Fiery Weapon"] = {
        { name = "Small Radiant Shard", count = 4 },
        { name = "Essence of Fire", count = 1 },
    },

    -- ============ 2H WEAPON ============
    ["Enchant 2H Weapon - Savagery"] = {
        { name = "Large Prismatic Shard", count = 4 },
        { name = "Arcane Dust", count = 40 },
    },
    ["Enchant 2H Weapon - Major Agility"] = {
        { name = "Large Prismatic Shard", count = 8 },
        { name = "Greater Planar Essence", count = 6 },
        { name = "Arcane Dust", count = 20 },
    },

    -- ============ CHEST ============
    ["Enchant Chest - Exceptional Stats"] = {
        { name = "Large Prismatic Shard", count = 4 },
        { name = "Greater Planar Essence", count = 4 },
        { name = "Arcane Dust", count = 4 },
    },
    ["Enchant Chest - Major Resilience"] = {
        { name = "Greater Planar Essence", count = 4 },
        { name = "Arcane Dust", count = 10 },
    },
    ["Enchant Chest - Exceptional Health"] = {
        { name = "Arcane Dust", count = 8 },
        { name = "Major Healing Potion", count = 4 },
        { name = "Large Brilliant Shard", count = 2 },
    },
    ["Enchant Chest - Defense"] = {
        { name = "Greater Planar Essence", count = 4 },
        { name = "Arcane Dust", count = 8 },
        { name = "Eternium Ore", count = 4 },
    },
    ["Enchant Chest - Major Spirit"] = {
        { name = "Greater Planar Essence", count = 2 },
    },
    ["Enchant Chest - Restore Mana Prime"] = {
        { name = "Lesser Planar Essence", count = 2 },
        { name = "Arcane Dust", count = 2 },
    },

    -- ============ BRACER / WRIST ============
    ["Enchant Bracer - Spellpower"] = {
        { name = "Large Prismatic Shard", count = 6 },
        { name = "Primal Fire", count = 6 },
        { name = "Primal Water", count = 6 },
    },
    ["Enchant Bracer - Superior Healing"] = {
        { name = "Greater Planar Essence", count = 4 },
        { name = "Primal Life", count = 4 },
    },
    ["Enchant Bracer - Fortitude"] = {
        { name = "Large Prismatic Shard", count = 1 },
        { name = "Greater Planar Essence", count = 10 },
        { name = "Arcane Dust", count = 20 },
    },
    ["Enchant Bracer - Major Defense"] = {
        { name = "Small Prismatic Shard", count = 2 },
        { name = "Arcane Dust", count = 10 },
    },
    ["Enchant Bracer - Assault"] = {
        { name = "Arcane Dust", count = 6 },
    },
    ["Enchant Bracer - Brawn"] = {
        { name = "Arcane Dust", count = 6 },
    },
    ["Enchant Bracer - Major Intellect"] = {
        { name = "Lesser Planar Essence", count = 3 },
    },
    ["Enchant Bracer - Stats"] = {
        { name = "Arcane Dust", count = 6 },
        { name = "Lesser Planar Essence", count = 6 },
    },
    ["Enchant Bracer - Restore Mana Prime"] = {
        { name = "Greater Planar Essence", count = 8 },
    },
    ["Enchant Bracer - Superior Stamina"] = {
        { name = "Illusion Dust", count = 15 },
    },

    -- ============ GLOVES ============
    ["Enchant Gloves - Spell Strike"] = {
        { name = "Greater Planar Essence", count = 8 },
        { name = "Arcane Dust", count = 2 },
        { name = "Large Prismatic Shard", count = 2 },
    },
    ["Enchant Gloves - Major Spellpower"] = {
        { name = "Greater Planar Essence", count = 6 },
        { name = "Large Prismatic Shard", count = 6 },
        { name = "Primal Mana", count = 6 },
    },
    ["Enchant Gloves - Major Healing"] = {
        { name = "Greater Planar Essence", count = 6 },
        { name = "Large Prismatic Shard", count = 6 },
        { name = "Primal Life", count = 6 },
    },
    ["Enchant Gloves - Superior Agility"] = {
        { name = "Small Prismatic Shard", count = 3 },
        { name = "Greater Planar Essence", count = 3 },
        { name = "Primal Air", count = 2 },
    },
    ["Enchant Gloves - Major Strength"] = {
        { name = "Arcane Dust", count = 12 },
        { name = "Greater Planar Essence", count = 1 },
    },
    ["Enchant Gloves - Assault"] = {
        { name = "Arcane Dust", count = 8 },
    },
    ["Enchant Gloves - Blasting"] = {
        { name = "Lesser Planar Essence", count = 1 },
        { name = "Arcane Dust", count = 4 },
    },
    ["Enchant Gloves - Threat"] = {
        { name = "Small Prismatic Shard", count = 4 },
        { name = "Greater Planar Essence", count = 2 },
        { name = "Primal Life", count = 8 },
    },

    -- ============ BOOTS ============
    ["Enchant Boots - Cat's Swiftness"] = {
        { name = "Large Prismatic Shard", count = 8 },
        { name = "Primal Air", count = 8 },
    },
    ["Enchant Boots - Boar's Speed"] = {
        { name = "Large Prismatic Shard", count = 8 },
        { name = "Primal Earth", count = 8 },
    },
    ["Enchant Boots - Surefooted"] = {
        { name = "Void Crystal", count = 2 },
        { name = "Large Prismatic Shard", count = 4 },
        { name = "Primal Nether", count = 1 },
    },
    ["Enchant Boots - Vitality"] = {
        { name = "Arcane Dust", count = 6 },
        { name = "Major Healing Potion", count = 4 },
        { name = "Major Mana Potion", count = 4 },
    },
    ["Enchant Boots - Fortitude"] = {
        { name = "Arcane Dust", count = 12 },
    },
    ["Enchant Boots - Dexterity"] = {
        { name = "Greater Planar Essence", count = 8 },
        { name = "Arcane Dust", count = 8 },
    },
    ["Enchant Boots - Minor Speed"] = {
        { name = "Small Radiant Shard", count = 1 },
        { name = "Aquamarine", count = 1 },
        { name = "Lesser Nether Essence", count = 1 },
    },

    -- ============ CLOAK ============
    ["Enchant Cloak - Subtlety"] = {
        { name = "Small Prismatic Shard", count = 4 },
        { name = "Greater Planar Essence", count = 2 },
        { name = "Primal Shadow", count = 8 },
    },
    ["Enchant Cloak - Spell Penetration"] = {
        { name = "Greater Planar Essence", count = 2 },
        { name = "Arcane Dust", count = 6 },
        { name = "Primal Mana", count = 2 },
    },
    ["Enchant Cloak - Greater Agility"] = {
        { name = "Greater Planar Essence", count = 1 },
        { name = "Arcane Dust", count = 4 },
        { name = "Primal Air", count = 1 },
    },
    ["Enchant Cloak - Major Armor"] = {
        { name = "Arcane Dust", count = 8 },
    },
    ["Enchant Cloak - Major Resistance"] = {
        { name = "Greater Planar Essence", count = 4 },
        { name = "Primal Fire", count = 4 },
        { name = "Primal Air", count = 4 },
        { name = "Primal Earth", count = 4 },
        { name = "Primal Water", count = 4 },
    },
    ["Enchant Cloak - Stealth"] = {
        { name = "Small Prismatic Shard", count = 3 },
        { name = "Greater Planar Essence", count = 3 },
        { name = "Fel Lotus", count = 2 },
    },
    ["Enchant Cloak - Dodge"] = {
        { name = "Small Prismatic Shard", count = 3 },
        { name = "Greater Planar Essence", count = 3 },
        { name = "Primal Earth", count = 8 },
    },
    ["Enchant Cloak - Greater Arcane Resistance"] = {
        { name = "Large Prismatic Shard", count = 4 },
        { name = "Primal Mana", count = 8 },
    },
    ["Enchant Cloak - Greater Fire Resistance"] = {
        { name = "Small Prismatic Shard", count = 3 },
        { name = "Greater Planar Essence", count = 3 },
        { name = "Essence of Fire", count = 4 },
    },
    ["Enchant Cloak - Greater Nature Resistance"] = {
        { name = "Small Prismatic Shard", count = 2 },
        { name = "Greater Planar Essence", count = 3 },
        { name = "Living Essence", count = 4 },
    },
    ["Enchant Cloak - Greater Shadow Resistance"] = {
        { name = "Large Prismatic Shard", count = 4 },
        { name = "Primal Shadow", count = 8 },
    },

    -- ============ SHIELD ============
    ["Enchant Shield - Intellect"] = {
        { name = "Greater Planar Essence", count = 4 },
    },
    ["Enchant Shield - Major Stamina"] = {
        { name = "Arcane Dust", count = 15 },
    },
    ["Enchant Shield - Tough Shield"] = {
        { name = "Arcane Dust", count = 6 },
        { name = "Primal Earth", count = 10 },
    },
    ["Enchant Shield - Resilience"] = {
        { name = "Large Prismatic Shard", count = 1 },
        { name = "Lesser Planar Essence", count = 4 },
    },
    ["Enchant Shield - Shield Block"] = {
        { name = "Arcane Dust", count = 12 },
        { name = "Greater Planar Essence", count = 4 },
        { name = "Primal Earth", count = 10 },
    },

    -- ============ RING (Enchanter-only) ============
    ["Enchant Ring - Spellpower"] = {
        { name = "Large Prismatic Shard", count = 2 },
        { name = "Greater Planar Essence", count = 2 },
    },
    ["Enchant Ring - Healing Power"] = {
        { name = "Large Prismatic Shard", count = 2 },
        { name = "Greater Planar Essence", count = 3 },
        { name = "Arcane Dust", count = 5 },
    },
    ["Enchant Ring - Stats"] = {
        { name = "Void Crystal", count = 2 },
        { name = "Large Prismatic Shard", count = 2 },
    },
    ["Enchant Ring - Striking"] = {
        { name = "Large Prismatic Shard", count = 2 },
        { name = "Arcane Dust", count = 6 },
    },
}

-- Helper: get expected mats for an enchant name
function EnchantBro.GetExpectedMats(enchantName)
    return EnchantBro.ENCHANT_MATERIALS[enchantName]
end
