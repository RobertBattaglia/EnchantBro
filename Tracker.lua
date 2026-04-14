-- EnchantBro: Stats tracking, enchant completion detection, and tip tracking

local Debug = EnchantBro.Debug
local Print = EnchantBro.Print

-- ============================================================================
-- Match stats recording (called from Matcher on every match)
-- ============================================================================
function EnchantBro.RecordMatch(enchantName)
    local stats = EnchantBroDB.stats
    if not stats then return end

    stats.matchesByEnchant[enchantName] = (stats.matchesByEnchant[enchantName] or 0) + 1

    local day = date("%Y-%m-%d")
    stats.matchesByDay[day] = (stats.matchesByDay[day] or 0) + 1

    local hour = tonumber(date("%H"))
    stats.matchesByHour[hour] = (stats.matchesByHour[hour] or 0) + 1
end

-- ============================================================================
-- Enchant completion + tip tracking
-- ============================================================================

-- State
local currentTradeTarget = nil
local lastTradeTarget = nil     -- persists after trade close for re-trade detection
local tradeEnchants = {}        -- list of enchant names cast during this trade
local lastSnapshotTip = 0       -- snapshot of target's gold, updated live during trade
local tradeRecorded = false     -- prevent double-recording from multiple events
local lastSnapshotItemsReceived = {}  -- items from target in current trade window
local lastSnapshotItemsGiven = {}     -- items from player in current trade window
-- Accumulated items across multiple trades with the same player
-- Keyed by player name -> { received = { {name, count}, ... }, given = { {name, count}, ... } }
local pendingMats = {}

-- Equip location -> enchant slot prefix mapping (for cast button highlighting)
local EQUIP_TO_ENCHANT_SLOT = {
    INVTYPE_WEAPON = "Weapon",
    INVTYPE_WEAPONMAINHAND = "Weapon",
    INVTYPE_WEAPONOFFHAND = "Weapon",
    INVTYPE_2HWEAPON = "Weapon",  -- treat 2H same as Weapon
    INVTYPE_RANGED = "Weapon",
    INVTYPE_CHEST = "Chest",
    INVTYPE_ROBE = "Chest",
    INVTYPE_WRIST = "Bracer",
    INVTYPE_HAND = "Gloves",
    INVTYPE_FEET = "Boots",
    INVTYPE_CLOAK = "Cloak",
    INVTYPE_SHIELD = "Shield",
    INVTYPE_HOLDABLE = "Shield",   -- off-hand items, close enough
    INVTYPE_FINGER = "Ring",
}
local currentTradeSlots = {}  -- set of enchant slot prefixes in current trade

-- Format copper amount to gold string
local function FormatMoney(copper)
    if not copper or copper == 0 then return "0g" end
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local cop = copper % 100
    if gold > 0 then
        return string.format("%dg %ds %dc", gold, silver, cop)
    elseif silver > 0 then
        return string.format("%ds %dc", silver, cop)
    else
        return string.format("%dc", cop)
    end
end

EnchantBro.FormatMoney = FormatMoney

-- Snapshot the trade money (called frequently to always have latest value)
local function SnapshotTradeMoney()
    if GetTargetTradeMoney then
        local money = GetTargetTradeMoney()
        if money and money > 0 then
            lastSnapshotTip = money
            Debug("Tip snapshot: " .. FormatMoney(money))
        end
    end
end

-- Scan trade window items for equip slots (cast button highlighting)
-- GetItemInfo can return nil for uncached items; retries after a short delay
local pendingSlotRetry = false
local function ScanTradeItemSlots()
    wipe(currentTradeSlots)
    if not GetTradeTargetItemLink then return end
    local needsRetry = false
    for slot = 1, 7 do
        local link = GetTradeTargetItemLink(slot)
        if link then
            local _, _, _, _, _, _, _, _, equipLoc = GetItemInfo(link)
            if equipLoc and equipLoc ~= "" then
                local enchantSlot = EQUIP_TO_ENCHANT_SLOT[equipLoc]
                if enchantSlot then
                    currentTradeSlots[enchantSlot] = true
                end
            else
                -- GetItemInfo returned nil — item not cached yet
                needsRetry = true
            end
        end
    end
    -- Notify work order panel to refresh highlights
    if EnchantBro.RefreshWorkOrderPanel then
        EnchantBro.RefreshWorkOrderPanel()
    end
    -- Retry once after a short delay for uncached items
    if needsRetry and not pendingSlotRetry then
        pendingSlotRetry = true
        C_Timer.After(0.5, function()
            pendingSlotRetry = false
            ScanTradeItemSlots()
        end)
    end
