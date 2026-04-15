-- EnchantBro: Configuration GUI

local Debug = EnchantBro.Debug
local Print = EnchantBro.Print

local mainFrame = nil
local currentTab = "enchants"

-- ============================================================================
-- Utility: Create styled button
-- ============================================================================
local function CreateButton(parent, text, width, height, onClick)
	local btn = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	btn:SetSize(width, height)
	btn:SetText(text)
	btn:SetScript("OnClick", onClick)
	return btn
end

-- ============================================================================
-- Utility: Create checkbox
-- ============================================================================
local function CreateCheckbox(parent, label, tooltip, onClick)
	local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	cb.text = cb:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	cb.text:SetPoint("LEFT", cb, "RIGHT", 2, 0)
	cb.text:SetText(label)
	if tooltip then
		cb:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(tooltip, 1, 1, 1, 1, true)
			GameTooltip:Show()
		end)
		cb:SetScript("OnLeave", function()
			GameTooltip:Hide()
		end)
	end
	cb:SetScript("OnClick", function(self)
		if onClick then
			onClick(self, self:GetChecked())
		end
	end)
	return cb
end

-- ============================================================================
-- Utility: Create scrollable frame
-- ============================================================================
local function CreateScrollFrame(parent, width, height)
	local scrollFrame = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
	-- Use size as default, but allow anchoring to override
	scrollFrame:SetSize(width, height)

	local content = CreateFrame("Frame", nil, scrollFrame)
	content:SetSize(width - 20, 1)
	scrollFrame:SetScrollChild(content)

	-- Update content width when scroll frame resizes
	scrollFrame:SetScript("OnSizeChanged", function(self, w, h)
		content:SetWidth(w - 20)
	end)

	return scrollFrame, content
end

