local addonName, addon = ...

-- =========================================================
-- Theme & Color Palette (Matched to Dave's AddOns)
-- =========================================================
local WINDOW_COLOR = { 0.73, 0.60, 0.37 }
local WINDOW_BORDER_COLOR = { 0.48, 0.36, 0.22 }
local GOLD_TEXT_COLOR = { 1, 0.82, 0.30 }
local MUTED_GOLD_COLOR = { 0.95, 0.82, 0.48 }

-- Native Blizzard in-line textures
local ICON_CHECK = "|TInterface\\RAIDFRAME\\ReadyCheck-Ready:15:15:0:0|t"
local ICON_UNCHECK = "|TInterface\\Buttons\\UI-CheckBox-Up:14:14:0:0|t"

-- Data persistence
DavesQuestsDB = DavesQuestsDB or {}
if DavesQuestsDB.x == nil then DavesQuestsDB.x = -20 end
if DavesQuestsDB.y == nil then DavesQuestsDB.y = -80 end
if DavesQuestsDB.point == nil then DavesQuestsDB.point = "TOPRIGHT" end
if DavesQuestsDB.hideBlizzTracker == nil then DavesQuestsDB.hideBlizzTracker = true end
if DavesQuestsDB.lockWindow == nil then DavesQuestsDB.lockWindow = false end
if DavesQuestsDB.isOpen == nil then DavesQuestsDB.isOpen = true end
if DavesQuestsDB.sortMode == nil then DavesQuestsDB.sortMode = "default" end
if DavesQuestsDB.autoPinZone == nil then DavesQuestsDB.autoPinZone = false end

local questRows = {}
local questWindow = nil
local needsRefreshAfterCombat = false
local UpdateOptionsMenu = nil

-- =========================================================
-- Theme Helper Functions
-- =========================================================
local function setTextureColor(texture, r, g, b, a)
    texture:SetTexture("Interface\\Buttons\\WHITE8X8")
    texture:SetVertexColor(r, g, b, a or 1)
end

local function createBorder(frame, color, thickness)
    thickness = thickness or 2
    local top = frame:CreateTexture(nil, "BORDER")
    setTextureColor(top, color[1], color[2], color[3], 1)
    top:SetPoint("TOPLEFT", frame, "TOPLEFT")
    top:SetPoint("TOPRIGHT", frame, "TOPRIGHT")
    top:SetHeight(thickness)

    local bottom = frame:CreateTexture(nil, "BORDER")
    setTextureColor(bottom, color[1], color[2], color[3], 1)
    bottom:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT")
    bottom:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT")
    bottom:SetHeight(thickness)

    local left = frame:CreateTexture(nil, "BORDER")
    setTextureColor(left, color[1], color[2], color[3], 1)
    left:SetPoint("TOPLEFT", frame, "TOPLEFT")
    left:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT")
    left:SetWidth(thickness)

    local right = frame:CreateTexture(nil, "BORDER")
    setTextureColor(right, color[1], color[2], color[3], 1)
    right:SetPoint("TOPRIGHT", frame, "TOPRIGHT")
    right:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT")
    right:SetWidth(thickness)
    
    return { top = top, bottom = bottom, left = left, right = right }
end

local function applyWindowBackground(frame)
    frame.background = frame:CreateTexture(nil, "BACKGROUND")
    frame.background:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Background")
    frame.background:SetAllPoints(frame)
    if frame.background.SetHorizTile then frame.background:SetHorizTile(true) end
    if frame.background.SetVertTile then frame.background:SetVertTile(true) end
end

local function registerEscapeFrame(frameName)
    UISpecialFrames = UISpecialFrames or {}
    for index = 1, #UISpecialFrames do
        if UISpecialFrames[index] == frameName then return end
    end
    table.insert(UISpecialFrames, frameName)
end

local function UpdateEscapeRegistration()
    if not UISpecialFrames then return end
    for i = #UISpecialFrames, 1, -1 do
        if UISpecialFrames[i] == "DavesQuestsFrame" then
            table.remove(UISpecialFrames, i)
        end
    end
    if not DavesQuestsDB.lockWindow then
        table.insert(UISpecialFrames, "DavesQuestsFrame")
    end
end

-- =========================================================
-- Quest Difficulty Colors (Matches In-Game Level Tiers)
-- =========================================================
local function GetDifficultyColor(level, questID)
    local playerLevel = (UnitLevel and UnitLevel("player")) or 1
    local questLevel = tonumber(level)

    if (not questLevel or questLevel <= 0) and questID and C_QuestLog and C_QuestLog.GetQuestDifficultyLevel then
        questLevel = C_QuestLog.GetQuestDifficultyLevel(questID)
    end

    if not questLevel or questLevel <= 0 then
        questLevel = playerLevel
    end

    if GetQuestDifficultyColor then
        local color = GetQuestDifficultyColor(questLevel)
        if type(color) == "table" then
            if color.r and color.g and color.b then
                return color.r, color.g, color.b
            elseif color.GetRGB then
                return color:GetRGB()
            end
        elseif type(color) == "number" then
            local r = color
            local _, g, b = GetQuestDifficultyColor(questLevel)
            if g and b then
                return r, g, b
            end
        end
    end

    -- Fallback difficulty calculation:
    -- Red: 5+ lvls above, Orange: 3-4 lvls above, Yellow: +/- 2 lvls, Green: lower, Gray: trivial
    local diff = questLevel - playerLevel
    if diff >= 5 then
        return 1.00, 0.10, 0.10
    elseif diff >= 3 then
        return 1.00, 0.50, 0.25
    elseif diff >= -2 then
        return 1.00, 0.82, 0.00
    elseif diff >= -7 then
        return 0.25, 0.75, 0.25
    else
        return 0.55, 0.55, 0.55
    end
end

local function GetDifficultyColorHex(level, questID)
    local r, g, b = GetDifficultyColor(level, questID)
    return string.format("|cff%02x%02x%02x", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end

-- =========================================================
-- Hide / Restore Blizzard's Default Objective Tracker
-- =========================================================
local function SuppressBlizzardTracker()
    local tracker = ObjectiveTrackerContainer or ObjectiveTrackerFrame or WatchFrame or QuestWatchFrame
    if not tracker then return end

    local function ApplyTrackerVisibility(f, hide)
        if not f then return end
        if hide then
            f:SetAlpha(0)
            if not InCombatLockdown() then
                f:Hide()
                if f.EnableMouse then f:EnableMouse(false) end
            end
        else
            f:SetAlpha(1)
            if not InCombatLockdown() then
                f:Show()
                if f.EnableMouse then f:EnableMouse(true) end
            end
        end
    end

    ApplyTrackerVisibility(tracker, DavesQuestsDB.hideBlizzTracker)

    if ObjectiveTrackerFrame and ObjectiveTrackerFrame ~= tracker then
        ApplyTrackerVisibility(ObjectiveTrackerFrame, DavesQuestsDB.hideBlizzTracker)
    end
    if QuestWatchFrame and QuestWatchFrame ~= tracker then
        ApplyTrackerVisibility(QuestWatchFrame, DavesQuestsDB.hideBlizzTracker)
    end

    -- Hook tracker once to keep hidden if hideBlizzTracker is true without combat taint
    if not tracker._davesQuestsHooked then
        tracker._davesQuestsHooked = true
        tracker:HookScript("OnShow", function(self)
            if DavesQuestsDB.hideBlizzTracker then
                self:SetAlpha(0)
                if not InCombatLockdown() then
                    self:Hide()
                end
            end
        end)
    end

    if QuestWatchFrame and not QuestWatchFrame._davesQuestsHooked then
        QuestWatchFrame._davesQuestsHooked = true
        QuestWatchFrame:HookScript("OnShow", function(self)
            if DavesQuestsDB.hideBlizzTracker then
                self:SetAlpha(0)
                if not InCombatLockdown() then
                    self:Hide()
                end
            end
        end)
    end
end

-- =========================================================
-- Dave's Notes Synergy
-- =========================================================
local function ExportQuestToDavesNotes(questData)
    if type(DavesNotes_AddItemInfo) ~= "function" then
        DEFAULT_CHAT_FRAME:AddMessage("|cffff3333[Dave's Quests]|r Dave's Notes addon is not loaded.")
        return false
    end

    local title = string.format("Quest: %s", questData.title or "Quest Note")
    local lines = {}
    table.insert(lines, string.format("Zone/Header: %s", questData.header or "World"))
    table.insert(lines, "Objectives:")

    if questData.objectives and #questData.objectives > 0 then
        for _, obj in ipairs(questData.objectives) do
            local mark = obj.finished and "[x] " or "[ ] "
            table.insert(lines, mark .. (obj.text or "Objective"))
        end
    else
        local mark = questData.isComplete and "[x] Complete Quest" or "[ ] Complete Quest"
        table.insert(lines, mark)
    end

    local action = DavesNotes_AddItemInfo(title, table.concat(lines, "\n"))
    if action == "inserted" then
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ff00[Dave's Quests]|r Inserted " .. questData.title .. " into active note.")
    else
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ff00[Dave's Quests]|r Created note for " .. questData.title .. ".")
    end
    return true
end

-- =========================================================
-- Dave's Gather Synergy (Tooltip Scan for Objectives)
-- =========================================================
local function ShowQuestObjectiveTooltip(frame, questData)
    GameTooltip:SetOwner(frame, "ANCHOR_LEFT")
    local r, g, b = GetDifficultyColor(questData and questData.level, questData and questData.questID)
    GameTooltip:AddLine(string.format("[%d] %s", (questData and questData.level) or 0, (questData and questData.title) or "Quest"), r, g, b)
    GameTooltip:AddLine((questData and questData.header) or "General", 0.7, 0.7, 0.7)
    GameTooltip:AddLine(" ")

    if questData.objectives then
        for _, obj in ipairs(questData.objectives) do
            local mark = obj.finished and (ICON_CHECK .. " |cff008800") or (ICON_UNCHECK .. " |cffffffff")
            GameTooltip:AddLine(mark .. (obj.text or "") .. "|r")

            if type(DavesGather_GetLocationsForItem) == "function" and not obj.finished then
                local spots = DavesGather_GetLocationsForItem(obj.text or "")
                if spots and #spots > 0 then
                    for i = 1, math.min(2, #spots) do
                        GameTooltip:AddLine(string.format("   |cffffd100[Gather]|r %s: %s (x%d)", spots[i].zone, spots[i].subZone, spots[i].count), 0.85, 0.75, 0.5)
                    end
                end
            end
        end
    end

    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("<Left-Click: Open Quest Map>", 0.5, 0.8, 1)
    GameTooltip:AddLine("<Alt + Right-Click: Export to Dave's Notes>", 0.48, 0.82, 0.48)
    GameTooltip:Show()
end

-- =========================================================
-- Pin Logic Helper
-- =========================================================
local function GetPinnedIndex(qID)
    if not DavesQuestsDB.pinnedOrder then return nil end
    for i, id in ipairs(DavesQuestsDB.pinnedOrder) do
        if id == qID then return i end
    end
    return nil
end

local function SetQuestPinned(qID, state)
    if not qID then return end
    DavesQuestsDB.pinnedQuests = DavesQuestsDB.pinnedQuests or {}
    DavesQuestsDB.pinnedOrder = DavesQuestsDB.pinnedOrder or {}
    
    if state then
        if not DavesQuestsDB.pinnedQuests[qID] then
            DavesQuestsDB.pinnedQuests[qID] = true
            table.insert(DavesQuestsDB.pinnedOrder, qID)
        end
    else
        DavesQuestsDB.pinnedQuests[qID] = nil
        local idx = GetPinnedIndex(qID)
        if idx then table.remove(DavesQuestsDB.pinnedOrder, idx) end
    end
end

local function SyncZonePins()
    if not DavesQuestsDB or not DavesQuestsDB.autoPinZone then return end
    if not C_QuestLog or not C_QuestLog.GetNumQuestLogEntries then return end

    local currentZone = (GetRealZoneText and GetRealZoneText()) or (GetZoneText and GetZoneText()) or ""
    if currentZone == "" then return end
    local zoneLower = string.lower(currentZone)

    local currentHeader = ""
    local numEntries = C_QuestLog.GetNumQuestLogEntries()
    for index = 1, numEntries do
        local info = C_QuestLog.GetInfo(index)
        if info then
            if info.isHeader then
                currentHeader = info.title or ""
            elseif not info.isHidden and info.questID then
                local inZone = (string.lower(currentHeader) == zoneLower)
                SetQuestPinned(info.questID, inZone)
            end
        end
    end
end

local questContextMenu

-- =========================================================
-- Main Quest Tracker Panel Setup
-- =========================================================
local function BuildQuestWindow()
    if not questContextMenu then
        questContextMenu = CreateFrame("Frame", "DavesQuestsContextMenu", UIParent)
        questContextMenu:SetSize(180, 50)
        questContextMenu:SetFrameStrata("FULLSCREEN_DIALOG")
        questContextMenu:SetClampedToScreen(true)
        questContextMenu:EnableMouse(true)
        questContextMenu:Hide()
        
        local cmBg = questContextMenu:CreateTexture(nil, "BACKGROUND")
        cmBg:SetAllPoints()
        cmBg:SetColorTexture(0.05, 0.05, 0.05, 0.95)
        questContextMenu.borders = createBorder(questContextMenu, {0.6, 0.5, 0.2}, 1)
        
        local pinOpt = CreateFrame("Button", nil, questContextMenu)
        pinOpt:SetSize(170, 20)
        pinOpt:SetPoint("TOP", questContextMenu, "TOP", 0, -5)
        pinOpt.text = pinOpt:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        pinOpt.text:SetPoint("LEFT", 5, 0)
        local pinHl = pinOpt:CreateTexture(nil, "HIGHLIGHT")
        pinHl:SetColorTexture(1, 0.8, 0, 0.3)
        pinHl:SetAllPoints()
        questContextMenu.pinOpt = pinOpt
        
        local closeOpt = CreateFrame("Button", nil, questContextMenu)
        closeOpt:SetSize(170, 20)
        closeOpt:SetPoint("TOP", pinOpt, "BOTTOM", 0, -5)
        closeOpt.text = closeOpt:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        closeOpt.text:SetPoint("LEFT", 5, 0)
        closeOpt.text:SetText("Cancel")
        local closeHl = closeOpt:CreateTexture(nil, "HIGHLIGHT")
        closeHl:SetColorTexture(1, 0.8, 0, 0.3)
        closeHl:SetAllPoints()
        closeOpt:SetScript("OnClick", function() questContextMenu:Hide() end)
        
        questContextMenu:SetScript("OnUpdate", function(self)
            if not self:IsMouseOver() and not (self.owner and self.owner:IsMouseOver()) then
                self:Hide()
            end
        end)
    end
    local frame = CreateFrame("Frame", "DavesQuestsFrame", UIParent)
    frame:SetSize(350, DavesQuestsDB.height or 480)
    frame:SetPoint(DavesQuestsDB.point or "TOPRIGHT", UIParent, DavesQuestsDB.point or "TOPRIGHT", DavesQuestsDB.x or -20, DavesQuestsDB.y or -80)
    
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:SetClampedToScreen(true)
    if frame.SetResizable then frame:SetResizable(true) end
    if frame.SetResizeBounds then
        frame:SetResizeBounds(350, 200, 350, 1200)
    else
        if frame.SetMinResize then frame:SetMinResize(350, 200) end
        if frame.SetMaxResize then frame:SetMaxResize(350, 1200) end
    end
    
    applyWindowBackground(frame)
    frame.blackBg = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
    frame.blackBg:SetAllPoints(frame)
    frame.blackBg:SetColorTexture(0, 0, 0, DavesQuestsDB.bgOpacity or 0.0)
    frame.borders = createBorder(frame, WINDOW_BORDER_COLOR, 3)
    UpdateEscapeRegistration()

    local resizeBtn = CreateFrame("Button", nil, frame)
    resizeBtn:SetSize(16, 16)
    resizeBtn:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -4, 4)
    resizeBtn:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    resizeBtn:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    resizeBtn:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    resizeBtn:SetScript("OnMouseDown", function(self)
        frame:StartSizing("BOTTOM")
    end)
    resizeBtn:SetScript("OnMouseUp", function(self)
        frame:StopMovingOrSizing()
        DavesQuestsDB.height = frame:GetHeight()
    end)

    -- Header Panel
    local header = CreateFrame("Frame", nil, frame)
    header:SetPoint("TOPLEFT", frame, "TOPLEFT", 4, -4)
    header:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -4)
    header:SetHeight(36)
    applyWindowBackground(header)
    header.borders = createBorder(header, WINDOW_BORDER_COLOR, 2)
    frame.header = header

    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() frame:StartMoving() end)
    header:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        local pt, _, relPt, x, y = frame:GetPoint()
        DavesQuestsDB.point = pt
        DavesQuestsDB.x = x
        DavesQuestsDB.y = y
    end)

    local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", header, "TOPLEFT", 10, -5)
    title:SetText("Dave's Quests")
    title:SetTextColor(GOLD_TEXT_COLOR[1], GOLD_TEXT_COLOR[2], GOLD_TEXT_COLOR[3])

    frame.subTitle = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.subTitle:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 10, 4)
    frame.subTitle:SetTextColor(MUTED_GOLD_COLOR[1], MUTED_GOLD_COLOR[2], MUTED_GOLD_COLOR[3])

    local close = CreateFrame("Button", nil, header, "UIPanelCloseButton")
    close:SetPoint("RIGHT", header, "RIGHT", -4, 0)
    close:SetScript("OnClick", function() frame:Hide(); DavesQuestsDB.isOpen = false end)

    -- Options Dropdown Menu Button
    local optionsBtn = CreateFrame("Button", "DavesQuestsOptionsBtn", header, "UIPanelButtonTemplate")
    optionsBtn:SetSize(75, 22)
    optionsBtn:SetPoint("RIGHT", close, "LEFT", -4, 0)
    optionsBtn:SetText("Options v")

    -- Options Dropdown Menu Frame
    local optionsMenu = CreateFrame("Frame", nil, frame)
    optionsMenu:SetSize(225, 54)
    optionsMenu:SetPoint("TOPRIGHT", optionsBtn, "BOTTOMRIGHT", 0, 0)
    optionsMenu:SetFrameStrata("FULLSCREEN_DIALOG")
    optionsMenu:SetToplevel(true)
    optionsMenu:SetFrameLevel(250)
    optionsMenu:EnableMouse(true)

    optionsMenu.solidBg = optionsMenu:CreateTexture(nil, "BACKGROUND", nil, -8)
    setTextureColor(optionsMenu.solidBg, 0.98, 0.95, 0.86, 1.0)
    optionsMenu.solidBg:SetAllPoints(optionsMenu)
    createBorder(optionsMenu, WINDOW_BORDER_COLOR, 2)
    optionsMenu:Hide()

    local function CreateQuestMenuItem(parent, yOffset, onClick)
        local btn = CreateFrame("Button", nil, parent)
        btn:SetSize(215, 20)
        btn:SetPoint("TOPLEFT", parent, "TOPLEFT", 5, yOffset)

        btn.highlight = btn:CreateTexture(nil, "HIGHLIGHT")
        setTextureColor(btn.highlight, 0.85, 0.70, 0.40, 0.4)
        btn.highlight:SetAllPoints(btn)

        btn.text = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        btn.text:SetPoint("LEFT", btn, "LEFT", 6, 0)
        btn.text:SetPoint("RIGHT", btn, "RIGHT", -4, 0)
        btn.text:SetJustifyH("LEFT")
        btn.text:SetWordWrap(false)
        btn.text:SetTextColor(0.12, 0.09, 0.05)

        btn:SetScript("OnClick", function(self)
            if onClick then onClick(self) end
        end)
        return btn
    end

    optionsMenu:SetSize(225, 216)

    local trackerOpt = CreateQuestMenuItem(optionsMenu, -5, function()
        DavesQuestsDB.hideBlizzTracker = not DavesQuestsDB.hideBlizzTracker
        SuppressBlizzardTracker()
        UpdateOptionsMenu()
    end)

    local lockOpt = CreateQuestMenuItem(optionsMenu, -27, function()
        DavesQuestsDB.lockWindow = not DavesQuestsDB.lockWindow
        UpdateEscapeRegistration()
        UpdateOptionsMenu()
    end)

    local autoOpenOpt = CreateQuestMenuItem(optionsMenu, -49, function()
        DavesQuestsDB.preventAutoOpen = not DavesQuestsDB.preventAutoOpen
        UpdateOptionsMenu()
    end)

    local autoPinOpt = CreateQuestMenuItem(optionsMenu, -71, function()
        DavesQuestsDB.preventAutoPin = not DavesQuestsDB.preventAutoPin
        UpdateOptionsMenu()
    end)
    
    local nativeTrackerOpt = CreateQuestMenuItem(optionsMenu, -93, function()
        DavesQuestsDB.nativeTrackerStyle = not DavesQuestsDB.nativeTrackerStyle
        UpdateOptionsMenu()
        if questWindow then questWindow:RefreshQuests() end
    end)

    local SORT_CYCLE = { "default", "level", "location", "location_level" }
    local SORT_LABELS = {
        default = "Default",
        level = "By Level",
        location = "By Location",
        location_level = "Location + Level",
    }

    local sortOpt = CreateQuestMenuItem(optionsMenu, -115, function()
        local cur = DavesQuestsDB.sortMode or "default"
        local nextIdx = 1
        for i, mode in ipairs(SORT_CYCLE) do
            if mode == cur then
                nextIdx = (i % #SORT_CYCLE) + 1
                break
            end
        end
        DavesQuestsDB.sortMode = SORT_CYCLE[nextIdx]
        UpdateOptionsMenu()
        if questWindow then questWindow:RefreshQuests() end
    end)

    local autoPinZoneOpt = CreateQuestMenuItem(optionsMenu, -137, function()
        DavesQuestsDB.autoPinZone = not DavesQuestsDB.autoPinZone
        if DavesQuestsDB.autoPinZone then
            SyncZonePins()
        end
        UpdateOptionsMenu()
        if questWindow then questWindow:RefreshQuests() end
    end)
    
    local okSlider, opacitySlider = pcall(CreateFrame, "Slider", "DavesQuestsOpacitySlider", optionsMenu, "OptionsSliderTemplate")
    if not okSlider or not opacitySlider then
        opacitySlider = CreateFrame("Slider", "DavesQuestsOpacitySlider", optionsMenu, "BackdropTemplate")
        opacitySlider:SetOrientation("HORIZONTAL")
        opacitySlider:SetHeight(16)
        opacitySlider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
        if opacitySlider.SetBackdrop then
            opacitySlider:SetBackdrop({
                bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
                edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
                tile = true, tileSize = 8, edgeSize = 8,
                insets = { left = 3, right = 3, top = 6, bottom = 6 },
            })
        end
    end
    opacitySlider:SetPoint("TOP", optionsMenu, "TOP", 0, -181)
    opacitySlider:SetWidth(180)
    opacitySlider:SetMinMaxValues(0, 1)
    opacitySlider:SetValueStep(0.05)
    opacitySlider:SetObeyStepOnDrag(true)
    opacitySlider:SetValue(DavesQuestsDB.bgOpacity or 0.0)
    
    if _G[opacitySlider:GetName() .. "Low"] then _G[opacitySlider:GetName() .. "Low"]:SetText("0%") end
    if _G[opacitySlider:GetName() .. "High"] then _G[opacitySlider:GetName() .. "High"]:SetText("100%") end
    if _G[opacitySlider:GetName() .. "Text"] then _G[opacitySlider:GetName() .. "Text"]:SetText("Tracker Background Opacity") end
    
    opacitySlider:SetScript("OnValueChanged", function(self, value)
        DavesQuestsDB.bgOpacity = value
        if questWindow and questWindow.blackBg then
            questWindow.blackBg:SetColorTexture(0, 0, 0, value)
        end
    end)

    function UpdateOptionsMenu()
        if DavesQuestsDB.hideBlizzTracker then
            trackerOpt.text:SetText("|cff888888[ ]|r In-Game Tracker (Hidden)")
        else
            trackerOpt.text:SetText("|cff008800[x]|r In-Game Tracker (Shown)")
        end

        if DavesQuestsDB.lockWindow then
            lockOpt.text:SetText("|cff008800[x]|r Lock Window (ESC ignores)")
        else
            lockOpt.text:SetText("|cff888888[ ]|r Lock Window (ESC closes)")
        end
        
        if DavesQuestsDB.preventAutoOpen then
            autoOpenOpt.text:SetText("|cff888888[ ]|r Auto-Open Window (Disabled)")
        else
            autoOpenOpt.text:SetText("|cff008800[x]|r Auto-Open Window (Enabled)")
        end

        if DavesQuestsDB.preventAutoPin then
            autoPinOpt.text:SetText("|cff888888[ ]|r Auto-Pin Quests (Disabled)")
        else
            autoPinOpt.text:SetText("|cff008800[x]|r Auto-Pin Quests (Enabled)")
        end
        
        if DavesQuestsDB.nativeTrackerStyle then
            nativeTrackerOpt.text:SetText("|cff008800[x]|r Native Tracker Style (Enabled)")
        else
            nativeTrackerOpt.text:SetText("|cff888888[ ]|r Native Tracker Style (Disabled)")
        end

        local mode = DavesQuestsDB.sortMode or "default"
        sortOpt.text:SetText("|cff0066aa•|r Organize: " .. (SORT_LABELS[mode] or "Default"))

        if DavesQuestsDB.autoPinZone then
            autoPinZoneOpt.text:SetText("|cff008800[x]|r Auto-Pin Current Zone")
        else
            autoPinZoneOpt.text:SetText("|cff888888[ ]|r Auto-Pin Current Zone")
        end
    end

    local function CheckOptionsHover()
        if not optionsBtn:IsMouseOver() and not optionsMenu:IsMouseOver() then
            optionsMenu:Hide()
        end
    end

    optionsBtn:SetScript("OnEnter", function()
        UpdateOptionsMenu()
        optionsMenu:Show()
    end)
    
    optionsBtn:SetScript("OnClick", function()
        if optionsMenu:IsShown() then
            optionsMenu:Hide()
        else
            UpdateOptionsMenu()
            optionsMenu:Show()
        end
    end)

    optionsBtn:SetScript("OnLeave", function()
        C_Timer.After(0.35, CheckOptionsHover)
    end)
    
    optionsMenu:SetScript("OnLeave", function()
        C_Timer.After(0.35, CheckOptionsHover)
    end)

    frame:HookScript("OnHide", function()
        optionsMenu:Hide()
    end)

    -- Scroll Area
    local scroll = CreateFrame("ScrollFrame", nil, frame)
    scroll:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 6, -6)
    scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -6, 8) -- Reclaimed 22px from missing scrollbar
    scroll:HookScript("OnMouseDown", function()
        optionsMenu:Hide()
    end)
    
    -- Native mouse wheel scrolling
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local curY = self:GetVerticalScroll()
        local maxY = self:GetVerticalScrollRange()
        local newY = curY - (delta * 40)
        if newY < 0 then newY = 0 end
        if newY > maxY then newY = maxY end
        self:SetVerticalScroll(newY)
    end)

    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(330, 1)
    scroll:SetScrollChild(content)

    frame.emptyText = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    frame.emptyText:SetPoint("CENTER", scroll, "CENTER", 0, 0)
    frame.emptyText:SetWidth(260)
    frame.emptyText:SetJustifyH("CENTER")
    frame.emptyText:SetText("No active quests tracked.")
    frame.emptyText:SetTextColor(MUTED_GOLD_COLOR[1], MUTED_GOLD_COLOR[2], MUTED_GOLD_COLOR[3])

    -- Row Generator
    local function GetQuestRow(index)
        if not questRows[index] then
            local row = CreateFrame("Button", nil, content)
            row:SetWidth(330)
            row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

            -- Solid Parchment Card Background
            row.bg = row:CreateTexture(nil, "BACKGROUND")
            setTextureColor(row.bg, 0.99, 0.98, 0.94, 1.0)
            row.bg:SetAllPoints(row)
            row.borders = createBorder(row, { 0.45, 0.32, 0.18 }, 1)

            row.highlight = row:CreateTexture(nil, "HIGHLIGHT")
            setTextureColor(row.highlight, 1, 0.85, 0.40, 0.35)
            row.highlight:SetAllPoints(row)

            -- Quest Title
            row.title = row:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
            row.title:SetPoint("TOPLEFT", row, "TOPLEFT", 10, -8)
            row.title:SetPoint("TOPRIGHT", row, "TOPRIGHT", -125, -8)
            row.title:SetJustifyH("LEFT")
            row.title:SetWordWrap(true)
            row.title:SetTextColor(0.50, 0.22, 0.02)
            
            row.pinBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
            row.pinBtn:SetSize(110, 22)
            row.pinBtn:SetPoint("TOPRIGHT", row, "TOPRIGHT", -8, -6)
            
            row.pinBtn:SetScript("OnClick", function(self)
                local qID = row.questData and row.questData.questID
                if not qID then return end
                DavesQuestsDB.pinnedQuests = DavesQuestsDB.pinnedQuests or {}
                SetQuestPinned(qID, not DavesQuestsDB.pinnedQuests[qID])
                if questWindow then questWindow:RefreshQuests() end
            end)

            local itemBtnName = "DavesQuestsItemBtn" .. index
            row.itemBtn = CreateFrame("Button", itemBtnName, row, "SecureActionButtonTemplate")
            row.itemBtn:SetSize(28, 28)
            row.itemBtn:SetPoint("TOPRIGHT", row.pinBtn, "BOTTOMRIGHT", -2, -4)
            row.itemBtn:SetFrameLevel(row:GetFrameLevel() + 15)
            row.itemBtn:EnableMouse(true)
            row.itemBtn:SetAttribute("useOnKeyDown", false)
