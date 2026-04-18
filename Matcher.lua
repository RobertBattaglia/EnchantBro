-- EnchantBro: Trade chat message matcher
-- SPEED-OPTIMIZED: every microsecond between CHAT_MSG_CHANNEL and InviteUnit matters

local Debug = EnchantBro.Debug
local Print = EnchantBro.Print

-- Local references: avoids global table lookups in the hot path
local strfind = string.find
local strlower = string.lower
local strgmatch = string.gmatch
local strgsub = string.gsub
local GetTime = GetTime

-- Pre-built lookup structures (rebuilt when enchants or indicators change)
local matchCache = {}           -- array: { { keyword, enchantName, len }, ... }
local matchCacheLen = 0         -- cached length to avoid # operator
local phraseWordSet = {}        -- hash set of all unique words in all phrases (pre-filter)
local negIndicatorSet = {}      -- hash set for single-word negative indicators
local negIndicatorPhrases = {}  -- array of multi-word negative indicator phrases
local negIndicatorPhrasesLen = 0
local posIndicatorSet = {}      -- hash set for single-word positive indicators
local posIndicatorPhrases = {}  -- array of multi-word positive indicator phrases
local posIndicatorPhrasesLen = 0
local negKeywordList = {}       -- array of learned negative keywords
local negKeywordListLen = 0
local genericPhraseList = {}    -- array of generic enchanter request phrases
local genericPhraseListLen = 0
local whisperPhraseSet = {}     -- hash set of whisper invite triggers
local synonymLookup = {}        -- word -> canonical word (built from synonymGroups)

