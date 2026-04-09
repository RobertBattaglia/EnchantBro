-- EnchantBro: Work Order system
-- Tracks pending enchant requests per customer with auto-populate from matches,
-- party/whisper scanning for additional requests, and auto-completion detection.

local Debug = EnchantBro.Debug
local Print = EnchantBro.Print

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

    for i = 1, count do
        local unit = prefix .. i
        local name = UnitName(unit)
        if name and not iconAssignments[name] then
            local icon = GetNextAvailableIcon()
            if icon then
                iconAssignments[name] = icon
                ApplyRaidTarget(unit, icon)
            end
        end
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
    if not EnchantBroDB.enabled then return end

    if not workOrders[player] then
        workOrders[player] = {
            enchants = {},
            created = GetTime(),
        }
        Debug("Work order created for: " .. player)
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
        -- Auto-select this customer if none selected
        if not selectedCustomer then
            selectedCustomer = player
        end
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
-- Completion Hook (called from Tracker.lua on spell cast)
-- ============================================================================

function EnchantBro.OnWorkOrderSpellCast(enchantName)
    -- Can't determine specific enchant from "Enchanting" alone
    if not enchantName or enchantName == "Enchanting" then return end

    -- Prefer trade target for attribution
    local target = EnchantBro.GetTradeTarget and EnchantBro.GetTradeTarget()
    if target and workOrders[target] then
        EnchantBro.MarkEnchantCompleted(target, enchantName)
        return
    end

    -- Fallback: find single work order with this enchant uncompleted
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

        -- Detect new members: in current but not in previous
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

        -- Detect members who left: in previous but not in current
        -- Only clean up if we're still in a group (numGroup > 0) or group disbanded
        for name in pairs(previousMembers) do
            if not currentMembers[name] then
                ReleaseIcon(name)
                EnchantBro.RemoveWorkOrder(name)
            end
        end

        previousMembers = currentMembers

        -- If group disbanded, reset icon state
        local numGroup = GetNumGroupMembers() or 0
        if numGroup <= 1 then
            wipe(iconAssignments)
            playerIconSet = false
        else
            -- Assign raid target icons (slightly deferred so units are fully available)
            C_Timer.After(0.5, RefreshAllIcons)
        end
        return
    end

    if event == "UNIT_PET" then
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

        local msgLower = message:lower()
        local matches = EnchantBro.MatchMessage(msgLower, message)

        -- Skip indicator checks — customer is already in party, context is established
        -- But still reject negative indicators to avoid matching "I can do mongoose" from them
        if #matches > 0 and EnchantBro.HasNegative and EnchantBro.HasNegative(msgLower) then
            return
        end

        if #matches > 0 then
            local names = {}
            for _, m in ipairs(matches) do names[#names + 1] = m.enchantName end
            EnchantBro.CreateWorkOrder(senderBase, names, event == "CHAT_MSG_WHISPER" and "whisper" or "party")
        end
    end
end)

-- ============================================================================
-- SecureActionButton Pool (created at load time, guaranteed out of combat)
-- ============================================================================

local POOL_SIZE = 8
local buttonPool = {}
local pendingButtonUpdates = {}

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
    local htex = btn:CreateTexture()
    htex:SetAllPoints()
    htex:SetColorTexture(0.3, 0.3, 0.5, 0.8)
    btn:SetHighlightTexture(htex)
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

-- Track which enchant the Cast button is about to cast (since UNIT_SPELLCAST_SUCCEEDED
-- only returns "Enchanting", not the specific enchant name)
local pendingCastEnchant = nil
local pendingCastCustomer = nil

-- Get and consume the pending cast enchant (called by Tracker on "Enchanting" spell)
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
    scrollFrame:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -30, 90)

    local scrollContent = CreateFrame("Frame", nil, scrollFrame)
    scrollContent:SetSize(225, 1)
    scrollFrame:SetScrollChild(scrollContent)
    panel.scrollContent = scrollContent

    -- Material summary area
    local matHeader = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    matHeader:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 12, 65)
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
    end

    -- Update customer label
    local list = GetCustomerList()
    if #list == 0 then
        panelCustomerLabel:SetText("|cff888888No work orders|r")
        panel.matHeader:Hide()
        panel.matText:SetText("")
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
            label:SetWidth(110)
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

        local shortName = GetShortName(enchant.name)

        -- Configure checkbox
        row.checkbox:SetChecked(enchant.completed)
        row.checkbox:SetScript("OnClick", function(self)
            enchant.completed = self:GetChecked()
            EnchantBro.RefreshWorkOrderPanel()
        end)

        -- Configure label
        if enchant.completed then
            row.label:SetText("|cff888888" .. shortName .. "|r")
        else
            row.label:SetText(shortName)
        end

        -- Tooltip on hover: full enchant name + materials
        row.label:GetParent():EnableMouse(true)
        row.label:GetParent():SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(enchant.name, 1, 1, 1)
            local mats = EnchantBro.ENCHANT_MATERIALS and EnchantBro.ENCHANT_MATERIALS[enchant.name]
            if mats then
                GameTooltip:AddLine(" ")
                for _, mat in ipairs(mats) do
                    GameTooltip:AddLine(mat.name .. " x" .. mat.count, 0.8, 0.8, 0.8)
                end
            end
            GameTooltip:Show()
        end)
        row.label:GetParent():SetScript("OnLeave", function()
            GameTooltip:Hide()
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