-- ============================================================================
-- Tab: Enchants list (with nickname editing)
-- ============================================================================
local function BuildEnchantsTab(container)
	-- Top row: action buttons
	local selectAll = CreateButton(container, "Select All", 80, 22, function()
		for _, data in pairs(EnchantBroDB.enchants) do
			data.enabled = true
		end
		if EnchantBro.RebuildMatchCache then
			EnchantBro.RebuildMatchCache()
		end
		EnchantBro.RefreshGUI()
	end)
	selectAll:SetPoint("TOPLEFT", 0, 0)

	local deselectAll = CreateButton(container, "Deselect All", 80, 22, function()
		for _, data in pairs(EnchantBroDB.enchants) do
			data.enabled = false
		end
		if EnchantBro.RebuildMatchCache then
			EnchantBro.RebuildMatchCache()
		end
		EnchantBro.RefreshGUI()
	end)
	deselectAll:SetPoint("LEFT", selectAll, "RIGHT", 4, 0)

	local scanBtn = CreateButton(container, "Scan Enchants", 100, 22, function()
		EnchantBro.ScanEnchants()
	end)
	scanBtn:SetPoint("LEFT", deselectAll, "RIGHT", 4, 0)

	-- Manual add
	local addBox = CreateFrame("EditBox", nil, container, "InputBoxTemplate")
	addBox:SetSize(130, 20)
	addBox:SetPoint("LEFT", scanBtn, "RIGHT", 10, 0)
	addBox:SetAutoFocus(false)
	addBox:SetMaxLetters(60)

	local addBtn = CreateButton(container, "+Add", 45, 22, function()
		local text = addBox:GetText()
		if text and text:trim() ~= "" then
			EnchantBro.AddManualEnchant(text:trim())
			addBox:SetText("")
			EnchantBro.RefreshGUI()
		end
	end)
	addBtn:SetPoint("LEFT", addBox, "RIGHT", 2, 0)

	addBox:SetScript("OnEnterPressed", function(self)
		local text = self:GetText()
		if text and text:trim() ~= "" then
			EnchantBro.AddManualEnchant(text:trim())
			self:SetText("")
			EnchantBro.RefreshGUI()
		end
		self:ClearFocus()
	end)
	addBox:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
	end)

	local trackBtn = CreateButton(container, "+Track", 50, 22, function()
		local text = addBox:GetText()
		if text and text:trim() ~= "" then
			EnchantBro.AddTrackedEnchant(text:trim())
			addBox:SetText("")
			EnchantBro.RefreshGUI()
		end
	end)
	trackBtn:SetPoint("LEFT", addBtn, "RIGHT", 2, 0)

	-- Filter row
	local searchLabel = container:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	searchLabel:SetPoint("TOPLEFT", 0, -28)
	searchLabel:SetText("Filter:")

	local searchBox = CreateFrame("EditBox", nil, container, "InputBoxTemplate")
	searchBox:SetSize(200, 20)
	searchBox:SetPoint("LEFT", searchLabel, "RIGHT", 5, 0)
	searchBox:SetAutoFocus(false)
	searchBox:SetMaxLetters(50)

	local nickHint = container:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	nickHint:SetPoint("LEFT", searchBox, "RIGHT", 10, 0)
	nickHint:SetText("|cff888888Click name=nickname, phrases=comma-sep matches|r")

	-- Scroll frame for enchant list
	local scrollFrame, scrollContent = CreateScrollFrame(container, 530, 330)
	scrollFrame:SetPoint("TOPLEFT", searchLabel, "BOTTOMLEFT", 0, -6)
	scrollFrame:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -25, 0)

	local enchantRows = {}

	local function PopulateEnchantList(filter)
		for _, row in ipairs(enchantRows) do
			row:Hide()
			row:SetParent(nil)
		end
		wipe(enchantRows)

		local sorted = {}
		for name in pairs(EnchantBroDB.enchants) do
			if not filter or filter == "" or name:lower():find(filter:lower(), 1, true) then
				table.insert(sorted, name)
			end
		end
		table.sort(sorted)

		local yOffset = 0
		for _, enchantName in ipairs(sorted) do
			local data = EnchantBroDB.enchants[enchantName]
			if not data.phrases then
				data.phrases = {}
			end

			local row = CreateFrame("Frame", nil, scrollContent)
			row:SetSize(510, 48)
			row:SetPoint("TOPLEFT", 0, yOffset)

			-- Alternating background
			local bg = row:CreateTexture(nil, "BACKGROUND")
			bg:SetAllPoints()
			bg:SetColorTexture(0.1, 0.1, 0.1, (#enchantRows % 2 == 0) and 0.2 or 0)

			-- === TOP LINE: checkbox, name, nickname, remove ===
			local cb = CreateCheckbox(row, "", nil, function(self, checked)
				data.enabled = checked
				if EnchantBro.RebuildMatchCache then
					EnchantBro.RebuildMatchCache()
				end
			end)
			cb:SetPoint("TOPLEFT", 0, -2)
			cb:SetChecked(data.enabled)

			-- Enchant name (clickable to edit nickname)
			local nameBtn = CreateFrame("Button", nil, row)
			nameBtn:SetSize(220, 18)
			nameBtn:SetPoint("LEFT", cb, "RIGHT", 2, 0)
			local nameText = nameBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
			nameText:SetAllPoints()
			nameText:SetJustifyH("LEFT")
			local displayName = enchantName:match("^.-%-%s*(.+)$") or enchantName
			local isTracked = data.learned == false
			if isTracked then
				nameText:SetText("|cff888888[Tracking]|r " .. displayName)
			else
				nameText:SetText(displayName)
			end
			nameBtn:SetScript("OnEnter", function(self)
				nameText:SetTextColor(0, 1, 1)
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:AddLine(enchantName)
				if isTracked then
					GameTooltip:AddLine("Tracking only — unlearned enchant", 1, 0.5, 0)
					GameTooltip:AddLine("Will not auto-invite or whisper", 1, 0.5, 0)
				end
				GameTooltip:AddLine("Phrases: " .. table.concat(data.phrases, ", "), 0.5, 1, 0.5, true)
				GameTooltip:AddLine("Click to edit nickname", 0.5, 0.5, 0.5)
				GameTooltip:Show()
			end)
			nameBtn:SetScript("OnLeave", function()
				nameText:SetTextColor(isTracked and 0.5 or 1, isTracked and 0.5 or 0.82, isTracked and 0.5 or 0)
				GameTooltip:Hide()
			end)
			nameText:SetTextColor(isTracked and 0.5 or 1, isTracked and 0.5 or 0.82, isTracked and 0.5 or 0)

			-- Nickname display/edit (inline after name)
			local nickLabel = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
			nickLabel:SetPoint("LEFT", nameBtn, "RIGHT", 4, 0)

			local nickEdit = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
			nickEdit:SetSize(100, 18)
			nickEdit:SetPoint("LEFT", nameBtn, "RIGHT", 4, 0)
			nickEdit:SetAutoFocus(false)
			nickEdit:SetMaxLetters(40)
			nickEdit:SetText(data.nickname or "")
			nickEdit:Hide()

			local function ShowNickLabel()
				nickEdit:Hide()
				local nick = data.nickname or ""
				if nick ~= "" then
					nickLabel:SetText('|cff00ff00"' .. nick .. '"|r')
				else
					nickLabel:SetText("|cff555555(no nick)|r")
				end
				nickLabel:Show()
			end
			ShowNickLabel()

			nameBtn:SetScript("OnClick", function()
				nickLabel:Hide()
				nickEdit:Show()
				nickEdit:SetFocus()
			end)
			nickEdit:SetScript("OnEnterPressed", function(self)
				local val = self:GetText():trim()
				data.nickname = val ~= "" and val or nil
				self:ClearFocus()
				ShowNickLabel()
			end)
			nickEdit:SetScript("OnEscapePressed", function(self)
				self:SetText(data.nickname or "")
				self:ClearFocus()
				ShowNickLabel()
			end)

			-- Remove button
			local removeBtn = CreateButton(row, "X", 20, 18, function()
				EnchantBroDB.enchants[enchantName] = nil
				if not EnchantBroDB.removedEnchants then
					EnchantBroDB.removedEnchants = {}
				end
				EnchantBroDB.removedEnchants[enchantName] = true
				if EnchantBro.RebuildMatchCache then
					EnchantBro.RebuildMatchCache()
				end
				EnchantBro.RefreshGUI()
			end)
			removeBtn:SetPoint("TOPRIGHT", row, "TOPRIGHT", -2, -2)

			-- === BOTTOM LINE: match phrases (fully editable, comma-separated) ===
			local phrasesLabel = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
			phrasesLabel:SetPoint("TOPLEFT", cb, "BOTTOMLEFT", 22, -1)
			phrasesLabel:SetText("|cff888888Phrases:|r")

			local phrasesEdit = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
			phrasesEdit:SetSize(420, 16)
			phrasesEdit:SetPoint("LEFT", phrasesLabel, "RIGHT", 4, 0)
			phrasesEdit:SetAutoFocus(false)
			phrasesEdit:SetMaxLetters(300)
			phrasesEdit:SetText(table.concat(data.phrases, ", "))
			phrasesEdit:SetScript("OnEnterPressed", function(self)
				local phrases = {}
				for phrase in self:GetText():gmatch("[^,]+") do
					phrase = phrase:lower():trim()
					if phrase ~= "" then
						phrases[#phrases + 1] = phrase
					end
				end
				data.phrases = phrases
				self:SetText(table.concat(phrases, ", "))
				self:ClearFocus()
				if EnchantBro.RebuildMatchCache then
					EnchantBro.RebuildMatchCache()
				end
				Print(enchantName .. ": " .. #phrases .. " phrases set.")
			end)
			phrasesEdit:SetScript("OnEscapePressed", function(self)
				self:SetText(table.concat(data.phrases, ", "))
				self:ClearFocus()
			end)

			table.insert(enchantRows, row)
			yOffset = yOffset - 50
		end

		if #sorted == 0 then
			local empty = scrollContent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
			empty:SetPoint("TOPLEFT", 5, 0)
			empty:SetText("|cff888888No enchants. Open Enchanting and click Scan, or add manually above.|r")
			table.insert(enchantRows, empty)
			yOffset = yOffset - 20
		end

		-- Show removed enchants so they can be restored
		local removed = EnchantBroDB.removedEnchants or {}
		local removedList = {}
		for name in pairs(removed) do
			removedList[#removedList + 1] = name
		end
		table.sort(removedList)

		if #removedList > 0 then
			yOffset = yOffset - 10
			local removedHeader = scrollContent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
			removedHeader:SetPoint("TOPLEFT", 5, yOffset)
			removedHeader:SetText("|cffff8888--- Removed (won't re-scan) ---|r")
			table.insert(enchantRows, removedHeader)
			yOffset = yOffset - 18

			for _, name in ipairs(removedList) do
				local row = CreateFrame("Frame", nil, scrollContent)
				row:SetSize(510, 20)
				row:SetPoint("TOPLEFT", 0, yOffset)

				local label = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
				label:SetPoint("LEFT", 25, 0)
				local displayName = name:match("^.-%-%s*(.+)$") or name
				label:SetText("|cff888888" .. displayName .. "|r")

				local restoreBtn = CreateButton(row, "Restore", 55, 18, function()
					EnchantBroDB.removedEnchants[name] = nil
					-- Re-add with default phrases
					EnchantBro.AddManualEnchant(name)
					EnchantBro.RefreshGUI()
				end)
				restoreBtn:SetPoint("RIGHT", row, "RIGHT", -2, 0)

				table.insert(enchantRows, row)
				yOffset = yOffset - 22
			end
		end

		scrollContent:SetHeight(math.max(1, math.abs(yOffset)))
	end

	searchBox:SetScript("OnTextChanged", function(self)
		PopulateEnchantList(self:GetText())
	end)

	PopulateEnchantList("")

	container.Refresh = function()
		PopulateEnchantList(searchBox:GetText())
	end
end

-- ============================================================================
-- Tab: Settings
-- ============================================================================
local function BuildSettingsTab(container)
	local scrollFrame, scrollContent = CreateScrollFrame(container, 530, 440)
	scrollFrame:SetPoint("TOPLEFT", 0, 0)
	scrollFrame:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -25, 0)

	-- Reparent all settings to scrollContent
	local sc = scrollContent
	local yPos = 0

	-- Master toggle
	local masterToggle = CreateCheckbox(
		sc,
		"|cffffcc00Master Enable|r",
		"Enable/disable all EnchantBro functionality",
		function(self, checked)
			EnchantBro.SetMasterEnabled(checked)
		end
	)
	masterToggle:SetPoint("TOPLEFT", 5, yPos)
	masterToggle:SetChecked(EnchantBroDB.enabled)
	yPos = yPos - 28

	-- Auto-invite toggle
	local inviteToggle = CreateCheckbox(
		sc,
		"Auto-Invite (instant)",
		"Immediately invite players who request your enchants",
		function(self, checked)
			EnchantBroDB.autoInvite = checked
		end
	)
	inviteToggle:SetPoint("TOPLEFT", 5, yPos)
	inviteToggle:SetChecked(EnchantBroDB.autoInvite)
	yPos = yPos - 28

	-- Auto-respond toggle
	local respondToggle = CreateCheckbox(
		sc,
		"Auto-Respond (delayed whisper)",
		"Send a whisper with a human-like delay",
		function(self, checked)
			EnchantBroDB.autoRespond = checked
		end
	)
	respondToggle:SetPoint("TOPLEFT", 5, yPos)
	respondToggle:SetChecked(EnchantBroDB.autoRespond)
	yPos = yPos - 32

	-- Channel scanning toggles
	local channelLabel = sc:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	channelLabel:SetPoint("TOPLEFT", 5, yPos)
	channelLabel:SetText("Scan Channels:")
	local channelHint = sc:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	channelHint:SetPoint("LEFT", channelLabel, "RIGHT", 6, 0)
	channelHint:SetText("|cff888888(Trade is always on)|r")
	yPos = yPos - 20

	local channelDefs = {
		{ key = "scanGeneral", label = "General", tip = "Scan General chat" },
		{ key = "scanLFG", label = "LFG", tip = "Scan LookingForGroup channel" },
		{ key = "scanSay", label = "Say", tip = "Scan /say messages" },
		{ key = "scanYell", label = "Yell", tip = "Scan /yell messages" },
	}
	local channelToggles = {}
	local chanX = 5
	for _, def in ipairs(channelDefs) do
		local toggle = CreateCheckbox(sc, def.label, def.tip, function(self, checked)
			EnchantBroDB[def.key] = checked
		end)
		toggle:SetPoint("TOPLEFT", chanX, yPos)
		toggle:SetChecked(EnchantBroDB[def.key])
		channelToggles[def.key] = toggle
		chanX = chanX + 130
	end
	yPos = yPos - 32

	-- Auto-mark party members toggle
	local markToggle = CreateCheckbox(
		sc,
		"Auto-Mark Party Members",
		"Automatically assign raid target icons to party members",
		function(self, checked)
			EnchantBroDB.autoMark = checked
		end
	)
	markToggle:SetPoint("TOPLEFT", 5, yPos)
	markToggle:SetChecked(EnchantBroDB.autoMark)
	yPos = yPos - 32

	-- Response template
	local templateLabel = sc:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	templateLabel:SetPoint("TOPLEFT", 5, yPos)
	templateLabel:SetText("Response Template:")
	yPos = yPos - 16

	local templateHint = sc:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	templateHint:SetPoint("TOPLEFT", 5, yPos)
	templateHint:SetText("|cff888888Variables: %enchant% %nickname% %player%  |  Separate with ; for random variety|r")
	yPos = yPos - 16

	local templateBox = CreateFrame("EditBox", nil, sc, "InputBoxTemplate")
	templateBox:SetSize(520, 20)
	templateBox:SetPoint("TOPLEFT", 10, yPos)
	templateBox:SetAutoFocus(false)
	templateBox:SetMaxLetters(500)
	templateBox:SetText(EnchantBroDB.responseTemplate or "")
	templateBox:SetScript("OnEnterPressed", function(self)
		self:ClearFocus()
	end)
	templateBox:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
	end)
	yPos = yPos - 28

	-- Template preview
	local previewLabel = sc:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	previewLabel:SetPoint("TOPLEFT", 5, yPos)
	previewLabel:SetText("|cff888888Preview: |r")

	local previewText = sc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	previewText:SetPoint("LEFT", previewLabel, "RIGHT", 2, 0)
	previewText:SetJustifyH("LEFT")
	local function UpdatePreview()
		local raw = templateBox:GetText() or ""
		local templates = {}
		for part in raw:gmatch("[^;]+") do
			part = part:match("^%s*(.-)%s*$")
			if part ~= "" then
				templates[#templates + 1] = part
			end
		end
		local tmpl = templates[math.random(math.max(1, #templates))] or raw
		local preview =
			tmpl:gsub("%%enchant%%", "Mongoose"):gsub("%%nickname%%", "goose"):gsub("%%player%%", "Playername")
		local countStr = #templates > 1 and (" |cff888888(" .. #templates .. " variants)|r") or ""
		previewText:SetText("|cff00ff00" .. preview .. "|r" .. countStr)
	end
	templateBox:SetScript("OnTextChanged", function(self, userInput)
		EnchantBroDB.responseTemplate = self:GetText()
		UpdatePreview()
	end)
	UpdatePreview()
	yPos = yPos - 28

	-- Delay sliders
	local delayLabel = sc:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	delayLabel:SetPoint("TOPLEFT", 5, yPos)
	delayLabel:SetText("Response Delay Range (seconds):")
	yPos = yPos - 22

	local minSlider = CreateFrame("Slider", nil, sc, "OptionsSliderTemplate")
	minSlider:SetSize(200, 17)
	minSlider:SetPoint("TOPLEFT", 10, yPos)
	minSlider:SetMinMaxValues(0.5, 15)
	minSlider:SetValueStep(0.5)
	minSlider:SetObeyStepOnDrag(true)
	minSlider:SetValue(EnchantBroDB.respondDelayMin or 2.0)
	minSlider.Low:SetText("0.5s")
	minSlider.High:SetText("15s")
	minSlider.Text:SetText(string.format("Min: %.1fs", EnchantBroDB.respondDelayMin or 2.0))
	minSlider:SetScript("OnValueChanged", function(self, value)
		EnchantBroDB.respondDelayMin = value
		self.Text:SetText(string.format("Min: %.1fs", value))
	end)

	local maxSlider = CreateFrame("Slider", nil, sc, "OptionsSliderTemplate")
	maxSlider:SetSize(200, 17)
	maxSlider:SetPoint("LEFT", minSlider, "RIGHT", 40, 0)
	maxSlider:SetMinMaxValues(1, 30)
	maxSlider:SetValueStep(0.5)
	maxSlider:SetObeyStepOnDrag(true)
	maxSlider:SetValue(EnchantBroDB.respondDelayMax or 5.0)
	maxSlider.Low:SetText("1s")
	maxSlider.High:SetText("30s")
	maxSlider.Text:SetText(string.format("Max: %.1fs", EnchantBroDB.respondDelayMax or 5.0))
	maxSlider:SetScript("OnValueChanged", function(self, value)
		EnchantBroDB.respondDelayMax = value
		self.Text:SetText(string.format("Max: %.1fs", value))
	end)
	yPos = yPos - 45

	-- Per-player cooldown slider
	local cooldownLabel = sc:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	cooldownLabel:SetPoint("TOPLEFT", 5, yPos)
	cooldownLabel:SetText("Per-Player Cooldown:")
	local cooldownHint = sc:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	cooldownHint:SetPoint("LEFT", cooldownLabel, "RIGHT", 6, 0)
	cooldownHint:SetText("|cff888888(how long before responding to the same player again)|r")
	yPos = yPos - 22

	local cooldownSlider = CreateFrame("Slider", nil, sc, "OptionsSliderTemplate")
	cooldownSlider:SetSize(200, 17)
	cooldownSlider:SetPoint("TOPLEFT", 10, yPos)
	cooldownSlider:SetMinMaxValues(10, 300)
	cooldownSlider:SetValueStep(5)
	cooldownSlider:SetObeyStepOnDrag(true)
	cooldownSlider:SetValue(EnchantBroDB.respondCooldown or 60)
	cooldownSlider.Low:SetText("10s")
	cooldownSlider.High:SetText("5m")
	cooldownSlider.Text:SetText(string.format("Cooldown: %ds", EnchantBroDB.respondCooldown or 60))
	cooldownSlider:SetScript("OnValueChanged", function(self, value)
		EnchantBroDB.respondCooldown = value
		self.Text:SetText(string.format("Cooldown: %ds", value))
	end)
	yPos = yPos - 45

	-- Fuzzy matching controls
	local fuzzyLabel = sc:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	fuzzyLabel:SetPoint("TOPLEFT", 5, yPos)
	fuzzyLabel:SetText("Fuzzy Matching:")
	local fuzzyHint = sc:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	fuzzyHint:SetPoint("LEFT", fuzzyLabel, "RIGHT", 6, 0)
	fuzzyHint:SetText("|cff888888(catches typos — set distance to 0 to disable)|r")
	yPos = yPos - 22

	local fuzzyMinSlider = CreateFrame("Slider", nil, sc, "OptionsSliderTemplate")
	fuzzyMinSlider:SetSize(200, 17)
	fuzzyMinSlider:SetPoint("TOPLEFT", 10, yPos)
	fuzzyMinSlider:SetMinMaxValues(3, 10)
	fuzzyMinSlider:SetValueStep(1)
	fuzzyMinSlider:SetObeyStepOnDrag(true)
	fuzzyMinSlider:SetValue(EnchantBroDB.fuzzyMinLen or 5)
	fuzzyMinSlider.Low:SetText("3")
	fuzzyMinSlider.High:SetText("10")
	fuzzyMinSlider.Text:SetText(string.format("Min Length: %d", EnchantBroDB.fuzzyMinLen or 5))
	fuzzyMinSlider:SetScript("OnValueChanged", function(self, value)
		EnchantBroDB.fuzzyMinLen = value
		self.Text:SetText(string.format("Min Length: %d", value))
	end)

	local fuzzyDistSlider = CreateFrame("Slider", nil, sc, "OptionsSliderTemplate")
	fuzzyDistSlider:SetSize(200, 17)
	fuzzyDistSlider:SetPoint("LEFT", fuzzyMinSlider, "RIGHT", 40, 0)
	fuzzyDistSlider:SetMinMaxValues(0, 3)
	fuzzyDistSlider:SetValueStep(1)
	fuzzyDistSlider:SetObeyStepOnDrag(true)
	fuzzyDistSlider:SetValue(EnchantBroDB.fuzzyMaxDist or 1)
	fuzzyDistSlider.Low:SetText("0")
	fuzzyDistSlider.High:SetText("3")
	fuzzyDistSlider.Text:SetText(string.format("Max Distance: %d", EnchantBroDB.fuzzyMaxDist or 1))
	fuzzyDistSlider:SetScript("OnValueChanged", function(self, value)
		EnchantBroDB.fuzzyMaxDist = value
		self.Text:SetText(string.format("Max Distance: %d", value))
	end)
	yPos = yPos - 45

	-- Positive indicators
	local posLabel = sc:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	posLabel:SetPoint("TOPLEFT", 5, yPos)
	posLabel:SetText("Positive Indicators (comma-separated, Enter to save):")
	yPos = yPos - 16

	local posBox = CreateFrame("EditBox", nil, sc, "InputBoxTemplate")
	posBox:SetSize(520, 20)
	posBox:SetPoint("TOPLEFT", 10, yPos)
	posBox:SetAutoFocus(false)
	posBox:SetMaxLetters(500)
	posBox:SetText(table.concat(EnchantBroDB.positiveIndicators, ", "))
	posBox:SetScript("OnEnterPressed", function(self)
		local indicators = {}
		for word in self:GetText():gmatch("[^,]+") do
			word = word:lower():trim()
			if word ~= "" then
				table.insert(indicators, word)
			end
		end
		EnchantBroDB.positiveIndicators = indicators
		self:ClearFocus()
		Print("Positive indicators updated (" .. #indicators .. " total).")
	end)
	posBox:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
	end)
	yPos = yPos - 30

	-- Negative indicators
	local negLabel = sc:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	negLabel:SetPoint("TOPLEFT", 5, yPos)
	negLabel:SetText("Negative Indicators (comma-separated, Enter to save):")
	yPos = yPos - 16

	local negBox = CreateFrame("EditBox", nil, sc, "InputBoxTemplate")
	negBox:SetSize(520, 20)
	negBox:SetPoint("TOPLEFT", 10, yPos)
	negBox:SetAutoFocus(false)
	negBox:SetMaxLetters(500)
	negBox:SetText(table.concat(EnchantBroDB.negativeIndicators, ", "))
	negBox:SetScript("OnEnterPressed", function(self)
		local indicators = {}
		for word in self:GetText():gmatch("[^,]+") do
			word = word:lower():trim()
			if word ~= "" then
				table.insert(indicators, word)
			end
		end
		EnchantBroDB.negativeIndicators = indicators
		self:ClearFocus()
		Print("Negative indicators updated (" .. #indicators .. " total).")
	end)
	negBox:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
	end)
	yPos = yPos - 30

	-- === GENERIC ENCHANTER REQUESTS ===
	local genHeader = sc:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	genHeader:SetPoint("TOPLEFT", 5, yPos)
	genHeader:SetText("|cffffcc00--- Generic Enchanter Requests ---|r")
	yPos = yPos - 18

	local genericToggle = CreateCheckbox(
		sc,
		'Match generic requests (e.g., "LF enchanter")',
		nil,
		function(self, checked)
			EnchantBroDB.genericEnabled = checked
		end
	)
	genericToggle:SetPoint("TOPLEFT", 5, yPos)
	genericToggle:SetChecked(EnchantBroDB.genericEnabled)
	yPos = yPos - 26

	local genPhrasesLabel = sc:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	genPhrasesLabel:SetPoint("TOPLEFT", 5, yPos)
	genPhrasesLabel:SetText("Generic Phrases (comma-separated, Enter to save):")
	yPos = yPos - 16

	local genPhrasesBox = CreateFrame("EditBox", nil, sc, "InputBoxTemplate")
	genPhrasesBox:SetSize(520, 20)
	genPhrasesBox:SetPoint("TOPLEFT", 10, yPos)
	genPhrasesBox:SetAutoFocus(false)
	genPhrasesBox:SetMaxLetters(500)
	genPhrasesBox:SetText(table.concat(EnchantBroDB.genericPhrases or {}, ", "))
	genPhrasesBox:SetScript("OnEnterPressed", function(self)
		local phrases = {}
		for phrase in self:GetText():gmatch("[^,]+") do
			phrase = phrase:lower():trim()
			if phrase ~= "" then
				phrases[#phrases + 1] = phrase
			end
		end
		EnchantBroDB.genericPhrases = phrases
		self:ClearFocus()
		if EnchantBro.RebuildMatchCache then
			EnchantBro.RebuildMatchCache()
		end
		Print("Generic phrases updated (" .. #phrases .. " total).")
	end)
	genPhrasesBox:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
	end)
	yPos = yPos - 26

	local genRespLabel = sc:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	genRespLabel:SetPoint("TOPLEFT", 5, yPos)
	genRespLabel:SetText("Generic Response (whispered to requester):")
	yPos = yPos - 16

	local genRespBox = CreateFrame("EditBox", nil, sc, "InputBoxTemplate")
	genRespBox:SetSize(520, 20)
	genRespBox:SetPoint("TOPLEFT", 10, yPos)
	genRespBox:SetAutoFocus(false)
	genRespBox:SetMaxLetters(250)
	genRespBox:SetText(EnchantBroDB.genericResponse or "")
	genRespBox:SetScript("OnTextChanged", function(self)
		EnchantBroDB.genericResponse = self:GetText()
	end)
	genRespBox:SetScript("OnEnterPressed", function(self)
		self:ClearFocus()
	end)
	genRespBox:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
	end)
	yPos = yPos - 30

	-- === WHISPER AUTO-INVITE ===
	local whisperHeader = sc:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	whisperHeader:SetPoint("TOPLEFT", 5, yPos)
	whisperHeader:SetText("|cffffcc00--- Whisper Auto-Invite ---|r")
	yPos = yPos - 18

	local whisperToggle = CreateCheckbox(sc, 'Auto-invite on whisper (e.g., "inv")', nil, function(self, checked)
		EnchantBroDB.whisperInviteEnabled = checked
	end)
	whisperToggle:SetPoint("TOPLEFT", 5, yPos)
	whisperToggle:SetChecked(EnchantBroDB.whisperInviteEnabled)
	yPos = yPos - 26

	local whisperPhrasesLabel = sc:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	whisperPhrasesLabel:SetPoint("TOPLEFT", 5, yPos)
	whisperPhrasesLabel:SetText("Whisper Invite Phrases (comma-separated, Enter to save):")
	yPos = yPos - 16

	local whisperPhrasesBox = CreateFrame("EditBox", nil, sc, "InputBoxTemplate")
	whisperPhrasesBox:SetSize(520, 20)
	whisperPhrasesBox:SetPoint("TOPLEFT", 10, yPos)
	whisperPhrasesBox:SetAutoFocus(false)
	whisperPhrasesBox:SetMaxLetters(300)
	whisperPhrasesBox:SetText(table.concat(EnchantBroDB.whisperInvitePhrases or {}, ", "))
	whisperPhrasesBox:SetScript("OnEnterPressed", function(self)
		local phrases = {}
		for phrase in self:GetText():gmatch("[^,]+") do
			phrase = phrase:lower():trim()
			if phrase ~= "" then
				phrases[#phrases + 1] = phrase
			end
		end
		EnchantBroDB.whisperInvitePhrases = phrases
		self:ClearFocus()
		if EnchantBro.RebuildMatchCache then
			EnchantBro.RebuildMatchCache()
		end
		Print("Whisper phrases updated (" .. #phrases .. " total).")
	end)
	whisperPhrasesBox:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
	end)
	yPos = yPos - 20

	-- === SYNONYM GROUPS ===
	yPos = yPos - 10
	local synHeader = sc:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	synHeader:SetPoint("TOPLEFT", 5, yPos)
	synHeader:SetText("|cffffcc00Word Synonyms|r  |cff888888(first word = canonical, rest = aliases)|r")
	yPos = yPos - 16

	local synHint = sc:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	synHint:SetPoint("TOPLEFT", 5, yPos)
	synHint:SetText("|cff888888One group per line. Words separated by commas. Press Enter to save.|r")
	yPos = yPos - 16

	local synBox = CreateFrame("EditBox", nil, sc, "InputBoxTemplate")
	synBox:SetSize(500, 200)
	synBox:SetPoint("TOPLEFT", 10, yPos)
	synBox:SetAutoFocus(false)
	synBox:SetMaxLetters(2000)
	synBox:SetMultiLine(true)
	synBox:SetFontObject("GameFontHighlightSmall")

	-- Background for the multi-line box
	local synBg = synBox:CreateTexture(nil, "BACKGROUND")
	synBg:SetAllPoints()
	synBg:SetColorTexture(0, 0, 0, 0.3)

	-- Serialize synonym groups to editable text
	local function SynGroupsToText()
		local lines = {}
		for _, group in ipairs(EnchantBroDB.synonymGroups or {}) do
			lines[#lines + 1] = table.concat(group, ", ")
		end
		return table.concat(lines, "\n")
	end

	-- Parse edited text back to synonym groups
	local function TextToSynGroups(text)
		local groups = {}
		for line in text:gmatch("[^\n]+") do
			local words = {}
			for word in line:gmatch("[^,]+") do
				word = word:lower():match("^%s*(.-)%s*$")
				if word ~= "" then
					words[#words + 1] = word
				end
			end
			if #words >= 2 then
				groups[#groups + 1] = words
			end
		end
		return groups
	end

	synBox:SetText(SynGroupsToText())

	local synSaveBtn = CreateButton(sc, "Save Synonyms", 100, 20, function()
		EnchantBroDB.synonymGroups = TextToSynGroups(synBox:GetText())
		synBox:ClearFocus()
		if EnchantBro.DeduplicatePhrases then
			EnchantBro.DeduplicatePhrases()
		end
		if EnchantBro.RebuildMatchCache then
			EnchantBro.RebuildMatchCache()
		end
		Print("Synonyms updated (" .. #EnchantBroDB.synonymGroups .. " groups).")
	end)
	synSaveBtn:SetPoint("TOPLEFT", 10, yPos - 205)
	yPos = yPos - 230

	-- Set scroll content height
	sc:SetHeight(math.abs(yPos) + 10)

	container.Refresh = function()
		masterToggle:SetChecked(EnchantBroDB.enabled)
		inviteToggle:SetChecked(EnchantBroDB.autoInvite)
		respondToggle:SetChecked(EnchantBroDB.autoRespond)
		for key, toggle in pairs(channelToggles) do
			toggle:SetChecked(EnchantBroDB[key])
		end
		markToggle:SetChecked(EnchantBroDB.autoMark)
		templateBox:SetText(EnchantBroDB.responseTemplate or "")
		minSlider:SetValue(EnchantBroDB.respondDelayMin or 2.0)
		maxSlider:SetValue(EnchantBroDB.respondDelayMax or 5.0)
		fuzzyMinSlider:SetValue(EnchantBroDB.fuzzyMinLen or 5)
		fuzzyDistSlider:SetValue(EnchantBroDB.fuzzyMaxDist or 1)
		posBox:SetText(table.concat(EnchantBroDB.positiveIndicators, ", "))
		negBox:SetText(table.concat(EnchantBroDB.negativeIndicators, ", "))
		genericToggle:SetChecked(EnchantBroDB.genericEnabled)
		genPhrasesBox:SetText(table.concat(EnchantBroDB.genericPhrases or {}, ", "))
		genRespBox:SetText(EnchantBroDB.genericResponse or "")
		whisperToggle:SetChecked(EnchantBroDB.whisperInviteEnabled)
		whisperPhrasesBox:SetText(table.concat(EnchantBroDB.whisperInvitePhrases or {}, ", "))
		synBox:SetText(SynGroupsToText())
		UpdatePreview()
	end
end

-- ============================================================================
-- Tab: Dashboard (stats + completions)
-- ============================================================================
local function BuildDashboardTab(container)
	local scrollFrame, scrollContent = CreateScrollFrame(container, 530, 440)
	scrollFrame:SetPoint("TOPLEFT", 0, 0)
	scrollFrame:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -25, 25)

	local elements = {}

	local function Populate()
		for _, el in ipairs(elements) do
			el:Hide()
			el:SetParent(nil)
		end
		wipe(elements)

		local stats = EnchantBroDB.stats or {}
		local completions = EnchantBroDB.completions or {}
		local yOffset = 0

		local FormatMoney = EnchantBro.FormatMoney or function(c)
			return c .. "c"
		end

		-- === CURRENT SESSION ===
		local session = EnchantBro.GetCurrentSession and EnchantBro.GetCurrentSession()
		if session then
			local sessionHeader = scrollContent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
			sessionHeader:SetPoint("TOPLEFT", 5, yOffset)
			sessionHeader:SetText("|cff00ff00--- Current Session ---|r")
			elements[#elements + 1] = sessionHeader
			yOffset = yOffset - 16

			local elapsed = time() - session.startTime
			local mins = math.floor(elapsed / 60)
			local sessionText = scrollContent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			sessionText:SetPoint("TOPLEFT", 5, yOffset)
			sessionText:SetText(
				"Duration: |cff00ff00"
					.. mins
					.. "m|r    "
					.. "Matches: |cff00ff00"
					.. session.matches
					.. "|r    "
					.. "Enchants: |cff00ff00"
					.. session.completions
					.. "|r    "
					.. "Tips: |cff00ff00"
					.. FormatMoney(session.tips)
					.. "|r"
			)
			elements[#elements + 1] = sessionText
			yOffset = yOffset - 18
		end

		-- === RECENT SESSIONS ===
		local sessions = EnchantBroDB.sessions or {}
		if #sessions > 0 then
			local sessHeader = scrollContent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
			sessHeader:SetPoint("TOPLEFT", 5, yOffset)
			sessHeader:SetText("|cffffcc00--- Recent Sessions ---|r")
			elements[#elements + 1] = sessHeader
			yOffset = yOffset - 16

			for i = 1, math.min(10, #sessions) do
				local s = sessions[i]
				local duration = (s.endTime or s.startTime) - s.startTime
				local mins = math.floor(duration / 60)
				local avgTip = s.completions > 0 and math.floor(s.tips / s.completions) or 0

				local sessRow = scrollContent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
				sessRow:SetPoint("TOPLEFT", 5, yOffset)
				sessRow:SetJustifyH("LEFT")
				sessRow:SetText(
					date("%m/%d %H:%M", s.startTime)
						.. "  "
						.. "|cffaaaaaa"
						.. mins
						.. "m|r  "
						.. "Matches: "
						.. s.matches
						.. "  "
						.. "Enchants: "
						.. s.completions
						.. "  "
						.. "Tips: |cff00ff00"
						.. FormatMoney(s.tips)
						.. "|r  "
						.. "|cffaaaaaa~"
						.. FormatMoney(avgTip)
						.. "/ea|r"
				)
				elements[#elements + 1] = sessRow
				yOffset = yOffset - 16
			end
			yOffset = yOffset - 6
		end

		-- === SUMMARY ===
		local summaryHeader = scrollContent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		summaryHeader:SetPoint("TOPLEFT", 5, yOffset)
		summaryHeader:SetText("|cffffcc00--- Summary ---|r")
		elements[#elements + 1] = summaryHeader
		yOffset = yOffset - 18

		local totalMatches = 0
		for _, count in pairs(stats.matchesByEnchant or {}) do
			totalMatches = totalMatches + count
		end

		-- Compute earnings by time window from completion data
		local now = time()
		local oneHour = 3600
		local oneDay = 86400
		local oneWeek = 604800
		local tips1h, tips24h, tips7d = 0, 0, 0
		local count1h, count24h, count7d, countAll = 0, 0, 0, 0
		local tipsAll = EnchantBroDB.totalTips or 0

		for _, entry in ipairs(completions) do
			local tip = entry.tip or 0
			local age = now - (entry.time or 0)
			countAll = countAll + 1
			if age <= oneWeek then
				tips7d = tips7d + tip
				count7d = count7d + 1
			end
			if age <= oneDay then
				tips24h = tips24h + tip
				count24h = count24h + 1
			end
			if age <= oneHour then
				tips1h = tips1h + tip
				count1h = count1h + 1
			end
		end

		local avgTip = countAll > 0 and math.floor(tipsAll / countAll) or 0

		-- Row 1: match + completion totals
		local summaryText = scrollContent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		summaryText:SetPoint("TOPLEFT", 5, yOffset)
		summaryText:SetJustifyH("LEFT")
		summaryText:SetText(
			"Total matches: |cff00ff00"
				.. totalMatches
				.. "|r    "
				.. "Enchants done: |cff00ff00"
				.. countAll
				.. "|r    "
				.. "Avg tip: |cff00ff00"
				.. FormatMoney(avgTip)
				.. "|r"
		)
		elements[#elements + 1] = summaryText
		yOffset = yOffset - 16

		-- Row 2: earnings breakdown
		local earningsHeader = scrollContent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		earningsHeader:SetPoint("TOPLEFT", 5, yOffset)
		earningsHeader:SetText("|cffffcc00Earnings:|r")
		elements[#elements + 1] = earningsHeader
		yOffset = yOffset - 16

		local periods = {
			{ label = "Last hour", tips = tips1h, count = count1h },
			{ label = "Last 24h", tips = tips24h, count = count24h },
			{ label = "Last 7 days", tips = tips7d, count = count7d, maxCount = EnchantBro.MAX_COMPLETIONS },
			{ label = "All time", tips = tipsAll, hideCount = true },
		}

		for _, p in ipairs(periods) do
			local row = CreateFrame("Frame", nil, scrollContent)
			row:SetSize(520, 16)
			row:SetPoint("TOPLEFT", 5, yOffset)

			local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			label:SetPoint("LEFT", 5, 0)
			label:SetText(p.label .. ":")

			local earned = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			earned:SetPoint("LEFT", 100, 0)
			local color = p.tips > 0 and "|cff00ff00" or "|cff888888"
			earned:SetText(color .. FormatMoney(p.tips) .. "|r")

			local cnt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			cnt:SetPoint("LEFT", 250, 0)
			if not p.hideCount then
				local countText = p.count .. " enchants"
				if p.maxCount and p.count >= p.maxCount then
					countText = countText .. "+"
				end
				cnt:SetText("|cffaaaaaa(" .. countText .. ")|r")
			end

			local rate = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			rate:SetPoint("LEFT", 360, 0)
			if p.count and p.count > 0 then
				rate:SetText("|cffaaaaaa~" .. FormatMoney(math.floor(p.tips / p.count)) .. "/ea|r")
			end

			elements[#elements + 1] = row
			yOffset = yOffset - 17
		end

		yOffset = yOffset - 6

		-- === RECENT COMPLETIONS & TIPS ===
		local compHeader = scrollContent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		compHeader:SetPoint("TOPLEFT", 5, yOffset)
		compHeader:SetText("|cffffcc00--- Recent Completions & Tips ---|r")
		elements[#elements + 1] = compHeader
		yOffset = yOffset - 16

		for i = 1, math.min(20, #completions) do
			local entry = completions[i]
			local row = scrollContent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			row:SetPoint("TOPLEFT", 5, yOffset)
			row:SetJustifyH("LEFT")
			local displayName = entry.enchant:match("^.-%-%s*(.+)$") or entry.enchant
			local tipStr = entry.tip > 0 and ("|cff00ff00" .. FormatMoney(entry.tip) .. "|r") or "|cff555555no tip|r"
			row:SetText(
				date("%m/%d %H:%M", entry.time)
					.. "  "
					.. "|cffffcc00"
					.. (entry.target or "?")
					.. "|r  "
					.. displayName
					.. "  "
					.. tipStr
			)
			elements[#elements + 1] = row

			-- Edit button
			local idx = i
			local editBtn = CreateButton(scrollContent, "Edit", 35, 15, function()
				EnchantBro.ShowTipEditPopup(idx)
			end)
			editBtn:SetPoint("LEFT", row, "RIGHT", 5, 0)
			elements[#elements + 1] = editBtn

			-- Delete button
			local delBtn = CreateButton(scrollContent, "Del", 30, 15, function()
				EnchantBro.ShowDeleteCompletionPopup(idx)
			end)
			delBtn:SetPoint("LEFT", editBtn, "RIGHT", 3, 0)
			elements[#elements + 1] = delBtn

			yOffset = yOffset - 16
		end

		if #completions == 0 then
			local empty = scrollContent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
			empty:SetPoint("TOPLEFT", 10, yOffset)
			empty:SetText("|cff888888No completions recorded. Enchant someone via trade to track!|r")
			elements[#elements + 1] = empty
			yOffset = yOffset - 16
		end

		yOffset = yOffset - 8

		-- === TIPS BY ENCHANT ===
		local tipsByEnchantHeader = scrollContent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		tipsByEnchantHeader:SetPoint("TOPLEFT", 5, yOffset)
		tipsByEnchantHeader:SetText("|cffffcc00--- Tips by Enchant ---|r")
		elements[#elements + 1] = tipsByEnchantHeader
		yOffset = yOffset - 16

		-- Use persistent per-enchant tip aggregates
		local tipsByEnchant = EnchantBroDB.tipsByEnchant or {}

		local tipEnchantList = {}
		for name, data in pairs(tipsByEnchant) do
			tipEnchantList[#tipEnchantList + 1] = { name = name, total = data.total, count = data.count }
		end
		table.sort(tipEnchantList, function(a, b)
			return a.total > b.total
		end)

		local maxTipTotal = tipEnchantList[1] and tipEnchantList[1].total or 1

		for _, entry in ipairs(tipEnchantList) do
			local row = CreateFrame("Frame", nil, scrollContent)
			row:SetSize(520, 16)
			row:SetPoint("TOPLEFT", 5, yOffset)

			local barBg = row:CreateTexture(nil, "BACKGROUND")
			barBg:SetHeight(14)
			barBg:SetPoint("LEFT", 0, 0)
			local barWidth = math.max(4, (entry.total / maxTipTotal) * 300)
			barBg:SetWidth(barWidth)
			barBg:SetColorTexture(0.6, 0.5, 0.0, 0.4)

			local displayName = entry.name:match("^.-%-%s*(.+)$") or entry.name
			local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			label:SetPoint("LEFT", 4, 0)
			label:SetText(displayName)

			local tipText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			tipText:SetPoint("RIGHT", row, "RIGHT", -5, 0)
			local avg = entry.count > 0 and math.floor(entry.total / entry.count) or 0
			tipText:SetText(
				"|cff00ff00"
					.. FormatMoney(math.floor(entry.total))
					.. "|r  |cffaaaaaa("
					.. entry.count
					.. "x, ~"
					.. FormatMoney(avg)
					.. "/ea)|r"
			)

			elements[#elements + 1] = row
			yOffset = yOffset - 17
		end

		if #tipEnchantList == 0 then
			local empty = scrollContent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
			empty:SetPoint("TOPLEFT", 10, yOffset)
			empty:SetText("|cff888888No tip data yet.|r")
			elements[#elements + 1] = empty
			yOffset = yOffset - 16
		end

		yOffset = yOffset - 8

		-- === MATCHES BY ENCHANT ===
		local enchantHeader = scrollContent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		enchantHeader:SetPoint("TOPLEFT", 5, yOffset)
		enchantHeader:SetText("|cffffcc00--- Matches by Enchant ---|r")
		elements[#elements + 1] = enchantHeader
		yOffset = yOffset - 16

		-- Sort by count descending
		local enchantList = {}
		for name, count in pairs(stats.matchesByEnchant or {}) do
			enchantList[#enchantList + 1] = { name = name, count = count }
		end
		table.sort(enchantList, function(a, b)
			return a.count > b.count
		end)

		local maxCount = enchantList[1] and enchantList[1].count or 1

		for _, entry in ipairs(enchantList) do
			local row = CreateFrame("Frame", nil, scrollContent)
			row:SetSize(520, 16)
			row:SetPoint("TOPLEFT", 5, yOffset)

			-- Bar background
			local barBg = row:CreateTexture(nil, "BACKGROUND")
			barBg:SetHeight(14)
			barBg:SetPoint("LEFT", 0, 0)
			local barWidth = math.max(4, (entry.count / maxCount) * 300)
			barBg:SetWidth(barWidth)
			barBg:SetColorTexture(0.0, 0.5, 0.8, 0.4)

			local displayName = entry.name:match("^.-%-%s*(.+)$") or entry.name
			local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			label:SetPoint("LEFT", 4, 0)
			label:SetText(displayName)

			local countText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			countText:SetPoint("RIGHT", row, "RIGHT", -5, 0)
			countText:SetText("|cff00ff00" .. entry.count .. "|r")

			elements[#elements + 1] = row
			yOffset = yOffset - 17
		end

		if #enchantList == 0 then
			local empty = scrollContent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
			empty:SetPoint("TOPLEFT", 10, yOffset)
			empty:SetText("|cff888888No matches recorded yet.|r")
			elements[#elements + 1] = empty
			yOffset = yOffset - 16
		end

		yOffset = yOffset - 8

		-- === MATCHES BY HOUR ===
		local hourHeader = scrollContent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		hourHeader:SetPoint("TOPLEFT", 5, yOffset)
		hourHeader:SetText("|cffffcc00--- Peak Hours (server time) ---|r")
		elements[#elements + 1] = hourHeader
		yOffset = yOffset - 16

		local hourData = stats.matchesByHour or {}
		local maxHourCount = 1
		for h = 0, 23 do
			if (hourData[h] or 0) > maxHourCount then
				maxHourCount = hourData[h]
			end
		end

		-- Compact hour display: 4 rows of 6 hours
		for rowStart = 0, 18, 6 do
			local hourRow = CreateFrame("Frame", nil, scrollContent)
			hourRow:SetSize(520, 18)
			hourRow:SetPoint("TOPLEFT", 5, yOffset)

			for j = 0, 5 do
				local h = rowStart + j
				local count = hourData[h] or 0
				local xOff = j * 88

				local hourLabel = hourRow:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
				hourLabel:SetPoint("TOPLEFT", xOff, 0)
				hourLabel:SetText(string.format("|cffaaaaaa%02d:00|r", h))

				-- Mini bar
				local bar = hourRow:CreateTexture(nil, "ARTWORK")
				bar:SetHeight(10)
				bar:SetPoint("LEFT", xOff + 35, 0)
				local bw = math.max(1, (count / maxHourCount) * 35)
				bar:SetWidth(bw)
				local intensity = count / maxHourCount
				bar:SetColorTexture(1 - intensity, intensity, 0.2, 0.8)

				local cntLabel = hourRow:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
				cntLabel:SetPoint("LEFT", xOff + 72, 0)
				cntLabel:SetText(count > 0 and ("|cff00ff00" .. count .. "|r") or "|cff555555-|r")
			end

			elements[#elements + 1] = hourRow
			yOffset = yOffset - 18
		end

		yOffset = yOffset - 8

		-- === MATCHES BY DAY (last 14 days) ===
		local dayHeader = scrollContent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		dayHeader:SetPoint("TOPLEFT", 5, yOffset)
		dayHeader:SetText("|cffffcc00--- Matches by Day (last 14 days) ---|r")
		elements[#elements + 1] = dayHeader
		yOffset = yOffset - 16

		local dayData = stats.matchesByDay or {}
		local days = {}
		for d, count in pairs(dayData) do
			days[#days + 1] = { day = d, count = count }
		end
		table.sort(days, function(a, b)
			return a.day > b.day
		end) -- newest first

		local maxDayCount = 1
		for i = 1, math.min(14, #days) do
			if days[i].count > maxDayCount then
				maxDayCount = days[i].count
			end
		end

		for i = 1, math.min(14, #days) do
			local entry = days[i]
			local row = CreateFrame("Frame", nil, scrollContent)
			row:SetSize(520, 16)
			row:SetPoint("TOPLEFT", 5, yOffset)

			local barBg = row:CreateTexture(nil, "BACKGROUND")
			barBg:SetHeight(14)
			barBg:SetPoint("LEFT", 80, 0)
			local bw = math.max(4, (entry.count / maxDayCount) * 300)
			barBg:SetWidth(bw)
			barBg:SetColorTexture(0.0, 0.6, 0.3, 0.4)

			local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			label:SetPoint("LEFT", 0, 0)
			label:SetText(entry.day)

			local countText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			countText:SetPoint("LEFT", 84, 0)
			countText:SetText("|cff00ff00" .. entry.count .. "|r")

			elements[#elements + 1] = row
			yOffset = yOffset - 17
		end

		if #days == 0 then
			local empty = scrollContent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
			empty:SetPoint("TOPLEFT", 10, yOffset)
			empty:SetText("|cff888888No daily data yet.|r")
			elements[#elements + 1] = empty
			yOffset = yOffset - 16
		end

		scrollContent:SetHeight(math.max(1, math.abs(yOffset)))
	end

	Populate()
	container.Refresh = Populate
end

-- ============================================================================
-- Tab: Recent Item Trades
-- ============================================================================
local function BuildMatsTab(container)
	local clearBtn = CreateButton(container, "Clear Item Data", 110, 22, function()
		if EnchantBroDB.completions then
			for _, entry in ipairs(EnchantBroDB.completions) do
				entry.itemsReceived = nil
				entry.itemsGiven = nil
				entry.expectedMats = nil
				entry.receivedMats = nil
			end
		end
		EnchantBro.Print("Item tracking data cleared.")
		EnchantBro.RefreshGUI()
	end)
	clearBtn:SetPoint("TOPLEFT", 0, 0)

	local scrollFrame, scrollContent = CreateScrollFrame(container, 530, 415)
	scrollFrame:SetPoint("TOPLEFT", clearBtn, "BOTTOMLEFT", 0, -5)
	scrollFrame:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -25, 0)

	local elements = {}

	local function Populate()
		for _, el in ipairs(elements) do
			el:Hide()
			el:SetParent(nil)
		end
		wipe(elements)

		local completions = EnchantBroDB.completions or {}
		local FormatMoney = EnchantBro.FormatMoney or function(c)
			return c .. "c"
		end
		local yOffset = 0
		local shown = 0

		for _, entry in ipairs(completions) do
			local hasItems = (entry.itemsReceived and #entry.itemsReceived > 0)
				or (entry.itemsGiven and #entry.itemsGiven > 0)
			if hasItems then
				shown = shown + 1
				if shown > 50 then
					break
				end

				-- Header row: time, target, enchant
				local displayName = entry.enchant and (entry.enchant:match("^.-%-%s*(.+)$") or entry.enchant) or "?"
				local tipStr = (entry.tip or 0) > 0 and ("  Tip: |cff00ff00" .. FormatMoney(entry.tip) .. "|r") or ""
				local header = scrollContent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
				header:SetPoint("TOPLEFT", 5, yOffset)
				header:SetText(
					date("%m/%d %H:%M", entry.time)
						.. "  "
						.. "|cffffcc00"
						.. (entry.target or "?")
						.. "|r  "
						.. "|cff00ccff"
						.. displayName
						.. "|r"
						.. tipStr
				)
				elements[#elements + 1] = header
				yOffset = yOffset - 16

				-- Items received from customer
				if entry.itemsReceived and #entry.itemsReceived > 0 then
					local parts = {}
					for _, item in ipairs(entry.itemsReceived) do
						parts[#parts + 1] = item.name .. " x" .. item.count
					end
					local recvText = scrollContent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
					recvText:SetPoint("TOPLEFT", 15, yOffset)
					recvText:SetJustifyH("LEFT")
					recvText:SetText("|cff00ff00Received:|r " .. table.concat(parts, ", "))
					elements[#elements + 1] = recvText
					yOffset = yOffset - 14
				end

				-- Items given to customer
				if entry.itemsGiven and #entry.itemsGiven > 0 then
					local parts = {}
					for _, item in ipairs(entry.itemsGiven) do
						parts[#parts + 1] = item.name .. " x" .. item.count
					end
					local givenText = scrollContent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
					givenText:SetPoint("TOPLEFT", 15, yOffset)
					givenText:SetJustifyH("LEFT")
					givenText:SetText("|cffff8800Given:|r " .. table.concat(parts, ", "))
					elements[#elements + 1] = givenText
					yOffset = yOffset - 14
				end

				yOffset = yOffset - 6
			end
		end

		if shown == 0 then
			local empty = scrollContent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
			empty:SetPoint("TOPLEFT", 10, yOffset)
			empty:SetText("|cff888888No item trades recorded yet.|r")
			elements[#elements + 1] = empty
			yOffset = yOffset - 16
		end

		scrollContent:SetHeight(math.max(1, math.abs(yOffset)))
	end

	Populate()
	container.Refresh = Populate
end

-- ============================================================================
-- Tab: Match Log (false positive tracking)
-- ============================================================================
local function BuildLogTab(container)
	local clearBtn = CreateButton(container, "Clear Log", 80, 22, function()
		wipe(EnchantBroDB.matchLog)
		EnchantBro.RefreshGUI()
	end)
	clearBtn:SetPoint("TOPLEFT", 0, 0)

	local hintLabel = container:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	hintLabel:SetPoint("LEFT", clearBtn, "RIGHT", 10, 0)
	hintLabel:SetText("|cff888888Click 'FP' to flag false positives|r")

	local scrollFrame, scrollContent = CreateScrollFrame(container, 530, 360)
	scrollFrame:SetPoint("TOPLEFT", clearBtn, "BOTTOMLEFT", 0, -5)
	scrollFrame:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -25, 0)

	local logRows = {}

	local function PopulateLog()
		for _, row in ipairs(logRows) do
			row:Hide()
			row:SetParent(nil)
		end
		wipe(logRows)

		local yOffset = 0
		local btnColWidth = 50  -- space reserved for buttons on the right
		for i, entry in ipairs(EnchantBroDB.matchLog) do
			local row = CreateFrame("Frame", nil, scrollContent)
			row:SetWidth(510)
			row:SetPoint("TOPLEFT", 0, yOffset)

			local bg = row:CreateTexture(nil, "BACKGROUND")
			bg:SetAllPoints()
			bg:SetColorTexture(0.1, 0.1, 0.1, (i % 2 == 0) and 0.3 or 0.1)

			local header = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
			header:SetPoint("TOPLEFT", 5, -2)
			header:SetPoint("RIGHT", row, "RIGHT", -btnColWidth, 0)
			header:SetJustifyH("LEFT")
			header:SetWordWrap(true)
			local timeStr = date("%H:%M:%S", entry.time)
			local flagStr = entry.flagged and " |cffff0000[FP]|r" or ""
			header:SetText(
				timeStr
					.. " |cffffcc00"
					.. (entry.sender or "?")
					.. "|r -> |cff00ff00"
					.. (entry.enchantName or "?")
					.. "|r"
					.. flagStr
			)

			local msgText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
			msgText:SetPoint("TOPLEFT", 5, -(2 + header:GetHeight() + 2))
			msgText:SetPoint("RIGHT", row, "RIGHT", -btnColWidth, 0)
			msgText:SetJustifyH("LEFT")
			msgText:SetText("|cffaaaaaa" .. (entry.message or "") .. "|r")
			msgText:SetWordWrap(true)

			-- Size row to fit content
			local rowHeight = 2 + header:GetHeight() + 2 + msgText:GetHeight() + 4
			row:SetHeight(math.max(42, rowHeight))

			-- Buttons in the right column
			if not entry.flagged then
				local fpBtn = CreateButton(row, "FP", 35, 20, function()
					EnchantBro.FlagFalsePositive(i)
				end)
				fpBtn:SetPoint("TOPRIGHT", -5, -2)
			else
				local undoBtn = CreateButton(row, "Undo", 40, 20, function()
					EnchantBro.UndoFalsePositive(i)
				end)
				undoBtn:SetPoint("TOPRIGHT", -5, -2)
			end

			-- Copy button: shows a popup with the message text highlighted for Ctrl+C
			local copyBtn = CreateButton(row, "Copy", 40, 20, function()
				if EnchantBroCopyDialog then
					EnchantBroCopyDialog:Hide()
				end
				local dialog = CreateFrame("Frame", "EnchantBroCopyDialog", UIParent, "BackdropTemplate")
				dialog:SetSize(450, 80)
				dialog:SetPoint("CENTER")
				dialog:SetBackdrop({
					bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
					edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
					tile = true,
					tileSize = 32,
					edgeSize = 16,
					insets = { left = 4, right = 4, top = 4, bottom = 4 },
				})
				dialog:SetFrameStrata("DIALOG")
				dialog:EnableMouse(true)
				dialog:SetMovable(true)
				dialog:RegisterForDrag("LeftButton")
				dialog:SetScript("OnDragStart", dialog.StartMoving)
				dialog:SetScript("OnDragStop", dialog.StopMovingOrSizing)

				local label = dialog:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
				label:SetPoint("TOPLEFT", 12, -10)
				label:SetText("|cff888888Ctrl+C to copy, Esc to close|r")

				local eb = CreateFrame("EditBox", nil, dialog, "InputBoxTemplate")
				eb:SetSize(420, 20)
				eb:SetPoint("BOTTOM", 0, 14)
				eb:SetAutoFocus(true)
				eb:SetText(entry.message or "")
				eb:HighlightText()
				eb:SetScript("OnChar", function(self)
					self:SetText(entry.message or "")
					self:HighlightText()
				end)
				eb:SetScript("OnEscapePressed", function()
					dialog:Hide()
				end)

				dialog:SetScript("OnHide", function(self)
					self:SetParent(nil)
					EnchantBroCopyDialog = nil
				end)
			end)
			copyBtn:SetPoint("TOPRIGHT", -5, -22)

			table.insert(logRows, row)
			yOffset = yOffset - (row:GetHeight() + 2)
		end

		if #EnchantBroDB.matchLog == 0 then
			local empty = scrollContent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
			empty:SetPoint("CENTER", 0, 0)
			empty:SetText("|cff888888No matches yet.|r")
		end

		scrollContent:SetHeight(math.max(1, math.abs(yOffset)))
	end

	PopulateLog()
	container.Refresh = PopulateLog
end

-- ============================================================================
-- Tab: Negative Keywords (learned blocklist)
-- ============================================================================
local function BuildKeywordsTab(container)
	local addLabel = container:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	addLabel:SetPoint("TOPLEFT", 5, 0)
	addLabel:SetText("Add Keyword:")

	local addBox = CreateFrame("EditBox", nil, container, "InputBoxTemplate")
	addBox:SetSize(200, 20)
	addBox:SetPoint("LEFT", addLabel, "RIGHT", 8, 0)
	addBox:SetAutoFocus(false)
	addBox:SetMaxLetters(50)

	local addBtn = CreateButton(container, "Add", 50, 22, function()
		local text = addBox:GetText()
		if text and text:trim() ~= "" then
			EnchantBro.AddNegativeKeyword(text)
			addBox:SetText("")
			EnchantBro.RefreshGUI()
		end
	end)
	addBtn:SetPoint("LEFT", addBox, "RIGHT", 4, 0)

	addBox:SetScript("OnEnterPressed", function(self)
		local text = self:GetText()
		if text and text:trim() ~= "" then
			EnchantBro.AddNegativeKeyword(text)
			self:SetText("")
			EnchantBro.RefreshGUI()
		end
		self:ClearFocus()
	end)
	addBox:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
	end)

	local hintLabel = container:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	hintLabel:SetPoint("TOPLEFT", 5, -28)
	hintLabel:SetText("|cff888888Messages containing these words are ignored even if they match an enchant name.|r")

	local scrollFrame, scrollContent = CreateScrollFrame(container, 530, 340)
	scrollFrame:SetPoint("TOPLEFT", hintLabel, "BOTTOMLEFT", 0, -5)
	scrollFrame:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -25, 0)

	local keywordRows = {}

	local function PopulateKeywords()
		for _, row in ipairs(keywordRows) do
			row:Hide()
			row:SetParent(nil)
		end
		wipe(keywordRows)

		local yOffset = 0
		for i, keyword in ipairs(EnchantBroDB.negativeKeywords) do
			local row = CreateFrame("Frame", nil, scrollContent)
			row:SetSize(510, 22)
			row:SetPoint("TOPLEFT", 0, yOffset)

			local label = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
			label:SetPoint("LEFT", 5, 0)
			label:SetText(keyword)

			local removeBtn = CreateButton(row, "X", 22, 20, function()
				EnchantBro.RemoveNegativeKeyword(keyword)
				EnchantBro.RefreshGUI()
			end)
			removeBtn:SetPoint("RIGHT", -5, 0)

			table.insert(keywordRows, row)
			yOffset = yOffset - 24
		end

		if #EnchantBroDB.negativeKeywords == 0 then
			local empty = scrollContent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
			empty:SetPoint("TOPLEFT", 5, 0)
			empty:SetText("|cff888888No negative keywords yet. Flag false positives in the Match Log tab.|r")
		end

		scrollContent:SetHeight(math.max(1, math.abs(yOffset)))
	end

	PopulateKeywords()
	container.Refresh = PopulateKeywords
end

-- ============================================================================
-- Tab: Players (cooldown cache + permanent ignore list)
-- ============================================================================
local function BuildPlayersTab(container)
	-- Add to ignore
	local addLabel = container:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	addLabel:SetPoint("TOPLEFT", 5, -8)
	addLabel:SetText("Ignore Player:")

	local addBox = CreateFrame("EditBox", nil, container, "InputBoxTemplate")
	addBox:SetSize(150, 20)
	addBox:SetPoint("LEFT", addLabel, "RIGHT", 8, 0)
	addBox:SetAutoFocus(false)
	addBox:SetMaxLetters(30)

	local addBtn = CreateButton(container, "Ignore", 55, 22, function()
		local text = addBox:GetText():trim()
		if text ~= "" then
			if not EnchantBroDB.ignoredPlayers then
				EnchantBroDB.ignoredPlayers = {}
			end
			EnchantBroDB.ignoredPlayers[text] = true
			addBox:SetText("")
			EnchantBro.Print("Permanently ignoring: " .. text)
			EnchantBro.RefreshGUI()
		end
	end)
	addBtn:SetPoint("LEFT", addBox, "RIGHT", 4, 0)

	addBox:SetScript("OnEnterPressed", function(self)
		local text = self:GetText():trim()
		if text ~= "" then
			if not EnchantBroDB.ignoredPlayers then
				EnchantBroDB.ignoredPlayers = {}
			end
			EnchantBroDB.ignoredPlayers[text] = true
			self:SetText("")
			EnchantBro.Print("Permanently ignoring: " .. text)
			EnchantBro.RefreshGUI()
		end
		self:ClearFocus()
	end)
	addBox:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
	end)

	local scrollFrame, scrollContent = CreateScrollFrame(container, 530, 400)
	scrollFrame:SetPoint("TOPLEFT", 0, -36)
	scrollFrame:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -25, 0)

	local rows = {}

	local function Populate()
		for _, row in ipairs(rows) do
			row:Hide()
			row:SetParent(nil)
		end
		wipe(rows)

		local yOffset = 0

		-- === COOLDOWN CACHE ===
		local recentMatches = EnchantBro._recentMatches or {}
		local cooldown = EnchantBro.GetMatchCooldown and EnchantBro.GetMatchCooldown() or 60
		local cooldownHeader = scrollContent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		cooldownHeader:SetPoint("TOPLEFT", 5, yOffset)
		cooldownHeader:SetText("|cffffcc00--- Cooldown Cache (" .. cooldown .. "s) ---|r")
		rows[#rows + 1] = cooldownHeader
		yOffset = yOffset - 16
		local now = GetTime()
		local cooldownCount = 0

		-- Sort by time remaining
		local cooldownList = {}
		for name, matchData in pairs(recentMatches) do
			local matchTime = type(matchData) == "table" and matchData.time or matchData
			local remaining = cooldown - (now - matchTime)
			if remaining > 0 then
				cooldownList[#cooldownList + 1] = { name = name, remaining = remaining }
			end
		end
		table.sort(cooldownList, function(a, b)
			return a.remaining > b.remaining
		end)

		for _, entry in ipairs(cooldownList) do
			local row = CreateFrame("Frame", nil, scrollContent)
			row:SetSize(510, 18)
			row:SetPoint("TOPLEFT", 5, yOffset)

			local nameLabel = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			nameLabel:SetPoint("LEFT", 5, 0)
			nameLabel:SetText("|cffffcc00" .. entry.name .. "|r")

			local timeLabel = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			timeLabel:SetPoint("LEFT", 150, 0)
			timeLabel:SetText(string.format("|cffaaaaaa%.0fs remaining|r", entry.remaining))

			-- Button to permanently ignore
			local ignoreBtn = CreateButton(row, "Ignore", 50, 16, function()
				if not EnchantBroDB.ignoredPlayers then
					EnchantBroDB.ignoredPlayers = {}
				end
				EnchantBroDB.ignoredPlayers[entry.name] = true
				EnchantBro.Print("Permanently ignoring: " .. entry.name)
				EnchantBro.RefreshGUI()
			end)
			ignoreBtn:SetPoint("RIGHT", -150, 0)

			rows[#rows + 1] = row
			yOffset = yOffset - 19
			cooldownCount = cooldownCount + 1
		end

		if cooldownCount == 0 then
			local empty = scrollContent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
			empty:SetPoint("TOPLEFT", 10, yOffset)
			empty:SetText("|cff888888No players on cooldown.|r")
			rows[#rows + 1] = empty
			yOffset = yOffset - 16
		end

		yOffset = yOffset - 10

		-- === PERMANENTLY IGNORED ===
		local ignoreHeader = scrollContent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		ignoreHeader:SetPoint("TOPLEFT", 5, yOffset)
		ignoreHeader:SetText("|cffffcc00--- Permanently Ignored ---|r")
		rows[#rows + 1] = ignoreHeader
		yOffset = yOffset - 16

		local ignoredPlayers = EnchantBroDB.ignoredPlayers or {}
		local sortedIgnored = {}
		for name in pairs(ignoredPlayers) do
			sortedIgnored[#sortedIgnored + 1] = name
		end
		table.sort(sortedIgnored)

		for _, name in ipairs(sortedIgnored) do
			local row = CreateFrame("Frame", nil, scrollContent)
			row:SetSize(510, 20)
			row:SetPoint("TOPLEFT", 5, yOffset)

			local nameLabel = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			nameLabel:SetPoint("LEFT", 5, 0)
			nameLabel:SetText("|cffff8888" .. name .. "|r")

			local removeBtn = CreateButton(row, "Unignore", 65, 18, function()
				EnchantBroDB.ignoredPlayers[name] = nil
				EnchantBro.Print("Unignored: " .. name)
				EnchantBro.RefreshGUI()
			end)
			removeBtn:SetPoint("RIGHT", -150, 0)

			rows[#rows + 1] = row
			yOffset = yOffset - 22
		end

		if #sortedIgnored == 0 then
			local empty = scrollContent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
			empty:SetPoint("TOPLEFT", 10, yOffset)
			empty:SetText("|cff888888No permanently ignored players.|r")
			rows[#rows + 1] = empty
			yOffset = yOffset - 16
		end

		scrollContent:SetHeight(math.max(1, math.abs(yOffset)))
	end

	Populate()
	container.Refresh = Populate
end

-- ============================================================================
-- Tip Edit Popup
-- ============================================================================
local tipPopup = nil

function EnchantBro.ShowTipEditPopup(index)
	local completions = EnchantBroDB.completions
	if not completions or not completions[index] then
		return
	end
	local entry = completions[index]
	local FormatMoney = EnchantBro.FormatMoney or function(c)
		return c .. "c"
	end

	if not tipPopup then
		local f = CreateFrame("Frame", "EnchantBroTipPopup", UIParent, "BasicFrameTemplateWithInset")
		f:SetSize(320, 170)
		f:SetPoint("CENTER")
		f:SetMovable(true)
		f:EnableMouse(true)
		f:RegisterForDrag("LeftButton")
		f:SetScript("OnDragStart", f.StartMoving)
		f:SetScript("OnDragStop", f.StopMovingOrSizing)
		f:SetFrameStrata("FULLSCREEN_DIALOG")
		table.insert(UISpecialFrames, "EnchantBroTipPopup")

		f.TitleText:SetText("|cff00ccffEdit Completion|r")

		f.info = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		f.info:SetPoint("TOPLEFT", 15, -30)
		f.info:SetWidth(290)
		f.info:SetJustifyH("LEFT")

		-- Enchant name edit
		local enchantLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		enchantLabel:SetPoint("TOPLEFT", 15, -55)
		enchantLabel:SetText("Enchant:")

		f.enchantBox = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
		f.enchantBox:SetSize(200, 20)
		f.enchantBox:SetPoint("LEFT", enchantLabel, "RIGHT", 10, 0)
		f.enchantBox:SetAutoFocus(false)
		f.enchantBox:SetMaxLetters(100)

		-- Tip edit
		local tipLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		tipLabel:SetPoint("TOPLEFT", 15, -82)
		tipLabel:SetText("Tip (gold):")

		f.editBox = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
		f.editBox:SetSize(100, 20)
		f.editBox:SetPoint("LEFT", tipLabel, "RIGHT", 10, 0)
		f.editBox:SetAutoFocus(false)
		f.editBox:SetMaxLetters(10)
		f.editBox:SetNumeric(false)

		local saveBtn = CreateButton(f, "Save", 60, 22, function()
			if f.onSave then
				f.onSave()
			end
		end)
		saveBtn:SetPoint("BOTTOMRIGHT", -15, 10)

		local cancelBtn = CreateButton(f, "Cancel", 60, 22, function()
			f:Hide()
		end)
		cancelBtn:SetPoint("RIGHT", saveBtn, "LEFT", -5, 0)

		f.editBox:SetScript("OnEnterPressed", function()
			if f.onSave then f.onSave() end
		end)
		f.editBox:SetScript("OnEscapePressed", function()
			f:Hide()
		end)
		f.enchantBox:SetScript("OnEnterPressed", function()
			if f.onSave then f.onSave() end
		end)
		f.enchantBox:SetScript("OnEscapePressed", function()
			f:Hide()
		end)

		tipPopup = f
	end

	local displayName = entry.enchant:match("^.-%-%s*(.+)$") or entry.enchant
	tipPopup.info:SetText(
		"|cffffcc00"
			.. (entry.target or "?")
			.. "|r  "
			.. date("%m/%d %H:%M", entry.time)
	)
	tipPopup.enchantBox:SetText(entry.enchant or "")
	tipPopup.editBox:SetText(string.format("%.1f", (entry.tip or 0) / 10000))
	tipPopup.enchantBox:SetFocus()
	tipPopup.enchantBox:HighlightText()

	tipPopup.onSave = function()
		-- Update enchant name if changed
		local newEnchant = tipPopup.enchantBox:GetText():trim()
		if newEnchant ~= "" and newEnchant ~= entry.enchant then
			local oldEnchant = entry.enchant
			entry.enchant = newEnchant
			-- Rebuild the enchants array from the display name
			local newNames = {}
			for part in newEnchant:gmatch("[^+]+") do
				newNames[#newNames + 1] = part:trim()
			end
			-- Try to resolve short names back to full enchant names
			if EnchantBroDB.enchants then
				for i, short in ipairs(newNames) do
					for fullName in pairs(EnchantBroDB.enchants) do
						local fullShort = fullName:match("^.-%-%s*(.+)$") or fullName
						if fullShort == short then
							newNames[i] = fullName
							break
						end
					end
				end
			end
			entry.enchants = newNames
			entry.count = #newNames
			-- Update tipsByEnchant aggregates: remove old, add new
			if EnchantBroDB.tipsByEnchant then
				local tipPer = (entry.tip or 0) / math.max(1, #(entry.enchants or {}))
				-- Remove from old enchant aggregates
				local oldNames = {}
				for part in oldEnchant:gmatch("[^+]+") do
					oldNames[#oldNames + 1] = part:trim()
				end
				for _, name in ipairs(oldNames) do
					local agg = EnchantBroDB.tipsByEnchant[name]
					if agg then
						agg.total = agg.total - tipPer
						agg.count = agg.count - 1
					end
				end
				-- Add to new enchant aggregates
				for _, name in ipairs(newNames) do
					if not EnchantBroDB.tipsByEnchant[name] then
						EnchantBroDB.tipsByEnchant[name] = { total = 0, count = 0 }
					end
					local agg = EnchantBroDB.tipsByEnchant[name]
					agg.total = agg.total + tipPer
					agg.count = agg.count + 1
				end
			end
			EnchantBro.Print("Enchant updated: " .. oldEnchant .. " -> " .. newEnchant)
		end

		-- Update tip if changed
		local val = tonumber(tipPopup.editBox:GetText())
		if val then
			local oldTip = entry.tip or 0
			local newTip = math.floor(val * 10000)
			if newTip ~= oldTip then
				entry.tip = newTip
				EnchantBroDB.totalTips = (EnchantBroDB.totalTips or 0) - oldTip + newTip
				-- Update persistent per-enchant tip aggregates
				if EnchantBroDB.tipsByEnchant then
					local names = entry.enchants or { entry.enchant }
					local oldPer = oldTip / #names
					local newPer = newTip / #names
					for _, name in ipairs(names) do
						local agg = EnchantBroDB.tipsByEnchant[name]
						if agg then
							agg.total = agg.total - oldPer + newPer
						end
					end
				end
				-- Update current session if active
				local session = EnchantBro.GetCurrentSession and EnchantBro.GetCurrentSession()
				if session then
					session.tips = session.tips - oldTip + newTip
				end
				EnchantBro.Print("Tip updated: " .. FormatMoney(newTip))
			end
		end
		tipPopup:Hide()
		if EnchantBro.RefreshGUI then
			EnchantBro.RefreshGUI()
		end
	end

	tipPopup:Show()
end

-- ============================================================================
-- Delete Completion Confirmation Popup
-- ============================================================================
local deletePopup = nil

function EnchantBro.ShowDeleteCompletionPopup(index)
	local completions = EnchantBroDB.completions
	if not completions or not completions[index] then return end
	local entry = completions[index]
	local FormatMoney = EnchantBro.FormatMoney or function(c) return c .. "c" end

	if not deletePopup then
		local f = CreateFrame("Frame", "EnchantBroDeletePopup", UIParent, "BasicFrameTemplateWithInset")
		f:SetSize(300, 120)
		f:SetPoint("CENTER")
		f:SetMovable(true)
		f:EnableMouse(true)
		f:RegisterForDrag("LeftButton")
		f:SetScript("OnDragStart", f.StartMoving)
		f:SetScript("OnDragStop", f.StopMovingOrSizing)
		f:SetFrameStrata("FULLSCREEN_DIALOG")
		table.insert(UISpecialFrames, "EnchantBroDeletePopup")

		f.TitleText:SetText("|cffff4444Delete Completion|r")

		f.info = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		f.info:SetPoint("TOPLEFT", 15, -30)
		f.info:SetPoint("RIGHT", f, "RIGHT", -15, 0)
		f.info:SetJustifyH("LEFT")
		f.info:SetWordWrap(true)

		local deleteBtn = CreateButton(f, "Delete", 60, 22, function()
			if f.onDelete then f.onDelete() end
		end)
		deleteBtn:SetPoint("BOTTOMRIGHT", -15, 10)

		local cancelBtn = CreateButton(f, "Cancel", 60, 22, function()
			f:Hide()
		end)
		cancelBtn:SetPoint("RIGHT", deleteBtn, "LEFT", -5, 0)

		f:SetScript("OnKeyDown", function(self, key)
			if key == "ESCAPE" then
				self:SetPropagateKeyboardInput(false)
				self:Hide()
			else
				self:SetPropagateKeyboardInput(true)
			end
		end)

		deletePopup = f
	end

	local displayName = entry.enchant:match("^.-%-%s*(.+)$") or entry.enchant
	local tipStr = (entry.tip or 0) > 0 and (" - " .. FormatMoney(entry.tip)) or ""
	deletePopup.info:SetText(
		"Are you sure you want to delete this completion?\n\n"
			.. "|cffffcc00" .. (entry.target or "?") .. "|r  "
			.. displayName .. tipStr
	)

	deletePopup.onDelete = function()
		local tip = entry.tip or 0
		-- Subtract from totalTips
		EnchantBroDB.totalTips = math.max(0, (EnchantBroDB.totalTips or 0) - tip)
		-- Subtract from per-enchant tip aggregates
		if EnchantBroDB.tipsByEnchant then
			local names = entry.enchants or { entry.enchant }
			local tipPer = tip / #names
			for _, name in ipairs(names) do
				local agg = EnchantBroDB.tipsByEnchant[name]
				if agg then
					agg.total = math.max(0, agg.total - tipPer)
					agg.count = math.max(0, agg.count - 1)
				end
			end
		end
		table.remove(completions, index)
		EnchantBro.Print("|cffff4444Deleted:|r " .. displayName .. " for " .. (entry.target or "?"))
		deletePopup:Hide()
		if EnchantBro.RefreshGUI then
			EnchantBro.RefreshGUI()
		end
	end

	deletePopup:Show()
end

-- ============================================================================
-- Main Frame (wider, taller, proper tab spacing)
-- ============================================================================
local function CreateMainFrame()
	local f = CreateFrame("Frame", "EnchantBroGUI", UIParent, "BasicFrameTemplateWithInset")
	local saved = EnchantBroDB.guiLayout
	f:SetSize(saved and saved.width or 600, saved and saved.height or 550)
	if saved and saved.point then
		f:SetPoint(saved.point, UIParent, saved.relPoint, saved.x, saved.y)
	else
		f:SetPoint("CENTER")
	end
	f:SetMovable(true)
	f:SetResizable(true)
	f:SetResizeBounds(450, 350, 900, 800)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function()
		f:StopMovingOrSizing()
		local point, _, relPoint, x, y = f:GetPoint(1)
		EnchantBroDB.guiLayout = EnchantBroDB.guiLayout or {}
		EnchantBroDB.guiLayout.point = point
		EnchantBroDB.guiLayout.relPoint = relPoint
		EnchantBroDB.guiLayout.x = x
		EnchantBroDB.guiLayout.y = y
	end)
	f:SetFrameStrata("DIALOG")

	-- Resize grip in bottom-right corner
	local resizeBtn = CreateFrame("Button", nil, f)
	resizeBtn:SetSize(16, 16)
	resizeBtn:SetPoint("BOTTOMRIGHT", -2, 2)
	resizeBtn:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	resizeBtn:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	resizeBtn:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	resizeBtn:SetScript("OnMouseDown", function()
		f:StartSizing("BOTTOMRIGHT")
	end)
	resizeBtn:SetScript("OnMouseUp", function()
		f:StopMovingOrSizing()
		local w, h = f:GetSize()
		EnchantBroDB.guiLayout = EnchantBroDB.guiLayout or {}
		EnchantBroDB.guiLayout.width = w
		EnchantBroDB.guiLayout.height = h
	end)

	-- Title
	f.TitleText:SetText("|cff00ccffEnchantBro|r v" .. EnchantBro.version)

	-- Work Orders button (top-right, next to close button)
	local woBtn = CreateButton(f, "Work Orders", 85, 20, function()
		if EnchantBro.ToggleWorkOrderPanel then
			EnchantBro.ToggleWorkOrderPanel()
		end
	end)
	woBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -28, -2)

	-- Close with Escape
	table.insert(UISpecialFrames, "EnchantBroGUI")

	-- Tab bar area (below title, above content)
	local tabBar = CreateFrame("Frame", nil, f)
	tabBar:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -26)
	tabBar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, -26)
	tabBar:SetHeight(28)
	tabBar:SetClipsChildren(true)

	local tabs = {}
	local tabData = {
		{ id = "enchants", label = "Enchants" },
		{ id = "settings", label = "Settings" },
		{ id = "dashboard", label = "Dashboard" },
		{ id = "mats", label = "Mats" },
		{ id = "log", label = "Log" },
		{ id = "players", label = "Players" },
		{ id = "keywords", label = "Neg KW" },
	}

	local tabContainers = {}

	for i, data in ipairs(tabData) do
		local tab = CreateFrame("Button", nil, tabBar, "UIPanelButtonTemplate")
		tab:SetSize(78, 24)
		tab:SetText(data.label)
		if i == 1 then
			tab:SetPoint("BOTTOMLEFT", tabBar, "BOTTOMLEFT", 5, 2)
		else
			tab:SetPoint("LEFT", tabs[i - 1], "RIGHT", 2, 0)
		end

		-- Content container lives below the tab bar with clear separation
		local container = CreateFrame("Frame", nil, f)
		container:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -60)
		container:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 8)
		container:SetClipsChildren(true)
		container:Hide()

		tabContainers[data.id] = container

		tab:SetScript("OnClick", function()
			currentTab = data.id
			for _, tc in pairs(tabContainers) do
				tc:Hide()
			end
			container:Show()
			for _, t in ipairs(tabs) do
				t:SetEnabled(true)
			end
			tab:SetEnabled(false)
			-- Refresh active tab
			if container.Refresh then
				container.Refresh()
			end
		end)

		tabs[i] = tab
	end

	-- Separator line below tabs
	local sep = f:CreateTexture(nil, "ARTWORK")
	sep:SetHeight(1)
	sep:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -55)
	sep:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, -55)
	sep:SetColorTexture(0.4, 0.4, 0.4, 0.8)

	-- Build tab contents
	BuildEnchantsTab(tabContainers["enchants"])
	BuildSettingsTab(tabContainers["settings"])
	BuildDashboardTab(tabContainers["dashboard"])
	BuildMatsTab(tabContainers["mats"])
	BuildPlayersTab(tabContainers["players"])
	BuildLogTab(tabContainers["log"])
	BuildKeywordsTab(tabContainers["keywords"])

	-- Show first tab
	tabContainers["enchants"]:Show()
	tabs[1]:SetEnabled(false)

	f.tabContainers = tabContainers
	f:Hide()
	return f
end

function EnchantBro.ToggleGUI()
	if not mainFrame then
		mainFrame = CreateMainFrame()
	end
	if mainFrame:IsShown() then
		mainFrame:Hide()
	else
		EnchantBro.RefreshGUI()
		mainFrame:Show()
	end
end

function EnchantBro.RefreshGUI()
	if not mainFrame or not mainFrame:IsShown() then
		return
	end
	for _, container in pairs(mainFrame.tabContainers) do
		if container.Refresh and container:IsShown() then
			container.Refresh()
		end
	end
end

-- ============================================================================
-- Minimap button (position saved, can be hidden via /eb minimap)
-- ============================================================================
local minimapBtn = CreateFrame("Button", "EnchantBroMinimapButton", Minimap)
minimapBtn:SetSize(32, 32)
minimapBtn:SetFrameStrata("MEDIUM")
minimapBtn:SetFrameLevel(8)
minimapBtn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

local overlay = minimapBtn:CreateTexture(nil, "OVERLAY")
overlay:SetSize(53, 53)
overlay:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
overlay:SetPoint("TOPLEFT")

local icon = minimapBtn:CreateTexture(nil, "BACKGROUND")
icon:SetSize(20, 20)
icon:SetTexture("Interface\\Icons\\Spell_Holy_GreaterHeal")
icon:SetPoint("CENTER", 0, 0)

local function UpdateMinimapIconColor()
	if EnchantBroDB and EnchantBroDB.enabled then
		icon:SetVertexColor(0.2, 1, 0.2)
	else
		icon:SetVertexColor(1, 0.2, 0.2)
	end
end

EnchantBro.UpdateMinimapIconColor = UpdateMinimapIconColor

local function GetMinimapAngle()
	return EnchantBroDB and EnchantBroDB.minimapAngle or 220
end

local function SaveMinimapAngle(angle)
	if EnchantBroDB then
		EnchantBroDB.minimapAngle = angle
	end
end

local function UpdateMinimapPosition()
	local rad = math.rad(GetMinimapAngle())
	minimapBtn:ClearAllPoints()
	minimapBtn:SetPoint("CENTER", Minimap, "CENTER", math.cos(rad) * 80, math.sin(rad) * 80)
end

local function UpdateMinimapVisibility()
	if EnchantBroDB and EnchantBroDB.hideMinimap then
		minimapBtn:Hide()
	else
		minimapBtn:Show()
		UpdateMinimapPosition()
		UpdateMinimapIconColor()
	end
end

EnchantBro.UpdateMinimapVisibility = UpdateMinimapVisibility

-- Toggle minimap icon visibility
function EnchantBro.ToggleMinimap()
	EnchantBroDB.hideMinimap = not EnchantBroDB.hideMinimap
	UpdateMinimapVisibility()
	EnchantBro.Print("Minimap icon: " .. (EnchantBroDB.hideMinimap and "|cffff0000Hidden|r" or "|cff00ff00Shown|r"))
end

-- Deferred init: position + visibility after saved vars are loaded
local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
	UpdateMinimapVisibility()
end)

minimapBtn:RegisterForDrag("LeftButton")
minimapBtn:SetScript("OnDragStart", function(self)
	self:SetScript("OnUpdate", function(self)
		local mx, my = Minimap:GetCenter()
		local cx, cy = GetCursorPosition()
		local scale = Minimap:GetEffectiveScale()
		local angle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
		SaveMinimapAngle(angle)
		UpdateMinimapPosition()
	end)
end)

minimapBtn:SetScript("OnDragStop", function(self)
	self:SetScript("OnUpdate", nil)
end)

minimapBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
minimapBtn:SetScript("OnClick", function(self, button)
	if button == "RightButton" and IsShiftKeyDown() then
		EnchantBroDB.autoInvite = not EnchantBroDB.autoInvite
		EnchantBro.Print("Auto-invite: " .. (EnchantBroDB.autoInvite and "|cff00ff00ON|r" or "|cffff0000OFF|r"))
		if GameTooltip:IsOwned(self) then
			self:GetScript("OnEnter")(self)
		end
	elseif button == "RightButton" then
		EnchantBro.SetMasterEnabled(not EnchantBroDB.enabled)
		local status = EnchantBroDB.enabled and "|cff00ff00ON|r" or "|cffff0000OFF|r"
		EnchantBro.Print("Master: " .. status)
		if GameTooltip:IsOwned(self) then
			self:GetScript("OnEnter")(self)
		end
	else
		EnchantBro.ToggleGUI()
	end
end)

minimapBtn:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip:AddLine("|cff00ccffEnchantBro|r")
	GameTooltip:AddLine("Left-click: open config", 1, 1, 1)
	GameTooltip:AddLine("Right-click: enable/disable", 1, 1, 1)
	GameTooltip:AddLine("Shift-right-click: toggle auto-invite", 1, 1, 1)
	local status = EnchantBroDB and EnchantBroDB.enabled and "|cff00ff00Active|r" or "|cffff0000Disabled|r"
	GameTooltip:AddLine("Status: " .. status)
	if EnchantBroDB and EnchantBroDB.enabled then
		local inv = EnchantBroDB.autoInvite and "|cff00ff00ON|r" or "|cffff0000OFF|r"
		local resp = EnchantBroDB.autoRespond and "|cff00ff00ON|r" or "|cffff0000OFF|r"
		GameTooltip:AddLine("Invite: " .. inv .. "  Respond: " .. resp)
	end
	GameTooltip:Show()
end)

minimapBtn:SetScript("OnLeave", function()
	GameTooltip:Hide()
end)