row.itemBtn:RegisterForClicks("AnyUp")
            row.itemBtn:SetAttribute("type", "item")
            row.itemBtn:SetAttribute("type1", "item")
            
            row.itemBtn.icon = row.itemBtn:CreateTexture(nil, "BACKGROUND")
            row.itemBtn.icon:SetAllPoints()

            row.itemBtn.cooldown = CreateFrame("Cooldown", itemBtnName .. "Cooldown", row.itemBtn, "CooldownFrameTemplate")
            row.itemBtn.cooldown:SetAllPoints()

            row.itemBtn.count = row.itemBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmallOutline")
            row.itemBtn.count:SetPoint("BOTTOMRIGHT", row.itemBtn, "BOTTOMRIGHT", -2, 2)
            
            local itemNormalTex = row.itemBtn:CreateTexture(nil, "OVERLAY")
            itemNormalTex:SetTexture("Interface\\Buttons\\UI-Quickslot2")
            itemNormalTex:SetSize(46, 46)
            itemNormalTex:SetPoint("CENTER", 0, 0)
            row.itemBtn:SetNormalTexture(itemNormalTex)
            
            row.itemBtn:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")
            row.itemBtn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
            
            local itemGlow = row.itemBtn:CreateTexture(nil, "OVERLAY")
            itemGlow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
            itemGlow:SetBlendMode("ADD")
            itemGlow:SetSize(52, 52)
            itemGlow:SetPoint("CENTER", 0, 0)
            itemGlow:SetVertexColor(1, 0.85, 0.1, 0.8)
            
            local glowAnim = itemGlow:CreateAnimationGroup()
            glowAnim:SetLooping("BOUNCE")
            local alphaAnim = glowAnim:CreateAnimation("Alpha")
            alphaAnim:SetFromAlpha(0.2)
            alphaAnim:SetToAlpha(1.0)
            alphaAnim:SetDuration(0.8)
            glowAnim:Play()
            
            row.itemBtn.glow = itemGlow
            
            row.itemBtn:SetScript("OnEnter", function(self)
                if self.itemLink then
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    GameTooltip:SetHyperlink(self.itemLink)
                end
            end)
            row.itemBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

            row:SetMovable(true)
            row:RegisterForDrag("LeftButton")
            
            row:SetScript("OnDragStart", function(self)
                local qID = self.questData and self.questData.questID
                if not qID then return end
                
                local currentIdx = GetPinnedIndex(qID)
                if not currentIdx then return end

                self.isDragging = true
                self.originalLevel = self:GetFrameLevel()
                self:SetFrameLevel(self.originalLevel + 50)
                self:ClearAllPoints()
                self:StartMoving()
            end)
            
            row:SetScript("OnDragStop", function(self)
                if not self.isDragging then return end
                self.isDragging = false
                self:StopMovingOrSizing()
                if self.originalLevel then self:SetFrameLevel(self.originalLevel) end
                
                local qID = self.questData.questID
                local currentIndex = GetPinnedIndex(qID)
                
                local dropTargetQuestID = nil
                for _, otherRow in pairs(questRows) do
                    if otherRow:IsShown() and otherRow ~= self and otherRow.questData then
                        local otherQID = otherRow.questData.questID
                        if GetPinnedIndex(otherQID) and otherRow:IsMouseOver() then
                            dropTargetQuestID = otherQID
                            break
                        end
                    end
                end
                
                if dropTargetQuestID then
                    table.remove(DavesQuestsDB.pinnedOrder, currentIndex)
                    local newIndex = GetPinnedIndex(dropTargetQuestID)
                    table.insert(DavesQuestsDB.pinnedOrder, newIndex, qID)
                end
                
                if questWindow then questWindow:RefreshQuests() end
            end)

            -- Objective Summary Lines
            row.objText = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            row.objText:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -6)
            row.objText:SetWidth(286)
            row.objText:SetJustifyH("LEFT")
            row.objText:SetWordWrap(true)
            row.objText:SetSpacing(4)
            row.objText:SetTextColor(0.10, 0.08, 0.06)

            row:SetScript("OnEnter", function(self)
                if self.questData then
                    ShowQuestObjectiveTooltip(self, self.questData)
                end
            end)

            row:SetScript("OnLeave", function()
                GameTooltip:Hide()
            end)

            row:SetScript("OnClick", function(self, button)
                if not self.questData then return end
                if button == "RightButton" then
                    if IsAltKeyDown() then
                        ExportQuestToDavesNotes(self.questData)
                    elseif DavesQuestsDB.nativeTrackerStyle then
                        questContextMenu.owner = self
                        local qID = self.questData.questID
                        local isPinned = DavesQuestsDB.pinnedQuests[qID]
                        
                        if isPinned then
                            questContextMenu.pinOpt.text:SetText("Unpin from In Progress")
                        else
                            questContextMenu.pinOpt.text:SetText("Pin to In Progress")
                        end
                        
                        questContextMenu.pinOpt:SetScript("OnClick", function()
                            SetQuestPinned(qID, not isPinned)
                            if questWindow then questWindow:RefreshQuests() end
                            questContextMenu:Hide()
                        end)
                        
                        local x, y = GetCursorPosition()
                        local scale = UIParent:GetEffectiveScale()
                        questContextMenu:ClearAllPoints()
                        questContextMenu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x/scale, y/scale)
                        questContextMenu:Show()
                    end
                elseif button == "LeftButton" then
                    if not QuestMapFrame_OpenToQuestDetails and C_AddOns and C_AddOns.LoadAddOn then
                        C_AddOns.LoadAddOn("Blizzard_WorldMap")
                    end
                    if QuestMapFrame_OpenToQuestDetails then
                        QuestMapFrame_OpenToQuestDetails(self.questData.questID)
                    elseif ShowUIPanel and QuestLogFrame then
                        ShowUIPanel(QuestLogFrame)
                    end
                end
            end)

            questRows[index] = row
        end
        return questRows[index]
    end

    local sectionHeaders = {}
    local function GetSectionHeader(index)
        if not sectionHeaders[index] then
            local header = CreateFrame("Frame", nil, content)
            header:SetSize(306, 24)
            local text = header:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            text:SetPoint("LEFT", header, "LEFT", 10, 0)
            text:SetTextColor(0.95, 0.82, 0.48)
            header.text = text
            
            local line = header:CreateTexture(nil, "ARTWORK")
            line:SetTexture("Interface\\Buttons\\WHITE8X8")
            line:SetVertexColor(0.48, 0.36, 0.22, 0.5)
            line:SetHeight(1)
            line:SetPoint("LEFT", text, "RIGHT", 10, 0)
            line:SetPoint("RIGHT", header, "RIGHT", -10, 0)
            
            sectionHeaders[index] = header
        end
        return sectionHeaders[index]
    end

    local function UpdateNativeStyle()
        local isNative = DavesQuestsDB.nativeTrackerStyle
        if not questWindow then return end

        if isNative then
            if questWindow.background then questWindow.background:Hide() end
            if questWindow.borders then for _, t in pairs(questWindow.borders) do t:Hide() end end
            if questWindow.header then
                if questWindow.header.background then questWindow.header.background:Hide() end
                if questWindow.header.borders then for _, t in pairs(questWindow.header.borders) do t:Hide() end end
            end
        else
            if questWindow.background then questWindow.background:Show() end
            if questWindow.borders then for _, t in pairs(questWindow.borders) do t:Show() end end
            if questWindow.header then
                if questWindow.header.background then questWindow.header.background:Show() end
                if questWindow.header.borders then for _, t in pairs(questWindow.header.borders) do t:Show() end end
            end
        end

        for _, row in pairs(questRows) do
            local r, g, b = 1, 0.82, 0
            if row.questData then
                r, g, b = GetDifficultyColor(row.questData.level, row.questData.questID)
            end

            if isNative then
                if row.bg then row.bg:Hide() end
                if row.highlight then row.highlight:Hide() end
                if row.borders then for _, t in pairs(row.borders) do t:Hide() end end
                if row.title then
                    row.title:SetTextColor(r, g, b)
                    row.title:SetPoint("TOPRIGHT", row, "TOPRIGHT", -40, -8)
                end
                if row.pinBtn then row.pinBtn:Hide() end
                if row.itemBtn then
                    row.itemBtn:ClearAllPoints()
                    row.itemBtn:SetPoint("TOPRIGHT", row, "TOPRIGHT", -5, -5)
                end
            else
                if row.bg then row.bg:Show() end
                if row.highlight then row.highlight:Show() end
                if row.borders then for _, t in pairs(row.borders) do t:Show() end end
                if row.title then
                    row.title:SetTextColor(r, g, b)
                    row.title:SetPoint("TOPRIGHT", row, "TOPRIGHT", -125, -8)
                end
                if row.pinBtn then row.pinBtn:Show() end
                if row.itemBtn then
                    row.itemBtn:ClearAllPoints()
                    row.itemBtn:SetPoint("TOPRIGHT", row.pinBtn, "BOTTOMRIGHT", -2, -4)
                end
            end
        end
    end

    function frame:RefreshQuests()
        if InCombatLockdown and InCombatLockdown() then
            needsRefreshAfterCombat = true
            return
        end

        local DUNGEON_HEADERS = {
            ["Ragefire Chasm"] = true,
            ["Wailing Caverns"] = true,
            ["The Deadmines"] = true,
            ["Deadmines"] = true,
            ["Shadowfang Keep"] = true,
            ["Blackfathom Deeps"] = true,
            ["The Stockade"] = true,
            ["Stockade"] = true,
            ["Gnomeregan"] = true,
            ["Razorfen Kraul"] = true,
            ["Scarlet Monastery"] = true,
            ["Razorfen Downs"] = true,
            ["Uldaman"] = true,
            ["Zul'Farrak"] = true,
            ["Maraudon"] = true,
            ["The Temple of Atal'Hakkar"] = true,
            ["Sunken Temple"] = true,
            ["Blackrock Depths"] = true,
            ["Blackrock Spire"] = true,
            ["Lower Blackrock Spire"] = true,
            ["Upper Blackrock Spire"] = true,
            ["Dire Maul"] = true,
            ["Stratholme"] = true,
            ["Scholomance"] = true,
            ["Molten Core"] = true,
            ["Onyxia's Lair"] = true,
            ["Blackwing Lair"] = true,
            ["Zul'Gurub"] = true,
            ["Ruins of Ahn'Qiraj"] = true,
            ["Ahn'Qiraj"] = true,
            ["Naxxramas"] = true,
        }

        local function IsDungeonQuest(qID, headerName)
            if C_QuestLog and C_QuestLog.GetQuestTagInfo then
                local tagInfo = C_QuestLog.GetQuestTagInfo(qID)
                if tagInfo then
                    local tagID = tagInfo.tagID
                    local tagName = tagInfo.tagName
                    if tagID == 81 or tagID == 85 or tagID == 62 or tagID == 88 or tagID == 89 then
                        return true
                    end
                    if Enum and Enum.QuestTag then
                        if tagID == Enum.QuestTag.Dungeon or tagID == Enum.QuestTag.Heroic or tagID == Enum.QuestTag.Raid or tagID == Enum.QuestTag.Raid10 or tagID == Enum.QuestTag.Raid25 then
                            return true
                        end
                    end
                    if tagName and (tagName == "Dungeon" or tagName == "Heroic" or tagName == "Raid") then
                        return true
                    end
                end
            elseif GetQuestTagInfo then
                local tagID, tagName = GetQuestTagInfo(qID)
                if tagID == 81 or tagID == 85 or tagID == 62 or tagName == "Dungeon" or tagName == "Raid" then
                    return true
                end
            end

            if headerName and DUNGEON_HEADERS[headerName] then
                return true
            end
            return false
        end

        local buckets = { current = {}, completed = {}, normal = {}, dungeon = {} }
        local numEntries = C_QuestLog.GetNumQuestLogEntries()
        local currentHeader = "World"
        DavesQuestsDB.pinnedQuests = DavesQuestsDB.pinnedQuests or {}
        DavesQuestsDB.pinnedOrder = DavesQuestsDB.pinnedOrder or {}
        
        -- Migrate any quests that were pinned before the ordering system was added
        for qID, isPinned in pairs(DavesQuestsDB.pinnedQuests) do
            if isPinned and not GetPinnedIndex(qID) then
                table.insert(DavesQuestsDB.pinnedOrder, qID)
            end
        end
        
        local totalCount = 0

        for index = 1, numEntries do
            local info = C_QuestLog.GetInfo(index)
            if info then
                if info.isHeader then
                    currentHeader = info.title or "World"
                elseif not info.isHidden then
                    local qID = info.questID
                    local objectives = C_QuestLog.GetQuestObjectives(qID)
                    local isComplete = C_QuestLog.IsComplete(qID)
                    
                    local logIndex = (C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(qID)) or index
                    local itemLink, itemIcon, itemCharges
                    if GetQuestLogSpecialItemInfo then
                        local link, texture, charges, showItemWhenComplete = GetQuestLogSpecialItemInfo(logIndex)
                        if not link and logIndex ~= qID then
                            link, texture, charges, showItemWhenComplete = GetQuestLogSpecialItemInfo(qID)
                        end
                        if link and texture then
                            if type(texture) == "string" and texture:find("|Hitem:") then
                                link, texture = texture, link
                            end
                            itemLink = link
                            itemIcon = texture
                            itemCharges = charges
                        end
                    end

                    local isDungeon = IsDungeonQuest(qID, currentHeader)
                    local qData = {
                        questID = qID,
                        logIndex = logIndex,
                        title = info.title,
                        level = info.level,
                        header = currentHeader,
                        isComplete = isComplete,
                        isDungeon = isDungeon,
                        objectives = objectives,
                        itemLink = itemLink,
                        itemIcon = itemIcon,
                        charges = itemCharges
                    }
                    totalCount = totalCount + 1
                    
                    if isComplete then
                        if DavesQuestsDB.pinnedQuests[qID] then
                            SetQuestPinned(qID, false)
                        end
                        table.insert(buckets.completed, qData)
                    elseif DavesQuestsDB.pinnedQuests[qID] then
                        table.insert(buckets.current, qData)
                    elseif isDungeon then
                        table.insert(buckets.dungeon, qData)
                    else
                        table.insert(buckets.normal, qData)
                    end
                end
            end
        end

        frame.subTitle:SetText(string.format("%d Active Quests", totalCount))

        if totalCount == 0 then
            frame.emptyText:Show()
        else
            frame.emptyText:Hide()
        end

        local currentY = 0
        local activeHeaderIndex = 1
        local activeRowIndex = 1

        local function RenderSection(title, qList)
            if #qList == 0 then return end
            
            local header = GetSectionHeader(activeHeaderIndex)
            header.text:SetText(title)
            header:ClearAllPoints()
            header:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -currentY)
            header:Show()
            activeHeaderIndex = activeHeaderIndex + 1
            currentY = currentY + 30
            
            for i = 1, #qList do
                local qData = qList[i]
                local row = GetQuestRow(activeRowIndex)
                row.questData = qData

                local r, g, b = GetDifficultyColor(qData.level, qData.questID)
                local hex = GetDifficultyColorHex(qData.level, qData.questID)
                row.title:SetTextColor(r, g, b)
                local completedBadge = qData.isComplete and ("  " .. ICON_CHECK .. " |cff00ff00COMPLETED|r") or ""
                row.title:SetText(string.format("%s[%d] %s|r%s", hex, qData.level or 0, qData.title or "Quest", completedBadge))
                
                if DavesQuestsDB.pinnedQuests[qData.questID] then
                    row.pinBtn:SetText("Remove")
                    row.pinBtn:GetFontString():SetTextColor(0.95, 0.82, 0.48)
                else
                    row.pinBtn:SetText("Set In Progress")
                    row.pinBtn:GetFontString():SetTextColor(0.95, 0.82, 0.48)
                end

                local isNative = DavesQuestsDB.nativeTrackerStyle
                local colorComplete = isNative and "|cff888888" or "|cff007700"
                local colorIncomplete = isNative and "|cffcccccc" or "|cff111111"
                local colorProgress = isNative and "|cffcccccc" or "|cff444444"

                local objLines = {}
                if qData.isDungeon then
                    local dungeonLabel = (qData.header and qData.header ~= "" and qData.header ~= "World" and qData.header ~= "General") and qData.header or "Dungeon"
                    table.insert(objLines, "|cff4da6ffDungeon: " .. dungeonLabel .. "|r")
                end
                if qData.isComplete then
                    table.insert(objLines, ICON_CHECK .. " " .. colorComplete .. "Ready for turn-in!|r")
                elseif qData.objectives and #qData.objectives > 0 then
                    for _, obj in ipairs(qData.objectives) do
                        if obj.finished then
                            table.insert(objLines, ICON_CHECK .. " " .. colorComplete .. (obj.text or "") .. "|r")
                        else
                            table.insert(objLines, ICON_UNCHECK .. " " .. colorIncomplete .. (obj.text or "") .. "|r")
                        end
                    end
                else
                    table.insert(objLines, ICON_UNCHECK .. " " .. colorProgress .. "Quest in progress...|r")
                end

                local formattedObjs = table.concat(objLines, "\n")
                row.objText:SetText(formattedObjs)
                
                if qData.itemIcon then
                    row.itemBtn:Show()
                    row.itemBtn.icon:SetTexture(qData.itemIcon)
                    row.itemBtn.itemLink = qData.itemLink
                    
                    if qData.charges and qData.charges > 1 then
                        row.itemBtn.count:SetText(tostring(qData.charges))
                        row.itemBtn.count:Show()
                    else
                        row.itemBtn.count:Hide()
                    end

                    if qData.logIndex and GetQuestLogSpecialItemCooldown then
                        local start, duration, enable = GetQuestLogSpecialItemCooldown(qData.logIndex)
                        if start and duration and duration > 0 then
                            row.itemBtn.cooldown:SetCooldown(start, duration)
                            row.itemBtn.cooldown:Show()
                        else
                            row.itemBtn.cooldown:Hide()
                        end
                    elseif row.itemBtn.cooldown then
                        row.itemBtn.cooldown:Hide()
                    end

                    if not InCombatLockdown() then
                        local itemTarget = qData.itemLink
                        if type(itemTarget) == "string" then
                            local parsedID = itemTarget:match("item:(%d+)")
                            if parsedID then
                                itemTarget = "item:" .. parsedID
                            end
                        end
                        row.itemBtn:SetAttribute("type", "item")
                        row.itemBtn:SetAttribute("type1", "item")
                        row.itemBtn:SetAttribute("item", itemTarget)
                        row.itemBtn:SetAttribute("item1", itemTarget)
                    end
                    row.objText:SetWidth(isNative and 275 or 250)
                else
                    row.itemBtn:Hide()
                    row.itemBtn.itemLink = nil
                    if row.itemBtn.cooldown then row.itemBtn.cooldown:Hide() end
                    if row.itemBtn.count then row.itemBtn.count:Hide() end
                    if not InCombatLockdown() then
                        row.itemBtn:SetAttribute("item", nil)
                        row.itemBtn:SetAttribute("item1", nil)
                    end
                    row.objText:SetWidth(isNative and 310 or 286)
                end

                local titleHeight = row.title:GetStringHeight() or 18
                local objHeight = row.objText:GetStringHeight() or 22
                local totalCardHeight = titleHeight + objHeight + 24
                if qData.itemIcon then
                    totalCardHeight = math.max(totalCardHeight, 60)
                end
                row:SetHeight(totalCardHeight)

                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -currentY)
                row:Show()

                activeRowIndex = activeRowIndex + 1
                currentY = currentY + totalCardHeight + 8
            end
            currentY = currentY + 8
        end
        
        table.sort(buckets.current, function(a, b)
            local idxA = GetPinnedIndex(a.questID) or 999
            local idxB = GetPinnedIndex(b.questID) or 999
            return idxA < idxB
        end)
        
        local sortMode = DavesQuestsDB.sortMode or "default"

        local function SortByLevel(list)
            table.sort(list, function(a, b)
                local lvlA = a.level or 0
                local lvlB = b.level or 0
                if lvlA ~= lvlB then
                    return lvlA < lvlB
                end
                return (a.title or "") < (b.title or "")
            end)
        end

        if sortMode == "level" then
            SortByLevel(buckets.completed)
            SortByLevel(buckets.normal)
            SortByLevel(buckets.dungeon)
        else
            table.sort(buckets.dungeon, function(a, b)
                local hA = a.header or ""
                local hB = b.header or ""
                if hA ~= hB then
                    return hA < hB
                end
                return (a.level or 0) < (b.level or 0)
            end)
        end

        RenderSection("In Progress", buckets.current)
        RenderSection("Completed Quests", buckets.completed)

        if sortMode == "location" or sortMode == "location_level" then
            -- Group open-world quests by Zone / Location, floating current zone to the top
            local currentZone = (GetRealZoneText and GetRealZoneText()) or (GetZoneText and GetZoneText()) or ""
            local byZone = {}
            local zoneOrder = {}
            for _, qData in ipairs(buckets.normal) do
                local z = (qData.header and qData.header ~= "") and qData.header or "World"
                if not byZone[z] then
                    byZone[z] = {}
                    table.insert(zoneOrder, z)
                end
                table.insert(byZone[z], qData)
            end

            table.sort(zoneOrder, function(a, b)
                if a == currentZone and b ~= currentZone then return true end
                if b == currentZone and a ~= currentZone then return false end
                return a < b
            end)

            for _, zoneName in ipairs(zoneOrder) do
                local zList = byZone[zoneName]
                if sortMode == "location_level" then
                    SortByLevel(zList)
                end
                local label = (zoneName == currentZone and currentZone ~= "") and (zoneName .. " (Current)") or zoneName
                RenderSection(label, zList)
            end
        else
            RenderSection("Active Quests", buckets.normal)
        end

        RenderSection("Dungeon Quests", buckets.dungeon)
        
        UpdateNativeStyle()

        content:SetHeight(math.max(1, currentY))

        for i = activeRowIndex, #questRows do
            questRows[i]:Hide()
        end
        for i = activeHeaderIndex, #sectionHeaders do
            sectionHeaders[i]:Hide()
        end
    end

    frame:Hide()
    questWindow = frame
    return frame
