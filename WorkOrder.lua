-- EnchantBro: Work Order system
-- Tracks pending enchant requests per customer with auto-populate from matches,
-- party/whisper scanning for additional requests, and auto-completion detection.

local Debug = EnchantBro.Debug
local Print = EnchantBro.Print

-- Item IDs for TBC enchanting materials (used to generate clickable item links)
local MAT_ITEM_IDS = {
    ["Arcane Dust"]             = 22445,
    ["Elixir of Major Strength"]= 22824,
    ["Eternium Ore"]            = 23427,
    ["Fel Lotus"]               = 22795,
    ["Greater Planar Essence"]  = 22446,
    ["Large Brilliant Shard"]   = 14344,
    ["Large Prismatic Shard"]   = 22449,
    ["Lesser Planar Essence"]   = 22447,
    ["Major Healing Potion"]    = 13446,
    ["Major Mana Potion"]       = 13444,
    ["Primal Air"]              = 22451,
    ["Primal Earth"]            = 22452,
    ["Primal Fire"]             = 21884,
    ["Primal Life"]             = 21886,
    ["Primal Mana"]             = 22457,
    ["Primal Might"]            = 23571,
    ["Primal Nether"]           = 23572,
    ["Primal Shadow"]           = 22456,
    ["Primal Water"]            = 21885,
    ["Small Prismatic Shard"]   = 22448,
    ["Void Crystal"]            = 22450,
}

-- Get item link for a mat name, falling back to plain text
local function GetMatLink(matName)
    local itemId = MAT_ITEM_IDS[matName]
    if itemId then
        local _, link = GetItemInfo(itemId)
        if link then return link end
    end
    return matName
end

-- Enchanting spell IDs for generating tradeskill links
local ENCHANT_SPELL_IDS = {
    ["Enchant Weapon - Mongoose"]           = 27984,
    ["Enchant Weapon - Executioner"]        = 42974,
    ["Enchant Weapon - Soulfrost"]          = 27982,
    ["Enchant Weapon - Sunfire"]            = 27981,
    ["Enchant Weapon - Major Spellpower"]   = 27975,
    ["Enchant Weapon - Major Intellect"]    = 27968,
    ["Enchant Weapon - Savagery"]           = 27972,
    ["Enchant Weapon - Potency"]            = 27972,
    ["Enchant Weapon - Major Healing"]      = 34010,
    ["Enchant Weapon - Battlemaster"]       = 28004,
    ["Enchant Weapon - Spellsurge"]         = 28003,
    ["Enchant Weapon - Deathfrost"]         = 46578,
    ["Enchant Weapon - Major Agility"]      = 27977,
    ["Enchant Weapon - Greater Agility"]    = 42620,
    ["Enchant Weapon - Major Striking"]     = 27971,
    ["Enchant 2H Weapon - Savagery"]        = 27971,
    ["Enchant 2H Weapon - Major Agility"]   = 27977,
    ["Enchant Chest - Exceptional Stats"]   = 27960,
    ["Enchant Chest - Major Resilience"]    = 33992,
    ["Enchant Chest - Exceptional Health"]  = 27957,
    ["Enchant Chest - Defense"]             = 46594,
    ["Enchant Chest - Major Spirit"]        = 33990,
    ["Enchant Chest - Restore Mana Prime"]  = 33991,
    ["Enchant Bracer - Spellpower"]         = 27917,
    ["Enchant Bracer - Superior Healing"]   = 27911,
    ["Enchant Bracer - Fortitude"]          = 27914,
    ["Enchant Bracer - Major Defense"]      = 27906,
    ["Enchant Bracer - Assault"]            = 34002,
    ["Enchant Bracer - Brawn"]              = 27899,
    ["Enchant Bracer - Major Intellect"]    = 34001,
    ["Enchant Bracer - Stats"]              = 27905,
    ["Enchant Bracer - Restore Mana Prime"] = 27913,
    ["Enchant Bracer - Superior Stamina"]   = 20011,
    ["Enchant Gloves - Spell Strike"]       = 33994,
    ["Enchant Gloves - Major Spellpower"]   = 33997,
    ["Enchant Gloves - Major Healing"]      = 33999,
    ["Enchant Gloves - Superior Agility"]   = 25080,
    ["Enchant Gloves - Major Strength"]     = 33995,
    ["Enchant Gloves - Assault"]            = 33996,
    ["Enchant Gloves - Blasting"]           = 33993,
    ["Enchant Gloves - Threat"]             = 25072,
    ["Enchant Boots - Cat's Swiftness"]     = 34007,
    ["Enchant Boots - Boar's Speed"]        = 34008,
    ["Enchant Boots - Surefooted"]          = 27954,
    ["Enchant Boots - Vitality"]            = 27948,
    ["Enchant Boots - Fortitude"]           = 27950,
    ["Enchant Boots - Dexterity"]           = 27951,
    ["Enchant Cloak - Subtlety"]            = 25084,
    ["Enchant Cloak - Spell Penetration"]   = 34003,
    ["Enchant Cloak - Greater Agility"]     = 34004,
    ["Enchant Cloak - Major Armor"]         = 27961,
    ["Enchant Cloak - Major Resistance"]    = 27962,
    ["Enchant Cloak - Stealth"]             = 25083,
    ["Enchant Cloak - Dodge"]                       = 25086,
    ["Enchant Cloak - Greater Arcane Resistance"]   = 34005,
    ["Enchant Cloak - Greater Fire Resistance"]     = 25081,
    ["Enchant Cloak - Greater Nature Resistance"]   = 25082,
    ["Enchant Cloak - Greater Shadow Resistance"]   = 34006,
    ["Enchant Shield - Intellect"]          = 27945,
    ["Enchant Shield - Major Stamina"]      = 34009,
    ["Enchant Shield - Tough Shield"]       = 27944,
    ["Enchant Shield - Resilience"]         = 44383,
    ["Enchant Shield - Shield Block"]       = 27946,
    ["Enchant Ring - Spellpower"]           = 27924,
    ["Enchant Ring - Healing Power"]        = 27926,
    ["Enchant Ring - Stats"]                = 27927,
    ["Enchant Ring - Striking"]             = 27920,
    -- Vanilla
    ["Enchant Weapon - Crusader"]           = 20034,
    ["Enchant Weapon - Fiery Weapon"]       = 13898,
    ["Enchant Boots - Minor Speed"]         = 13890,
}

-- Extract the slot category from an enchant name
-- "Enchant Weapon - Mongoose" -> "Weapon"
-- "Enchant 2H Weapon - Savagery" -> "Weapon" (treated same as 1H)
-- "Enchant Chest - Exceptional Stats" -> "Chest"
local function GetEnchantSlot(enchantName)
    local slot = enchantName:match("^Enchant (%S+)")
    if slot == "2H" then return "Weapon" end
    return slot
end

