-- EnchantBro: Auto-invite and auto-respond for enchant requests
local addonName = "EnchantBro"

EnchantBro = {}
EnchantBro.version = "1.3.12"
EnchantBro.MAX_COMPLETIONS = 5000

-- Defaults
local DEFAULTS = {
    autoInvite = false,
    autoRespond = false,
    respondDelayMin = 2.0,
    respondDelayMax = 5.0,
    responseTemplate = "I can do %nickname%! Inviting you now.",
    respondCooldown = 60,
    -- Fuzzy matching config
    fuzzyMinLen = 5,
    fuzzyMaxDist = 1,
    -- Enchant data: keyed by skillName -> { enabled = bool, keywords = { "keyword1", ... } }
    enchants = {},
    -- Matching config
    positiveIndicators = { "lf", "wtb", "looking for", "need", "anyone", "who can", "any enchanters", "enchanter for", "want", "can anyone", "got an enchanter", "lf enchant" },
    negativeIndicators = { "wts", "selling", "wtt", "trading", "i can do", "i have", "my enchant", "pst for enchant" },
    -- Learned negative keywords from false positive feedback
    negativeKeywords = {},
    -- Generic enchanter requests (no specific enchant, just "LF enchanter")
    genericPhrases = { "lf enchanter", "any enchanters", "looking for enchanter", "need enchanter", "need an enchanter", "lf an enchanter", "anyone enchant" },
    genericResponse = "I'm an enchanter! What do you need?",
    genericEnabled = true,
    -- Auto-invite on whisper (e.g., someone whispers "inv")
    whisperInviteEnabled = true,
    whisperInvitePhrases = { "inv", "invite", "invite me", "invite pls", "inv pls" },
    -- False positive log: { { timestamp, sender, message, matchedEnchant, flagged } }
    matchLog = {},
    matchLogMax = 200,
    -- Enchants removed by the user (won't be re-added by scan)
    removedEnchants = {},
    -- Minimap button
    minimapAngle = 220,
    hideMinimap = false,
    -- Stats: match frequency tracking
    stats = {
        matchesByEnchant = {},  -- enchantName -> count
        matchesByDay = {},      -- "YYYY-MM-DD" -> count
        matchesByHour = {},     -- 0-23 -> count (cumulative across days, shows peak hours)
    },
    -- Completed enchants + tips log
    completions = {},           -- { { time, enchant, target, tip }, ... }
    totalTips = 0,
    -- Persistent per-enchant tip aggregates (survives completions pruning)
    tipsByEnchant = {},         -- enchantName -> { total = copper, count = number }
    -- Permanently ignored players (won't match/invite)
    ignoredPlayers = {},        -- playerName -> true
    -- Session history
    sessions = {},              -- { { startTime, endTime, matches, completions, tips }, ... }
    -- Activity log for GUI display
    enabled = true,
    -- Which channels to scan (Trade is always on)
    scanGeneral = false,
    scanLFG = false,
    scanSay = false,
    scanYell = false,
    -- Auto-mark party members with raid icons
    autoMark = true,
    -- Play a sound when a new work order is created
    workOrderSound = true,
    -- Synonym groups: first word is canonical, rest are aliases
    -- Phrases and messages are normalized to canonical form before matching
    synonymGroups = {
        -- Slot synonyms
        { "weapon", "weap", "wep" },
        { "bracer", "bracers", "wrist", "wrists" },
        { "boots", "boot", "feet" },
        { "gloves", "glove" },
        { "cloak", "cape" },
        { "chest", "chestpiece" },
        { "shield", "shld" },
        -- Stat synonyms
        { "stamina", "stam" },
        { "intellect", "int" },
        { "agility", "agi" },
        { "strength", "str" },
        { "spellpower", "sp" },
        { "healing", "heal" },
        { "resilience", "resil" },
        { "defense", "def" },
        { "spirit", "spi" },
    },
}

local function Debug(msg)
    if EnchantBroDB and EnchantBroDB.debug then
        print("|cFF00FFFF[EnchantBro Debug]|r " .. tostring(msg))
    end
end

EnchantBro.Debug = Debug

local function Print(msg)
    print("|cff00ccff[EnchantBro]|r " .. tostring(msg))
end

EnchantBro.Print = Print

-- Deep copy for defaults
local function DeepCopy(t)
    if type(t) ~= "table" then return t end
    local copy = {}
    for k, v in pairs(t) do
        copy[k] = DeepCopy(v)
    end
    return copy
end

-- Initialize saved variables
local function InitDB()
    if not EnchantBroDB then
        EnchantBroDB = DeepCopy(DEFAULTS)
    else
        -- Fill in any missing keys from defaults
        for k, v in pairs(DEFAULTS) do
            if EnchantBroDB[k] == nil then
                EnchantBroDB[k] = DeepCopy(v)
            end
        end
        -- Always start disabled on login so you don't accidentally auto-invite/respond
        EnchantBroDB.autoInvite = false
        EnchantBroDB.autoRespond = false
        EnchantBroDB.enabled = false
    end
end

-- ============================================================================
-- Session tracking: a session starts when master is enabled, ends when disabled
-- ============================================================================
local currentSession = nil  -- { startTime, matches, completions, tips }

local function StartSession()
    currentSession = {
        startTime = time(),
        matches = 0,
        completions = 0,
        tips = 0,
    }
    Debug("Session started")
end

local function EndSession()
    if not currentSession then return end
    currentSession.endTime = time()

    -- Don't save empty sessions (no matches and no completions)
    if currentSession.matches == 0 and currentSession.completions == 0 then
        Debug("Session discarded (no activity)")
        currentSession = nil
        return
    end

    if not EnchantBroDB.sessions then EnchantBroDB.sessions = {} end
    table.insert(EnchantBroDB.sessions, 1, currentSession)
    -- Keep last 100 sessions
    while #EnchantBroDB.sessions > 100 do
        table.remove(EnchantBroDB.sessions)
    end

    local duration = currentSession.endTime - currentSession.startTime
    local mins = math.floor(duration / 60)
    local FormatMoney = EnchantBro.FormatMoney or function(c) return c .. "c" end
    Print(string.format("Session ended: %dm | %d matches | %d enchants | %s tips",
        mins, currentSession.matches, currentSession.completions, FormatMoney(currentSession.tips)))

    currentSession = nil
    Debug("Session ended")
end

function EnchantBro.GetCurrentSession()
    return currentSession
end

function EnchantBro.RecordSessionMatch()
    if currentSession then
        currentSession.matches = currentSession.matches + 1
    end
end

function EnchantBro.RecordSessionCompletion(tipCopper)
    if currentSession then
        currentSession.completions = currentSession.completions + 1
        currentSession.tips = currentSession.tips + (tipCopper or 0)
    end
end

-- Centralized master toggle: all enable/disable goes through here
function EnchantBro.SetMasterEnabled(enabled)
    local wasEnabled = EnchantBroDB.enabled
    EnchantBroDB.enabled = enabled

    if enabled and not wasEnabled then
        EnchantBroDB.autoInvite = true
        EnchantBroDB.autoRespond = true
        StartSession()
    elseif not enabled and wasEnabled then
        EndSession()
    end

    if EnchantBro.UpdateMinimapIconColor then
        EnchantBro.UpdateMinimapIconColor()
    end
end

-- Main event frame
local frame = CreateFrame("Frame", "EnchantBroFrame")

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")

frame:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        local name = ...
        if name == addonName then
            InitDB()
            Debug("SavedVariables loaded")
        end
    elseif event == "PLAYER_LOGIN" then
        -- Migrate old keywords+customPhrases -> unified phrases
        if EnchantBro.MigrateData then
            EnchantBro.MigrateData()
        end
        -- Ensure all enchants have the learned flag
        if EnchantBro.MigrateLearnedFlag then
            EnchantBro.MigrateLearnedFlag()
        end
        -- Prune empty sessions from saved data
        if EnchantBroDB.sessions then
            local pruned = {}
            for _, s in ipairs(EnchantBroDB.sessions) do
                if (s.matches or 0) > 0 or (s.completions or 0) > 0 then
                    pruned[#pruned + 1] = s
                end
            end
            EnchantBroDB.sessions = pruned
        end
        -- One-time: rebuild tipsByEnchant from all historical completions
        if not EnchantBroDB.tipsByEnchantBackfilled
            and EnchantBroDB.completions and #EnchantBroDB.completions > 0 then
            EnchantBroDB.tipsByEnchant = {}
            for _, c in ipairs(EnchantBroDB.completions) do
                local names = c.enchants or { c.enchant }
                local tipPer = (c.tip or 0) / #names
                for _, name in ipairs(names) do
                    if not EnchantBroDB.tipsByEnchant[name] then
                        EnchantBroDB.tipsByEnchant[name] = { total = 0, count = 0 }
                    end
                    EnchantBroDB.tipsByEnchant[name].total = EnchantBroDB.tipsByEnchant[name].total + tipPer
                    EnchantBroDB.tipsByEnchant[name].count = EnchantBroDB.tipsByEnchant[name].count + 1
                end
            end
            EnchantBroDB.tipsByEnchantBackfilled = true
            Debug("Rebuilt tipsByEnchant from " .. #EnchantBroDB.completions .. " completions")
        end
        -- Build match cache (also builds synonym lookup, needed for dedup)
        if EnchantBro.RebuildMatchCache then
            EnchantBro.RebuildMatchCache()
        end
        -- Deduplicate phrases that became identical after synonym normalization
        if EnchantBro.DeduplicatePhrases then
            EnchantBro.DeduplicatePhrases()
            -- Rebuild again with clean phrases
            if EnchantBro.RebuildMatchCache then
                EnchantBro.RebuildMatchCache()
            end
        end
        -- Register for trade chat after login
        if EnchantBro.RegisterChatEvents then
            EnchantBro.RegisterChatEvents()
        end
        -- Set minimap icon color based on enabled state
        if EnchantBro.UpdateMinimapIconColor then
            EnchantBro.UpdateMinimapIconColor()
        end
        Print("v" .. EnchantBro.version .. " loaded. Type /eb to open config.")
        -- Nudge if any learned enchant is missing a spellId (added in v1.3.8)
        if EnchantBroDB.enchants then
            local missing = 0
            for _, data in pairs(EnchantBroDB.enchants) do
                if data.learned and not data.spellId then
                    missing = missing + 1
                end
            end
            if missing > 0 then
                Print("|cffffcc00" .. missing .. " enchant(s) missing spell IDs.|r Open your enchanting window and run /eb scan to enable accurate links.")
            end
        end
    end
end)

-- Slash commands
SLASH_ENCHANTBRO1 = "/enchantbro"
SLASH_ENCHANTBRO2 = "/eb"
SlashCmdList["ENCHANTBRO"] = function(msg)
    msg = (msg or ""):lower():trim()
    if msg == "scan" then
        if EnchantBro.ScanEnchants then
            EnchantBro.ScanEnchants()
        else
            Print("Scanner not loaded.")
        end
    elseif msg == "toggle" then
        EnchantBro.SetMasterEnabled(not EnchantBroDB.enabled)
        Print(EnchantBroDB.enabled and "Enabled" or "Disabled")
    elseif msg == "invite" then
        EnchantBroDB.autoInvite = not EnchantBroDB.autoInvite
        Print("Auto-invite: " .. (EnchantBroDB.autoInvite and "|cff00ff00ON|r" or "|cffff0000OFF|r"))
    elseif msg == "respond" then
        EnchantBroDB.autoRespond = not EnchantBroDB.autoRespond
        Print("Auto-respond: " .. (EnchantBroDB.autoRespond and "|cff00ff00ON|r" or "|cffff0000OFF|r"))
    elseif msg == "minimap" then
        if EnchantBro.ToggleMinimap then
            EnchantBro.ToggleMinimap()
        end
    elseif msg == "debug" then
        EnchantBroDB.debug = not EnchantBroDB.debug
        Print("Debug: " .. (EnchantBroDB.debug and "ON" or "OFF"))
    elseif msg == "status" then
        Print("Master: " .. (EnchantBroDB.enabled and "|cff00ff00ON|r" or "|cffff0000OFF|r"))
        Print("Auto-invite: " .. (EnchantBroDB.autoInvite and "|cff00ff00ON|r" or "|cffff0000OFF|r"))
        Print("Auto-respond: " .. (EnchantBroDB.autoRespond and "|cff00ff00ON|r" or "|cffff0000OFF|r"))
        local count = 0
        for _ in pairs(EnchantBroDB.enchants) do count = count + 1 end
        Print("Known enchants: " .. count)
    elseif msg == "work" or msg == "wo" then
        if EnchantBro.ToggleWorkOrderPanel then
            EnchantBro.ToggleWorkOrderPanel()
        else
            Print("Work order system not loaded.")
        end
    elseif msg == "export" then
        if EnchantBro.ShowExport then
            EnchantBro.ShowExport()
        else
            Print("Export module not loaded.")
        end
    else
        -- Open GUI
        if EnchantBro.ToggleGUI then
            EnchantBro.ToggleGUI()
        else
            Print("Commands: /eb scan | toggle | invite | respond | minimap | wo | export | status | debug")
        end
    end
end