end

local function ToggleQuestWindow()
    if not questWindow then
        BuildQuestWindow()
    end

    if questWindow:IsShown() then
        questWindow:Hide()
        DavesQuestsDB.isOpen = false
        DavesQuestsDB.hideBlizzTracker = false
    else
        questWindow:RefreshQuests()
        questWindow:Show()
        DavesQuestsDB.isOpen = true
        DavesQuestsDB.hideBlizzTracker = true
    end
    
    SuppressBlizzardTracker()
    if type(UpdateOptionsMenu) == "function" then
        UpdateOptionsMenu()
    end
end

SLASH_DAVESQUESTS1 = "/dquests"
SLASH_DAVESQUESTS2 = "/davesquests"
SlashCmdList["DAVESQUESTS"] = ToggleQuestWindow

-- =========================================================
-- Event Handling (Live Tracking & Edit Mode Suppression)
-- =========================================================
local function FocusQuestInDavesQuests(qID)
    if not qID then return end
    
    if not questWindow then BuildQuestWindow() end
    
    -- Check user preference before automatically popping the window open
    if not DavesQuestsDB.preventAutoOpen then
        if not questWindow:IsShown() then
            questWindow:Show()
            DavesQuestsDB.isOpen = true
        end
    end
    
    if not DavesQuestsDB.preventAutoPin then
        SetQuestPinned(qID, true)
    end
    
    if questWindow:IsShown() then
        questWindow:RefreshQuests()
        
        for _, row in pairs(questRows) do
            if row:IsShown() and row.questData and row.questData.questID == qID then
                local flash = row.flashTex
                if not flash then
                    flash = row:CreateTexture(nil, "OVERLAY")
                    flash:SetAllPoints(row)
                    flash:SetColorTexture(0.2, 1, 0.2, 0.5)
                    row.flashTex = flash
                end
                
                flash:Show()
                flash:SetAlpha(0.6)
                if UIFrameFadeOut then
                    UIFrameFadeOut(flash, 2.0, 0.6, 0)
                end
                break
            end
        end
    end