-- Get a clickable enchant link (yellow, like tradeskill window links)
-- Uses enchant: hyperlink with the spell ID and the known enchant name,
-- since GetSpellInfo() returns "Enchanting" for all enchant spells in TBC Classic.
local function GetEnchantLink(enchantName)
    local data = EnchantBroDB and EnchantBroDB.enchants and EnchantBroDB.enchants[enchantName]
    local spellId = (data and data.spellId) or ENCHANT_SPELL_IDS[enchantName]
    if spellId then
        return "|cffffd000|Henchant:" .. spellId .. "|h[" .. enchantName .. "]|h|r"
    end
    return enchantName
end

-- ============================================================================
-- Data Model (ephemeral — not saved to EnchantBroDB)
-- ============================================================================

local workOrders = {}
-- workOrders["PlayerName"] = {
--     enchants = { { name = "Enchant Weapon - Mongoose", completed = false, source = "match" }, ... },
--     created = GetTime(),
-- }

local pendingInviter = nil      -- stashed name when someone invites us
local selectedCustomer = nil    -- currently viewed customer in the panel

-- ============================================================================
-- Raid Target Icon Management
-- ============================================================================
-- Player = 3 (Diamond), Pet = 8 (Skull), party members get from available pool
-- Icons: 1=Star, 2=Circle, 3=Diamond, 4=Triangle, 5=Moon, 6=Square, 7=Cross, 8=Skull

local PLAYER_ICON = 3   -- Diamond
local PET_ICON = 8      -- Skull
local PARTY_ICON_POOL = { 1, 2, 4, 5, 6, 7 }  -- remaining icons for party members

local iconAssignments = {}   -- playerName -> iconIndex
local playerIconSet = false  -- have we set our own icon this session?

-- Get the raid target icon texture path for a given index
local ICON_TEXTURES = {
    [1] = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:0|t",  -- Star
    [2] = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_2:0|t",  -- Circle
    [3] = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_3:0|t",  -- Diamond
    [4] = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_4:0|t",  -- Triangle
    [5] = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_5:0|t",  -- Moon
    [6] = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_6:0|t",  -- Square
    [7] = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_7:0|t",  -- Cross
    [8] = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_8:0|t",  -- Skull
}

-- Get the icon texture string for a player (for use in FontStrings)
function EnchantBro.GetPlayerIconText(playerName)
    local idx = iconAssignments[playerName]
    if idx then return ICON_TEXTURES[idx] end
    return nil
end

-- Find next available icon from the pool
local function GetNextAvailableIcon()
    local used = {}
    for _, idx in pairs(iconAssignments) do
        used[idx] = true
    end
    for _, idx in ipairs(PARTY_ICON_POOL) do
        if not used[idx] then
            return idx
        end
    end
    return nil  -- all icons used
end

-- Find the unit ID for a party member by name
local function FindUnitByName(targetName)
    local numGroup = GetNumGroupMembers() or 0
    if numGroup == 0 then return nil end
    local prefix = IsInRaid() and "raid" or "party"
    local count = IsInRaid() and numGroup or (numGroup - 1)
    for i = 1, count do
        local unit = prefix .. i
        local name = UnitName(unit)
        if name == targetName then
            return unit
        end
    end
    return nil
end

-- Apply a raid target icon to a unit (deferred slightly to ensure unit is targetable)
local function ApplyRaidTarget(unit, iconIndex)
    if not unit or not iconIndex then return end
    if InCombatLockdown() then return end
    SetRaidTarget(unit, iconIndex)
    Debug("Set raid target icon " .. iconIndex .. " on " .. unit)
end

-- Assign icons to player, pet, and all current party members
local function RefreshAllIcons()
    if not EnchantBroDB.autoMark then return end
    -- Set player icon
    if not playerIconSet then
        ApplyRaidTarget("player", PLAYER_ICON)
        playerIconSet = true
    end

    -- Set pet icon
    if UnitExists("pet") then
        ApplyRaidTarget("pet", PET_ICON)
    end

    -- Assign icons to party members who don't have one yet
    local numGroup = GetNumGroupMembers() or 0
    if numGroup == 0 then return end
    local prefix = IsInRaid() and "raid" or "party"
    local count = IsInRaid() and numGroup or (numGroup - 1)

    local changed = false
    for i = 1, count do
        local unit = prefix .. i
        local name = UnitName(unit)
        if name and not iconAssignments[name] then
            local icon = GetNextAvailableIcon()
            if icon then
                iconAssignments[name] = icon
                ApplyRaidTarget(unit, icon)
                changed = true
            end
        end
    end
    if changed and EnchantBro.RefreshWorkOrderPanel then
        EnchantBro.RefreshWorkOrderPanel()
    end
end

-- Release an icon assignment when a player leaves
local function ReleaseIcon(playerName)
    if iconAssignments[playerName] then
        Debug("Released icon " .. iconAssignments[playerName] .. " from " .. playerName)
        iconAssignments[playerName] = nil
    end
end

-- ============================================================================
-- Public API
-- ============================================================================

