-- =========================================================
-- Dave's Map - Transparent World Map Overlay & Dungeon Maps
-- =========================================================
local addonName, addon = ...

-- Theme Colors (Matched to Dave's AddOns Suite)
local WINDOW_BORDER_COLOR = { 0.48, 0.36, 0.22 }
local GOLD_TEXT_COLOR = { 1, 0.82, 0.30 }

local DEFAULTS = {
    opacity = 0.90,
    fadeWhileMoving = true,
    movingOpacity = 0.35,
    scale = 1.00,
    clickThrough = false,
    showCoords = true,
    autoDungeonMap = true,
    pos = nil,
    -- Diablo-Style Live Map Overlay settings
    overlayEnabled = false,
    overlayOpacity = 0.42,
    overlayZoom = 1.65,
    overlaySize = 460,
    overlayShowQuests = true,
    overlayShowGather = true,
    overlayShowFishing = true,
    overlayShowParty = true,
    overlayHideInCombat = true,
    overlayPos = nil,
}

local function InitDB()
    DavesMapDB = DavesMapDB or {}
    for k, v in pairs(DEFAULTS) do
        if DavesMapDB[k] == nil then
            DavesMapDB[k] = v
        end
    end
end

local function setTextureColor(tex, r, g, b, a)
    tex:SetTexture("Interface\\Buttons\\WHITE8X8")
    tex:SetVertexColor(r, g, b, a or 1)
end

local function createBorder(frame, color, thickness)
    thickness = thickness or 2
    local sides = {
        { "TOPLEFT", "TOPRIGHT", true },
        { "BOTTOMLEFT", "BOTTOMRIGHT", true },
        { "TOPLEFT", "BOTTOMLEFT", false },
        { "TOPRIGHT", "BOTTOMRIGHT", false },
    }
    for _, s in ipairs(sides) do
        local t = frame:CreateTexture(nil, "BORDER")
        setTextureColor(t, color[1], color[2], color[3], 1)
        t:SetPoint(s[1], frame, s[1])
        t:SetPoint(s[2], frame, s[2])
        if s[3] then t:SetHeight(thickness) else t:SetWidth(thickness) end
    end
end

-- =========================================================
-- Built-In Classic Dungeon & Raid UiMapID Table
-- (Uses native Blizzard in-client map textures — 0 KB art bloat)
-- =========================================================
local CLASSIC_DUNGEONS = {
    { name = "Ragefire Chasm",         lvl = "13-18", instID = 389, maps = { 213 } },
    { name = "Wailing Caverns",        lvl = "15-25", instID = 43,  maps = { 279 } },
    { name = "The Deadmines",          lvl = "17-24", instID = 36,  maps = { 291, 292 } },
    { name = "Shadowfang Keep",        lvl = "22-30", instID = 33,  maps = { 310, 311, 312, 313, 314, 315, 316 } },
    { name = "Blackfathom Deeps",      lvl = "24-32", instID = 48,  maps = { 221, 222, 223 } },
    { name = "The Stockade",           lvl = "24-32", instID = 34,  maps = { 225 } },
    { name = "Gnomeregan",             lvl = "29-38", instID = 90,  maps = { 226, 227, 228, 229 } },
    { name = "Razorfen Kraul",         lvl = "29-38", instID = 47,  maps = { 301 } },
    { name = "Scarlet Monastery",      lvl = "30-45", instID = 189, maps = { 302, 303, 304, 305 } },
    { name = "Razorfen Downs",         lvl = "37-46", instID = 129, maps = { 300 } },
    { name = "Uldaman",                lvl = "41-51", instID = 70,  maps = { 230, 231 } },
    { name = "Zul'Farrak",             lvl = "44-54", instID = 209, maps = { 219 } },
    { name = "Maraudon",               lvl = "46-55", instID = 349, maps = { 280, 281 } },
    { name = "Sunken Temple",          lvl = "50-56", instID = 109, maps = { 220 } },
    { name = "Blackrock Depths",       lvl = "52-60", instID = 230, maps = { 242, 243 } },
    { name = "Lower Blackrock Spire",  lvl = "55-60", instID = 229, maps = { 250, 251, 252, 253, 254, 255 } },
    { name = "Dire Maul",              lvl = "55-60", instID = 429, maps = { 234, 235, 236, 237, 238, 239 } },
    { name = "Stratholme",             lvl = "58-60", instID = 329, maps = { 317, 318 } },
    { name = "Scholomance",            lvl = "58-60", instID = 289, maps = { 306, 307, 308, 309 } },
    { name = "Molten Core (Raid)",     lvl = "60",    instID = 409, maps = { 232 } },
    { name = "Onyxia's Lair (Raid)",   lvl = "60",    instID = 249, maps = { 248 } },
    { name = "Blackwing Lair (Raid)",  lvl = "60",    instID = 469, maps = { 287, 288, 289, 290 } },
    { name = "Zul'Gurub (Raid)",       lvl = "60",    instID = 309, maps = { 233 } },
    { name = "Ruins of AQ (Raid)",     lvl = "60",    instID = 509, maps = { 247 } },
    { name = "Temple of AQ (Raid)",    lvl = "60",    instID = 531, maps = { 319, 320, 321 } },
    { name = "Naxxramas (Raid)",       lvl = "60",    instID = 533, maps = { 162, 163, 164, 165, 166, 167 } },
}

local DUNGEON_BY_INSTANCE_ID = {}
local DUNGEON_BY_MAP_ID = {}
for _, d in ipairs(CLASSIC_DUNGEONS) do
    DUNGEON_BY_INSTANCE_ID[d.instID] = d
    for _, mID in ipairs(d.maps) do
        DUNGEON_BY_MAP_ID[mID] = d
    end
end

-- =========================================================
-- Local State (Never Mutates Protected Blizzard Frames)
-- =========================================================
local isHooked = false
local isDraggingMap = false
local isSettingPoint = false
local controlBar = nil
local optionsMenu = nil
local dungeonMenu = nil
local floorBar = nil
local floorBtns = {}
local coordsFrame = nil
local currentAlpha = 0.90
local ToggleDiabloOverlay
local ToggleOverlayConfig
local RefreshDiabloOverlaySettings
local ToggleOverlayMoveMode

local function IsMapMaximized()
    return WorldMapFrame and WorldMapFrame.IsMaximized and WorldMapFrame:IsMaximized()
end

local function SafeCreateSlider(name, parent, width)
    local ok, s = pcall(CreateFrame, "Slider", name, parent, "OptionsSliderTemplate")
    if not ok or not s then
        s = CreateFrame("Slider", name, parent, "BackdropTemplate")
        s:SetOrientation("HORIZONTAL")
        s:SetHeight(16)
        s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
        if s.SetBackdrop then
            s:SetBackdrop({
                bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
                edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
                tile = true, tileSize = 8, edgeSize = 8,
                insets = { left = 3, right = 3, top = 6, bottom = 6 },
            })
        end
    end
    s:SetWidth(width or 176)
    if _G[name .. "Text"] then _G[name .. "Text"]:SetText("") end
    if _G[name .. "Low"] then _G[name .. "Low"]:SetTextColor(0.25, 0.20, 0.12) end
    if _G[name .. "High"] then _G[name .. "High"]:SetTextColor(0.25, 0.20, 0.12) end
    return s
end

-- =========================================================
-- Position, Scale, Opacity & Click-Through Application
-- =========================================================
local function RestoreMapPosition()
    if isSettingPoint or not WorldMapFrame or IsMapMaximized() then return end
    if not DavesMapDB or not DavesMapDB.pos then return end
    if InCombatLockdown and InCombatLockdown() then return end

    local p = DavesMapDB.pos
    isSettingPoint = true
    WorldMapFrame:ClearAllPoints()
    WorldMapFrame:SetPoint(p.point or "TOPLEFT", UIParent, p.relPoint or "BOTTOMLEFT", p.x or 100, p.y or 600)
    isSettingPoint = false
end

local function ApplyMapScale()
    if not WorldMapFrame or IsMapMaximized() then return end
    if InCombatLockdown and InCombatLockdown() then return end
    InitDB()
    local s = math.max(0.50, math.min(1.20, DavesMapDB.scale or 1.00))
    WorldMapFrame:SetScale(s)
    RestoreMapPosition()
end

local lastClickThroughApplied = false

local function ApplyClickThrough()
    if not WorldMapFrame then return end
    if InCombatLockdown and InCombatLockdown() then return end
    InitDB()

    local locked = (DavesMapDB.clickThrough == true) and (not IsMapMaximized())
    if locked ~= lastClickThroughApplied then
        lastClickThroughApplied = locked
        WorldMapFrame:EnableMouse(not locked)
        if WorldMapFrame.ScrollContainer then
            WorldMapFrame.ScrollContainer:EnableMouse(not locked)
        end
        if WorldMapFrame.BorderFrame and WorldMapFrame.BorderFrame.TitleContainer then
            WorldMapFrame.BorderFrame.TitleContainer:EnableMouse(not locked)
        end
    end

    if controlBar and controlBar.mapBtn then
        controlBar.mapBtn:SetText(locked and "|cffff5555Map [L]|r" or "Map v")
    end
end

local function ComputeTargetAlpha()
    InitDB()
    if IsMapMaximized() then return 1.0 end
    local moving = (IsPlayerMoving and IsPlayerMoving()) or ((GetUnitSpeed and GetUnitSpeed("player") or 0) > 0)
    if DavesMapDB.fadeWhileMoving and moving then
        return math.max(0.10, math.min(1.0, DavesMapDB.movingOpacity or 0.35))
    end
    return math.max(0.15, math.min(1.0, DavesMapDB.opacity or 0.90))
end

local function ApplyMapAlphaImmediate()
    if not WorldMapFrame then return end
    currentAlpha = ComputeTargetAlpha()
    WorldMapFrame:SetAlpha(currentAlpha)
end

-- =========================================================
-- Dungeon Floor Switcher Bar
-- =========================================================
local function UpdateFloorBar()
    if not floorBar or not WorldMapFrame or not WorldMapFrame:IsShown() then
        if floorBar then floorBar:Hide() end
        return
    end
    local mapID = WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
    local d = mapID and DUNGEON_BY_MAP_ID[mapID]
    if not d or #d.maps <= 1 then
        floorBar:Hide()
        return
    end

    local x = 4
    for i, fMapID in ipairs(d.maps) do
        local btn = floorBtns[i]
        if not btn then
            btn = CreateFrame("Button", nil, floorBar, "UIPanelButtonTemplate")
            btn:SetSize(26, 20)
            floorBtns[i] = btn
        end
        btn:ClearAllPoints()
        btn:SetPoint("LEFT", floorBar, "LEFT", x, 0)
        btn:SetText(tostring(i))
        if fMapID == mapID then
            btn:LockHighlight()
        else
            btn:UnlockHighlight()
        end
        btn:SetScript("OnClick", function()
            if WorldMapFrame and WorldMapFrame.SetMapID then
                pcall(WorldMapFrame.SetMapID, WorldMapFrame, fMapID)
            end
        end)
        btn:Show()
        x = x + 28
    end
    for i = #d.maps + 1, #floorBtns do
        floorBtns[i]:Hide()
    end

    floorBar:SetWidth(x + 4)
    floorBar:Show()
end

local function ClientHasDungeonMaps()
    if not C_Map or not C_Map.GetMapArtLayerTextures then return false end
    local ok, tex = pcall(C_Map.GetMapArtLayerTextures, 291, 1)
    return ok and type(tex) == "table" and #tex > 0
end

local function TryAutoSwitchDungeonMap()
    InitDB()
    if not ClientHasDungeonMaps() then return end
    if not DavesMapDB.autoDungeonMap or not WorldMapFrame or not WorldMapFrame:IsShown() then return end
    local inInst, instType = IsInInstance()
    if not inInst or (instType ~= "party" and instType ~= "raid") then return end

    local _, _, _, _, _, _, _, instanceID = GetInstanceInfo()
    local d = instanceID and DUNGEON_BY_INSTANCE_ID[instanceID]
    if d and d.maps and d.maps[1] and WorldMapFrame.SetMapID then
        local curMapID = WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
        if not DUNGEON_BY_MAP_ID[curMapID] then
            pcall(WorldMapFrame.SetMapID, WorldMapFrame, d.maps[1])
        end
    end
end

-- =========================================================
-- Map Overlay Controls (Bottom-Left: Map v & Dungeons v, Bottom-Right: Coords)
-- =========================================================
local function BuildControls()
    if controlBar or not WorldMapFrame then return end

    -- Parent to UIParent anchored to WorldMapFrame so Map v stays clickable even in Click-Through Lock mode!
    controlBar = CreateFrame("Frame", "DavesMapControlBar", UIParent)
    controlBar:SetSize(166, 24)
    controlBar:SetFrameStrata("TOOLTIP")
    controlBar:SetFrameLevel(50)
    controlBar:Hide()

    local mapBtn = CreateFrame("Button", "DavesMapOptionsBtn", controlBar, "UIPanelButtonTemplate")
    mapBtn:SetSize(72, 22)
    mapBtn:SetPoint("LEFT", controlBar, "LEFT", 0, 0)
    mapBtn:SetText("Map v")
    controlBar.mapBtn = mapBtn

    local dungBtn = CreateFrame("Button", "DavesMapDungeonsBtn", controlBar, "UIPanelButtonTemplate")
    dungBtn:SetSize(88, 22)
    dungBtn:SetPoint("LEFT", mapBtn, "RIGHT", 4, 0)
    dungBtn:SetText("Dungeons v")
    controlBar.dungBtn = dungBtn
    if not ClientHasDungeonMaps() then
        dungBtn:Hide()
        controlBar:SetWidth(74)
    end

    -- Floor Switcher Bar (appears next to Dungeons v when viewing a multi-floor dungeon)
    floorBar = CreateFrame("Frame", "DavesMapFloorBar", controlBar)
    floorBar:SetHeight(24)
    floorBar:SetPoint("LEFT", dungBtn, "RIGHT", 6, 0)
    floorBar.bg = floorBar:CreateTexture(nil, "BACKGROUND")
    setTextureColor(floorBar.bg, 0.08, 0.07, 0.05, 0.85)
    floorBar.bg:SetAllPoints(floorBar)
    createBorder(floorBar, WINDOW_BORDER_COLOR, 1)
    floorBar:Hide()

    -- Live Coordinates Pill (bottom-right of WorldMapFrame)
    coordsFrame = CreateFrame("Frame", "DavesMapCoordsFrame", UIParent)
    coordsFrame:SetSize(230, 22)
    coordsFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    coordsFrame:SetFrameLevel(45)
    coordsFrame:EnableMouse(false)
    coordsFrame.bg = coordsFrame:CreateTexture(nil, "BACKGROUND")
    setTextureColor(coordsFrame.bg, 0.06, 0.05, 0.04, 0.82)
    coordsFrame.bg:SetAllPoints(coordsFrame)
    createBorder(coordsFrame, WINDOW_BORDER_COLOR, 1)
    coordsFrame.text = coordsFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    coordsFrame.text:SetPoint("CENTER", coordsFrame, "CENTER", 0, 0)
    coordsFrame:Hide()

    -- =====================================================
    -- Map Options Dropdown Menu
    -- =====================================================
    optionsMenu = CreateFrame("Frame", "DavesMapOptionsMenu", UIParent)
    optionsMenu:SetSize(224, 286)
    optionsMenu:SetPoint("BOTTOMLEFT", mapBtn, "TOPLEFT", 0, 4)
    optionsMenu:SetFrameStrata("TOOLTIP")
    optionsMenu:SetFrameLevel(120)
    optionsMenu:SetClampedToScreen(true)
    optionsMenu:EnableMouse(true)
    optionsMenu.solidBg = optionsMenu:CreateTexture(nil, "BACKGROUND", nil, -8)
    setTextureColor(optionsMenu.solidBg, 0.98, 0.95, 0.86, 1.0)
    optionsMenu.solidBg:SetAllPoints(optionsMenu)
    createBorder(optionsMenu, WINDOW_BORDER_COLOR, 2)
    optionsMenu:Hide()

    local function AddToggleRow(y, getVal, onToggle, getLabel)
        local row = CreateFrame("Button", nil, optionsMenu)
        row:SetSize(212, 21)
        row:SetPoint("TOPLEFT", optionsMenu, "TOPLEFT", 6, y)
        row.hl = row:CreateTexture(nil, "HIGHLIGHT")
        setTextureColor(row.hl, 0.85, 0.70, 0.40, 0.4)
        row.hl:SetAllPoints(row)
        row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.text:SetPoint("LEFT", row, "LEFT", 4, 0)
        row.text:SetPoint("RIGHT", row, "RIGHT", -4, 0)
        row.text:SetJustifyH("LEFT")
        row.text:SetTextColor(0.12, 0.09, 0.05)
        function row:Refresh()
            local on = getVal()
            self.text:SetText((on and "|cff008800[x]|r " or "|cff888888[ ]|r ") .. getLabel())
        end
        row:SetScript("OnClick", function()
            onToggle()
            row:Refresh()
        end)
        return row
    end

    local lockRow = AddToggleRow(-6,
        function() return DavesMapDB.clickThrough end,
        function() DavesMapDB.clickThrough = not DavesMapDB.clickThrough; ApplyClickThrough() end,
        function() return "Click-Through Lock (/dmap lock)" end)

    local fadeRow = AddToggleRow(-28,
        function() return DavesMapDB.fadeWhileMoving end,
        function() DavesMapDB.fadeWhileMoving = not DavesMapDB.fadeWhileMoving; ApplyMapAlphaImmediate() end,
        function() return "Fade Map While Moving" end)

    local coordsRow = AddToggleRow(-50,
        function() return DavesMapDB.showCoords end,
        function()
            DavesMapDB.showCoords = not DavesMapDB.showCoords
            if not DavesMapDB.showCoords then coordsFrame:Hide() end
        end,
        function() return "Show Player & Cursor Coords" end)

    local autoDungRow = AddToggleRow(-72,
        function() return DavesMapDB.autoDungeonMap end,
        function() DavesMapDB.autoDungeonMap = not DavesMapDB.autoDungeonMap end,
        function() return "Auto-Load Dungeon Maps" end)

    -- Opacity Slider
    local opLabel = optionsMenu:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    opLabel:SetPoint("TOP", optionsMenu, "TOP", 0, -100)
    opLabel:SetTextColor(0.12, 0.09, 0.05)

    local opSlider = SafeCreateSlider("DavesMapOpacitySlider", optionsMenu, 186)
    opSlider:SetPoint("TOP", optionsMenu, "TOP", 0, -118)
    opSlider:SetMinMaxValues(0.15, 1.00)
    opSlider:SetValueStep(0.05)
    opSlider:SetObeyStepOnDrag(true)
    if _G["DavesMapOpacitySliderLow"] then _G["DavesMapOpacitySliderLow"]:SetText("15%") end
    if _G["DavesMapOpacitySliderHigh"] then _G["DavesMapOpacitySliderHigh"]:SetText("100%") end
    opSlider:SetScript("OnValueChanged", function(_, val)
        val = math.floor(val * 100 + 0.5) / 100
        DavesMapDB.opacity = val
        opLabel:SetText(string.format("Map Opacity: %d%%", math.floor(val * 100 + 0.5)))
        ApplyMapAlphaImmediate()
    end)

    -- Moving Opacity Slider
    local movLabel = optionsMenu:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    movLabel:SetPoint("TOP", optionsMenu, "TOP", 0, -150)
    movLabel:SetTextColor(0.12, 0.09, 0.05)

    local movSlider = SafeCreateSlider("DavesMapMoveOpacitySlider", optionsMenu, 186)
    movSlider:SetPoint("TOP", optionsMenu, "TOP", 0, -168)
    movSlider:SetMinMaxValues(0.10, 0.80)
    movSlider:SetValueStep(0.05)
    movSlider:SetObeyStepOnDrag(true)
    if _G["DavesMapMoveOpacitySliderLow"] then _G["DavesMapMoveOpacitySliderLow"]:SetText("10%") end
    if _G["DavesMapMoveOpacitySliderHigh"] then _G["DavesMapMoveOpacitySliderHigh"]:SetText("80%") end
    movSlider:SetScript("OnValueChanged", function(_, val)
        val = math.floor(val * 100 + 0.5) / 100
        DavesMapDB.movingOpacity = val
        movLabel:SetText(string.format("Moving Opacity: %d%%", math.floor(val * 100 + 0.5)))
        ApplyMapAlphaImmediate()
    end)

    -- Scale Slider
    local scLabel = optionsMenu:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    scLabel:SetPoint("TOP", optionsMenu, "TOP", 0, -200)
    scLabel:SetTextColor(0.12, 0.09, 0.05)

    local scSlider = SafeCreateSlider("DavesMapScaleSlider", optionsMenu, 186)
    scSlider:SetPoint("TOP", optionsMenu, "TOP", 0, -218)
    scSlider:SetMinMaxValues(0.50, 1.20)
    scSlider:SetValueStep(0.05)
    scSlider:SetObeyStepOnDrag(true)
    if _G["DavesMapScaleSliderLow"] then _G["DavesMapScaleSliderLow"]:SetText("50%") end
    if _G["DavesMapScaleSliderHigh"] then _G["DavesMapScaleSliderHigh"]:SetText("120%") end
    scSlider:SetScript("OnValueChanged", function(_, val)
        val = math.floor(val * 100 + 0.5) / 100
        DavesMapDB.scale = val
        scLabel:SetText(string.format("Map Scale: %d%%", math.floor(val * 100 + 0.5)))
        ApplyMapScale()
    end)

    -- Reset Button
    local resetBtn = CreateFrame("Button", nil, optionsMenu, "UIPanelButtonTemplate")
    resetBtn:SetSize(150, 22)
    resetBtn:SetPoint("BOTTOM", optionsMenu, "BOTTOM", 0, 8)
    resetBtn:SetText("Reset Map Settings")
    resetBtn:SetScript("OnClick", function()
        for k, v in pairs(DEFAULTS) do DavesMapDB[k] = v end
        DavesMapDB.pos = nil
        ApplyMapScale()
        ApplyClickThrough()
        ApplyMapAlphaImmediate()
        optionsMenu:Hide()
        print("|cff00ccff[Dave's Map]|r Settings and position reset.")
    end)

    local function RefreshOptionsMenu()
        InitDB()
        lockRow:Refresh()
        fadeRow:Refresh()
        coordsRow:Refresh()
        autoDungRow:Refresh()
        opSlider:SetValue(DavesMapDB.opacity or 0.90)
        opLabel:SetText(string.format("Map Opacity: %d%%", math.floor((DavesMapDB.opacity or 0.90) * 100 + 0.5)))
        movSlider:SetValue(DavesMapDB.movingOpacity or 0.35)
        movLabel:SetText(string.format("Moving Opacity: %d%%", math.floor((DavesMapDB.movingOpacity or 0.35) * 100 + 0.5)))
        scSlider:SetValue(DavesMapDB.scale or 1.00)
        scLabel:SetText(string.format("Map Scale: %d%%", math.floor((DavesMapDB.scale or 1.00) * 100 + 0.5)))
    end

    -- =====================================================
    -- Dungeons Dropdown Menu (Scrollable)
    -- =====================================================
    dungeonMenu = CreateFrame("Frame", "DavesMapDungeonsMenu", UIParent)
    dungeonMenu:SetSize(230, 260)
    dungeonMenu:SetPoint("BOTTOMLEFT", dungBtn, "TOPLEFT", 0, 4)
    dungeonMenu:SetFrameStrata("TOOLTIP")
    dungeonMenu:SetFrameLevel(120)
    dungeonMenu:SetClampedToScreen(true)
    dungeonMenu:EnableMouse(true)
    dungeonMenu.solidBg = dungeonMenu:CreateTexture(nil, "BACKGROUND", nil, -8)
    setTextureColor(dungeonMenu.solidBg, 0.98, 0.95, 0.86, 1.0)
    dungeonMenu.solidBg:SetAllPoints(dungeonMenu)
    createBorder(dungeonMenu, WINDOW_BORDER_COLOR, 2)
    dungeonMenu:Hide()

    local dScroll = CreateFrame("ScrollFrame", nil, dungeonMenu)
    dScroll:SetPoint("TOPLEFT", dungeonMenu, "TOPLEFT", 6, -6)
    dScroll:SetPoint("BOTTOMRIGHT", dungeonMenu, "BOTTOMRIGHT", -6, 6)
    dScroll:EnableMouseWheel(true)

    local dContent = CreateFrame("Frame", nil, dScroll)
    dContent:SetSize(214, #CLASSIC_DUNGEONS * 21)
    dScroll:SetScrollChild(dContent)
    dScroll:SetScript("OnMouseWheel", function(self, delta)
        local maxY = math.max(0, dContent:GetHeight() - self:GetHeight())
        local nextY = math.max(0, math.min(maxY, self:GetVerticalScroll() - delta * 36))
        self:SetVerticalScroll(nextY)
    end)

    for i, d in ipairs(CLASSIC_DUNGEONS) do
        local row = CreateFrame("Button", nil, dContent)
        row:SetSize(212, 20)
        row:SetPoint("TOPLEFT", dContent, "TOPLEFT", 0, -((i - 1) * 21))
        row.hl = row:CreateTexture(nil, "HIGHLIGHT")
        setTextureColor(row.hl, 0.85, 0.70, 0.40, 0.4)
        row.hl:SetAllPoints(row)
        row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.text:SetPoint("LEFT", row, "LEFT", 4, 0)
        row.text:SetPoint("RIGHT", row, "RIGHT", -4, 0)
        row.text:SetJustifyH("LEFT")
        row.text:SetWordWrap(false)
        row.text:SetTextColor(0.12, 0.09, 0.05)
        row.text:SetText(string.format("%s |cff665533(%s)|r", d.name, d.lvl))
        row:SetScript("OnClick", function()
            dungeonMenu:Hide()
            if WorldMapFrame and WorldMapFrame.SetMapID and d.maps[1] then
                local ok = pcall(WorldMapFrame.SetMapID, WorldMapFrame, d.maps[1])
                if ok then UpdateFloorBar() end
            end
        end)
    end

    mapBtn:SetScript("OnClick", function()
        dungeonMenu:Hide()
        if optionsMenu:IsShown() then
            optionsMenu:Hide()
        else
            RefreshOptionsMenu()
            optionsMenu:Show()
            optionsMenu:Raise()
        end
    end)

    dungBtn:SetScript("OnClick", function()
        optionsMenu:Hide()
        if dungeonMenu:IsShown() then
            dungeonMenu:Hide()
        else
            dungeonMenu:Show()
            dungeonMenu:Raise()
        end
    end)
end

local function SyncControlAnchors()
    if not WorldMapFrame or not WorldMapFrame:IsShown() then
        if controlBar then controlBar:Hide() end
        if optionsMenu then optionsMenu:Hide() end
        if dungeonMenu then dungeonMenu:Hide() end
        if coordsFrame then coordsFrame:Hide() end
        return
    end
    BuildControls()
    local target = WorldMapFrame.ScrollContainer or WorldMapFrame
    controlBar:ClearAllPoints()
    controlBar:SetPoint("BOTTOMLEFT", target, "BOTTOMLEFT", 10, 8)
    controlBar:Show()

    if DavesMapDB and DavesMapDB.showCoords then
        coordsFrame:ClearAllPoints()
        coordsFrame:SetPoint("BOTTOM", target, "BOTTOM", 0, 8)
        coordsFrame:Show()
    else
        coordsFrame:Hide()
    end
    UpdateFloorBar()
end

-- =========================================================
-- Hook WorldMapFrame Safely
-- =========================================================
local function HookWorldMap()
    if isHooked or not WorldMapFrame then return end
    isHooked = true

    WorldMapFrame:SetMovable(true)
    WorldMapFrame:SetClampedToScreen(true)
    if WorldMapFrame.SetUserPlaced then
        WorldMapFrame:SetUserPlaced(true)
    end

    -- Drag by TitleContainer only (keeps Quest Log toggle & corner buttons clickable)
    local dragHandle = (WorldMapFrame.BorderFrame and WorldMapFrame.BorderFrame.TitleContainer) or WorldMapFrame
    if dragHandle and dragHandle.RegisterForDrag then
        dragHandle:EnableMouse(true)
        dragHandle:RegisterForDrag("LeftButton")
        dragHandle:HookScript("OnDragStart", function()
            if InCombatLockdown and InCombatLockdown() then return end
            if IsMapMaximized() or (DavesMapDB and DavesMapDB.clickThrough) then return end
            WorldMapFrame:StartMoving()
            isDraggingMap = true
        end)
        dragHandle:HookScript("OnDragStop", function()
            if isDraggingMap then
                isDraggingMap = false
                if not (InCombatLockdown and InCombatLockdown()) then
                    WorldMapFrame:StopMovingOrSizing()
                    local left, top = WorldMapFrame:GetLeft(), WorldMapFrame:GetTop()
                    if left and top then
                        InitDB()
                        DavesMapDB.pos = {
                            point = "TOPLEFT",
                            relPoint = "BOTTOMLEFT",
                            x = math.floor(left + 0.5),
                            y = math.floor(top + 0.5),
                        }
                        RestoreMapPosition()
                    end
                end
            end
        end)
    end

    hooksecurefunc(WorldMapFrame, "SetPoint", function()
        if isSettingPoint or isDraggingMap then return end
        RestoreMapPosition()
    end)

    WorldMapFrame:HookScript("OnShow", function()
        ApplyMapScale()
        RestoreMapPosition()
        ApplyClickThrough()
        ApplyMapAlphaImmediate()
        TryAutoSwitchDungeonMap()
        SyncControlAnchors()
    end)

    WorldMapFrame:HookScript("OnHide", function()
        SyncControlAnchors()
    end)

    if WorldMapFrame.SynchronizeDisplayState then
        hooksecurefunc(WorldMapFrame, "SynchronizeDisplayState", function()
            ApplyMapScale()
            RestoreMapPosition()
            ApplyClickThrough()
            ApplyMapAlphaImmediate()
            SyncControlAnchors()
        end)
    end

    if WorldMapFrame.OnMapChanged then
        hooksecurefunc(WorldMapFrame, "OnMapChanged", UpdateFloorBar)
    end
    if WorldMapFrame.SetMapID then
        hooksecurefunc(WorldMapFrame, "SetMapID", UpdateFloorBar)
    end
    if UpdateUIPanelPositions then
        hooksecurefunc("UpdateUIPanelPositions", function()
            if WorldMapFrame and WorldMapFrame:IsShown() then
                RestoreMapPosition()
            end
        end)
    end

    if WorldMapFrame:IsShown() then
        ApplyMapScale()
        RestoreMapPosition()
        ApplyClickThrough()
        ApplyMapAlphaImmediate()
        SyncControlAnchors()
    end
end

-- Smooth Fade-While-Moving & Live Coordinates Ticker
local ticker = 0
local watcher = CreateFrame("Frame")
watcher:SetScript("OnUpdate", function(_, elapsed)
    if not WorldMapFrame or not WorldMapFrame:IsShown() then return end

    -- Smooth alpha transition when starting/stopping movement
    local targetAlpha = ComputeTargetAlpha()
    if math.abs(currentAlpha - targetAlpha) > 0.01 then
        local step = elapsed * 4.5
        if currentAlpha < targetAlpha then
            currentAlpha = math.min(targetAlpha, currentAlpha + step)
        else
            currentAlpha = math.max(targetAlpha, currentAlpha - step)
        end
        WorldMapFrame:SetAlpha(currentAlpha)
    end

    ticker = ticker + elapsed
    if ticker < 0.10 then return end
    ticker = 0

    if coordsFrame and coordsFrame:IsShown() and DavesMapDB and DavesMapDB.showCoords then
        local pStr = "--, --"
        if C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition then
            local pMap = C_Map.GetBestMapForUnit("player")
            if pMap then
                local pos = C_Map.GetPlayerMapPosition(pMap, "player")
                if pos then
                    local px, py = pos:GetXY()
                    if px and py and (px > 0 or py > 0) then
                        pStr = string.format("%.1f, %.1f", px * 100, py * 100)
                    end
                end
            end
        end

        local cStr = "--, --"
        if WorldMapFrame.GetNormalizedCursorPosition then
            local cx, cy = WorldMapFrame:GetNormalizedCursorPosition()
            if cx and cy and cx >= 0 and cx <= 1 and cy >= 0 and cy <= 1 then
                cStr = string.format("%.1f, %.1f", cx * 100, cy * 100)
            end
        end

        coordsFrame.text:SetText(string.format("|cffffd100Player:|r %s  |cff888888|||r  |cffffd100Cursor:|r %s", pStr, cStr))
    end
end)

-- =========================================================
-- Events & Slash Commands
-- =========================================================
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
pcall(eventFrame.RegisterEvent, eventFrame, "MAP_EXPLORATION_UPDATED")
eventFrame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == addonName then
            InitDB()
            if type(DavesMobileMenu_RegisterAddon) == "function" then
                DavesMobileMenu_RegisterAddon("DavesMap", "Dave's Map", "Interface\\Icons\\INV_Misc_Map_01", function()
                    if ToggleWorldMap then ToggleWorldMap() end
                end)
            end
        end
        if arg1 == "Blizzard_WorldMap" or WorldMapFrame then
            HookWorldMap()
        end
    elseif event == "PLAYER_LOGIN" then
        InitDB()
        HookWorldMap()
    elseif event == "MAP_EXPLORATION_UPDATED" then
        if DavesMapDB and DavesMapDB.overlayEnabled and RefreshDiabloOverlaySettings then
            RefreshDiabloOverlaySettings()
        end
    elseif event == "ZONE_CHANGED_NEW_AREA" then
        if WorldMapFrame and WorldMapFrame:IsShown() then
            TryAutoSwitchDungeonMap()
            UpdateFloorBar()
        end
    end
end)

SLASH_DAVESMAP1 = "/dmap"
SLASH_DAVESMAP2 = "/davesmap"
SlashCmdList["DAVESMAP"] = function(msg)
    InitDB()
    local cmd = (msg or ""):lower():match("^%s*(.-)%s*$")
    if cmd == "lock" then
        DavesMapDB.clickThrough = not DavesMapDB.clickThrough
        ApplyClickThrough()
        print("|cff00ccff[Dave's Map]|r Click-Through Lock: " .. (DavesMapDB.clickThrough and "|cffff5555ON|r" or "|cff55ff55OFF|r"))
    elseif cmd == "reset" then
        for k, v in pairs(DEFAULTS) do DavesMapDB[k] = v end
        DavesMapDB.pos = nil
        ApplyMapScale()
        ApplyClickThrough()
        ApplyMapAlphaImmediate()
        print("|cff00ccff[Dave's Map]|r Map settings and position reset.")
    elseif cmd == "overlay" or cmd == "d2" or cmd == "diablo" then
        if ToggleDiabloOverlay then ToggleDiabloOverlay() end
    elseif cmd == "config" or cmd == "settings" then
        if ToggleOverlayConfig then ToggleOverlayConfig() end
    elseif cmd == "move" or cmd == "unlock" then
        if ToggleOverlayMoveMode then ToggleOverlayMoveMode() end
    elseif cmd == "minimap" then
        DavesMapDB.hideMinimap = not DavesMapDB.hideMinimap
        if DavesMapMinimapBtn then
            if DavesMapDB.hideMinimap then DavesMapMinimapBtn:Hide() else DavesMapMinimapBtn:Show() end
        end
        print("|cff00ccff[Dave's Map]|r Minimap button " .. (DavesMapDB.hideMinimap and "hidden." or "shown."))
    else
        if ToggleWorldMap then ToggleWorldMap() end
    end
end

-- =========================================================
-- Draggable Minimap Button
-- =========================================================
local minimapBtn = CreateFrame("Button", "DavesMapMinimapBtn", Minimap)
minimapBtn:SetSize(32, 32)
minimapBtn:SetFrameLevel(8)
minimapBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
minimapBtn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

local mmIcon = minimapBtn:CreateTexture(nil, "BACKGROUND")
mmIcon:SetSize(20, 20)
mmIcon:SetPoint("TOPLEFT", 6, -6)
mmIcon:SetTexture("Interface\\Icons\\INV_Misc_Map_01")

local mmBorder = minimapBtn:CreateTexture(nil, "OVERLAY")
mmBorder:SetSize(54, 54)
mmBorder:SetPoint("TOPLEFT", 0, 0)
mmBorder:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

local function UpdateMinimapButtonPosition()
    InitDB()
    local angle = math.rad(DavesMapDB.minimapAngle or 170)
    local radius = (Minimap:GetWidth() / 2) + (minimapBtn:GetWidth() / 2)
    local x = math.cos(angle) * radius
    local y = math.sin(angle) * radius
    minimapBtn:ClearAllPoints()
    minimapBtn:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

minimapBtn:SetScript("OnClick", function(_, button)
    if button == "RightButton" then return end
    InitDB()
    if IsShiftKeyDown() then
        if ToggleOverlayConfig then ToggleOverlayConfig() end
    else
        if ToggleDiabloOverlay then ToggleDiabloOverlay() end
    end
end)

minimapBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Dave's Map", GOLD_TEXT_COLOR[1], GOLD_TEXT_COLOR[2], GOLD_TEXT_COLOR[3])
    GameTooltip:AddLine("Left-Click: Toggle Diablo Map Overlay", 1, 1, 1)
    GameTooltip:AddLine("Shift + Left-Click: Overlay Settings & Pin Filters", 0.85, 0.85, 0.85)
    GameTooltip:AddLine("Right-Click & Drag: Move around minimap", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end)

minimapBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

minimapBtn:RegisterForDrag("RightButton")
local isDraggingMM = false
minimapBtn:SetScript("OnDragStart", function() isDraggingMM = true end)
minimapBtn:SetScript("OnDragStop", function() isDraggingMM = false end)

minimapBtn:SetScript("OnUpdate", function()
    if isDraggingMM then
        local mx, my = Minimap:GetCenter()
        local px, py = GetCursorPosition()
        local scale = Minimap:GetEffectiveScale()
        px, py = px / scale, py / scale
        local angle = math.deg(math.atan2(py - my, px - mx))
        InitDB()
        DavesMapDB.minimapAngle = angle
        UpdateMinimapButtonPosition()
    end
end)

local mmLoader = CreateFrame("Frame")
mmLoader:RegisterEvent("PLAYER_LOGIN")
mmLoader:SetScript("OnEvent", function()
    UpdateMinimapButtonPosition()
    if DavesMapDB and DavesMapDB.hideMinimap then
        minimapBtn:Hide()
    end
    if RefreshDiabloOverlaySettings then
        RefreshDiabloOverlaySettings()
    end
end)

-- =========================================================
-- Diablo-Style Live Transparent Map Overlay (100% Click-Through)
-- =========================================================
local overlayClip = CreateFrame("Frame", "DavesMapDiabloOverlay", UIParent)
overlayClip:SetSize(460, 320)
overlayClip:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
overlayClip:SetFrameStrata("LOW")
overlayClip:SetClipsChildren(true)
overlayClip:SetMovable(true)
overlayClip:SetClampedToScreen(true)
overlayClip:EnableMouse(false)
overlayClip:RegisterForDrag("LeftButton")
overlayClip:Hide()

local isOverlayUnlocked = false

-- Visible drag frame border + hint only shown while unlocked for moving
local overlayMoveBorder = CreateFrame("Frame", nil, overlayClip)
overlayMoveBorder:SetAllPoints(overlayClip)
overlayMoveBorder:SetFrameLevel(overlayClip:GetFrameLevel() + 10)
createBorder(overlayMoveBorder, GOLD_TEXT_COLOR, 2)
local overlayMoveHint = overlayMoveBorder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
overlayMoveHint:SetPoint("BOTTOM", overlayMoveBorder, "BOTTOM", 0, 8)
overlayMoveHint:SetText("|cffffd100Drag to Move Overlay (Right-Click or /dmap move to Lock)|r")
overlayMoveBorder:Hide()

overlayClip:SetScript("OnDragStart", function(self)
    if isOverlayUnlocked then
        self:StartMoving()
    end
end)
overlayClip:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    InitDB()
    local pt, _, relPt, x, y = self:GetPoint()
    if pt then
        DavesMapDB.overlayPos = {
            point = pt,
            relPoint = relPt or "CENTER",
            x = math.floor((x or 0) + 0.5),
            y = math.floor((y or 0) + 0.5),
        }
    end
end)
overlayClip:SetScript("OnMouseUp", function(_, button)
    if isOverlayUnlocked and button == "RightButton" and ToggleOverlayMoveMode then
        ToggleOverlayMoveMode()
    end
end)