end

local hookedMapFuncs = {}
local function TryHookMapFuncs()
    if not hookedMapFuncs.OpenToDetails and type(QuestMapFrame_OpenToQuestDetails) == "function" then
        hooksecurefunc("QuestMapFrame_OpenToQuestDetails", FocusQuestInDavesQuests)
        hookedMapFuncs.OpenToDetails = true
    end
    if not hookedMapFuncs.ShowDetails and type(QuestMapFrame_ShowQuestDetails) == "function" then
        hooksecurefunc("QuestMapFrame_ShowQuestDetails", FocusQuestInDavesQuests)
        hookedMapFuncs.ShowDetails = true
    end
    if not hookedMapFuncs.SuperTrack and C_SuperTrack and type(C_SuperTrack.SetSuperTrackedQuestID) == "function" then
        hooksecurefunc(C_SuperTrack, "SetSuperTrackedQuestID", FocusQuestInDavesQuests)
        hookedMapFuncs.SuperTrack = true
    end
    if not hookedMapFuncs.POISelect and type(QuestPOI_SelectButton) == "function" then
        hooksecurefunc("QuestPOI_SelectButton", function(poiButton)
            if poiButton and poiButton.questID then
                FocusQuestInDavesQuests(poiButton.questID)
            end
        end)
        hookedMapFuncs.POISelect = true
    end
    if not hookedMapFuncs.QuestLogSelect and type(QuestLog_SetSelection) == "function" then
        hooksecurefunc("QuestLog_SetSelection", function(questLogIndex)
            if not C_QuestLog or not C_QuestLog.GetInfo then return end
            local info = C_QuestLog.GetInfo(questLogIndex)
            if info and info.questID then
                FocusQuestInDavesQuests(info.questID)
            end
        end)
        hookedMapFuncs.QuestLogSelect = true
    end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("QUEST_LOG_UPDATE")
