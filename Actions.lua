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