function EnchantBro.CreateWorkOrder(player, enchantNames, source)
    if not player or player == "" then return end
    if not EnchantBroDB.enabled and source ~= "manual" then return end

    local isNew = not workOrders[player]
    if isNew then
        workOrders[player] = {
            enchants = {},
            created = GetTime(),
        }
        Debug("Work order created for: " .. player)
        if EnchantBroDB.workOrderSound then
            PlaySound(SOUNDKIT.AUCTION_WINDOW_OPEN)
        end
        -- Auto-select first customer
        if not selectedCustomer then
            selectedCustomer = player
        end
        if EnchantBro.RefreshWorkOrderPanel then
            EnchantBro.RefreshWorkOrderPanel()
        end
    end

    -- Append new enchants, dedup by name
    local existing = {}
    for _, e in ipairs(workOrders[player].enchants) do
        existing[e.name] = true
    end

    local added = 0
    for _, name in ipairs(enchantNames) do
        if not existing[name] then
            workOrders[player].enchants[#workOrders[player].enchants + 1] = {
                name = name,
                completed = false,
                source = source or "manual",
            }
            existing[name] = true
            added = added + 1
        end
    end

    if added > 0 then
        local enchantList = {}
        for _, name in ipairs(enchantNames) do
            local short = name:match("^.-%-%s*(.+)$") or name
            enchantList[#enchantList + 1] = short
        end
        if source == "party" or source == "whisper" then
            Print("|cff88ccffWork order updated:|r " .. player .. " + " .. table.concat(enchantList, ", "))
        end
        if EnchantBro.RefreshWorkOrderPanel then
            EnchantBro.RefreshWorkOrderPanel()
        end
    end
end

function EnchantBro.RemoveWorkOrder(player)
    if workOrders[player] then
        workOrders[player] = nil
        Debug("Work order removed for: " .. player)
        if selectedCustomer == player then
            selectedCustomer = next(workOrders) or nil
        end
        if EnchantBro.RefreshWorkOrderPanel then
            EnchantBro.RefreshWorkOrderPanel()
        end
    end
end

function EnchantBro.GetWorkOrder(player)
    return workOrders[player]
end

function EnchantBro.GetAllWorkOrders()
    return workOrders
end

function EnchantBro.MarkEnchantCompleted(player, enchantName)
    local wo = workOrders[player]
    if not wo then return end
    for _, e in ipairs(wo.enchants) do
        if e.name == enchantName and not e.completed then
            e.completed = true
            local short = enchantName:match("^.-%-%s*(.+)$") or enchantName
            Print("|cff00ff00Work order:|r " .. short .. " completed for " .. player)
            if EnchantBro.RefreshWorkOrderPanel then
                EnchantBro.RefreshWorkOrderPanel()
            end
            return
        end
    end
end

function EnchantBro.AddManualEnchantToWorkOrder(player, enchantName)
    if not player or not enchantName then return end
    EnchantBro.CreateWorkOrder(player, { enchantName }, "manual")
end

function EnchantBro.RemoveEnchantFromWorkOrder(player, enchantName)
    local wo = workOrders[player]
    if not wo then return end
    for i, e in ipairs(wo.enchants) do
        if e.name == enchantName then
            table.remove(wo.enchants, i)
            if EnchantBro.RefreshWorkOrderPanel then
                EnchantBro.RefreshWorkOrderPanel()
            end
            return
        end
    end
end

function EnchantBro.GetSelectedCustomer()
    return selectedCustomer
end

function EnchantBro.SetSelectedCustomer(player)
    selectedCustomer = player
    if EnchantBro.RefreshWorkOrderPanel then
        EnchantBro.RefreshWorkOrderPanel()
    end
end

-- ============================================================================
-- Link Enchants: whisper clickable enchant links to a customer
-- ============================================================================

-- Phrases from work-order customers that trigger auto-linking
local LINK_REQUEST_PATTERNS = {
    "^links?$", "^links? pls", "^links? please", "link mats", "can you link",
    "link the enchant", "link enchant"
}

-- Whisper all uncompleted enchant links for a customer's work order
function EnchantBro.LinkEnchantsToCustomer(customerName)
    if not customerName then return end
    local wo = workOrders[customerName]
    if not wo then
        Print("No work order for " .. customerName)
        return
    end

    local links = {}
    for _, e in ipairs(wo.enchants) do
        if not e.completed then
            links[#links + 1] = GetEnchantLink(e.name)
        end
    end

    if #links == 0 then
        Print("No uncompleted enchants to link for " .. customerName)
        return
    end

    local name = customerName:match("^([^-]+)") or customerName

    -- Split into messages respecting ~255 char limit
    local MAX_LEN = 240
    local current = ""
    for _, link in ipairs(links) do
        local sep = current == "" and "" or " "
        if #current + #sep + #link > MAX_LEN then
            SendChatMessage(current, "WHISPER", nil, name)
            current = link
        else
            current = current .. sep .. link
        end
    end
    if current ~= "" then
        SendChatMessage(current, "WHISPER", nil, name)
    end

    Print("|cff00ff00Linked|r " .. #links .. " enchant(s) to " .. name)
end

-- Check if a message is a link request
local function IsLinkRequest(msgLower)
    for _, pattern in ipairs(LINK_REQUEST_PATTERNS) do
        if msgLower:find(pattern) then
            return true
        end
    end
    return false
end

-- Mark that a trade window has been opened for this customer (enables Thank button)
function EnchantBro.MarkTradeOpened(player)
    local wo = workOrders[player]
    if wo then
        wo.tradeOpened = true
    end
end

-- ============================================================================
-- Completion Hook (called from Tracker.lua on spell cast)
-- ============================================================================

function EnchantBro.OnWorkOrderSpellCast(enchantName)
    -- Only auto-complete when we know the specific enchant (via Cast button).
    -- In TBC Classic, tradeskill casts report as "Enchanting" — too ambiguous
    -- to safely mark work orders, and risks polluting completion data.
    if not enchantName or enchantName == "Enchanting" then return end

    -- If a trade window is open, only attribute to the trade target
    local target = EnchantBro.GetTradeTarget and EnchantBro.GetTradeTarget()
    if target then
        if workOrders[target] then
            EnchantBro.MarkEnchantCompleted(target, enchantName)
        end
        return  -- don't fall through to other work orders during a trade
    end

    -- No trade open: find single work order with this enchant uncompleted
    local found, foundName = nil, nil
    for name, wo in pairs(workOrders) do
        for _, e in ipairs(wo.enchants) do
            if e.name == enchantName and not e.completed then
                if found then return end -- ambiguous, bail
                found = wo
                foundName = name
            end
        end
    end
    if foundName then
        EnchantBro.MarkEnchantCompleted(foundName, enchantName)
    end
end

-- ============================================================================
-- Event Handling: Party management + party/whisper scanning
-- ============================================================================

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PARTY_INVITE_REQUEST")
eventFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
eventFrame:RegisterEvent("CHAT_MSG_PARTY")
eventFrame:RegisterEvent("CHAT_MSG_PARTY_LEADER")
eventFrame:RegisterEvent("CHAT_MSG_WHISPER")
eventFrame:RegisterEvent("UNIT_PET")

-- Build a set of current party/raid member base names
local function GetPartyMemberSet()
    local members = {}
    local numGroup = GetNumGroupMembers() or 0
    if numGroup > 0 then
        local prefix = IsInRaid() and "raid" or "party"
        local count = IsInRaid() and numGroup or (numGroup - 1)
        for i = 1, count do
            local name = UnitName(prefix .. i)
            if name then
                members[name] = true
            end
        end
    end
    return members
end

-- Track previous party member set for join/leave detection
local previousMembers = {}

eventFrame:SetScript("OnEvent", function(self, event, ...)
    if event == "PARTY_INVITE_REQUEST" then
        -- Someone invited us — stash their name so we can create a work order when we join
        local inviter = ...
        if inviter then
            pendingInviter = inviter:match("^([^-]+)") or inviter
            Debug("Pending inviter stashed: " .. pendingInviter)
        end
        return
    end

    if event == "GROUP_ROSTER_UPDATE" then
        local currentMembers = GetPartyMemberSet()

        -- Detect new members: in current but not in previous (only when master is on)
        if EnchantBroDB.enabled then
            for name in pairs(currentMembers) do
                if not previousMembers[name] then
                    -- New member joined
                    if not workOrders[name] then
                        -- Check if they have recent match data (we invited them, or they posted in trade)
                        local matchedEnchants = EnchantBro.GetRecentMatch and EnchantBro.GetRecentMatch(name)
                        if matchedEnchants and #matchedEnchants > 0 then
                            EnchantBro.CreateWorkOrder(name, matchedEnchants, "match")
                        else
                            -- No match data — create empty work order, party/whisper chat will fill it
                            EnchantBro.CreateWorkOrder(name, {}, "party")
                        end
                        Print("|cffffcc00Work order:|r " .. name .. " joined party")
                    end

                    -- Check if this is someone who invited us
                    if pendingInviter and name == pendingInviter then
                        if not workOrders[name] then
                            local matchedEnchants = EnchantBro.GetRecentMatch and EnchantBro.GetRecentMatch(name)
                            if matchedEnchants and #matchedEnchants > 0 then
                                EnchantBro.CreateWorkOrder(name, matchedEnchants, "match")
                            else
                                -- Cold invite — create empty work order, party chat will fill it
                                EnchantBro.CreateWorkOrder(name, {}, "invite")
                            end
                            Print("|cffffcc00Work order:|r " .. name .. " invited us to party")
                        end
                        pendingInviter = nil
                    end
                end
            end
        end

        -- Detect members who left: in previous but not in current
        local someoneLeft = false
        for name in pairs(previousMembers) do
            if not currentMembers[name] then
                ReleaseIcon(name)
                EnchantBro.RemoveWorkOrder(name)
                someoneLeft = true
            end
        end

        previousMembers = currentMembers

        -- Icon management only when master is enabled
        if EnchantBroDB.enabled then
            -- If group disbanded, reset icon state
            local numGroup = GetNumGroupMembers() or 0
            if numGroup <= 1 then
                -- Clear all remaining raid icons
                if not InCombatLockdown() then
                    for i = 1, (IsInRaid() and numGroup or math.max(0, numGroup - 1)) do
                        local unit = (IsInRaid() and "raid" or "party") .. i
                        if UnitExists(unit) then SetRaidTarget(unit, 0) end
                    end
                    SetRaidTarget("player", 0)
                    if UnitExists("pet") then SetRaidTarget("pet", 0) end
                end
                wipe(iconAssignments)
                playerIconSet = false
            else
                if someoneLeft then
                    -- Clear all icons and reassign so departed player's icon is removed
                    C_Timer.After(0.3, function()
                        if InCombatLockdown() then return end
                        local prefix = IsInRaid() and "raid" or "party"
                        local count = IsInRaid() and (GetNumGroupMembers() or 0) or math.max(0, (GetNumGroupMembers() or 0) - 1)
                        for i = 1, count do
                            local unit = prefix .. i
                            if UnitExists(unit) then SetRaidTarget(unit, 0) end
                        end
                        SetRaidTarget("player", 0)
                        if UnitExists("pet") then SetRaidTarget("pet", 0) end
                        wipe(iconAssignments)
                        playerIconSet = false
                        C_Timer.After(0.2, RefreshAllIcons)
                    end)
                else
                    -- Assign raid target icons (slightly deferred so units are fully available)
                    C_Timer.After(0.5, RefreshAllIcons)
                end
            end
        end
        return
    end

    if event == "UNIT_PET" then
        if not EnchantBroDB.enabled then return end
        local unit = ...
        if unit == "player" and UnitExists("pet") then
            C_Timer.After(0.5, function()
                if UnitExists("pet") then
                    ApplyRaidTarget("pet", PET_ICON)
                end
            end)
        end
        return
    end

    -- Party/whisper scanning for additional enchant requests from WO customers
    if event == "CHAT_MSG_PARTY" or event == "CHAT_MSG_PARTY_LEADER" or event == "CHAT_MSG_WHISPER" then
        if not EnchantBro.MatchMessage then return end

        local message, sender = ...
        local senderBase = sender:match("^([^-]+)") or sender

        -- Only scan messages from players who have a work order
        if not workOrders[senderBase] then return end

        -- Heartbeat: track last whisper from this customer (used by stale-WO pruner)
        if event == "CHAT_MSG_WHISPER" then
            workOrders[senderBase].lastWhisperFromCustomer = GetTime()
        end

        local msgLower = message:lower()

        -- Auto-link enchants when customer asks for links
        if IsLinkRequest(msgLower) then
            local wo = workOrders[senderBase]
            local hasUncompleted = false
            if wo then
                for _, e in ipairs(wo.enchants) do
                    if not e.completed then hasUncompleted = true break end
                end
            end
            if hasUncompleted then
                local name = senderBase
                C_Timer.After(1.0 + math.random() * 1.5, function()
                    EnchantBro.LinkEnchantsToCustomer(name)
                end)
                return
            end
        end

        local matches = EnchantBro.MatchMessage(msgLower, message)

        -- Skip indicator checks — customer is already in party, context is established
        -- But still reject negative indicators to avoid matching "I can do mongoose" from them
        if #matches > 0 and EnchantBro.HasNegative and EnchantBro.HasNegative(msgLower) then
            return
        end

        if #matches > 0 then
            local learnedNames = {}
            local unlearnedNames = {}
            for _, m in ipairs(matches) do
                if m.learned then
                    learnedNames[#learnedNames + 1] = m.enchantName
                else
                    unlearnedNames[#unlearnedNames + 1] = m.enchantName
                end
            end

            -- Add learned enchants to the work order
            if #learnedNames > 0 then
                EnchantBro.CreateWorkOrder(senderBase, learnedNames, event == "CHAT_MSG_WHISPER" and "whisper" or "party")
            end

            -- Auto-respond for unlearned enchants the customer asks about
            if #unlearnedNames > 0 and EnchantBro.RespondUnlearned then
                EnchantBro.RespondUnlearned(senderBase, unlearnedNames)
            end
        end
    end
end)

-- ============================================================================
-- Stale Work Order Pruner
-- ============================================================================
-- Drop work orders for customers who never joined our party and never
-- whispered us back within STALE_TIMEOUT seconds. Manual orders and orders
-- where a trade has been opened are exempt.

local STALE_TIMEOUT = 60
local PRUNE_INTERVAL = 15

C_Timer.NewTicker(PRUNE_INTERVAL, function()
    if not EnchantBroDB or not EnchantBroDB.enabled then return end
    local now = GetTime()
    local partyMembers = GetPartyMemberSet()
    for name, wo in pairs(workOrders) do
        local exempt = wo.tradeOpened
            or partyMembers[name]
            or (wo.enchants[1] and wo.enchants[1].source == "manual")
        if not exempt then
            local lastActivity = math.max(wo.created or 0, wo.lastWhisperFromCustomer or 0)
            if (now - lastActivity) > STALE_TIMEOUT then
                Print("|cff888888Pruned stale work order:|r " .. name)
                EnchantBro.RemoveWorkOrder(name)
            end
        end
    end
end)

-- ============================================================================
-- SecureActionButton Pool (created at load time, guaranteed out of combat)
-- ============================================================================

local POOL_SIZE = 8
local buttonPool = {}
local pendingButtonUpdates = {}
local pendingCastEnchant = nil
local pendingCastCustomer = nil

for i = 1, POOL_SIZE do
    local btn = CreateFrame("Button", "EnchantBroWOCastBtn" .. i, UIParent, "SecureActionButtonTemplate")
    btn:RegisterForClicks("AnyUp", "AnyDown")
    btn:SetAttribute("type", "macro")
    btn:SetAttribute("macrotext", "")
    btn:SetSize(45, 20)
    local btnText = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    btnText:SetAllPoints()
    btnText:SetText("Cast")
    btn.text = btnText
    -- Style it to look like a button
    local ntex = btn:CreateTexture()
    ntex:SetAllPoints()
    ntex:SetColorTexture(0.2, 0.2, 0.2, 0.8)
    btn:SetNormalTexture(ntex)
    btn.normalTex = ntex
    local htex = btn:CreateTexture()
    htex:SetAllPoints()
    htex:SetColorTexture(0.3, 0.3, 0.5, 0.8)
    btn:SetHighlightTexture(htex)
    -- Slot match glow (hidden by default)
    local glow = btn:CreateTexture(nil, "OVERLAY")
    glow:SetPoint("TOPLEFT", -2, 2)
    glow:SetPoint("BOTTOMRIGHT", 2, -2)
    glow:SetColorTexture(0.2, 0.8, 0.2, 0.4)
    glow:Hide()
    btn.slotGlow = glow
    -- When clicked, record which enchant is being cast so the tracker can pick it up
    -- (UNIT_SPELLCAST_SUCCEEDED only returns "Enchanting", not the specific enchant)
    btn:SetScript("PreClick", function(self)
        if self.enchantName then
            pendingCastEnchant = self.enchantName
            pendingCastCustomer = self.customer
            Debug("Cast button clicked: " .. self.enchantName)
        end
    end)
    btn:Hide()
    buttonPool[i] = btn
end

-- Get and consume the pending cast enchant (called by Tracker on "Enchanting" spell)
-- Note: pendingCastEnchant/pendingCastCustomer are declared earlier (before button pool)
function EnchantBro.GetPendingCast()
    local enchant = pendingCastEnchant
    pendingCastEnchant = nil
    pendingCastCustomer = nil
    return enchant
end

-- Update a secure button's macro attribute (combat-safe)
-- Uses FULL enchant name (e.g., "Enchant Boots - Major Healing") for /cast
local function UpdateButtonMacro(btn, fullEnchantName, customer)
    local macrotext = "/cast " .. fullEnchantName .. "\n/run TradeRecipientItem7ItemButton:Click()\n/click StaticPopup1Button1"
    if InCombatLockdown() then
        pendingButtonUpdates[btn] = macrotext
    else
        btn:SetAttribute("macrotext", macrotext)
    end
    -- Store enchant info on the button for the PreClick handler
    btn.enchantName = fullEnchantName
    btn.customer = customer
end

-- Flush pending attribute updates when combat ends
local combatFrame = CreateFrame("Frame")
combatFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
combatFrame:SetScript("OnEvent", function()
    for btn, macrotext in pairs(pendingButtonUpdates) do
        btn:SetAttribute("macrotext", macrotext)
    end
    wipe(pendingButtonUpdates)
    if EnchantBro.RefreshWorkOrderPanel then
        EnchantBro.RefreshWorkOrderPanel()
    end
end)

-- ============================================================================
-- Floating Panel UI
-- ============================================================================

local panel = nil
local panelRows = {}        -- reusable row frames
local panelSearchBox = nil
local panelCustomerLabel = nil

local function CreatePanelButton(parent, text, width, height, onClick)
    local btn = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    btn:SetSize(width, height)
    btn:SetText(text)
    btn:SetScript("OnClick", onClick)
    return btn
end

local function GetShortName(enchantName)
    return enchantName:match("^.-%-%s*(.+)$") or enchantName
end

-- Get sorted list of customer names for navigation
local function GetCustomerList()
    local list = {}
    for name in pairs(workOrders) do
        list[#list + 1] = name
    end
    table.sort(list)
    return list
end

local function CreatePanel()
    if panel then return panel end

    panel = CreateFrame("Frame", "EnchantBroWorkOrderPanel", UIParent, "BasicFrameTemplateWithInset")
    local savedSize = EnchantBroDB and EnchantBroDB.workOrderPanelSize
    if savedSize then
        panel:SetSize(savedSize[1], savedSize[2])
    else
        panel:SetSize(280, 430)
    end
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", panel.StartMoving)
    panel:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        -- Save position
        local point, _, relPoint, x, y = self:GetPoint()
        EnchantBroDB.workOrderPanelPos = { point, relPoint, x, y }
    end)
    panel:SetClampedToScreen(true)
    panel:EnableKeyboard(false)
    panel:SetResizable(true)

    -- Resize handle (bottom-right corner)
    local resizeBtn = CreateFrame("Button", nil, panel)
    resizeBtn:SetSize(16, 16)
    resizeBtn:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -2, 2)
    resizeBtn:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    resizeBtn:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    resizeBtn:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    resizeBtn:SetScript("OnMouseDown", function()
        panel:StartSizing("BOTTOMRIGHT")
    end)
    resizeBtn:SetScript("OnMouseUp", function()
        panel:StopMovingOrSizing()
        -- Clamp size manually (TBC Classic has no SetMinResize/SetMaxResize)
        local w, h = panel:GetSize()
        w = math.max(240, math.min(400, w))
        h = math.max(300, math.min(700, h))
        panel:SetSize(w, h)
        local point, _, relPoint, x, y = panel:GetPoint()
        EnchantBroDB.workOrderPanelPos = { point, relPoint, x, y }
        EnchantBroDB.workOrderPanelSize = { w, h }
        EnchantBro.RefreshWorkOrderPanel()
    end)

    -- Restore saved position or default to center
    if EnchantBroDB and EnchantBroDB.workOrderPanelPos then
        local pos = EnchantBroDB.workOrderPanelPos
        panel:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        panel:SetPoint("CENTER", UIParent, "CENTER", 200, 0)
    end

    panel.TitleText:SetText("Work Orders")

    -- Don't add to UISpecialFrames — we don't want Escape to close it
    -- tinsert(UISpecialFrames, "EnchantBroWorkOrderPanel")

    -- New customer: name input + button
    local newNameBox = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    newNameBox:SetSize(120, 18)
    newNameBox:SetPoint("TOPLEFT", panel, "TOPLEFT", 40, -32)
    newNameBox:SetAutoFocus(false)
    newNameBox:SetFontObject("GameFontHighlightSmall")
    newNameBox:Hide()

    local newBtn = CreatePanelButton(panel, "New", 35, 20, nil)
    newBtn:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -12, -32)

    local newConfirmBtn = CreatePanelButton(panel, "OK", 30, 18, nil)
    newConfirmBtn:SetPoint("LEFT", newNameBox, "RIGHT", 3, 0)
    newConfirmBtn:Hide()

    local newCancelBtn = CreatePanelButton(panel, "X", 22, 18, nil)
    newCancelBtn:SetPoint("LEFT", newConfirmBtn, "RIGHT", 2, 0)
    newCancelBtn:Hide()

    local function ShowNewCustomerInput()
        -- Pre-fill with current target name if it's a player
        local targetName = UnitIsPlayer("target") and UnitName("target") or ""
        newNameBox:SetText(targetName or "")
        newNameBox:Show()
        newNameBox:SetFocus()
        newConfirmBtn:Show()
        newCancelBtn:Show()
        -- If we have a target, auto-confirm immediately
        if targetName and targetName ~= "" then
            newNameBox:SetText(targetName)
            -- Select all so user can easily replace if wrong
            newNameBox:HighlightText()
        end
    end

    local function HideNewCustomerInput()
        newNameBox:Hide()
        newNameBox:ClearFocus()
        newConfirmBtn:Hide()
        newCancelBtn:Hide()
    end

    local function ConfirmNewCustomer()
        local name = newNameBox:GetText():trim()
        if name ~= "" then
            -- Capitalize first letter
            name = name:sub(1,1):upper() .. name:sub(2):lower()
            EnchantBro.CreateWorkOrder(name, {}, "manual")
            selectedCustomer = name
            EnchantBro.RefreshWorkOrderPanel()
        end
        HideNewCustomerInput()
    end

    newBtn:SetScript("OnClick", ShowNewCustomerInput)
    newConfirmBtn:SetScript("OnClick", ConfirmNewCustomer)
    newCancelBtn:SetScript("OnClick", HideNewCustomerInput)
    newNameBox:SetScript("OnEnterPressed", ConfirmNewCustomer)
    newNameBox:SetScript("OnEscapePressed", HideNewCustomerInput)

    -- Customer navigation header
    local prevBtn = CreatePanelButton(panel, "<", 22, 20, function()
        local list = GetCustomerList()
        if #list == 0 then return end
        local idx = 1
        for i, name in ipairs(list) do
            if name == selectedCustomer then idx = i break end
        end
        idx = idx - 1
        if idx < 1 then idx = #list end
        selectedCustomer = list[idx]
        EnchantBro.RefreshWorkOrderPanel()
    end)
    prevBtn:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -55)

    panelCustomerLabel = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    panelCustomerLabel:SetPoint("LEFT", prevBtn, "RIGHT", 5, 0)
    panelCustomerLabel:SetWidth(170)
    panelCustomerLabel:SetJustifyH("CENTER")

    local nextBtn = CreatePanelButton(panel, ">", 22, 20, function()
        local list = GetCustomerList()
        if #list == 0 then return end
        local idx = 1
        for i, name in ipairs(list) do
            if name == selectedCustomer then idx = i break end
        end
        idx = idx + 1
        if idx > #list then idx = 1 end
        selectedCustomer = list[idx]
        EnchantBro.RefreshWorkOrderPanel()
    end)
    nextBtn:SetPoint("LEFT", panelCustomerLabel, "RIGHT", 5, 0)

    -- Scroll area for enchant rows
    local scrollFrame = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -80)
    scrollFrame:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -30, 107)

    local scrollContent = CreateFrame("Frame", nil, scrollFrame)
    scrollContent:SetSize(225, 1)
    scrollFrame:SetScrollChild(scrollContent)
    panel.scrollContent = scrollContent

    -- Material summary area
    local matHeader = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    matHeader:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 12, 82)
    matHeader:SetText("|cffffcc00Materials Needed:|r")
    panel.matHeader = matHeader

    local matText = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    matText:SetPoint("TOPLEFT", matHeader, "BOTTOMLEFT", 0, -2)
    matText:SetPoint("RIGHT", panel, "RIGHT", -12, 0)
    matText:SetJustifyH("LEFT")
    matText:SetWordWrap(true)
    matText:SetMaxLines(3)
    panel.matText = matText

    -- Add enchant search box
    local searchBox = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    searchBox:SetSize(170, 18)
    searchBox:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 18, 10)
    searchBox:SetAutoFocus(false)
    searchBox:SetFontObject("GameFontHighlightSmall")
    searchBox:ClearFocus()

    -- Autocomplete dropdown
    local dropdown = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    dropdown:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    dropdown:SetBackdropColor(0.1, 0.1, 0.1, 0.95)
    dropdown:SetPoint("BOTTOMLEFT", searchBox, "TOPLEFT", -5, 0)
    dropdown:SetSize(250, 10)
    dropdown:SetFrameStrata("TOOLTIP")
    dropdown:Hide()
    panel.dropdown = dropdown

    local dropdownButtons = {}
    local MAX_DROPDOWN = 6
    local dropdownClickPending = false  -- flag to prevent hide-on-focus-lost from racing

    for i = 1, MAX_DROPDOWN do
        local dbtn = CreateFrame("Button", nil, dropdown)
        dbtn:SetSize(240, 16)
        dbtn:SetPoint("TOPLEFT", 5, -(i - 1) * 16 - 3)
        local label = dbtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetAllPoints()
        label:SetJustifyH("LEFT")
        dbtn.label = label
        local highlight = dbtn:CreateTexture(nil, "HIGHLIGHT")
        highlight:SetAllPoints()
        highlight:SetColorTexture(1, 1, 1, 0.15)
        dbtn:EnableMouse(true)
        dbtn:SetScript("OnMouseDown", function(self)
            dropdownClickPending = true
            -- Handle the add directly on mouse down to avoid race with focus-lost
            if not self.enchantName then return end
            if not selectedCustomer then
                Print("No work order active. A customer must join your party first.")
                return
            end
            EnchantBro.AddManualEnchantToWorkOrder(selectedCustomer, self.enchantName)
            searchBox:SetText("")
            searchBox:ClearFocus()
            dropdown:Hide()
            dropdownClickPending = false
        end)
        dropdownButtons[i] = dbtn
    end

    searchBox:SetScript("OnTextChanged", function(self)
        local text = self:GetText():lower():trim()
        if text == "" or not EnchantBroDB or not EnchantBroDB.enchants then
            dropdown:Hide()
            return
        end

        local results = {}
        for enchantName, data in pairs(EnchantBroDB.enchants) do
            if data.enabled then
                local short = GetShortName(enchantName):lower()
                if short:find(text, 1, true) or enchantName:lower():find(text, 1, true) then
                    results[#results + 1] = enchantName
                end
                -- Also check nickname
                if data.nickname and data.nickname:lower():find(text, 1, true) then
                    results[#results + 1] = enchantName
                end
            end
        end

        -- Dedup
        local seen = {}
        local unique = {}
        for _, name in ipairs(results) do
            if not seen[name] then
                seen[name] = true
                unique[#unique + 1] = name
            end
        end
        results = unique

        table.sort(results, function(a, b) return #a < #b end)

        if #results == 0 then
            dropdown:Hide()
            return
        end

        local shown = math.min(#results, MAX_DROPDOWN)
        for i = 1, MAX_DROPDOWN do
            if i <= shown then
                dropdownButtons[i].enchantName = results[i]
                dropdownButtons[i].label:SetText(results[i])
                dropdownButtons[i]:Show()
            else
                dropdownButtons[i]:Hide()
            end
        end
        dropdown:SetHeight(shown * 16 + 6)
        dropdown:Show()
    end)

    searchBox:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
        dropdown:Hide()
    end)

    searchBox:SetScript("OnEditFocusLost", function()
        C_Timer.After(0.2, function()
            if not dropdownClickPending then
                dropdown:Hide()
            end
            dropdownClickPending = false
        end)
    end)

    panelSearchBox = searchBox

    local addLabel = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    addLabel:SetPoint("RIGHT", searchBox, "LEFT", -3, 0)
    addLabel:SetText("+")

    -- Remove customer button
    local removeBtn = CreatePanelButton(panel, "Remove", 60, 18, function()
        if selectedCustomer then
            EnchantBro.RemoveWorkOrder(selectedCustomer)
        end
    end)
    removeBtn:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -12, 32)

    -- Clear all work orders button
    local clearAllBtn = CreatePanelButton(panel, "Clear All", 60, 18, function()
        for name in pairs(workOrders) do
            workOrders[name] = nil
        end
        selectedCustomer = nil
        EnchantBro.RefreshWorkOrderPanel()
        Print("|cffffcc00All work orders cleared.|r")
    end)
    clearAllBtn:SetPoint("RIGHT", removeBtn, "LEFT", -4, 0)

    -- Thank customer button (hidden until first trade opens)
    local thankBtn = CreatePanelButton(panel, "Thank", 55, 18, function()
        if selectedCustomer and EnchantBro.ThankCustomer then
            EnchantBro.ThankCustomer(selectedCustomer)
        end
    end)
    thankBtn:SetPoint("RIGHT", clearAllBtn, "LEFT", -4, 0)
    thankBtn:Hide()
    panel.thankBtn = thankBtn

    -- Link enchants button: whisper clickable enchant links to the customer
    local linkBtn = CreatePanelButton(panel, "Link", 40, 18, function()
        if selectedCustomer then
            EnchantBro.LinkEnchantsToCustomer(selectedCustomer)
        end
    end)
    linkBtn:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 12, 32)
    panel.linkBtn = linkBtn

    -- Invite button: party-invite the selected customer
    local inviteBtn = CreatePanelButton(panel, "Invite", 50, 18, function()
        if not selectedCustomer then return end
        local fn = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
        if fn then fn(selectedCustomer) end
    end)
    inviteBtn:SetPoint("LEFT", linkBtn, "RIGHT", 4, 0)
    panel.inviteBtn = inviteBtn

    -- Whisper button: open chat prefilled with /w to the selected customer
    local whisperBtn = CreatePanelButton(panel, "Whisper", 60, 18, function()
        if selectedCustomer and ChatFrame_SendTell then
            ChatFrame_SendTell(selectedCustomer)
        end
    end)
    whisperBtn:SetPoint("LEFT", inviteBtn, "RIGHT", 4, 0)
    panel.whisperBtn = whisperBtn

    -- Trade button: initiate trade with the selected customer
    local tradeBtn = CreatePanelButton(panel, "Trade", 50, 18, function()
        if not selectedCustomer then return end
        local unit = FindUnitByName(selectedCustomer)
        InitiateTrade(unit or selectedCustomer)
    end)
    tradeBtn:SetPoint("LEFT", whisperBtn, "RIGHT", 4, 0)
    panel.tradeBtn = tradeBtn

    panel:Hide()
    return panel
end

-- Refresh the panel contents
function EnchantBro.RefreshWorkOrderPanel()
    if not panel or not panel:IsShown() then return end
    if not panelCustomerLabel or not panel.scrollContent then return end

    local scrollContent = panel.scrollContent

    -- Hide all existing rows and detach pool buttons
    for _, row in ipairs(panelRows) do
        if row.castBtn then
            row.castBtn:Hide()
            row.castBtn:ClearAllPoints()
            row.castBtn = nil
        end
        row:Hide()
    end
    for j = 1, POOL_SIZE do
        buttonPool[j]:Hide()
        buttonPool[j]:ClearAllPoints()
        if buttonPool[j].slotGlow then buttonPool[j].slotGlow:Hide() end
        buttonPool[j].normalTex:SetColorTexture(0.2, 0.2, 0.2, 0.8)
        buttonPool[j].text:SetTextColor(1, 1, 1)
    end

    -- Update customer label
    local list = GetCustomerList()
    if #list == 0 then
        panelCustomerLabel:SetText("|cff888888No work orders|r")
        panel.matHeader:Hide()
        panel.matText:SetText("")
        if panel.thankBtn then panel.thankBtn:Hide() end
        if panel.linkBtn then panel.linkBtn:Hide() end
        if panel.inviteBtn then panel.inviteBtn:Hide() end
        if panel.whisperBtn then panel.whisperBtn:Hide() end
        if panel.tradeBtn then panel.tradeBtn:Hide() end
        return
    end

    -- Ensure selectedCustomer is valid
    if not selectedCustomer or not workOrders[selectedCustomer] then
        selectedCustomer = list[1]
    end

    -- Find position for counter
    local idx = 1
    for i, name in ipairs(list) do
        if name == selectedCustomer then idx = i break end
    end
    local iconText = EnchantBro.GetPlayerIconText(selectedCustomer) or ""
    if iconText ~= "" then iconText = iconText .. " " end
    panelCustomerLabel:SetText(iconText .. "|cff00ff00" .. selectedCustomer .. "|r (" .. idx .. "/" .. #list .. ")")

    local wo = workOrders[selectedCustomer]
    if not wo then return end

    -- Show Thank button only after a trade has been opened with this customer
    if panel.thankBtn then
        if wo.tradeOpened then
            panel.thankBtn:Show()
        else
            panel.thankBtn:Hide()
        end
    end

    -- Show Link button when there are uncompleted enchants
    if panel.linkBtn then
        local hasUncompleted = false
        for _, e in ipairs(wo.enchants) do
            if not e.completed then hasUncompleted = true break end
        end
        if hasUncompleted then
            panel.linkBtn:Show()
        else
            panel.linkBtn:Hide()
        end
    end

    -- Invite + Whisper buttons are visible whenever a customer is selected
    if panel.inviteBtn then panel.inviteBtn:Show() end
    if panel.whisperBtn then panel.whisperBtn:Show() end
    if panel.tradeBtn then panel.tradeBtn:Show() end

    local yOffset = 0
    local poolIdx = 0

    for i, enchant in ipairs(wo.enchants) do
        -- Reuse or create row frame
        if not panelRows[i] then
            panelRows[i] = CreateFrame("Frame", nil, scrollContent)
            panelRows[i]:SetSize(225, 24)

            -- Completion checkbox
            local cb = CreateFrame("CheckButton", nil, panelRows[i], "UICheckButtonTemplate")
            cb:SetSize(20, 20)
            cb:SetPoint("LEFT", 0, 0)
            panelRows[i].checkbox = cb

            -- Enchant name label
            local label = panelRows[i]:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            label:SetPoint("LEFT", cb, "RIGHT", 2, 0)
            label:SetWidth(170)
            label:SetJustifyH("LEFT")
            label:SetWordWrap(false)
            panelRows[i].label = label

            -- Cast button (SecureActionButton from pool)
            -- Will be assigned in refresh
            panelRows[i].castBtn = nil

            -- Remove button
            local removeBtn = CreatePanelButton(panelRows[i], "X", 18, 18, nil)
            removeBtn:SetPoint("RIGHT", panelRows[i], "RIGHT", 0, 0)
            panelRows[i].removeBtn = removeBtn
        end

        local row = panelRows[i]
        row:SetParent(scrollContent)
        row:SetPoint("TOPLEFT", 0, yOffset)
        row:Show()

        -- Configure checkbox
        row.checkbox:SetChecked(enchant.completed)
        row.checkbox:SetScript("OnClick", function(self)
            enchant.completed = self:GetChecked()
            EnchantBro.RefreshWorkOrderPanel()
        end)

        -- Configure label with full enchant name
        if enchant.completed then
            row.label:SetText("|cff888888" .. enchant.name .. "|r")
        else
            row.label:SetText(enchant.name)
        end

        -- Tooltip + shift-click on the label itself
        local enchantNameForClick = enchant.name
        row.label:EnableMouse(true)
        row.label:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(enchant.name, 1, 1, 1)
            local mats = EnchantBro.ENCHANT_MATERIALS and EnchantBro.ENCHANT_MATERIALS[enchant.name]
            if mats then
                GameTooltip:AddLine(" ")
                for _, mat in ipairs(mats) do
                    GameTooltip:AddLine(mat.name .. " x" .. mat.count, 0.8, 0.8, 0.8)
                end
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine("Shift-click to link enchant in chat", 0.5, 0.8, 1)
            end
            GameTooltip:Show()
        end)
        row.label:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        row.label:SetScript("OnMouseUp", function(self, button)
            if button == "LeftButton" and IsShiftKeyDown() then
                local text = GetEnchantLink(enchantNameForClick)
                local editBox = ChatFrame1EditBox or (SELECTED_CHAT_FRAME and SELECTED_CHAT_FRAME.editBox)
                if editBox and editBox:IsShown() then
                    editBox:Insert(text)
                else
                    ChatFrame_OpenChat(text)
                end
            end
        end)

        -- Assign cast button from pool (if not completed)
        -- IMPORTANT: SecureActionButtons must be parented to the panel directly,
        -- NOT inside the ScrollFrame, or they won't receive clicks.
        if row.castBtn then
            row.castBtn:Hide()
            row.castBtn:ClearAllPoints()
            row.castBtn = nil
        end

        if not enchant.completed then
            poolIdx = poolIdx + 1
            if poolIdx <= POOL_SIZE then
                local castBtn = buttonPool[poolIdx]
                UpdateButtonMacro(castBtn, enchant.name, selectedCustomer)
                -- Parent to panel (not scroll content) so secure clicks work
                castBtn:SetParent(panel)
                castBtn:SetFrameStrata("HIGH")
                castBtn:SetFrameLevel(panel:GetFrameLevel() + 10)
                castBtn:RegisterForClicks("AnyUp", "AnyDown")
                castBtn:ClearAllPoints()
                -- Position at absolute offset from panel top, matching the row
                -- scrollFrame starts at -80 from panel top, each row is 26px tall
                castBtn:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -55, -82 + yOffset)
                castBtn:EnableMouse(true)

                if InCombatLockdown() then
                    castBtn:Disable()
                else
                    castBtn:Enable()
                end

                -- Highlight if enchant slot matches a traded item
                local tradeSlots = EnchantBro.GetTradeSlots and EnchantBro.GetTradeSlots() or {}
                local enchantSlot = GetEnchantSlot(enchant.name)
                if enchantSlot and tradeSlots[enchantSlot] then
                    castBtn.normalTex:SetColorTexture(0.1, 0.5, 0.1, 0.9)
                    castBtn.text:SetTextColor(1, 1, 0)
                    if castBtn.slotGlow then castBtn.slotGlow:Show() end
                else
                    castBtn.normalTex:SetColorTexture(0.2, 0.2, 0.2, 0.8)
                    castBtn.text:SetTextColor(1, 1, 1)
                    if castBtn.slotGlow then castBtn.slotGlow:Hide() end
                end

                -- Debug: verify macrotext is set
                Debug("Cast btn " .. poolIdx .. ": " .. (castBtn:GetAttribute("macrotext") or "NIL"))

                castBtn:Show()
                row.castBtn = castBtn
            end
        end

        -- Remove button
        local enchantName = enchant.name
        local customer = selectedCustomer
        row.removeBtn:SetScript("OnClick", function()
            EnchantBro.RemoveEnchantFromWorkOrder(customer, enchantName)
        end)

        yOffset = yOffset - 26
    end

    scrollContent:SetHeight(math.max(1, math.abs(yOffset)))

    -- Material summary: aggregate uncompleted enchant mats
    panel.matHeader:Show()
    local matTotals = {}
    local matOrder = {}
    for _, enchant in ipairs(wo.enchants) do
        if not enchant.completed then
            local mats = EnchantBro.ENCHANT_MATERIALS and EnchantBro.ENCHANT_MATERIALS[enchant.name]
            if mats then
                for _, mat in ipairs(mats) do
                    if not matTotals[mat.name] then
                        matTotals[mat.name] = 0
                        matOrder[#matOrder + 1] = mat.name
                    end
                    matTotals[mat.name] = matTotals[mat.name] + mat.count
                end
            end
        end
    end

    if #matOrder > 0 then
        local parts = {}
        for _, name in ipairs(matOrder) do
            parts[#parts + 1] = name .. " x" .. matTotals[name]
        end
        panel.matText:SetText(table.concat(parts, ", "))
    else
        panel.matText:SetText("|cff888888None|r")
    end
end

function EnchantBro.ToggleWorkOrderPanel()
    if not panel then
        CreatePanel()
    end
    if panel:IsShown() then
        panel:Hide()
    else
        panel:Show()
        EnchantBro.RefreshWorkOrderPanel()
    end
end

function EnchantBro.ShowWorkOrderPanel()
    if not panel then
        CreatePanel()
    end
    panel:Show()
    EnchantBro.RefreshWorkOrderPanel()
end

Debug("WorkOrder module loaded")