eventFrame:RegisterEvent("QUEST_WATCH_UPDATE")
eventFrame:RegisterEvent("QUEST_ACCEPTED")
eventFrame:RegisterEvent("QUEST_REMOVED")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
pcall(eventFrame.RegisterEvent, eventFrame, "EDIT_MODE_LAYOUTS_UPDATED")

local objectiveCache = {}
local function CheckForQuestProgress()
    if not C_QuestLog then return false end
    local progressDetected = false

    local questsToCheck = {}
    local numEntries = C_QuestLog.GetNumQuestLogEntries()
    for index = 1, numEntries do
        local info = C_QuestLog.GetInfo(index)
        if info and not info.isHeader and not info.isHidden then
            questsToCheck[info.questID] = true
        end
    end
    
    for qID in pairs(objectiveCache) do
        questsToCheck[qID] = true
    end

    for qID in pairs(questsToCheck) do
        if not C_QuestLog.GetLogIndexForQuestID(qID) then
            objectiveCache[qID] = nil
        else
            local objectives = C_QuestLog.GetQuestObjectives(qID)
            local currentCount = 0
            if objectives then
                for _, obj in ipairs(objectives) do
                    currentCount = currentCount + (obj.numFulfilled or 0)
                    if obj.finished then currentCount = currentCount + 1000 end
                end
            end
            
            local isComplete = C_QuestLog.IsComplete(qID)
            if isComplete then currentCount = 99999 end

            if objectiveCache[qID] then
                if currentCount > objectiveCache[qID] then
                    if not isComplete then
                        SetQuestPinned(qID, true)
                        progressDetected = true
                    end
                end
            end
            objectiveCache[qID] = currentCount
        end
    end
    
    return progressDetected