end

-- Snapshot items in trade window (slots 1-6, skip 7 which is enchant-only slot)
local function SnapshotTradeItems()
    wipe(lastSnapshotItemsReceived)
    wipe(lastSnapshotItemsGiven)

    if GetTradeTargetItemInfo then
        for slot = 1, 6 do
            local name, _, quantity = GetTradeTargetItemInfo(slot)
            if name then
                local count = quantity or 1
                lastSnapshotItemsReceived[#lastSnapshotItemsReceived + 1] = { name = name, count = count }
                Debug("Trade item received: " .. name .. " x" .. count)
            end
        end
    end

    if GetTradePlayerItemInfo then
        for slot = 1, 6 do
            local name, _, quantity = GetTradePlayerItemInfo(slot)
            if name then
                local count = quantity or 1
                lastSnapshotItemsGiven[#lastSnapshotItemsGiven + 1] = { name = name, count = count }
                Debug("Trade item given: " .. name .. " x" .. count)
            end
        end
    end
end

-- Flush current trade snapshot into the pending accumulator for the target
local function AccumulateTradeItems(target)
    if not target then return end
    if not pendingMats[target] then
        pendingMats[target] = { received = {}, given = {} }
    end
    for _, item in ipairs(lastSnapshotItemsReceived) do
        pendingMats[target].received[#pendingMats[target].received + 1] = { name = item.name, count = item.count }
    end
    for _, item in ipairs(lastSnapshotItemsGiven) do
        pendingMats[target].given[#pendingMats[target].given + 1] = { name = item.name, count = item.count }
    end
    if #lastSnapshotItemsReceived > 0 or #lastSnapshotItemsGiven > 0 then
        Debug("Accumulated items for " .. target .. ": +" .. #lastSnapshotItemsReceived .. " received, +" .. #lastSnapshotItemsGiven .. " given")
    end
end

-- Track when we cast an enchant spell (may happen multiple times per trade)
-- In TBC Classic, UNIT_SPELLCAST_SUCCEEDED returns "Enchanting" for all enchants,
-- so we also check the WorkOrder pending cast for the specific enchant name.
local function OnSpellCast(spellName)
    if not EnchantBroDB or not EnchantBroDB.enchants then return end
    if not spellName then return end

    -- TBC Classic: spell name is "Enchanting" for all enchants
    -- Check if WorkOrder has a pending cast that tells us which specific enchant
    if spellName == "Enchanting" then
        local pendingEnchant = EnchantBro.GetPendingCast and EnchantBro.GetPendingCast()
        if pendingEnchant then
            tradeEnchants[#tradeEnchants + 1] = pendingEnchant
            tradeRecorded = false
            Debug("Enchant cast (from Cast button): " .. pendingEnchant)
            if EnchantBro.OnWorkOrderSpellCast then EnchantBro.OnWorkOrderSpellCast(pendingEnchant) end
            return
        end
        -- "Enchanting" with no pending cast — we know an enchant was cast but not which one
        Debug("Enchant cast detected but can't determine which enchant (TBC limitation)")
        tradeRecorded = false
        if EnchantBro.OnWorkOrderSpellCast then EnchantBro.OnWorkOrderSpellCast("Enchanting") end
        return
    end

    local spellLower = spellName:lower()

    for enchantName in pairs(EnchantBroDB.enchants) do
        -- Exact match
        if enchantName == spellName then
            tradeEnchants[#tradeEnchants + 1] = enchantName
            tradeRecorded = false
            Debug("Enchant cast (exact): " .. enchantName)
            if EnchantBro.OnWorkOrderSpellCast then EnchantBro.OnWorkOrderSpellCast(enchantName) end
            return
        end

        -- Spell name matches the part after the dash
        local afterDash = enchantName:match("^.-%-%s*(.+)$")
        if afterDash and afterDash == spellName then
            tradeEnchants[#tradeEnchants + 1] = enchantName
            tradeRecorded = false
            Debug("Enchant cast (after-dash): " .. enchantName)
            if EnchantBro.OnWorkOrderSpellCast then EnchantBro.OnWorkOrderSpellCast(enchantName) end
            return
        end

        -- Loose: spell name is contained in enchant name or vice versa
        if afterDash and (spellLower:find(afterDash:lower(), 1, true) or afterDash:lower():find(spellLower, 1, true)) then
            tradeEnchants[#tradeEnchants + 1] = enchantName
            tradeRecorded = false
            Debug("Enchant cast (partial): " .. spellName .. " -> " .. enchantName)
            if EnchantBro.OnWorkOrderSpellCast then EnchantBro.OnWorkOrderSpellCast(enchantName) end
            return
        end
    end

    Debug("Spell cast not matched to any enchant: " .. spellName)
end

-- Record completed enchant(s) with tip and traded items as one entry
local function RecordCompletion(target, enchantNames, tipCopper, itemsReceived, itemsGiven)
    if not EnchantBroDB.completions then EnchantBroDB.completions = {} end

    -- Build display name: "Mongoose + Exceptional Stats" or just "Mongoose"
    local displayParts = {}
    for _, name in ipairs(enchantNames) do
        local short = name:match("^.-%-%s*(.+)$") or name
        displayParts[#displayParts + 1] = short
    end
    local enchantDisplay = table.concat(displayParts, " + ")

    table.insert(EnchantBroDB.completions, 1, {
        time = time(),
        enchant = enchantDisplay,
        enchants = enchantNames,
        count = #enchantNames,
        target = target,
        tip = tipCopper or 0,
        itemsReceived = itemsReceived or {},
        itemsGiven = itemsGiven or {},
    })

    EnchantBroDB.totalTips = (EnchantBroDB.totalTips or 0) + (tipCopper or 0)

    -- Update persistent per-enchant tip aggregates
    if not EnchantBroDB.tipsByEnchant then EnchantBroDB.tipsByEnchant = {} end
    local tipPer = (tipCopper or 0) / #enchantNames
    for _, name in ipairs(enchantNames) do
        if not EnchantBroDB.tipsByEnchant[name] then
            EnchantBroDB.tipsByEnchant[name] = { total = 0, count = 0 }
        end
        EnchantBroDB.tipsByEnchant[name].total = EnchantBroDB.tipsByEnchant[name].total + tipPer
        EnchantBroDB.tipsByEnchant[name].count = EnchantBroDB.tipsByEnchant[name].count + 1
    end

    -- Track in current session
    if EnchantBro.RecordSessionCompletion then
        EnchantBro.RecordSessionCompletion(tipCopper)
    end

    while #EnchantBroDB.completions > EnchantBro.MAX_COMPLETIONS do
        table.remove(EnchantBroDB.completions)
    end

    local tipStr = tipCopper and tipCopper > 0 and (" | Tip: " .. FormatMoney(tipCopper)) or ""
    local countStr = #enchantNames > 1 and (" (" .. #enchantNames .. " enchants)") or ""
    Print("|cff00ff00Completed:|r " .. enchantDisplay .. " for " .. target .. countStr .. tipStr)

    -- Print items received
    if itemsReceived and #itemsReceived > 0 then
        local parts = {}
        for _, item in ipairs(itemsReceived) do
            parts[#parts + 1] = item.name .. " x" .. item.count
        end
        Print("|cffaaaaaa  Received:|r " .. table.concat(parts, ", "))
    end
end

-- Try to finalize a trade completion
local function TryRecordTrade()
    if tradeRecorded then return end
    if #tradeEnchants == 0 then return end

    tradeRecorded = true
    local target = currentTradeTarget or "Unknown"
    local tip = lastSnapshotTip

    -- Flush current trade items into accumulator before recording
    AccumulateTradeItems(target)

    -- Copy the list since we're about to clear it
    local enchants = {}
    for _, name in ipairs(tradeEnchants) do
        enchants[#enchants + 1] = name
    end

    -- Pull all accumulated items for this player
    local accumulated = pendingMats[target]
    local received = accumulated and accumulated.received or {}
    local given = accumulated and accumulated.given or {}

    RecordCompletion(target, enchants, tip, received, given)

    -- Reset: clear enchants, tip, snapshots, AND the accumulated mats for this player
    wipe(tradeEnchants)
    lastSnapshotTip = 0
    wipe(lastSnapshotItemsReceived)
    wipe(lastSnapshotItemsGiven)
    pendingMats[target] = nil
end

-- Event frame
local tracker = CreateFrame("Frame")
tracker:RegisterEvent("TRADE_SHOW")
tracker:RegisterEvent("TRADE_CLOSED")
tracker:RegisterEvent("TRADE_MONEY_CHANGED")
tracker:RegisterEvent("TRADE_ACCEPT_UPDATE")
tracker:RegisterEvent("TRADE_REQUEST_CANCEL")
tracker:RegisterEvent("TRADE_PLAYER_ITEM_CHANGED")
tracker:RegisterEvent("TRADE_TARGET_ITEM_CHANGED")
tracker:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
tracker:RegisterEvent("UI_INFO_MESSAGE")

tracker:SetScript("OnEvent", function(self, event, ...)
    if event == "TRADE_SHOW" then
        local newTarget = UnitName("NPC") or UnitName("target")
        -- Clear stale enchants if the customer changed (prevents bleed-through)
        -- but preserve across re-trades with the same customer (multi-enchant orders)
        -- Compare against lastTradeTarget since currentTradeTarget is nil'd on close
        if newTarget ~= lastTradeTarget then
            wipe(tradeEnchants)
            Debug("New customer — cleared stale tradeEnchants")
        end
        currentTradeTarget = newTarget
        lastTradeTarget = newTarget
        lastSnapshotTip = 0
        tradeRecorded = false
        wipe(lastSnapshotItemsReceived)
        wipe(lastSnapshotItemsGiven)
        wipe(currentTradeSlots)
        -- pendingMats still accumulate across trades (same customer re-trading mats)
        Debug("Trade opened with: " .. (currentTradeTarget or "unknown"))

        -- Auto-open work order panel for this customer
        if currentTradeTarget and EnchantBroDB.enabled then
            if not EnchantBro.GetWorkOrder(currentTradeTarget) then
                EnchantBro.CreateWorkOrder(currentTradeTarget, {}, "manual")
            end
            EnchantBro.SetSelectedCustomer(currentTradeTarget)
            if EnchantBro.MarkTradeOpened then
                EnchantBro.MarkTradeOpened(currentTradeTarget)
            end
            if EnchantBro.ShowWorkOrderPanel then
                EnchantBro.ShowWorkOrderPanel()
            end
        end

    elseif event == "TRADE_MONEY_CHANGED" then
        SnapshotTradeMoney()

    elseif event == "TRADE_PLAYER_ITEM_CHANGED" or event == "TRADE_TARGET_ITEM_CHANGED" then
        -- Snapshot while trade window is open and APIs are reliable
        SnapshotTradeItems()
        SnapshotTradeMoney()
        ScanTradeItemSlots()

    elseif event == "TRADE_ACCEPT_UPDATE" then
        -- Don't re-snapshot here — trade window may be closing
        -- Just use whatever we last captured from item/money change events
        SnapshotTradeMoney()
        local playerAccepted, targetAccepted = ...
        if playerAccepted == 1 and targetAccepted == 1 then
            if not tradeRecorded then
                if #tradeEnchants > 0 then
                    TryRecordTrade()
                else
                    tradeRecorded = true
                    AccumulateTradeItems(currentTradeTarget)
                    Debug("Accumulated " .. #lastSnapshotItemsReceived .. " items from non-enchant trade")
                    wipe(lastSnapshotItemsReceived)
                    wipe(lastSnapshotItemsGiven)
                end
            end
        end

    elseif event == "UI_INFO_MESSAGE" then
        local _, msg = ...
        if msg and msg:find("Trade complete") then
            if not tradeRecorded then
                if #tradeEnchants > 0 then
                    TryRecordTrade()
                else
                    tradeRecorded = true
                    AccumulateTradeItems(currentTradeTarget)
                    Debug("Accumulated " .. #lastSnapshotItemsReceived .. " items from non-enchant trade (UI_INFO)")
                    wipe(lastSnapshotItemsReceived)
                    wipe(lastSnapshotItemsGiven)
                end
            end
        end

    elseif event == "TRADE_CLOSED" then
        -- Small delay: trade complete events may fire just after close
        C_Timer.After(0.1, function()
            currentTradeTarget = nil
        end)

    elseif event == "TRADE_REQUEST_CANCEL" then
        -- Don't clear pendingMats — customer may re-trade
        currentTradeTarget = nil
        lastSnapshotTip = 0
        wipe(lastSnapshotItemsReceived)
        wipe(lastSnapshotItemsGiven)

    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        local unit, _, spellID = ...
        if unit == "player" then
            local spellName = GetSpellInfo(spellID)
            if spellName then
                OnSpellCast(spellName)
            end
        end
    end
end)

-- Expose current trade target for WorkOrder system
function EnchantBro.GetTradeTarget()
    return currentTradeTarget
end

-- Expose live tip snapshot for Thank feature
function EnchantBro.GetLiveTip()
    return lastSnapshotTip or 0
end

-- Expose current trade item slots for cast button highlighting
function EnchantBro.GetTradeSlots()
    return currentTradeSlots
end

-- Manual completion: /eb done [tip in gold]
function EnchantBro.ManualComplete(enchantName, tipGold)
    local tipCopper = (tipGold or 0) * 10000
    local enchants = #tradeEnchants > 0 and tradeEnchants or { enchantName or "Unknown" }
    RecordCompletion(currentTradeTarget or "Unknown", enchants, tipCopper)
end
