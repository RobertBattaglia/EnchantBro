-- EnchantBro: Auto-respond action (invite is inline in Matcher.lua for speed)

local Debug = EnchantBro.Debug
local Print = EnchantBro.Print

-- Strip server name from "Player-Server" format
local function StripRealm(name)
    if not name then return name end
    return name:match("^([^-]+)") or name
end

-- Format response message with variable substitution
local function FormatResponse(template, enchantName, playerName)
    local friendly = (enchantName:match("^.-%-%s*(.+)$") or enchantName):lower()
    local nickname = friendly
    local data = EnchantBroDB.enchants[enchantName]
    if data and data.nickname and data.nickname ~= "" then
        nickname = data.nickname
    end
    local result = template
    result = result:gsub("%%enchant%%", friendly)
    result = result:gsub("%%nickname%%", nickname)
    result = result:gsub("%%player%%", playerName or "")
    return result
end

-- Pick a random template from semicolon-separated list
local function PickTemplate(templateStr)
    local templates = {}
    for part in templateStr:gmatch("[^;]+") do
        part = part:match("^%s*(.-)%s*$")  -- trim whitespace
        if part ~= "" then
            templates[#templates + 1] = part
        end
    end
    if #templates == 0 then return templateStr end
    return templates[math.random(#templates)]
end

-- Delayed whisper to look human
function EnchantBro.OnRespond(sender, enchantName)
    local minDelay = EnchantBroDB.respondDelayMin or 2.0
    local maxDelay = EnchantBroDB.respondDelayMax or 5.0
    local delay = minDelay + math.random() * (maxDelay - minDelay)

    local name = StripRealm(sender)
    local template = PickTemplate(EnchantBroDB.responseTemplate)
    local message = FormatResponse(template, enchantName, name)

    Debug(string.format("Will whisper %s in %.1fs: %s", name, delay, message))

    C_Timer.After(delay, function()
        SendChatMessage(message, "WHISPER", nil, name)
        Print("|cff00ff00Whispered|r " .. name .. ": " .. message)
    end)
end

-- ============================================================================
-- Unlearned Enchant Response: politely tell customer we don't have it
-- ============================================================================

local UNLEARNED_RESPONSES = {
    "sorry don't have that one :(",
    "no :( never lucky",
    "I wish, haven't gotten that recipe yet",
    "don't have that one unfortunately",
    "nah sorry, don't have that one yet",
}

local unlearnedResponseCooldowns = {}  -- playerName -> GetTime()

function EnchantBro.RespondUnlearned(playerName, enchantNames)
    if not playerName then return end

    -- Per-player cooldown (30s) to avoid spamming
    local now = GetTime()
    if unlearnedResponseCooldowns[playerName] and (now - unlearnedResponseCooldowns[playerName]) < 30 then
        return
    end
    unlearnedResponseCooldowns[playerName] = now

    local name = StripRealm(playerName)
    local response = UNLEARNED_RESPONSES[math.random(#UNLEARNED_RESPONSES)]

    -- Small delay to look natural
    local delay = 1.0 + math.random() * 2.0
    C_Timer.After(delay, function()
        SendChatMessage(response, "WHISPER", nil, name)
        local enchantList = table.concat(enchantNames, ", ")
        Print("|cffff8800Unlearned:|r told " .. name .. " we don't have " .. enchantList)
    end)
end

-- ============================================================================
-- Thank Customer: tiered emote + whisper based on tip amount
-- ============================================================================

-- Tip thresholds in copper (1g = 10000c)
local THANK_TIERS = {
    { maxCopper = 9999,   -- < 1g
      emote = "THANK",
      whispers = { "ty", "thanks" },
    },
    { maxCopper = 49999,  -- 1-5g
      emote = "THANK",
      whispers = { "tyty", "thanks" },
    },
    { maxCopper = 100000, -- 5-10g
      emote = "BOW",
      whispers = { "tyty!", "thanks!", "much appreciated!" },
    },
    { maxCopper = 200000, -- 10-20g
      emote = "CHEER",
      whispers = { "thanks so much!", "really appreciate it!", "wow thanks!" },
    },
    { maxCopper = math.huge, -- 20g+
      emote = "CHEER",
      whispers = { "tysm!!", "you're amazing, thank you!", "wow thanks so much!" },
    },
}

-- Find party unit ID by name
local function FindPartyUnit(targetName)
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

-- Get the tip amount: live trade window first, then snapshot fallback
local function GetCurrentTip()
    -- Live trade window
    if GetTargetTradeMoney then
        local money = GetTargetTradeMoney()
        if money and money > 0 then
            return money
        end
    end
    -- Fallback to last snapshot from Tracker
    if EnchantBro.GetLiveTip then
        return EnchantBro.GetLiveTip()
    end
    return 0
end

-- Pick the tier for a given tip amount
local function GetThankTier(tipCopper)
    for _, tier in ipairs(THANK_TIERS) do
        if tipCopper <= tier.maxCopper then
            return tier
        end
    end
    return THANK_TIERS[1]
end

function EnchantBro.ThankCustomer(customerName)
    if not customerName then return end

    local tipCopper = GetCurrentTip()
    local tier = GetThankTier(tipCopper)
    local name = StripRealm(customerName)

    -- Emote first (needs party unit for targeting)
    local unit = FindPartyUnit(name)
    if unit then
        C_Timer.After(3.75, function()
	    DoEmote(tier.emote)
        end)
    else
        C_Timer.After(3.75, function()
	    DoEmote(tier.emote)
        end)
    end

    -- Whisper after 750ms delay
    local whisper = tier.whispers[math.random(#tier.whispers)]
    C_Timer.After(3, function()
        SendChatMessage(whisper, "WHISPER", nil, name)
        Print("|cff00ff00Thanked|r " .. name .. ": " .. whisper)
    end)
end

-- Cleanup stale invite cooldown entries periodically
C_Timer.NewTicker(60, function()
    if not EnchantBro._recentInvites then return end
    local now = GetTime()
    for name, timestamp in pairs(EnchantBro._recentInvites) do
        if (now - timestamp) > 30 then
            EnchantBro._recentInvites[name] = nil
        end
    end
end)