end

eventFrame:SetScript("OnEvent", function(self, event, arg1, ...)
    if event == "ADDON_LOADED" then
        TryHookMapFuncs()
    elseif event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" or event == "EDIT_MODE_LAYOUTS_UPDATED" then
        SuppressBlizzardTracker()

        if event == "PLAYER_LOGIN" then
            TryHookMapFuncs()
            if type(DavesMobileMenu_RegisterAddon) == "function" then
                DavesMobileMenu_RegisterAddon("DavesQuests", "Dave's Quests", "Interface\\Icons\\INV_Misc_Book_08", ToggleQuestWindow)
            end
            if DavesQuestsDB.isOpen then
                if not questWindow then BuildQuestWindow() end
                questWindow:RefreshQuests()
                questWindow:Show()
            end
        end
        CheckForQuestProgress() -- Initialize cache on login/enter world
        if DavesQuestsDB.autoPinZone then
            SyncZonePins()
            if questWindow and questWindow:IsShown() then questWindow:RefreshQuests() end
        end
    elseif event == "BAG_UPDATE_COOLDOWN" then
        for _, row in pairs(questRows) do
            if row:IsShown() and row.itemBtn and row.itemBtn:IsShown() and row.questData and row.questData.logIndex then
                if GetQuestLogSpecialItemCooldown then
                    local start, duration, enable = GetQuestLogSpecialItemCooldown(row.questData.logIndex)
                    if start and duration and duration > 0 then
                        row.itemBtn.cooldown:SetCooldown(start, duration)
                        row.itemBtn.cooldown:Show()
                    else
                        row.itemBtn.cooldown:Hide()
                    end
                end
            end
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if needsRefreshAfterCombat then
            needsRefreshAfterCombat = false
            if questWindow and questWindow:IsShown() then
                questWindow:RefreshQuests()
            end
        end
    else
        if event == "ZONE_CHANGED_NEW_AREA" or event == "QUEST_ACCEPTED" or event == "QUEST_LOG_UPDATE" then
            if DavesQuestsDB.autoPinZone then
                SyncZonePins()
            end
        end
        if event == "QUEST_LOG_UPDATE" or event == "QUEST_WATCH_UPDATE" or event == "QUEST_ACCEPTED" then
            local progressed = CheckForQuestProgress()
            if progressed and not DavesQuestsDB.preventAutoOpen and not InCombatLockdown() then
                if questWindow and not questWindow:IsShown() then
                    questWindow:Show()
                    DavesQuestsDB.isOpen = true
                    DavesQuestsDB.hideBlizzTracker = true
                    SuppressBlizzardTracker()
                    if type(UpdateOptionsMenu) == "function" then UpdateOptionsMenu() end
                end
            end
        end
        if questWindow and questWindow:IsShown() then
            questWindow:RefreshQuests()
        end
    end
end)

eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:RegisterEvent("BAG_UPDATE_COOLDOWN")

-- =========================================================
-- Public API: Check if an item is needed for active quests
-- =========================================================
function DavesQuests_GetItemQuestRequirements(itemName)
    if not itemName or itemName == "" then return nil end
    local lowerItem = string.lower(itemName)
    local results = {}

    local numEntries = C_QuestLog.GetNumQuestLogEntries()
    for index = 1, numEntries do
        local info = C_QuestLog.GetInfo(index)
        if info and not info.isHeader and not info.isHidden then
            local qID = info.questID
            local objectives = C_QuestLog.GetQuestObjectives(qID)
            if objectives then
                for _, obj in ipairs(objectives) do
                    local objText = obj.text or ""
                    local lowerObj = string.lower(objText)
                    -- Check if the objective text mentions this item
                    if string.find(lowerObj, lowerItem, 1, true) then
                        table.insert(results, {
                            questTitle = info.title or "Quest",
                            questLevel = info.level or 0,
                            objectiveText = objText,
                            finished = obj.finished or false,
                        })
                    end
                end
            end
        end
    end

    return #results > 0 and results or nil
end
-- =========================================================
-- Minimap Button
-- =========================================================
local minimapBtn = CreateFrame("Button", "DavesQuestsMinimapBtn", Minimap)
minimapBtn:SetSize(32, 32)
minimapBtn:SetFrameLevel(8)
minimapBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
minimapBtn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