local function RestoreOverlayPosition()
    if DavesMapDB and DavesMapDB.overlayPos and DavesMapDB.overlayPos.point then
        local p = DavesMapDB.overlayPos
        overlayClip:ClearAllPoints()
        overlayClip:SetPoint(p.point, UIParent, p.relPoint or "CENTER", p.x or 0, p.y or 30)
    else
        overlayClip:ClearAllPoints()
        overlayClip:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
    end
end

-- Scrollable/pannable map tile canvas (moves under fixed center player arrow)
local mapCanvas = CreateFrame("Frame", nil, overlayClip)
mapCanvas:SetSize(1002, 668)
mapCanvas:EnableMouse(false)

-- Dedicated top child frame so Player Arrow & Title always render ABOVE mapCanvas tiles & pins
local overlayHudLayer = CreateFrame("Frame", nil, overlayClip)
overlayHudLayer:SetAllPoints(overlayClip)
overlayHudLayer:SetFrameLevel(mapCanvas:GetFrameLevel() + 15)
overlayHudLayer:EnableMouse(false)

-- Subtle zone name + coords header at top of the Diablo overlay
local overlayTitle = overlayHudLayer:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
overlayTitle:SetPoint("TOP", overlayHudLayer, "TOP", 0, -4)
overlayTitle:SetTextColor(GOLD_TEXT_COLOR[1], GOLD_TEXT_COLOR[2], GOLD_TEXT_COLOR[3], 0.95)