-- Normalize text by replacing synonym words with their canonical form
-- Word-boundary-aware: only replaces whole words
local function NormalizeText(text)
    if not text or not next(synonymLookup) then return text end
    local result = {}
    for word in strgmatch(text, "%S+") do
        result[#result + 1] = synonymLookup[word] or word
    end
    return table.concat(result, " ")
end

-- Expose for use by other modules
EnchantBro.NormalizeText = NormalizeText

-- Fuzzy matching: configurable min length and max edit distance
local strsub = string.sub
local strbyte = string.byte
local strlen = string.len

local function GetFuzzyMinLen()
    return EnchantBroDB and EnchantBroDB.fuzzyMinLen or 5
end

local function GetFuzzyMaxDist()
    return EnchantBroDB and EnchantBroDB.fuzzyMaxDist or 1
end

-- Damerau-Levenshtein distance with early exit at maxDist
-- Counts transpositions (adjacent char swaps) as a single edit
local function EditDistance(a, b, maxDist)
    local lenA, lenB = strlen(a), strlen(b)
    if math.abs(lenA - lenB) > maxDist then return maxDist + 1 end

    -- Fast path for maxDist == 1 (substitution, insertion, deletion, transposition)
    if maxDist == 1 then
        if lenA == lenB then
            -- Check for single substitution or single transposition
            local firstDiff = nil
            for i = 1, lenA do
                if strbyte(a, i) ~= strbyte(b, i) then
                    if not firstDiff then
                        firstDiff = i
                    elseif firstDiff == i - 1 then
                        -- Check transposition: ab -> ba
                        if strbyte(a, firstDiff) == strbyte(b, i)
                            and strbyte(a, i) == strbyte(b, firstDiff) then
                            -- Verify rest matches
                            for k = i + 1, lenA do
                                if strbyte(a, k) ~= strbyte(b, k) then return 2 end
                            end
                            return 1
                        end
                        return 2
                    else
                        return 2  -- two non-adjacent differences
                    end
                end
            end
            return firstDiff and 1 or 0
        elseif math.abs(lenA - lenB) == 1 then
            local long, short = a, b
            if lenA < lenB then long, short = b, a end
            local longLen, shortLen = strlen(long), strlen(short)
            local j = 1
            local skipped = false
            for i = 1, longLen do
                if j <= shortLen and strbyte(long, i) == strbyte(short, j) then
                    j = j + 1
                elseif skipped then
                    return 2
                else
                    skipped = true
                end
            end
            return 1
        end
    end

    -- General Damerau-Levenshtein for maxDist >= 2
    local prev2 = {}  -- row i-2
    local prev = {}   -- row i-1
    local curr = {}
    for j = 0, lenB do prev[j] = j end
    -- Initialize prev2 for transposition check on i==2
    for j = 0, lenB do prev2[j] = j + 1 end
    for i = 1, lenA do
        curr[0] = i
        local minVal = curr[0]
        for j = 1, lenB do
            local cost = (strbyte(a, i) == strbyte(b, j)) and 0 or 1
            curr[j] = math.min(prev[j] + 1, curr[j - 1] + 1, prev[j - 1] + cost)
            -- Transposition
            if i > 1 and j > 1
                and strbyte(a, i) == strbyte(b, j - 1)
                and strbyte(a, i - 1) == strbyte(b, j) then
                curr[j] = math.min(curr[j], prev2[j - 2] + cost)
            end
            if curr[j] < minVal then minVal = curr[j] end
        end
        if minVal > maxDist then return maxDist + 1 end
        prev2, prev, curr = prev, curr, prev2
    end
    return prev[lenB]
end

-- Check if two words are within the configured fuzzy distance
local function IsWithinFuzzyDist(a, b)
    local maxDist = GetFuzzyMaxDist()
    if maxDist == 0 then return false end
    return EditDistance(a, b, maxDist) <= maxDist
end

-- Fuzzy match for multi-word phrases using pre-split word arrays.
-- Slides through msgWords checking if a contiguous sequence matches
-- phraseWords (exact or fuzzy per-word, short words must be exact).
local function FuzzyPhraseMatch(msgWords, msgWordCount, phraseWords, phraseWordCount)
    local fuzzyMinLen = GetFuzzyMinLen()
    for i = 1, msgWordCount - phraseWordCount + 1 do
        local allMatch = true
        for j = 1, phraseWordCount do
            local mw = msgWords[i + j - 1]
            local pw = phraseWords[j]
            if mw ~= pw then
                if strlen(mw) >= fuzzyMinLen and strlen(pw) >= fuzzyMinLen
                    and IsWithinFuzzyDist(mw, pw) then
                    -- fuzzy hit
                else
                    allMatch = false
                    break
                end
            end
        end
        if allMatch then return true end
    end
    return false
end

-- Cached at login
local myName = nil
local recentInvites = {}        -- local table, not on EnchantBro global
local recentMatches = {}        -- sender -> timestamp, dedup across channels (60s)
local function GetMatchCooldown()
    return EnchantBroDB and EnchantBroDB.respondCooldown or 60
end
local DoInvite = nil            -- resolved invite function, cached once

local function BuildIndicatorLookup(list)
    local set = {}
    local phrases = {}
    for _, indicator in ipairs(list) do
        if strfind(indicator, " ", 1, true) then
            phrases[#phrases + 1] = indicator
        else
            set[indicator] = true
        end
    end
    return set, phrases
end

function EnchantBro.RebuildMatchCache()
    matchCache = {}

    if not EnchantBroDB then return end

    -- Build synonym lookup table from synonym groups
    synonymLookup = {}
    if EnchantBroDB.synonymGroups then
        for _, group in ipairs(EnchantBroDB.synonymGroups) do
            if #group >= 2 then
                local canonical = strlower(group[1])
                for i = 2, #group do
                    synonymLookup[strlower(group[i])] = canonical
                end
            end
        end
    end

    -- These are independent of having enchants configured
    -- and must always be initialized (whisper invite, generic phrases, etc.)

    -- Whisper invite triggers (lowercased hash set for O(1) lookup)
    whisperPhraseSet = {}
    for _, phrase in ipairs(EnchantBroDB.whisperInvitePhrases or {}) do
        whisperPhraseSet[phrase:lower()] = true
    end

    -- Generic enchanter phrases
    genericPhraseList = EnchantBroDB.genericPhrases or {}
    genericPhraseListLen = #genericPhraseList

    -- Rebuild indicator lookups
    negIndicatorSet, negIndicatorPhrases = BuildIndicatorLookup(EnchantBroDB.negativeIndicators or {})
    negIndicatorPhrasesLen = #negIndicatorPhrases
    posIndicatorSet, posIndicatorPhrases = BuildIndicatorLookup(EnchantBroDB.positiveIndicators or {})
    posIndicatorPhrasesLen = #posIndicatorPhrases
    negKeywordList = EnchantBroDB.negativeKeywords or {}
    negKeywordListLen = #negKeywordList

    -- Cache player name
    myName = UnitName("player")

    -- Resolve invite function once
    if C_PartyInfo and C_PartyInfo.InviteUnit then
        DoInvite = C_PartyInfo.InviteUnit
    elseif InviteUnit then
        DoInvite = InviteUnit
    end

    -- Enchant-specific match cache requires enchants table
    if not EnchantBroDB.enchants then
        matchCacheLen = 0
        Debug("Match cache rebuilt: 0 phrases (no enchants), invite func: " .. (DoInvite and "ready" or "MISSING"))
        return
    end

    local normalizedDedup = {}  -- track normalized keywords per enchant to avoid duplicates
    for enchantName, data in pairs(EnchantBroDB.enchants) do
        if data.enabled then
            local learned = data.learned ~= false  -- default true for backward compat
            local dedupKey = enchantName
            normalizedDedup[dedupKey] = {}
            -- Always match the full enchant name (handles linked enchants)
            -- NOT normalized: must match exact link text
            local fullKey = strlower(enchantName)
            normalizedDedup[dedupKey][fullKey] = true
            matchCache[#matchCache + 1] = {
                keyword = fullKey,
                enchantName = enchantName,
                len = #enchantName,
                learned = learned,
            }
            if data.phrases then
                for _, phrase in ipairs(data.phrases) do
                    -- Normalize phrase through synonyms
                    local normalized = NormalizeText(strlower(phrase))
                    if not normalizedDedup[dedupKey][normalized] then
                        normalizedDedup[dedupKey][normalized] = true
                        matchCache[#matchCache + 1] = {
                            keyword = normalized,
                            enchantName = enchantName,
                            len = #normalized,
                            learned = learned,
                        }
                    end
                end
            end
        end
    end

    -- Longest first: more specific matches win, reduces false positives
    table.sort(matchCache, function(a, b) return a.len > b.len end)
    matchCacheLen = #matchCache

    -- Pre-split multi-word phrases into word arrays for fuzzy phrase matching
    for i = 1, matchCacheLen do
        local entry = matchCache[i]
        if strfind(entry.keyword, " ", 1, true) then
            local words = {}
            for w in strgmatch(entry.keyword, "%S+") do
                words[#words + 1] = w
            end
            entry.words = words
            entry.wordCount = #words
        end
    end

    -- Build word pre-filter: set of all unique words across all phrases
    -- If no word from a message appears in this set, skip full phrase iteration
    phraseWordSet = {}
    for i = 1, matchCacheLen do
        for word in strgmatch(matchCache[i].keyword, "%S+") do
            phraseWordSet[word] = true
        end
    end

    Debug("Match cache rebuilt: " .. matchCacheLen .. " phrases, invite func: " .. (DoInvite and "ready" or "MISSING"))
end

-- Check negative indicators against a lowercased message
-- Returns true if message should be REJECTED
local function HasNegative(msgLower)
    -- Single-word negatives via word splitting
    for word in strgmatch(msgLower, "%S+") do
        if negIndicatorSet[word] then return true end
    end
    -- Multi-word negative phrases
    for i = 1, negIndicatorPhrasesLen do
        if strfind(msgLower, negIndicatorPhrases[i], 1, true) then return true end
    end
    -- Learned negative keywords
    for i = 1, negKeywordListLen do
        if strfind(msgLower, negKeywordList[i], 1, true) then return true end
    end
    return false
end

-- Check positive indicators against a lowercased message
-- Returns true if message has buying intent
local function HasPositive(msgLower)
    for word in strgmatch(msgLower, "%S+") do
        if posIndicatorSet[word] then return true end
    end
    for i = 1, posIndicatorPhrasesLen do
        if strfind(msgLower, posIndicatorPhrases[i], 1, true) then return true end
    end
    return false
end

-- Strip WoW links: |cFFFFFFFF|Htype:data|h[Visible Text]|h|r -> Visible Text
local LINK_PATTERN = "|c%x%x%x%x%x%x%x%x|H[^|]*|h%[([^%]]*)%]|h|r"

-- Public: match a lowered message against all enchant phrases
-- Returns: matches (array of {enchantName, keyword}), isGeneric (bool), genericKeyword (string|nil)
-- This is extracted from the hot path so WorkOrder.lua can reuse it for party/whisper scanning
function EnchantBro.MatchMessage(msgLower, rawMessage)
    local matches = {}
    local seen = {}
    local isGeneric = false
    local genericKeyword = nil

    -- Normalize message through synonyms (e.g., "wep" -> "weapon")
    local msgNorm = NormalizeText(msgLower)

    -- Pre-filter: check if ANY word in the message exists in ANY phrase (exact or fuzzy)
    local mayMatch = false
    for word in strgmatch(msgNorm, "%S+") do
        if phraseWordSet[word] then
            mayMatch = true
            break
        end
        -- Fuzzy: try edit-distance-1 against phrase words (only for words >= 5 chars)
        if strlen(word) >= GetFuzzyMinLen() then
            for pw in pairs(phraseWordSet) do
                if strlen(pw) >= GetFuzzyMinLen() and IsWithinFuzzyDist(word, pw) then
                    mayMatch = true
                    break
                end
            end
            if mayMatch then break end
        end
    end

    if mayMatch then
        -- Determine if we need to strip links, then normalize
        local searchMsg = msgNorm
        if rawMessage and strfind(rawMessage, "|c", 1, true) then
            searchMsg = NormalizeText(strlower(strgsub(rawMessage, LINK_PATTERN, "%1")))
        end

        -- Split message words once for fuzzy matching reuse
        local searchWords = {}
        local searchWordCount = 0
        for w in strgmatch(searchMsg, "%S+") do
            searchWordCount = searchWordCount + 1
            searchWords[searchWordCount] = w
        end

        -- Full substring matching, collect ALL matches deduped by enchantName
        for i = 1, matchCacheLen do
            local entry = matchCache[i]
            if not seen[entry.enchantName] then
                if strfind(searchMsg, entry.keyword, 1, true) then
                    seen[entry.enchantName] = true
                    matches[#matches + 1] = { enchantName = entry.enchantName, keyword = entry.keyword, learned = entry.learned }
                elseif entry.words then
                    -- Multi-word phrase: fuzzy word-by-word sliding window
                    if FuzzyPhraseMatch(searchWords, searchWordCount, entry.words, entry.wordCount) then
                        seen[entry.enchantName] = true
                        matches[#matches + 1] = { enchantName = entry.enchantName, keyword = entry.keyword, learned = entry.learned }
                    end
                elseif strlen(entry.keyword) >= GetFuzzyMinLen() then
                    -- Single-word: fuzzy per-word comparison
                    for j = 1, searchWordCount do
                        if strlen(searchWords[j]) >= GetFuzzyMinLen() and IsWithinFuzzyDist(searchWords[j], entry.keyword) then
                            seen[entry.enchantName] = true
                            matches[#matches + 1] = { enchantName = entry.enchantName, keyword = entry.keyword, learned = entry.learned }
                            break
                        end
                    end
                end
            end
        end
    end

    -- If no specific enchant matched, check for generic enchanter requests
    if #matches == 0 and EnchantBroDB and EnchantBroDB.genericEnabled then
        local cleanMsg = msgNorm
        if rawMessage and strfind(rawMessage, "|c", 1, true) then
            cleanMsg = NormalizeText(strlower(strgsub(rawMessage, LINK_PATTERN, "%1")))
        end
        cleanMsg = strgsub(cleanMsg, "[%p%s]+", " "):trim()
        for i = 1, genericPhraseListLen do
            if cleanMsg == genericPhraseList[i] then
                isGeneric = true
                genericKeyword = genericPhraseList[i]
                break
            end
        end
    end

    return matches, isGeneric, genericKeyword
end

-- Expose HasNegative for WorkOrder party/whisper scanning
EnchantBro.HasNegative = HasNegative

-- Get recent match data for a player (used by WorkOrder for incoming invites)
function EnchantBro.GetRecentMatch(playerName)
    local data = recentMatches[playerName]
    if not data then return nil end
    if type(data) == "table" and (GetTime() - data.time) < GetMatchCooldown() then
        return data.enchants
    end
    return nil
end

-- Log a match for false positive tracking (called deferred, not in hot path)
function EnchantBro.LogMatch(sender, message, enchantName, keyword)
    if not EnchantBroDB.matchLog then EnchantBroDB.matchLog = {} end

    table.insert(EnchantBroDB.matchLog, 1, {
        time = time(),
        sender = sender,
        message = message,
        enchantName = enchantName,
        keyword = keyword,
        flagged = false,
    })

    while #EnchantBroDB.matchLog > (EnchantBroDB.matchLogMax or 200) do
        table.remove(EnchantBroDB.matchLog)
    end
end

-- Flag a match as false positive: subtract from stats and auto-add matched keyword to negative list
function EnchantBro.FlagFalsePositive(index)
    local entry = EnchantBroDB.matchLog[index]
    if not entry or entry.flagged then return end

    entry.flagged = true

    -- Subtract from stats (undo the false match)
    local stats = EnchantBroDB.stats
    if stats and entry.enchantName then
        if stats.matchesByEnchant[entry.enchantName] then
            stats.matchesByEnchant[entry.enchantName] = math.max(0, stats.matchesByEnchant[entry.enchantName] - 1)
        end
        local day = date("%Y-%m-%d", entry.time)
        if stats.matchesByDay[day] then
            stats.matchesByDay[day] = math.max(0, stats.matchesByDay[day] - 1)
        end
        local hour = tonumber(date("%H", entry.time))
        if stats.matchesByHour[hour] then
            stats.matchesByHour[hour] = math.max(0, stats.matchesByHour[hour] - 1)
        end
    end

    Print("False positive flagged.")

    if EnchantBro.RefreshGUI then
        EnchantBro.RefreshGUI()
    end
end

-- Undo a false positive flag: restore stats
function EnchantBro.UndoFalsePositive(index)
    local entry = EnchantBroDB.matchLog[index]
    if not entry or not entry.flagged then return end

    entry.flagged = false

    -- Re-add to stats
    local stats = EnchantBroDB.stats
    if stats and entry.enchantName then
        stats.matchesByEnchant[entry.enchantName] = (stats.matchesByEnchant[entry.enchantName] or 0) + 1
        local day = date("%Y-%m-%d", entry.time)
        stats.matchesByDay[day] = (stats.matchesByDay[day] or 0) + 1
        local hour = tonumber(date("%H", entry.time))
        stats.matchesByHour[hour] = (stats.matchesByHour[hour] or 0) + 1
    end

    Print("False positive undone.")

    if EnchantBro.RefreshGUI then
        EnchantBro.RefreshGUI()
    end
end

-- Add a negative keyword to the learned list
function EnchantBro.AddNegativeKeyword(keyword)
    keyword = strlower(keyword):trim()
    if keyword == "" then return end

    for _, existing in ipairs(EnchantBroDB.negativeKeywords) do
        if existing == keyword then
            Print("'" .. keyword .. "' is already a negative keyword.")
            return
        end
    end

    table.insert(EnchantBroDB.negativeKeywords, keyword)
    negKeywordList = EnchantBroDB.negativeKeywords
    negKeywordListLen = #negKeywordList
    Print("Added negative keyword: '" .. keyword .. "'")
end

-- Remove a negative keyword
function EnchantBro.RemoveNegativeKeyword(keyword)
    keyword = strlower(keyword):trim()
    for i, existing in ipairs(EnchantBroDB.negativeKeywords) do
        if existing == keyword then
            table.remove(EnchantBroDB.negativeKeywords, i)
            negKeywordList = EnchantBroDB.negativeKeywords
            negKeywordListLen = #negKeywordList
            Print("Removed negative keyword: '" .. keyword .. "'")
            return
        end
    end
end

-- ============================================================================
-- HOT PATH: event -> match -> invite, fully inlined, minimal work
-- ============================================================================
function EnchantBro.RegisterChatEvents()
    local db = EnchantBroDB
    local chatFrame = CreateFrame("Frame")
    chatFrame:RegisterEvent("CHAT_MSG_CHANNEL")
    chatFrame:RegisterEvent("CHAT_MSG_YELL")
    chatFrame:RegisterEvent("CHAT_MSG_SAY")
    chatFrame:RegisterEvent("CHAT_MSG_WHISPER")

    -- Helper: invite a player (with cooldown check)
    -- Uses full name (Player-Server) for the invite API, senderBase for dedup
    -- delay: optional seconds to wait before sending invite
    -- skipCooldown: if true, ignore the 30s invite cooldown (used for explicit whisper invites)
    local function TryInvite(senderBase, senderFull, delay, skipCooldown)
        if not DoInvite then return end
        local now = GetTime()
        if skipCooldown or not recentInvites[senderBase] or (now - recentInvites[senderBase]) > 30 then
            recentInvites[senderBase] = now
            local inviteName = senderFull or senderBase
            if delay and delay > 0 then
                C_Timer.After(delay, function()
                    DoInvite(inviteName)
                    Debug("Invite sent (delayed) to: " .. inviteName)
                end)
            else
                DoInvite(inviteName)
                Debug("Invite sent to: " .. inviteName)
            end
        end
    end

    chatFrame:SetScript("OnEvent", function(self, event, message, sender, _, _, _, _, _, channelIndex, channelName)
        if not db.enabled then return end
        if not myName then myName = UnitName("player") end
        local senderBase = sender:match("^([^-]+)") or sender
        if senderBase == myName then return end

        -- === WHISPER AUTO-INVITE ===
        if event == "CHAT_MSG_WHISPER" then
            if db.autoInvite and db.whisperInviteEnabled then
                local msgTrimmed = strlower(message):trim()
                if whisperPhraseSet[msgTrimmed] then
                    TryInvite(senderBase, sender, 1.5, true)
                    C_Timer.After(0, function()
                        Print("|cff88ccffWhisper invite:|r " .. senderBase .. " said \"" .. message .. "\"")
                    end)
                end
            end
            return
        end

        -- Filter by channel/event type
        if event == "CHAT_MSG_CHANNEL" then
            if not channelName then return end
            local allowed = strfind(channelName, "Trade", 1, true)
                or (db.scanGeneral and strfind(channelName, "General", 1, true))
                or (db.scanLFG and strfind(channelName, "LookingForGroup", 1, true))
            if not allowed then return end
        elseif event == "CHAT_MSG_SAY" then
            if not db.scanSay then return end
        elseif event == "CHAT_MSG_YELL" then
            if not db.scanYell then return end
        end

        -- Permanently ignored players
        if db.ignoredPlayers and db.ignoredPlayers[senderBase] then return end

        -- Dedup: skip if we already matched this sender recently (cross-channel spam)
        local now = GetTime()
        local recentData = recentMatches[senderBase]
        if recentData then
            local matchTime = type(recentData) == "table" and recentData.time or recentData
            if (now - matchTime) < GetMatchCooldown() then
                return
            end
        end

        -- === MATCH: uses extracted MatchMessage for multi-match support ===
        local msgLower = strlower(message)
        local matches, isGeneric, genericKeyword = EnchantBro.MatchMessage(msgLower, message)

        -- Nothing matched at all
        if #matches == 0 and not isGeneric then return end

        -- Primary match for backward-compatible logging/response
        local matchedEnchant = matches[1] and matches[1].enchantName or nil
        local matchedKeyword = isGeneric and genericKeyword or (matches[1] and matches[1].keyword or nil)

        -- === INDICATOR CHECKS ===
        -- Negative indicators -> reject
        if HasNegative(msgLower) then return end

        -- For specific enchant matches, require positive indicator
        -- For generic matches, the phrase itself implies intent (skip positive check)
        if matchedEnchant and not isGeneric then
            if not HasPositive(msgLower) then return end
        end

        -- Separate learned vs unlearned matches
        local hasLearned = isGeneric  -- generic requests always count as actionable
        local learnedMatch = nil      -- first learned match for response
        local matchedNames = {}
        for _, m in ipairs(matches) do
            matchedNames[#matchedNames + 1] = m.enchantName
            if m.learned then
                hasLearned = true
                if not learnedMatch then learnedMatch = m end
            end
        end

        -- Mark this sender as matched (dedup for 60s) — even for unlearned-only (stats)
        recentMatches[senderBase] = { time = now, enchants = matchedNames }

        -- === INVITE - FIRE IMMEDIATELY (only if we have a learned match) ===
        if db.autoInvite and hasLearned then
            TryInvite(senderBase, sender)
        end

        -- === EVERYTHING ELSE DEFERRED ===
        C_Timer.After(0, function()
            if isGeneric then
                EnchantBro.LogMatch(sender, message, "(Generic Request)", matchedKeyword)
                if EnchantBro.RecordMatch then EnchantBro.RecordMatch("(Generic Request)") end
                if EnchantBro.RecordSessionMatch then EnchantBro.RecordSessionMatch() end
                Print("|cffffcc00Generic match:|r " .. senderBase .. " is looking for an enchanter")
                -- Send generic response
                if EnchantBro.OnRespond and db.autoRespond and db.genericResponse then
                    local name = senderBase
                    local delay = (db.respondDelayMin or 2) + math.random() * ((db.respondDelayMax or 5) - (db.respondDelayMin or 2))
                    C_Timer.After(delay, function()
                        SendChatMessage(db.genericResponse, "WHISPER", nil, name)
                        Print("|cff00ff00Whispered|r " .. name .. ": " .. db.genericResponse)
                    end)
                end
            else
                -- Log ALL matches (learned + unlearned) for stats
                EnchantBro.LogMatch(sender, message, matchedEnchant, matchedKeyword)
                if EnchantBro.RecordMatch then EnchantBro.RecordMatch(matchedEnchant) end
                if EnchantBro.RecordSessionMatch then EnchantBro.RecordSessionMatch() end
                if hasLearned then
                    Print("|cffffcc00Match:|r " .. senderBase .. " wants |cff00ff00" .. learnedMatch.enchantName .. "|r")
                    if EnchantBro.OnRespond and db.autoRespond then
                        EnchantBro.OnRespond(sender, learnedMatch.enchantName)
                    end
                else
                    Print("|cff888888Tracked:|r " .. senderBase .. " wants |cffff8800" .. matchedEnchant .. "|r (unlearned)")
                end
            end
            -- Create work order only for learned matches (or generic)
            if EnchantBro.CreateWorkOrder then
                if hasLearned and #matches > 0 then
                    local names = {}
                    for _, m in ipairs(matches) do
                        if m.learned then names[#names + 1] = m.enchantName end
                    end
                    EnchantBro.CreateWorkOrder(senderBase, names, "match")
                elseif isGeneric then
                    EnchantBro.CreateWorkOrder(senderBase, {}, "generic")
                end
            end
            if EnchantBro.RefreshGUI then
                EnchantBro.RefreshGUI()
            end
        end)
    end)

    -- Expose caches for GUI and cleanup
    EnchantBro._recentInvites = recentInvites
    EnchantBro._recentMatches = recentMatches
    EnchantBro.GetMatchCooldown = GetMatchCooldown

    Debug("Chat events registered (speed-optimized)")
end