local icon = minimapBtn:CreateTexture(nil, "BACKGROUND")
icon:SetSize(20, 20)
icon:SetPoint("TOPLEFT", 6, -6)
icon:SetTexture("Interface\\Icons\\INV_Misc_Book_08") -- Quest book icon

local border = minimapBtn:CreateTexture(nil, "OVERLAY")
border:SetSize(54, 54)
border:SetPoint("TOPLEFT", 0, 0)
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

local function UpdateMinimapButtonPosition()
    local angle = math.rad(DavesQuestsDB.minimapAngle or 200)
    -- Calculate radius dynamically so it perfectly hugs the outside edge regardless of minimap size
    local radius = (Minimap:GetWidth() / 2) + (minimapBtn:GetWidth() / 2)
    local x = math.cos(angle) * radius
    local y = math.sin(angle) * radius
    minimapBtn:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

minimapBtn:SetScript("OnClick", function(self, button)
    if button == "RightButton" then return end
    ToggleQuestWindow()
end)

minimapBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Dave's Quests")
    GameTooltip:AddLine("Left-Click to toggle tracker.", 1, 1, 1)
    GameTooltip:AddLine("Right-Click and drag to move.", 1, 1, 1)
    GameTooltip:Show()
end)

minimapBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

minimapBtn:RegisterForDrag("RightButton")
local isDragging = false
minimapBtn:SetScript("OnDragStart", function(self) isDragging = true end)
minimapBtn:SetScript("OnDragStop", function(self) isDragging = false end)

minimapBtn:SetScript("OnUpdate", function(self)
    if isDragging then
        local mx, my = Minimap:GetCenter()
        local px, py = GetCursorPosition()
        local scale = Minimap:GetEffectiveScale()
        px, py = px / scale, py / scale
        local angle = math.deg(math.atan2(py - my, px - mx))
        if not DavesQuestsDB then return end
        DavesQuestsDB.minimapAngle = angle
        UpdateMinimapButtonPosition()
    end
end)

-- Delay initial positioning until DB is loaded
local minimapLoader = CreateFrame("Frame")
minimapLoader:RegisterEvent("PLAYER_LOGIN")
minimapLoader:SetScript("OnEvent", function()
    UpdateMinimapButtonPosition()
end)