-- Glowing Player Direction Arrow fixed at center of overlay
local playerArrow = overlayHudLayer:CreateTexture(nil, "OVERLAY", nil, 7)
playerArrow:SetSize(24, 24)
playerArrow:SetPoint("CENTER", overlayHudLayer, "CENTER", 0, 0)
playerArrow:SetTexture("Interface\\Minimap\\MinimapArrow")

local tilePool = {}
local exploredTilePool = {}
local overlayPinPool = {}
local activeOverlayPins = {}
local isShowingOverlayTooltip = false
local activeOverlayMapID = nil
local activeLayerW, activeLayerH = 1002, 668
local activeBaseScale = 0.90

local function GetOverlayPin(index)
    if not overlayPinPool[index] then
        local tex = mapCanvas:CreateTexture(nil, "OVERLAY", nil, 4)
        tex:SetSize(12, 12)
        overlayPinPool[index] = tex
    end
    return overlayPinPool[index]
end

local function HideAllOverlayPins()
    for _, t in ipairs(overlayPinPool) do t:Hide() end
    wipe(activeOverlayPins)
end

local function IsQuestCompletedSafe(qID)
    if not qID then return false end
    if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
        return C_QuestLog.IsQuestFlaggedCompleted(qID) and true or false
    elseif IsQuestFlaggedCompleted then
        return IsQuestFlaggedCompleted(qID) and true or false
    end
    return false
