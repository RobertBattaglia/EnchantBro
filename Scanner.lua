-- EnchantBro: Enchanting profession scanner
-- In TBC Classic, Enchanting uses the Craft API (not TradeSkill API).
-- Cooking/Alchemy/etc use TradeSkill. We support both.

local Debug = EnchantBro.Debug
local Print = EnchantBro.Print

-- Build default phrases for a new enchant from TBC_Phrases.lua
-- If no defaults exist, extract a basic phrase from the enchant name
local function GetDefaultPhrases(skillName)
    -- Check TBC_Phrases.lua defaults first
    if EnchantBro.DEFAULT_PHRASES and EnchantBro.DEFAULT_PHRASES[skillName] then
        local copy = {}
        for _, v in ipairs(EnchantBro.DEFAULT_PHRASES[skillName]) do
            copy[#copy + 1] = v
        end
        return copy
    end

    -- Fallback: extract the part after the dash as a single phrase
    local afterDash = skillName:match("^.-%-%s*(.+)$")
    if afterDash then
        local phrases = { afterDash:lower():trim() }
        -- Add apostrophe-free variant
        local noApostrophe = phrases[1]:gsub("'", "")
        if noApostrophe ~= phrases[1] then
            phrases[#phrases + 1] = noApostrophe
        end
        return phrases
    end

    return { skillName:lower():trim() }
end

-- Extract spell ID from a Craft recipe link (format: |Henchant:NNNN|h)
local function ExtractSpellId(link)
    if not link then return nil end
    local id = link:match("|Henchant:(%d+)")
    return id and tonumber(id) or nil
end

-- Capture per-craft spellId and reagents from the Craft API
local function CaptureCraftDetails(index)
    local spellId = nil
    if GetCraftRecipeLink then
        spellId = ExtractSpellId(GetCraftRecipeLink(index))
    end

    local reagents = {}
    if GetCraftNumReagents and GetCraftReagentInfo then
        local n = GetCraftNumReagents(index) or 0
        for j = 1, n do
            local rname, _, count = GetCraftReagentInfo(index, j)
            if rname and count then
                reagents[#reagents + 1] = { name = rname, count = count }
            end
        end
    end

    return spellId, reagents
end

local function AddEnchant(skillName, scanned, newCount, spellId, reagents)
    if not skillName:find("^Enchant") then
        return scanned, newCount
    end
    -- Skip enchants the user manually removed
    if EnchantBroDB.removedEnchants and EnchantBroDB.removedEnchants[skillName] then
        return scanned, newCount
    end
    if not EnchantBroDB.enchants[skillName] then
        EnchantBroDB.enchants[skillName] = {
            enabled = true,
            learned = true,
            nickname = nil,
            phrases = GetDefaultPhrases(skillName),
            spellId = spellId,
            reagents = reagents,
        }
        newCount = newCount + 1
    else
        local data = EnchantBroDB.enchants[skillName]
        -- Backfill phrases if empty
        if not data.phrases or #data.phrases == 0 then
            data.phrases = GetDefaultPhrases(skillName)
        end
        -- Always refresh spellId/reagents from the live scan (cheap, keeps data current)
        if spellId then data.spellId = spellId end
        if reagents and #reagents > 0 then data.reagents = reagents end
        -- Promote tracked enchant to learned if we now have it
        if data.learned == false then
            data.learned = true
            Print("Promoted to learned: " .. skillName)
        end
    end
    return scanned + 1, newCount
end

-- Try scanning via Craft API (used by Enchanting in TBC Classic)
local function ScanCraftWindow()
    local numCrafts = GetNumCrafts and GetNumCrafts() or 0
    if numCrafts == 0 then return 0, 0, nil end

    local craftName = GetCraftDisplaySkillLine and GetCraftDisplaySkillLine() or "Unknown"
    Debug("Scanning Craft window: " .. tostring(craftName) .. " (" .. numCrafts .. " entries)")

    local scanned, newCount = 0, 0
    for i = 1, numCrafts do
        local skillName, _, craftType = GetCraftInfo(i)
        if skillName and craftType ~= "header" then
            local spellId, reagents = CaptureCraftDetails(i)
            scanned, newCount = AddEnchant(skillName, scanned, newCount, spellId, reagents)
        end
    end
    return scanned, newCount, craftName
end

-- Try scanning via TradeSkill API (used by Cooking, Alchemy, etc — fallback)
local function ScanTradeSkillWindow()
    local numSkills = GetNumTradeSkills and GetNumTradeSkills() or 0
    if numSkills == 0 then return 0, 0, nil end

    local tradeName = GetTradeSkillLine and GetTradeSkillLine() or "Unknown"
    Debug("Scanning TradeSkill window: " .. tostring(tradeName) .. " (" .. numSkills .. " entries)")

    local scanned, newCount = 0, 0
    for i = 1, numSkills do
        local skillName, skillType = GetTradeSkillInfo(i)
        if skillName and skillType ~= "header" and skillType ~= "subheader" then
            scanned, newCount = AddEnchant(skillName, scanned, newCount, nil, nil)
        end
    end
    return scanned, newCount, tradeName
end

-- Main scan function: tries Craft API first, then TradeSkill API
function EnchantBro.ScanEnchants()
    local scanned, newCount, source = ScanCraftWindow()

    if scanned == 0 then
        scanned, newCount, source = ScanTradeSkillWindow()
    end

    if scanned == 0 and (not source or source == "Unknown" or source == nil) then
        Print("No enchants found. Open your Enchanting window and try again.")
        return
    end

    if scanned == 0 and source then
        Print("No enchants found in " .. source .. ". Is this your Enchanting window?")
        return
    end

    Print("Scanned " .. scanned .. " enchants (" .. newCount .. " new) from " .. (source or "Unknown") .. ".")

    if EnchantBro.RebuildMatchCache then
        EnchantBro.RebuildMatchCache()
    end

    if EnchantBro.RefreshGUI then
        EnchantBro.RefreshGUI()
    end
end

-- Manually add an enchant by name
function EnchantBro.AddManualEnchant(name)
    if EnchantBroDB.enchants[name] then
        Print("'" .. name .. "' already exists.")
        return
    end

    EnchantBroDB.enchants[name] = {
        enabled = true,
        nickname = nil,
        phrases = GetDefaultPhrases(name),
    }
    Print("Added: " .. name)

    if EnchantBro.RebuildMatchCache then
        EnchantBro.RebuildMatchCache()
    end
end

-- Migrate old data format: merge keywords + customPhrases -> phrases
function EnchantBro.MigrateData()
    if not EnchantBroDB or not EnchantBroDB.enchants then return end
    local migrated = 0
    for name, data in pairs(EnchantBroDB.enchants) do
        -- Already migrated if phrases exists and no keywords
        if data.phrases and not data.keywords and not data.customPhrases then
            -- nothing to do
        else
            -- Build unified phrases list
            local seen = {}
            local phrases = {}
            -- Add customPhrases first (user's manual entries take priority)
            if data.customPhrases then
                for _, p in ipairs(data.customPhrases) do
                    local lower = p:lower():trim()
                    if lower ~= "" and not seen[lower] then
                        seen[lower] = true
                        phrases[#phrases + 1] = lower
                    end
                end
            end
            -- Add old keywords that aren't already covered
            if data.keywords then
                for _, k in ipairs(data.keywords) do
                    local lower = k:lower():trim()
                    if lower ~= "" and not seen[lower] then
                        seen[lower] = true
                        phrases[#phrases + 1] = lower
                    end
                end
            end
            -- If still empty, generate defaults
            if #phrases == 0 then
                phrases = GetDefaultPhrases(name)
            end
            data.phrases = phrases
            data.keywords = nil
            data.customPhrases = nil
            migrated = migrated + 1
        end
    end
    if migrated > 0 then
        Debug("Migrated " .. migrated .. " enchants to unified phrases format")
    end
end

-- Migrate: ensure all existing enchants have the learned flag
function EnchantBro.MigrateLearnedFlag()
    if not EnchantBroDB or not EnchantBroDB.enchants then return end
    local count = 0
    for _, data in pairs(EnchantBroDB.enchants) do
        if data.learned == nil then
            data.learned = true
            count = count + 1
        end
    end
    if count > 0 then
        Debug("Backfilled learned=true on " .. count .. " enchants")
    end
end

-- Add a tracked (unlearned) enchant for popularity monitoring
function EnchantBro.AddTrackedEnchant(name)
    if not name or name == "" then return end
    if EnchantBroDB.enchants[name] then
        Print("'" .. name .. "' already exists.")
        return
    end

    -- Remove from removedEnchants if it was there
    if EnchantBroDB.removedEnchants then
        EnchantBroDB.removedEnchants[name] = nil
    end

    EnchantBroDB.enchants[name] = {
        enabled = true,
        learned = false,
        nickname = nil,
        phrases = GetDefaultPhrases(name),
    }
    Print("Tracking: " .. name .. " (unlearned)")

    if EnchantBro.RebuildMatchCache then
        EnchantBro.RebuildMatchCache()
    end
end

-- Deduplicate phrases that are identical after synonym normalization
function EnchantBro.DeduplicatePhrases()
    if not EnchantBroDB or not EnchantBroDB.enchants then return end
    local normalize = EnchantBro.NormalizeText
    if not normalize then return end

    local totalRemoved = 0
    for enchantName, data in pairs(EnchantBroDB.enchants) do
        if data.phrases and #data.phrases > 1 then
            local seen = {}
            local unique = {}
            for _, phrase in ipairs(data.phrases) do
                local normalized = normalize(phrase:lower():trim())
                if not seen[normalized] then
                    seen[normalized] = true
                    unique[#unique + 1] = phrase
                else
                    totalRemoved = totalRemoved + 1
                end
            end
            if #unique < #data.phrases then
                data.phrases = unique
            end
        end
    end
    if totalRemoved > 0 then
        Debug("Removed " .. totalRemoved .. " duplicate phrases after synonym normalization")
        Print("Cleaned " .. totalRemoved .. " duplicate phrases (synonym normalization).")
    end
end

-- No auto-scan. Use /eb scan or the Scan button in the GUI.