end

local function IsQuestActiveSafe(qID)
    if not qID then return false end
    if C_QuestLog and C_QuestLog.IsOnQuest then
        return C_QuestLog.IsOnQuest(qID) and true or false
    end
    return false
end

local function LoadOverlayTilesForMap(mapID)
    if not mapID or not C_Map or not C_Map.GetMapArtLayers or not C_Map.GetMapArtLayerTextures then
        return false
    end
    local layers = C_Map.GetMapArtLayers(mapID)
    local layer = layers and layers[1]
    if not layer then return false end

    local textures = C_Map.GetMapArtLayerTextures(mapID, 1)
    if not textures or #textures == 0 then return false end

    local layerW = layer.layerWidth or 1002
    local layerH = layer.layerHeight or 668
    local tileW  = layer.tileWidth or 256
    local tileH  = layer.tileHeight or 256
    local cols   = math.ceil(layerW / tileW)
    local rows   = math.ceil(layerH / tileH)

    activeLayerW = layerW
    activeLayerH = layerH
    activeOverlayMapID = mapID

    local zoom = (DavesMapDB and DavesMapDB.overlayZoom) or 1.65
    local baseScale = 0.55 * zoom
    activeBaseScale = baseScale
    local scaledW = layerW * baseScale
    local scaledH = layerH * baseScale
    local sTileW  = tileW * baseScale
    local sTileH  = tileH * baseScale

    mapCanvas:SetSize(scaledW, scaledH)

    local idx = 0
    for r = 1, rows do
        for c = 1, cols do
            idx = idx + 1
            local texID = textures[idx]
            local tile = tilePool[idx]
            if not tile then
                tile = mapCanvas:CreateTexture(nil, "ARTWORK", nil, 0)
                tilePool[idx] = tile
            end
            if texID then
                tile:SetTexture(texID)
                tile:SetSize(sTileW, sTileH)
                tile:ClearAllPoints()
                tile:SetPoint("TOPLEFT", mapCanvas, "TOPLEFT", (c - 1) * sTileW, -((r - 1) * sTileH))
                tile:Show()
            else
                tile:Hide()
            end
        end
    end
    for i = idx + 1, #tilePool do
        tilePool[i]:Hide()
    end

    -- Render explored / uncovered sub-area textures on top of the base map tiles
    local expIdx = 0
    if C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures then
        local explored = C_MapExplorationInfo.GetExploredMapTextures(mapID)
        if explored then
            local TILE_SIZE = 256
            for _, info in ipairs(explored) do
                if info and info.fileDataIDs and info.textureWidth and info.textureHeight then
                    local numX = math.ceil(info.textureWidth / TILE_SIZE)
                    local numY = math.ceil(info.textureHeight / TILE_SIZE)
                    for ty = 1, numY do
                        local h = (ty < numY) and TILE_SIZE or (info.textureHeight - ((ty - 1) * TILE_SIZE))
                        for tx = 1, numX do
                            local w = (tx < numX) and TILE_SIZE or (info.textureWidth - ((tx - 1) * TILE_SIZE))
                            local fileID = info.fileDataIDs[((ty - 1) * numX) + tx]
                            if fileID and w > 0 and h > 0 then
                                expIdx = expIdx + 1
                                local et = exploredTilePool[expIdx]
                                if not et then
                                    et = mapCanvas:CreateTexture(nil, "ARTWORK", nil, 2)
                                    exploredTilePool[expIdx] = et
                                end
                                et:SetTexture(fileID)
                                -- Blizzard exploration textures are padded to power-of-2; map exact UV slice
                                local powW = 1
                                while powW < w do powW = powW * 2 end
                                local powH = 1
                                while powH < h do powH = powH * 2 end
                                et:SetTexCoord(0, w / powW, 0, h / powH)
                                et:SetSize(w * baseScale, h * baseScale)
                                et:ClearAllPoints()
                                local ox = ((info.offsetX or 0) + ((tx - 1) * TILE_SIZE)) * baseScale
                                local oy = ((info.offsetY or 0) + ((ty - 1) * TILE_SIZE)) * baseScale
                                et:SetPoint("TOPLEFT", mapCanvas, "TOPLEFT", ox, -oy)
                                et:Show()
                            end
                        end
                    end
                end
            end
        end
    end
    for i = expIdx + 1, #exploredTilePool do
        exploredTilePool[i]:Hide()
    end

    return true
end

local function RefreshOverlayPins(mapID)
    HideAllOverlayPins()
    if not mapID then return end
    InitDB()

    local cW = mapCanvas:GetWidth()
    local cH = mapCanvas:GetHeight()
    if not cW or cW == 0 or not cH or cH == 0 then return end

    local pinIdx = 0
    local function PlacePin(x, y, texPath, size, r, g, b, a, tipData)
        if not x or not y or x < 0 or x > 1 or y < 0 or y > 1 then return end
        pinIdx = pinIdx + 1
        local t = GetOverlayPin(pinIdx)
        t:SetTexture(texPath)
        t:SetSize(size, size)
        t:SetVertexColor(r or 1, g or 1, b or 1, a or 1)
        t:ClearAllPoints()
        t:SetPoint("CENTER", mapCanvas, "TOPLEFT", x * cW, -y * cH)
        t:Show()
        if tipData then
            table.insert(activeOverlayPins, { tex = t, tip = tipData })
        end
    end

    -- 1. Dave's Gather Pins
    if DavesMapDB.overlayShowGather and DavesGatherDB and DavesGatherDB.nodes and DavesGatherDB.nodes[mapID] then
        local gFilters = DavesGatherDB.filters or {}
        for _, node in ipairs(DavesGatherDB.nodes[mapID]) do
            local prof = node.profession or "Gather"
            if gFilters["show_" .. prof] ~= false then
                local r, g, b = 0.25, 0.95, 0.40
                if prof == "Mining" then r, g, b = 0.85, 0.65, 0.35
                elseif prof == "Tailoring / Cloth" then r, g, b = 0.80, 0.45, 1.00
                elseif prof == "Skinning" then r, g, b = 0.85, 0.50, 0.25
                elseif prof == "Fishing" then r, g, b = 0.25, 0.80, 1.00
                end
                local lines = {
                    { text = string.format("Category: %s  |  Count: x%d", prof, node.count or 1), r = 0.9, g = 0.9, b = 0.9 },
                    { text = string.format("Coords: %.1f, %.1f", (node.x or 0) * 100, (node.y or 0) * 100), r = 0.7, g = 0.7, b = 0.7 },
                }
                if type(node.mobs) == "table" and next(node.mobs) then
                    local mobNames = {}
                    for mName, mCnt in pairs(node.mobs) do
                        table.insert(mobNames, string.format("%s (x%d)", mName, mCnt))
                    end
                    table.insert(lines, { text = "From: " .. table.concat(mobNames, ", "), r = 0.95, g = 0.85, b = 0.55 })
                end
                PlacePin(node.x, node.y, "Interface\\Buttons\\WHITE8X8", 6, r, g, b, 0.95, {
                    title = node.name or "Gather Node",
                    r = r, g = g, b = b,
                    lines = lines,
                })
            end
        end
    end

    -- 2. Dave's Tackle Box Fishing Pins
    if DavesMapDB.overlayShowFishing and DavesTackleBoxDB and DavesTackleBoxDB.spots then
        for _, spot in ipairs(DavesTackleBoxDB.spots) do
            if spot.mapID == mapID then
                local lines = {
                    { text = string.format("Catches: %d  |  Coords: %.1f, %.1f", spot.total or 0, (spot.x or 0) * 100, (spot.y or 0) * 100), r = 0.85, g = 0.92, b = 1.0 },
                }
                if type(spot.fish) == "table" then
                    local fNames = (DavesTackleBoxDB and DavesTackleBoxDB.fishNames) or {}
                    local fl = {}
                    for fid, cnt in pairs(spot.fish) do
                        table.insert(fl, { name = fNames[fid] or ("Fish #" .. tostring(fid)), cnt = cnt })
                    end
                    table.sort(fl, function(a, b) return a.cnt > b.cnt end)
                    for i = 1, math.min(4, #fl) do
                        table.insert(lines, { text = string.format("  %s (x%d)", fl[i].name, fl[i].cnt), r = 0.9, g = 0.9, b = 0.9 })
                    end
                end
                PlacePin(spot.x, spot.y, "Interface\\Icons\\Trade_Fishing", 12, 0.35, 0.90, 1.00, 0.95, {
                    title = "Fishing Spot: " .. (spot.subZone or spot.zone or "Water"),
                    r = 0.35, g = 0.90, b = 1.00,
                    lines = lines,
                })
            end
        end
    end

    -- 3. Dave's Quests Available (!) Pins (grouped per NPC/coord)
    if DavesMapDB.overlayShowQuests and type(DavesQuests_GetZoneQuests) == "function" then
        local quests = DavesQuests_GetZoneQuests(mapID)
        local mq = (DavesQuestsDB and DavesQuestsDB.mapQuests) or {}
        local pLvl = UnitLevel("player") or 1
        local pFac = UnitFactionGroup("player")
        local fCode = (pFac == "Alliance") and "A" or ((pFac == "Horde") and "H" or "B")
        local npcGroups = {}
        local npcOrder = {}

        for _, q in ipairs(quests or {}) do
            local ok = true
            if q.f and q.f ~= "B" and fCode ~= "B" and q.f ~= fCode then ok = false end
            if ok and q.p and not IsQuestCompletedSafe(q.p) then ok = false end
            if ok and (mq.hideCompleted ~= false) and IsQuestCompletedSafe(q.id) then ok = false end
            if ok and (mq.hideActive ~= false) and IsQuestActiveSafe(q.id) then ok = false end
            if ok and (mq.hideLowLevel ~= false) and (q.l or pLvl) <= pLvl - 7 then ok = false end
            if ok and (mq.hideHighLevel ~= false) and (pLvl < (q.m or 1) or (q.l or pLvl) >= pLvl + 5) then ok = false end

            if ok and q.x and q.y then
                local k = string.format("%.2f_%.2f", q.x, q.y)
                if not npcGroups[k] then
                    npcGroups[k] = { x = q.x, y = q.y, giver = q.g or "Quest Giver", quests = {} }
                    table.insert(npcOrder, k)
                end
                table.insert(npcGroups[k].quests, q)
            end
        end

        for _, k in ipairs(npcOrder) do
            local g = npcGroups[k]
            local lines = {
                { text = string.format("Coords: %.1f, %.1f", g.x * 100, g.y * 100), r = 0.72, g = 0.72, b = 0.72 },
            }
            for _, q in ipairs(g.quests) do
                table.insert(lines, { text = string.format("[%d] %s", q.l or 0, q.n or "Quest"), r = 1.0, g = 0.90, b = 0.35 })
            end
            PlacePin(g.x, g.y, "Interface\\GossipFrame\\AvailableQuestIcon", 13, 1, 0.90, 0.20, 1, {
                title = g.giver,
                r = 1.0, g = 0.82, b = 0.30,
                lines = lines,
            })
        end
    end

    -- 4. Party / Raid Members (Live Class-Colored Dots)
    if DavesMapDB.overlayShowParty and IsInGroup and IsInGroup() and C_Map.GetPlayerMapPosition then
        local prefix = (IsInRaid and IsInRaid()) and "raid" or "party"
        local maxN = (prefix == "raid") and (GetNumGroupMembers and GetNumGroupMembers() or 0) or 4
        for i = 1, maxN do
            local u = prefix .. i
            if UnitExists(u) and not UnitIsUnit(u, "player") then
                local p = C_Map.GetPlayerMapPosition(mapID, u)
                if p then
                    local ux, uy = p:GetXY()
                    if ux and uy and (ux > 0 or uy > 0) then
                        local uName = UnitName(u) or u
                        local classLoc, classFile = UnitClass(u)
                        local c = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
                        local r, g, b = (c and c.r) or 0.30, (c and c.g) or 0.70, (c and c.b) or 1.00
                        PlacePin(ux, uy, "Interface\\Buttons\\WHITE8X8", 7, r, g, b, 1, {
                            title = uName,
                            r = r, g = g, b = b,
                            lines = {
                                { text = classLoc or "Group Member", r = 0.85, g = 0.85, b = 0.85 },
                                { text = string.format("Coords: %.1f, %.1f", ux * 100, uy * 100), r = 0.7, g = 0.7, b = 0.7 },
                            },
                        })
                    end
                end
            end
        end
    end
end

local function ResolveCurrentOverlayMapID()
    if ClientHasDungeonMaps() then
        local inInst, instType = IsInInstance()
        if inInst and (instType == "party" or instType == "raid") then
            local _, _, _, _, _, _, _, instanceID = GetInstanceInfo()
            local d = instanceID and DUNGEON_BY_INSTANCE_ID[instanceID]
            if d and d.maps and d.maps[1] then
                return d.maps[1], d.name, true
            end
        end
    end
    if C_Map and C_Map.GetBestMapForUnit then
        local mapID = C_Map.GetBestMapForUnit("player")
        if mapID then
            local info = C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
            return mapID, (info and info.name) or GetZoneText() or "", false
        end
    end
    return nil, "", false
end

local overlayPinTick = 0

RefreshDiabloOverlaySettings = function()
    InitDB()
    local w = math.max(260, math.min(760, DavesMapDB.overlaySize or 460))
    local h = math.floor(w * 0.68)
    overlayClip:SetSize(w, h)
    RestoreOverlayPosition()

    if isOverlayUnlocked then
        overlayClip:SetAlpha(math.max(0.55, DavesMapDB.overlayOpacity or 0.42))
        overlayClip:SetFrameStrata("DIALOG")
        overlayClip:EnableMouse(true)
        overlayMoveBorder:Show()
    else
        overlayClip:SetAlpha(math.max(0.10, math.min(0.90, DavesMapDB.overlayOpacity or 0.42)))
        overlayClip:SetFrameStrata("LOW")
        overlayClip:EnableMouse(false)
        overlayMoveBorder:Hide()
    end

    if DavesMapDB.overlayEnabled then
        overlayClip:Show()
        local mapID = ResolveCurrentOverlayMapID()
        if mapID then
            LoadOverlayTilesForMap(mapID)
            RefreshOverlayPins(mapID)
        end
    else
        overlayClip:Hide()
    end
end

ToggleOverlayMoveMode = function()
    InitDB()
    isOverlayUnlocked = not isOverlayUnlocked
    if isOverlayUnlocked and not DavesMapDB.overlayEnabled then
        DavesMapDB.overlayEnabled = true
    end
    RefreshDiabloOverlaySettings()
    if overlayConfigFrame and overlayConfigFrame:IsShown() and overlayConfigFrame.Refresh then
        overlayConfigFrame:Refresh()
    end
    print("|cff00ccff[Dave's Map]|r Overlay move mode: " .. (isOverlayUnlocked and "|cffffd100UNLOCKED (Drag to move, Right-Click to lock)|r" or "|cff55ff55LOCKED (Click-through)|r"))
end

ToggleDiabloOverlay = function()
    InitDB()
    DavesMapDB.overlayEnabled = not DavesMapDB.overlayEnabled
    RefreshDiabloOverlaySettings()
    print("|cff00ccff[Dave's Map]|r Diablo Map Overlay: " .. (DavesMapDB.overlayEnabled and "|cff55ff55ON|r" or "|cffff5555OFF|r"))
end

local overlayCurrentAlpha = 0.42

overlayClip:SetScript("OnUpdate", function(_, elapsed)
    if not DavesMapDB or not DavesMapDB.overlayEnabled then return end

    -- Smooth fade-out in combat & fade-in out of combat
    local inCombat = UnitAffectingCombat and UnitAffectingCombat("player")
    local desiredAlpha
    if isOverlayUnlocked then
        desiredAlpha = math.max(0.55, DavesMapDB.overlayOpacity or 0.42)
    elseif DavesMapDB.overlayHideInCombat and inCombat then
        desiredAlpha = 0
    else
        desiredAlpha = math.max(0.10, math.min(0.90, DavesMapDB.overlayOpacity or 0.42))
    end
    if math.abs(overlayCurrentAlpha - desiredAlpha) > 0.01 then
        local step = elapsed * 4.5
        if overlayCurrentAlpha < desiredAlpha then
            overlayCurrentAlpha = math.min(desiredAlpha, overlayCurrentAlpha + step)
        else
            overlayCurrentAlpha = math.max(desiredAlpha, overlayCurrentAlpha - step)
        end
        overlayClip:SetAlpha(overlayCurrentAlpha)
    end
    if overlayCurrentAlpha <= 0.01 then
        if isShowingOverlayTooltip then
            GameTooltip:Hide()
            isShowingOverlayTooltip = false
        end
        return
    end

    local mapID, zoneName, isDungeon = ResolveCurrentOverlayMapID()
    if not mapID then return end

    if mapID ~= activeOverlayMapID then
        LoadOverlayTilesForMap(mapID)
        RefreshOverlayPins(mapID)
    end

    local cW = mapCanvas:GetWidth()
    local cH = mapCanvas:GetHeight()

    if isDungeon then
        playerArrow:Hide()
        mapCanvas:ClearAllPoints()
        mapCanvas:SetPoint("CENTER", overlayClip, "CENTER", 0, 0)
        overlayTitle:SetText(zoneName)
    else
        local pos = C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(mapID, "player")
        if pos then
            local px, py = pos:GetXY()
            if px and py and (px > 0 or py > 0) then
                playerArrow:Show()
                local facing = GetPlayerFacing and GetPlayerFacing()
                if facing and playerArrow.SetRotation then
                    playerArrow:SetRotation(facing)
                end
                mapCanvas:ClearAllPoints()
                mapCanvas:SetPoint("TOPLEFT", overlayClip, "CENTER", -(px * cW), (py * cH))
                overlayTitle:SetText(string.format("%s  (%.1f, %.1f)", zoneName, px * 100, py * 100))
            end
        end
    end

    -- Shift + Hover Tooltip Inspection (keeps overlay 100% click-through!)
    if IsShiftKeyDown() and #activeOverlayPins > 0 and not isOverlayUnlocked then
        local scale = overlayClip:GetEffectiveScale() or 1
        local cx, cy = GetCursorPosition()
        cx, cy = cx / scale, cy / scale
        local left, right, bottom, top = overlayClip:GetLeft(), overlayClip:GetRight(), overlayClip:GetBottom(), overlayClip:GetTop()
        local bestTip = nil
        if left and right and bottom and top and cx >= left and cx <= right and cy >= bottom and cy <= top then
            local bestDistSq = 16 * 16 -- 16px hover radius
            for _, p in ipairs(activeOverlayPins) do
                if p.tex and p.tex:IsShown() then
                    local px, py = p.tex:GetCenter()
                    if px and py then
                        local dx = cx - px
                        local dy = cy - py
                        local dSq = (dx * dx) + (dy * dy)
                        if dSq < bestDistSq then
                            bestDistSq = dSq
                            bestTip = p.tip
                        end
                    end
                end
            end
        end

        if bestTip then
            GameTooltip:SetOwner(UIParent, "ANCHOR_CURSOR")
            GameTooltip:ClearLines()
            GameTooltip:SetText(bestTip.title or "Pin", bestTip.r or 1, bestTip.g or 0.82, bestTip.b or 0.30)
            for _, ln in ipairs(bestTip.lines or {}) do
                GameTooltip:AddLine(ln.text, ln.r or 1, ln.g or 1, ln.b or 1, true)
            end
            GameTooltip:Show()
            isShowingOverlayTooltip = true
        elseif isShowingOverlayTooltip then
            GameTooltip:Hide()
            isShowingOverlayTooltip = false
        end
    elseif isShowingOverlayTooltip then
        GameTooltip:Hide()
        isShowingOverlayTooltip = false
    end

    overlayPinTick = overlayPinTick + elapsed
    if overlayPinTick >= 1.0 then
        overlayPinTick = 0
        RefreshOverlayPins(mapID)
    end
end)

-- =========================================================
-- Diablo Overlay Settings & Pin Filter Panel (Shift+Click Minimap or /dmap config)
-- =========================================================
local overlayConfigFrame = nil

ToggleOverlayConfig = function()
    InitDB()
    if not overlayConfigFrame then
        local f = CreateFrame("Frame", "DavesMapOverlayConfigFrame", UIParent)
        f:SetSize(270, 408)
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
        f:SetFrameStrata("DIALOG")
        f:SetToplevel(true)
        f:SetMovable(true)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetClampedToScreen(true)

        f.darkBg = f:CreateTexture(nil, "BACKGROUND", nil, -8)
        setTextureColor(f.darkBg, 0.05, 0.04, 0.03, 0.94)
        f.darkBg:SetAllPoints(f)
        createBorder(f, WINDOW_BORDER_COLOR, 2)

        f:SetScript("OnDragStart", function(self) self:StartMoving() end)
        f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
        UISpecialFrames = UISpecialFrames or {}
        table.insert(UISpecialFrames, "DavesMapOverlayConfigFrame")

        local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -12)
        title:SetText("Dave's Map - Overlay")
        title:SetTextColor(GOLD_TEXT_COLOR[1], GOLD_TEXT_COLOR[2], GOLD_TEXT_COLOR[3])

        local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)
        close:SetScript("OnClick", function() f:Hide() end)

        local function AddCheck(y, label, key)
            local cb = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
            cb:SetSize(22, 22)
            cb:SetPoint("TOPLEFT", f, "TOPLEFT", 14, y)
            cb:SetChecked(DavesMapDB[key])
            local txt = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            txt:SetPoint("LEFT", cb, "RIGHT", 4, 0)
            txt:SetText(label)
            cb:SetScript("OnClick", function(self)
                DavesMapDB[key] = self:GetChecked() and true or false
                RefreshDiabloOverlaySettings()
            end)
            return cb
        end

        f.cbEnable  = AddCheck(-42,  "Enable Diablo Map Overlay",       "overlayEnabled")
        f.cbQuests  = AddCheck(-68,  "Show Quest Pins (Dave's Quests)", "overlayShowQuests")
        f.cbGather  = AddCheck(-94,  "Show Gather Pins (Dave's Gather)","overlayShowGather")
        f.cbFishing = AddCheck(-120, "Show Fishing Pins (Tackle Box)",  "overlayShowFishing")
        f.cbParty   = AddCheck(-146, "Show Party / Raid Dots",          "overlayShowParty")
        f.cbCombat  = AddCheck(-172, "Fade Out Overlay in Combat",      "overlayHideInCombat")

        -- Overlay Opacity
        local opLbl = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        opLbl:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -204)
        local opSl = SafeCreateSlider("DavesMapDiabloOpacitySlider", f, 234)
        opSl:SetPoint("TOPLEFT", opLbl, "BOTTOMLEFT", 0, -4)
        opSl:SetMinMaxValues(0.10, 0.85)
        opSl:SetValueStep(0.05)
        opSl:SetObeyStepOnDrag(true)
        if _G["DavesMapDiabloOpacitySliderLow"] then _G["DavesMapDiabloOpacitySliderLow"]:SetText("10%") end
        if _G["DavesMapDiabloOpacitySliderHigh"] then _G["DavesMapDiabloOpacitySliderHigh"]:SetText("85%") end
        opSl:SetScript("OnValueChanged", function(_, v)
            DavesMapDB.overlayOpacity = math.floor(v * 100 + 0.5) / 100
            opLbl:SetText(string.format("Overlay Opacity: %d%%", math.floor(DavesMapDB.overlayOpacity * 100 + 0.5)))
            RefreshDiabloOverlaySettings()
        end)

        -- Overlay Zoom
        local zLbl = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        zLbl:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -254)
        local zSl = SafeCreateSlider("DavesMapDiabloZoomSlider", f, 234)
        zSl:SetPoint("TOPLEFT", zLbl, "BOTTOMLEFT", 0, -4)
        zSl:SetMinMaxValues(1.0, 3.0)
        zSl:SetValueStep(0.1)
        zSl:SetObeyStepOnDrag(true)
        if _G["DavesMapDiabloZoomSliderLow"] then _G["DavesMapDiabloZoomSliderLow"]:SetText("1.0x") end
        if _G["DavesMapDiabloZoomSliderHigh"] then _G["DavesMapDiabloZoomSliderHigh"]:SetText("3.0x") end
        zSl:SetScript("OnValueChanged", function(_, v)
            DavesMapDB.overlayZoom = math.floor(v * 10 + 0.5) / 10
            zLbl:SetText(string.format("Overlay Zoom: %.1fx", DavesMapDB.overlayZoom))
            RefreshDiabloOverlaySettings()
        end)

        -- Overlay Size
        local sLbl = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        sLbl:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -304)
        local sSl = SafeCreateSlider("DavesMapDiabloSizeSlider", f, 234)
        sSl:SetPoint("TOPLEFT", sLbl, "BOTTOMLEFT", 0, -4)
        sSl:SetMinMaxValues(280, 720)
        sSl:SetValueStep(20)
        sSl:SetObeyStepOnDrag(true)
        if _G["DavesMapDiabloSizeSliderLow"] then _G["DavesMapDiabloSizeSliderLow"]:SetText("Small") end
        if _G["DavesMapDiabloSizeSliderHigh"] then _G["DavesMapDiabloSizeSliderHigh"]:SetText("Large") end
        sSl:SetScript("OnValueChanged", function(_, v)
            DavesMapDB.overlaySize = math.floor(v + 0.5)
            sLbl:SetText(string.format("Overlay Size: %dpx", DavesMapDB.overlaySize))
            RefreshDiabloOverlaySettings()
        end)

        -- Move / Lock & Reset Position Buttons
        local moveBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        moveBtn:SetSize(134, 24)
        moveBtn:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 12)
        moveBtn:SetText("Unlock & Move")
        moveBtn:SetScript("OnClick", function()
            ToggleOverlayMoveMode()
        end)
        f.moveBtn = moveBtn

        local resetPosBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        resetPosBtn:SetSize(102, 24)
        resetPosBtn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 12)
        resetPosBtn:SetText("Reset Spot")
        resetPosBtn:SetScript("OnClick", function()
            DavesMapDB.overlayPos = nil
            RestoreOverlayPosition()
            print("|cff00ccff[Dave's Map]|r Overlay position reset to center.")
        end)

        f.Refresh = function()
            f.cbEnable:SetChecked(DavesMapDB.overlayEnabled)
            f.cbQuests:SetChecked(DavesMapDB.overlayShowQuests)
            f.cbGather:SetChecked(DavesMapDB.overlayShowGather)
            f.cbFishing:SetChecked(DavesMapDB.overlayShowFishing)
            f.cbParty:SetChecked(DavesMapDB.overlayShowParty)
            f.cbCombat:SetChecked(DavesMapDB.overlayHideInCombat)
            opSl:SetValue(DavesMapDB.overlayOpacity or 0.42)
            opLbl:SetText(string.format("Overlay Opacity: %d%%", math.floor((DavesMapDB.overlayOpacity or 0.42) * 100 + 0.5)))
            zSl:SetValue(DavesMapDB.overlayZoom or 1.65)
            zLbl:SetText(string.format("Overlay Zoom: %.1fx", DavesMapDB.overlayZoom or 1.65))
            sSl:SetValue(DavesMapDB.overlaySize or 460)
            sLbl:SetText(string.format("Overlay Size: %dpx", DavesMapDB.overlaySize or 460))
            if f.moveBtn then
                f.moveBtn:SetText(isOverlayUnlocked and "|cff55ff55Lock Overlay|r" or "Unlock & Move")
            end
        end

        overlayConfigFrame = f
        f:Hide()
    end

    if overlayConfigFrame:IsShown() then
        overlayConfigFrame:Hide()
    else
        overlayConfigFrame:Refresh()
        overlayConfigFrame:Show()
        overlayConfigFrame:Raise()
    end
end
