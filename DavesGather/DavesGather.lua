local addonName, addon = ...

-- =========================================================
-- Theme & Color Palette (Matched to Dave's Notes & Bags)
-- =========================================================
local WINDOW_COLOR = { 0.73, 0.60, 0.37 }
local WINDOW_BORDER_COLOR = { 0.48, 0.36, 0.22 }
local GOLD_TEXT_COLOR = { 1, 0.82, 0.30 }
local MUTED_GOLD_COLOR = { 0.95, 0.82, 0.48 }

-- Data persistence
DavesGatherDB = DavesGatherDB or {}
DavesGatherDB.nodes = DavesGatherDB.nodes or {}

local function GetFilters()
    DavesGatherDB = DavesGatherDB or {}
    DavesGatherDB.nodes = DavesGatherDB.nodes or {}
    if type(DavesGatherDB.filters) ~= "table" then
        DavesGatherDB.filters = {
            showPins = true,
            showMinimapPins = true,
            showHerb = true,
            showOre = true,
            showCloth = true,
            showLeather = true,
            showFishing = true,
            showOther = true,
            pinSize = 12,
            pinStyle = "dot",
            colorByProf = true,
        }
    end
    if DavesGatherDB.filters.showPins == nil then
        DavesGatherDB.filters.showPins = true
    end
    if DavesGatherDB.filters.showMinimapPins == nil then
        DavesGatherDB.filters.showMinimapPins = true
    end
    if DavesGatherDB.filters.pinSize == nil then
        DavesGatherDB.filters.pinSize = 12
    end
    if DavesGatherDB.filters.pinStyle == nil then
        DavesGatherDB.filters.pinStyle = "dot"
    end
    if DavesGatherDB.filters.colorByProf == nil then
        DavesGatherDB.filters.colorByProf = true
    end
    return DavesGatherDB.filters
end

local RefreshWorldMapPins, RefreshMinimapPins

-- Tracking state
local lastGatherSpell = nil
local lastGatherTime = 0
local gatherWindow = nil
local nodeRows = {}

-- Filter & Search State
local selectedMapID = "ALL"
local selectedCategory = "ALL"
local currentSearchText = ""
local expandedItems = {}

-- Spells considered a node gather
local GATHER_SPELLS = {
    ["Herb Gathering"] = "Herbalism",
    ["Herbalism"] = "Herbalism",
    ["Mining"] = "Mining",
    ["Opening"] = "Treasure",
    ["Extract Gas"] = "Engineering",
    ["Skinning"] = "Skinning",
    ["Fishing"] = "Fishing",
    ["Mob Drop"] = "Mob Drop",
    ["Armor"] = "Armor",
    ["Weapon"] = "Weapon",
    ["Food"] = "Food",
    ["Potion"] = "Potion",
    ["Scroll"] = "Scroll",
}


-- Cloth items dropped by mobs to be monitored
local TRACKED_CLOTH = {
    ["Linen Cloth"] = true,
    ["Wool Cloth"] = true,
    ["Silk Cloth"] = true,
    ["Mageweave Cloth"] = true,
    ["Runecloth"] = true,
    ["Felcloth"] = true,
    ["Mooncloth"] = true,
    ["Netherweave Cloth"] = true,
    ["Frostweave Cloth"] = true,
    ["Embersilk Cloth"] = true,
    ["Windwool Cloth"] = true,
    ["Sumptuous Fur"] = true,
    ["Shal'dorei Silk"] = true,
    ["Tidespray Linen"] = true,
    ["Deep Sea Satin"] = true,
    ["Shrouded Cloth"] = true,
    ["Lightless Silk"] = true,
    ["Wildercloth"] = true,
    ["Weavercloth"] = true,
    ["Spool of Weavercloth"] = true,
    ["Duskweave"] = true,
    ["Spool of Duskweave"] = true,
    ["Dawnweave"] = true,
    ["Spool of Dawnweave"] = true,
}


-- =========================================================
-- Theme Helper Functions
-- =========================================================
local function setTextureColor(texture, r, g, b, a)
    if texture.SetColorTexture then
        texture:SetColorTexture(r, g, b, a or 1)
    else
        texture:SetTexture("Interface\\Buttons\\WHITE8X8")
        texture:SetVertexColor(r, g, b, a or 1)
    end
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
    
    return {top, bottom, left, right}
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

local function makeDraggableRegion(region, window)
    region:EnableMouse(true)
    region:RegisterForDrag("LeftButton")
    region:SetScript("OnMouseDown", function() window:Raise() end)
    region:SetScript("OnDragStart", function() window:Raise(); window:StartMoving() end)
    region:SetScript("OnDragStop", function() window:StopMovingOrSizing() end)
end

-- =========================================================
-- Public Query API for Tooltips & External Addons
-- =========================================================
function DavesGather_GetLocationsForItem(itemName)
    if not itemName or not DavesGatherDB or not DavesGatherDB.nodes then return nil end
    local lowerQuery = string.lower(itemName)
    local results = {}

    for mapID, nodes in pairs(DavesGatherDB.nodes) do
        local mapInfo = C_Map.GetMapInfo(mapID)
        local zoneName = mapInfo and mapInfo.name or "Unknown Zone"

        for _, node in ipairs(nodes) do
            local nodeName = string.lower(node.name or "")
            local isMatch = (nodeName == lowerQuery) or string.find(nodeName, lowerQuery, 1, true) or string.find(lowerQuery, nodeName, 1, true)

            if not isMatch then
                local coreName = string.gsub(lowerQuery, " ore", "")
                if string.find(nodeName, coreName, 1, true) then
                    isMatch = true
                end
            end

            if isMatch then
                local locKey = zoneName .. ": " .. (node.subZone or "Wilderness")
                if not results[locKey] then
                    results[locKey] = {
                        zone = zoneName,
                        subZone = node.subZone or "Wilderness",
                        count = node.count or 1
                    }
                else
                    results[locKey].count = results[locKey].count + (node.count or 1)
                end
            end
        end
    end

    local list = {}
    for _, data in pairs(results) do
        table.insert(list, data)
    end
    table.sort(list, function(a, b) return a.count > b.count end)
    return list
end

-- =========================================================
-- Dave's Notes Integration
-- =========================================================
local function ExportGroupedNodeToDavesNotes(itemData)
    if type(DavesNotes_AddItemInfo) ~= "function" then
        DEFAULT_CHAT_FRAME:AddMessage("|cffff3333[Dave's Gather]|r Dave's Notes addon is not loaded.")
        return false
    end

    local title = string.format("Gathered Item: %s", itemData.name)
    local lines = {}
    table.insert(lines, string.format("Profession: %s", itemData.profession or "Gathering"))
    table.insert(lines, string.format("Total Gathered: %d", itemData.totalCount or 1))
    table.insert(lines, "Locations Found:")

    for _, loc in ipairs(itemData.locations) do
        table.insert(lines, string.format(" • %s: %s (x%d)", loc.zone, loc.subZone, loc.count))
    end

    local action = DavesNotes_AddItemInfo(title, table.concat(lines, "\n"))
    if action == "inserted" then
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ff00[Dave's Gather]|r Inserted " .. itemData.name .. " into active note.")
    else
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ff00[Dave's Gather]|r Created note for " .. itemData.name .. ".")
    end
    return true
end

-- =========================================================
-- World Map Pins System
-- =========================================================
local mapPinsPool = {}
local mapPinsFrame = nil

local PIN_SIZES = { 8, 10, 12, 14, 18, 24 }
local PIN_SIZE_LABELS = {
    [8]  = "Tiny (8px)",
    [10] = "Small (10px)",
    [12] = "Normal (12px)",
    [14] = "Medium (14px)",
    [18] = "Large (18px)",
    [24] = "Huge (24px)",
}

local PROFESSION_COLORS = {
    ["Herbalism"]     = { 0.20, 0.90, 0.35 },  -- Vibrant Flora Green
    ["Mining"]        = { 1.00, 0.60, 0.15 },  -- Warm Copper / Orange
    ["Skinning"]      = { 0.85, 0.48, 0.22 },  -- Leather Brown / Rust
    ["Fishing"]       = { 0.20, 0.75, 1.00 },  -- Ocean Azure / Blue
    ["Engineering"]   = { 0.95, 0.85, 0.20 },  -- Cog Yellow / Brass
    ["Treasure"]      = { 1.00, 0.85, 0.10 },  -- Radiant Gold
    ["Mob Drop"]      = { 0.95, 0.30, 0.30 },  -- Combat Crimson Red
    ["Armor"]         = { 0.30, 0.55, 0.95 },  -- Steel Blue
    ["Weapon"]        = { 0.90, 0.25, 0.35 },  -- Ruby Red
    ["Food"]          = { 0.95, 0.70, 0.25 },  -- Wheat / Food
    ["Potion"]        = { 0.25, 0.90, 0.80 },  -- Alchemical Teal
    ["Scroll"]        = { 0.85, 0.75, 0.55 },  -- Parchment Tan
    ["Trade Goods"]   = { 0.75, 0.45, 0.95 },  -- Mystic Purple
    ["Quest"]         = { 1.00, 0.82, 0.00 },  -- Quest Yellow
    ["Miscellaneous"] = { 0.85, 0.85, 0.85 },  -- Silver White
}

local function EnsureMapPinsFrame()
    if mapPinsFrame then return mapPinsFrame end
    if not WorldMapFrame or not WorldMapFrame.GetCanvas then return nil end
    local canvas = WorldMapFrame:GetCanvas()
    if not canvas then return nil end
    mapPinsFrame = CreateFrame("Frame", "DavesGatherMapOverlay", canvas)
    mapPinsFrame:SetAllPoints(canvas)
    mapPinsFrame:SetFrameStrata("HIGH")
    return mapPinsFrame
end

local function ApplyPinStyle(pin, node)
    local filters = GetFilters()
    local size = filters.pinSize or 12
    local style = filters.pinStyle or "dot"
    local colorByProf = (filters.colorByProf ~= false)

    local prof = node and node.profession or "Gather"
    local color = GOLD_TEXT_COLOR
    if colorByProf and PROFESSION_COLORS[prof] then
        color = PROFESSION_COLORS[prof]
    end

    pin:SetSize(size, size)

    if style == "dot" then
        -- Clean Colored Dot Style
        -- 1. Dark circular shadow ring
        pin.bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
        pin.bg:SetVertexColor(0, 0, 0, 0.90)
        pin.bg:SetSize(size + 3, size + 3)
        pin.bg:ClearAllPoints()
        pin.bg:SetPoint("CENTER", pin, "CENTER", 0, 0)
        pin.bg:Show()

        -- 2. Solid vibrant circular colored dot (TempPortraitAlphaMask is a smooth antialiased circle)
        pin.border:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        pin.border:SetBlendMode("BLEND")
        pin.border:SetVertexColor(color[1], color[2], color[3], 1.0)
        pin.border:SetSize(size, size)
        pin.border:ClearAllPoints()
        pin.border:SetPoint("CENTER", pin, "CENTER", 0, 0)
        pin.border:Show()

        -- 3. Center highlight core for a 3D gem / blip dot look
        if pin.dotCore then
            pin.dotCore:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
            pin.dotCore:SetBlendMode("BLEND")
            pin.dotCore:SetVertexColor(math.min(1, color[1] + 0.35), math.min(1, color[2] + 0.35), math.min(1, color[3] + 0.35), 0.65)
            pin.dotCore:SetSize(math.max(3, math.floor(size * 0.45)), math.max(3, math.floor(size * 0.45)))
            pin.dotCore:ClearAllPoints()
            pin.dotCore:SetPoint("CENTER", pin, "CENTER", 0, 0)
            pin.dotCore:Show()
        end

        -- 4. Hide icon texture on the map in dot mode
        pin.texture:Hide()

        -- 5. Hover ring highlight
        pin.highlight:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
        pin.highlight:SetBlendMode("ADD")
        pin.highlight:SetVertexColor(1, 1, 1, 0.85)
        pin.highlight:SetSize(size + 8, size + 8)
        pin.highlight:ClearAllPoints()
        pin.highlight:SetPoint("CENTER", pin, "CENTER", 0, 0)
    elseif style == "circle" then
        if pin.dotCore then pin.dotCore:Hide() end

        -- 1. Dark circular backing / drop shadow
        pin.bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
        pin.bg:SetVertexColor(0, 0, 0, 0.85)
        pin.bg:SetSize(size + 4, size + 4)
        pin.bg:ClearAllPoints()
        pin.bg:SetPoint("CENTER", pin, "CENTER", 0, 0)
        pin.bg:Show()

        -- 2. Icon texture masked to circle
        pin.texture:SetSize(size, size)
        pin.texture:ClearAllPoints()
        pin.texture:SetPoint("CENTER", pin, "CENTER", 0, 0)
        if pin.CreateMaskTexture and pin.mask then
            pin.texture:AddMaskTexture(pin.mask)
            pin.mask:SetAllPoints(pin.texture)
            pin.texture:SetTexCoord(0, 1, 0, 1)
        else
            pin.texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        end
        pin.texture:Show()

        -- 3. Circular ring border
        pin.border:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
        pin.border:SetBlendMode("ADD")
        pin.border:SetVertexColor(color[1], color[2], color[3], 0.95)
        pin.border:SetSize(size + 4, size + 4)
        pin.border:ClearAllPoints()
        pin.border:SetPoint("CENTER", pin, "CENTER", 0, 0)
        pin.border:Show()

        -- 4. Hover highlight
        pin.highlight:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
        pin.highlight:SetBlendMode("ADD")
        pin.highlight:SetVertexColor(1, 1, 1, 0.80)
        pin.highlight:SetSize(size + 8, size + 8)
        pin.highlight:ClearAllPoints()
        pin.highlight:SetPoint("CENTER", pin, "CENTER", 0, 0)
    else
        -- Modern square style
        if pin.dotCore then pin.dotCore:Hide() end

        -- 1. Dark square backing
        pin.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
        pin.bg:SetVertexColor(0, 0, 0, 0.90)
        pin.bg:SetSize(size + 2, size + 2)
        pin.bg:ClearAllPoints()
        pin.bg:SetPoint("CENTER", pin, "CENTER", 0, 0)
        pin.bg:Show()

        -- 2. Icon texture unmasked
        pin.texture:SetSize(size, size)
        pin.texture:ClearAllPoints()
        pin.texture:SetPoint("CENTER", pin, "CENTER", 0, 0)
        if pin.mask and pin.texture.RemoveMaskTexture then
            pin.texture:RemoveMaskTexture(pin.mask)
        end
        pin.texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        pin.texture:Show()

        -- 3. Square border
        pin.border:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
        pin.border:SetBlendMode("ADD")
        pin.border:SetVertexColor(color[1], color[2], color[3], 0.90)
        pin.border:SetSize(size + 4, size + 4)
        pin.border:ClearAllPoints()
        pin.border:SetPoint("CENTER", pin, "CENTER", 0, 0)
        pin.border:Show()

        -- 4. Hover highlight
        pin.highlight:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
        pin.highlight:SetBlendMode("ADD")
        pin.highlight:SetVertexColor(1, 1, 1, 0.70)
        pin.highlight:SetSize(size + 6, size + 6)
        pin.highlight:ClearAllPoints()
        pin.highlight:SetPoint("CENTER", pin, "CENTER", 0, 0)
    end
end

local function GetMapPin(index)
    local parent = EnsureMapPinsFrame()
    if not mapPinsPool[index] then
        local pin = CreateFrame("Button", nil, parent or WorldMapFrame)
        pin:SetSize(12, 12)
        pin:EnableMouse(true)
        pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        -- Dark circular background backing / drop shadow
        pin.bg = pin:CreateTexture(nil, "BACKGROUND")
        pin.bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
        pin.bg:SetSize(15, 15)
        pin.bg:SetPoint("CENTER", pin, "CENTER", 0, 0)
        pin.bg:SetVertexColor(0, 0, 0, 0.85)

        -- Item icon texture (used in icon mode)
        pin.texture = pin:CreateTexture(nil, "ARTWORK")
        pin.texture:SetSize(12, 12)
        pin.texture:SetPoint("CENTER", pin, "CENTER", 0, 0)

        -- Circular alpha mask for smooth round icon clipping
        if pin.CreateMaskTexture then
            local mask = pin:CreateMaskTexture()
            mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            mask:SetAllPoints(pin.texture)
            pin.mask = mask
        end

        -- Border / Dot texture (in dot mode, this is the solid colored circle)
        pin.border = pin:CreateTexture(nil, "OVERLAY")
        pin.border:SetSize(12, 12)
        pin.border:SetPoint("CENTER", pin, "CENTER", 0, 0)

        -- Inner core highlight for 3D gem dot appearance
        pin.dotCore = pin:CreateTexture(nil, "OVERLAY", nil, 1)
        pin.dotCore:SetSize(5, 5)
        pin.dotCore:SetPoint("CENTER", pin, "CENTER", 0, 0)

        -- Subtle circular glow on hover
        pin.highlight = pin:CreateTexture(nil, "HIGHLIGHT")
        pin.highlight:SetBlendMode("ADD")
        pin.highlight:SetSize(20, 20)
        pin.highlight:SetPoint("CENTER", pin, "CENTER", 0, 0)

        pin:SetScript("OnEnter", function(self)
            if not self.nodeData then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            local prof = self.nodeData.profession or "Gather"
            local profColor = PROFESSION_COLORS[prof] or GOLD_TEXT_COLOR
            local iconStr = ""
            if self.nodeData.icon then
                iconStr = string.format("|T%s:20:20:0:0|t ", tostring(self.nodeData.icon))
            end
            GameTooltip:AddLine(iconStr .. self.nodeData.name, 1, 0.85, 0.20)
            GameTooltip:AddLine("● " .. prof, profColor[1], profColor[2], profColor[3])
            if self.nodeData.subZone and self.nodeData.subZone ~= "" then
                GameTooltip:AddLine("Location: " .. self.nodeData.subZone, 0.95, 0.82, 0.48)
            end
            GameTooltip:AddLine(string.format("Coordinates: %.1f, %.1f", self.nodeData.x * 100, self.nodeData.y * 100), 1, 1, 1)
            GameTooltip:AddLine(string.format("Times Gathered: %d", self.nodeData.count or 1), 0.7, 0.7, 0.7)
            if self.nodeData.lastSeen then
                GameTooltip:AddLine("Last Seen: " .. self.nodeData.lastSeen, 0.6, 0.6, 0.6)
            end
            if C_Map and C_Map.SetUserWaypoint then
                GameTooltip:AddLine("|cff00ff00Left-Click:|r Set Waypoint", 0.7, 1, 0.7)
            end
            if DavesNotes_AddItemInfo then
                GameTooltip:AddLine("|cff00ffffRight-Click:|r Save to Dave's Notes", 0.7, 0.9, 1)
            end
            GameTooltip:Show()
        end)

        pin:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)

        pin:SetScript("OnClick", function(self, button)
            if not self.nodeData then return end
            if button == "RightButton" and DavesNotes_AddItemInfo then
                local title = self.nodeData.name .. " (Node)"
                local lines = {
                    "Location: " .. (self.nodeData.subZone or "Unknown"),
                    string.format("Coordinates: %.1f, %.1f", self.nodeData.x * 100, self.nodeData.y * 100),
                    "Profession: " .. (self.nodeData.profession or "Gather"),
                    "Times Gathered: " .. tostring(self.nodeData.count or 1),
                }
                DavesNotes_AddItemInfo(title, table.concat(lines, "\n"))
                DEFAULT_CHAT_FRAME:AddMessage("|cff00ff00[Dave's Gather]|r Saved " .. self.nodeData.name .. " to Dave's Notes.")
            else
                local mapID = WorldMapFrame and WorldMapFrame:GetMapID()
                if mapID and C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
                    pcall(function()
                        local pt = UiMapPoint.CreateFromCoordinates(mapID, self.nodeData.x, self.nodeData.y)
                        C_Map.SetUserWaypoint(pt)
                        if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
                            C_SuperTrack.SetSuperTrackedUserWaypoint(true)
                        end
                        DEFAULT_CHAT_FRAME:AddMessage(string.format("|cff00ff00[Dave's Gather]|r Waypoint set to %s (%.1f, %.1f)", self.nodeData.name, self.nodeData.x * 100, self.nodeData.y * 100))
                    end)
                end
            end
        end)

        mapPinsPool[index] = pin
    end
    return mapPinsPool[index]
end

function RefreshWorldMapPins()
    if not WorldMapFrame:IsShown() then return end
    local mapID = WorldMapFrame:GetMapID()
    if not mapID or not DavesGatherDB.nodes[mapID] then
        for _, pin in ipairs(mapPinsPool) do pin:Hide() end
        return
    end

    local nodes = DavesGatherDB.nodes[mapID]
    local canvas = WorldMapFrame:GetCanvas()
    local canvasWidth = canvas:GetWidth()
    local canvasHeight = canvas:GetHeight()

    if canvasWidth == 0 or canvasHeight == 0 then return end

    local activePinIndex = 1
    for i = 1, #nodes do
        local node = nodes[i]
        
        local prof = node.profession or "Gather"
        local filters = GetFilters()
        local show = filters.showPins
        if show then
            local filterKey = "show_" .. prof
            if filters[filterKey] == false then
                show = false
            end
        end

        if show then
            local pin = GetMapPin(activePinIndex)
            pin.nodeData = node
            pin.texture:SetTexture(node.icon or 134400)
            ApplyPinStyle(pin, node)

            pin:ClearAllPoints()
            pin:SetPoint("CENTER", canvas, "TOPLEFT", node.x * canvasWidth, -node.y * canvasHeight)
            pin:Show()
            activePinIndex = activePinIndex + 1
        end
    end

    for i = activePinIndex, #mapPinsPool do
        mapPinsPool[i]:Hide()
    end
end

local function InitWorldMapHooks()
    if not WorldMapFrame then return end
    if not WorldMapFrame._davesGatherHooked then
        WorldMapFrame._davesGatherHooked = true
        if WorldMapFrame.OnMapChanged then
            hooksecurefunc(WorldMapFrame, "OnMapChanged", RefreshWorldMapPins)
        end
        if EventRegistry and EventRegistry.RegisterCallback then
            EventRegistry:RegisterCallback("MapCanvas.MapSet", RefreshWorldMapPins, "DavesGather")
        end
        WorldMapFrame:HookScript("OnShow", RefreshWorldMapPins)
    end
end

if WorldMapFrame then
    InitWorldMapHooks()
end

-- =========================================================
-- Minimap Pins System
-- =========================================================
local minimapPinsPool = {}
local minimapPinsFrame = nil

local MINIMAP_RADII = {
    outdoor = {
        [0] = 233.3,
        [1] = 200.0,
        [2] = 133.3,
        [3] = 100.0,
        [4] = 66.6,
        [5] = 33.3,
    },
    indoor = {
        [0] = 150.0,
        [1] = 120.0,
        [2] = 90.0,
        [3] = 60.0,
        [4] = 40.0,
        [5] = 25.0,
    }
}

local zoneDimensionsCache = {}

local function GetZoneDimensions(mapID)
    if not mapID then return 1500, 1500 end
    if zoneDimensionsCache[mapID] then
        return zoneDimensionsCache[mapID].width, zoneDimensionsCache[mapID].height
    end

    local width, height = 1500, 1500
    if C_Map and C_Map.GetWorldPosFromMapPos then
        local MakeVec2 = function(x, y)
            if CreateVector2D then return CreateVector2D(x, y) end
            return { x = x, y = y }
        end

        local ok, w, h = pcall(function()
            local _, p0 = C_Map.GetWorldPosFromMapPos(mapID, MakeVec2(0, 0))
            local _, pX = C_Map.GetWorldPosFromMapPos(mapID, MakeVec2(1, 0))
            local _, pY = C_Map.GetWorldPosFromMapPos(mapID, MakeVec2(0, 1))
            if p0 and pX and pY then
                local calcW = math.sqrt((pX.x - p0.x)^2 + (pX.y - p0.y)^2)
                local calcH = math.sqrt((pY.x - p0.x)^2 + (pY.y - p0.y)^2)
                if calcW > 10 and calcH > 10 then
                    return calcW, calcH
                end
            end
            local _, p1 = C_Map.GetWorldPosFromMapPos(mapID, MakeVec2(1, 1))
            if p0 and p1 then
                local dx = math.abs(p1.x - p0.x)
                local dy = math.abs(p1.y - p0.y)
                if dx > 10 and dy > 10 then
                    return math.max(dx, dy), math.min(dx, dy)
                end
            end
            return nil
        end)
        if ok and w and h then
            width, height = w, h
        end
    end

    zoneDimensionsCache[mapID] = { width = width, height = height }
    return width, height
end

local function GetMinimapRadiusYards()
    local zoom = (Minimap and Minimap.GetZoom and Minimap:GetZoom()) or 0
    local isIndoor = (IsIndoors and IsIndoors()) or false
    local scaleTable = isIndoor and MINIMAP_RADII.indoor or MINIMAP_RADII.outdoor
    return scaleTable[zoom] or scaleTable[2] or 100.0
end

local function EnsureMinimapPinsFrame()
    if minimapPinsFrame then return minimapPinsFrame end
    if not Minimap then return nil end
    minimapPinsFrame = CreateFrame("Frame", "DavesGatherMinimapOverlay", Minimap)
    minimapPinsFrame:SetAllPoints(Minimap)
    minimapPinsFrame:SetFrameStrata(Minimap:GetFrameStrata() or "MEDIUM")
    minimapPinsFrame:SetFrameLevel((Minimap:GetFrameLevel() or 10) + 5)
    return minimapPinsFrame
end

local function GetMinimapPin(index)
    local parent = EnsureMinimapPinsFrame()
    if not minimapPinsPool[index] then
        local pin = CreateFrame("Button", nil, parent or Minimap)
        pin:SetSize(12, 12)
        pin:EnableMouse(true)
        pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        pin.bg = pin:CreateTexture(nil, "BACKGROUND")
        pin.bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
        pin.bg:SetSize(15, 15)
        pin.bg:SetPoint("CENTER", pin, "CENTER", 0, 0)
        pin.bg:SetVertexColor(0, 0, 0, 0.85)

        pin.texture = pin:CreateTexture(nil, "ARTWORK")
        pin.texture:SetSize(12, 12)
        pin.texture:SetPoint("CENTER", pin, "CENTER", 0, 0)

        if pin.CreateMaskTexture then
            local mask = pin:CreateMaskTexture()
            mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            mask:SetAllPoints(pin.texture)
            pin.mask = mask
        end

        pin.border = pin:CreateTexture(nil, "OVERLAY")
        pin.border:SetSize(12, 12)
        pin.border:SetPoint("CENTER", pin, "CENTER", 0, 0)

        pin.dotCore = pin:CreateTexture(nil, "OVERLAY", nil, 1)
        pin.dotCore:SetSize(5, 5)
        pin.dotCore:SetPoint("CENTER", pin, "CENTER", 0, 0)

        pin.highlight = pin:CreateTexture(nil, "HIGHLIGHT")
        pin.highlight:SetBlendMode("ADD")
        pin.highlight:SetSize(20, 20)
        pin.highlight:SetPoint("CENTER", pin, "CENTER", 0, 0)

        pin:SetScript("OnEnter", function(self)
            if not self.nodeData then return end
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            local prof = self.nodeData.profession or "Gather"
            local profColor = PROFESSION_COLORS[prof] or GOLD_TEXT_COLOR
            local iconStr = ""
            if self.nodeData.icon then
                iconStr = string.format("|T%s:20:20:0:0|t ", tostring(self.nodeData.icon))
            end
            GameTooltip:AddLine(iconStr .. self.nodeData.name, 1, 0.85, 0.20)
            GameTooltip:AddLine("● " .. prof, profColor[1], profColor[2], profColor[3])
            if self.nodeData.subZone and self.nodeData.subZone ~= "" then
                GameTooltip:AddLine("Location: " .. self.nodeData.subZone, 0.95, 0.82, 0.48)
            end
            GameTooltip:AddLine(string.format("Coordinates: %.1f, %.1f", self.nodeData.x * 100, self.nodeData.y * 100), 1, 1, 1)
            GameTooltip:AddLine(string.format("Times Gathered: %d", self.nodeData.count or 1), 0.7, 0.7, 0.7)
            if self.nodeData.lastSeen then
                GameTooltip:AddLine("Last Seen: " .. self.nodeData.lastSeen, 0.6, 0.6, 0.6)
            end
            if C_Map and C_Map.SetUserWaypoint then
                GameTooltip:AddLine("|cff00ff00Left-Click:|r Set Waypoint", 0.7, 1, 0.7)
            end
            if DavesNotes_AddItemInfo then
                GameTooltip:AddLine("|cff00ffffRight-Click:|r Save to Dave's Notes", 0.7, 0.9, 1)
            end
            GameTooltip:Show()
        end)

        pin:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)

        pin:SetScript("OnClick", function(self, button)
            if not self.nodeData then return end
            if button == "RightButton" and DavesNotes_AddItemInfo then
                local title = self.nodeData.name .. " (Node)"
                local lines = {
                    "Location: " .. (self.nodeData.subZone or "Unknown"),
                    string.format("Coordinates: %.1f, %.1f", self.nodeData.x * 100, self.nodeData.y * 100),
                    "Profession: " .. (self.nodeData.profession or "Gather"),
                    "Times Gathered: " .. tostring(self.nodeData.count or 1),
                }
                DavesNotes_AddItemInfo(title, table.concat(lines, "\n"))
                DEFAULT_CHAT_FRAME:AddMessage("|cff00ff00[Dave's Gather]|r Saved " .. self.nodeData.name .. " to Dave's Notes.")
            else
                local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
                if mapID and C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
                    pcall(function()
                        local pt = UiMapPoint.CreateFromCoordinates(mapID, self.nodeData.x, self.nodeData.y)
                        C_Map.SetUserWaypoint(pt)
                        if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
                            C_SuperTrack.SetSuperTrackedUserWaypoint(true)
                        end
                        DEFAULT_CHAT_FRAME:AddMessage(string.format("|cff00ff00[Dave's Gather]|r Waypoint set to %s (%.1f, %.1f)", self.nodeData.name, self.nodeData.x * 100, self.nodeData.y * 100))
                    end)
                end
            end
        end)

        minimapPinsPool[index] = pin
    end
    return minimapPinsPool[index]
end

local lastPlayerPos = { mapID = nil, x = 0, y = 0, facing = 0, zoom = -1 }

function RefreshMinimapPins(force)
    local filters = GetFilters()
    local show = (filters.showMinimapPins ~= false)

    if not show or not Minimap or not Minimap:IsShown() then
        for _, pin in ipairs(minimapPinsPool) do pin:Hide() end
        return
    end

    local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if not mapID or not DavesGatherDB.nodes or not DavesGatherDB.nodes[mapID] then
        for _, pin in ipairs(minimapPinsPool) do pin:Hide() end
        return
    end

    local pos = C_Map.GetPlayerMapPosition(mapID, "player")
    if not pos then
        for _, pin in ipairs(minimapPinsPool) do pin:Hide() end
        return
    end

    local px, py = pos:GetXY()
    if not px or not py or (px == 0 and py == 0) then
        for _, pin in ipairs(minimapPinsPool) do pin:Hide() end
        return
    end

    local facing = (GetPlayerFacing and GetPlayerFacing()) or 0
    local zoom = (Minimap.GetZoom and Minimap:GetZoom()) or 0
    local isRotating = (GetCVar and GetCVar("rotateMinimap") == "1")

    if not force and lastPlayerPos.mapID == mapID and
       math.abs(lastPlayerPos.x - px) < 0.00001 and
       math.abs(lastPlayerPos.y - py) < 0.00001 and
       math.abs(lastPlayerPos.facing - facing) < 0.005 and
       lastPlayerPos.zoom == zoom then
        return
    end

    lastPlayerPos.mapID = mapID
    lastPlayerPos.x = px
    lastPlayerPos.y = py
    lastPlayerPos.facing = facing
    lastPlayerPos.zoom = zoom

    local zoneWidth, zoneHeight = GetZoneDimensions(mapID)
    local radiusYards = GetMinimapRadiusYards()
    local minimapWidth = Minimap:GetWidth()
    local minimapHeight = Minimap:GetHeight()
    local radiusPixels = math.min(minimapWidth, minimapHeight) / 2
    local pixelsPerYard = radiusPixels / radiusYards

    -- Max bounding box in normalized zone coordinates with 25% safety margin
    local maxNormX = (radiusYards * 1.25) / zoneWidth
    local maxNormY = (radiusYards * 1.25) / zoneHeight

    local nodes = DavesGatherDB.nodes[mapID]
    local activePinIndex = 1
    local isSquare = (GetMinimapShape and GetMinimapShape() == "SQUARE")

    for i = 1, #nodes do
        local node = nodes[i]
        local dNormX = node.x - px
        local dNormY = node.y - py

        if math.abs(dNormX) <= maxNormX and math.abs(dNormY) <= maxNormY then
            local prof = node.profession or "Gather"
            local profFilterKey = "show_" .. prof
            if filters[profFilterKey] ~= false then
                local distEast = dNormX * zoneWidth
                local distNorth = -dNormY * zoneHeight

                local distYards = math.sqrt((distEast * distEast) + (distNorth * distNorth))
                local screenDist = distYards * pixelsPerYard

                local targetBearing = math.atan2(-distEast, distNorth)
                local relAngle = targetBearing
                if isRotating then
                    relAngle = targetBearing - facing
                end

                local screenX = -math.sin(relAngle) * screenDist
                local screenY = math.cos(relAngle) * screenDist

                local pinSize = filters.pinSize or 12
                local maxAllowedRadius = radiusPixels - (pinSize / 2) - 2

                local inside = false
                if isSquare then
                    inside = (math.abs(screenX) <= maxAllowedRadius and math.abs(screenY) <= maxAllowedRadius)
                else
                    inside = (screenDist <= maxAllowedRadius)
                end

                if inside then
                    local pin = GetMinimapPin(activePinIndex)
                    pin.nodeData = node
                    pin.texture:SetTexture(node.icon or 134400)
                    ApplyPinStyle(pin, node)

                    pin:ClearAllPoints()
                    pin:SetPoint("CENTER", Minimap, "CENTER", screenX, screenY)
                    pin:Show()
                    activePinIndex = activePinIndex + 1
                end
            end
        end
    end

    for i = activePinIndex, #minimapPinsPool do
        minimapPinsPool[i]:Hide()
    end
end

-- Ticker and event hooks for live minimap updates
local minimapTicker = CreateFrame("Frame")
local minimapUpdateElapsed = 0
minimapTicker:SetScript("OnUpdate", function(self, elapsed)
    minimapUpdateElapsed = minimapUpdateElapsed + elapsed
    if minimapUpdateElapsed >= 0.08 then
        minimapUpdateElapsed = 0
        RefreshMinimapPins(false)
    end
end)

local minimapEvents = CreateFrame("Frame")
minimapEvents:RegisterEvent("PLAYER_ENTERING_WORLD")
minimapEvents:RegisterEvent("ZONE_CHANGED_NEW_AREA")
minimapEvents:RegisterEvent("ZONE_CHANGED")
minimapEvents:RegisterEvent("ZONE_CHANGED_INDOORS")
minimapEvents:RegisterEvent("MINIMAP_UPDATE_ZOOM")
minimapEvents:RegisterEvent("CVAR_UPDATE")
minimapEvents:SetScript("OnEvent", function(self, event, ...)
    RefreshMinimapPins(true)
end)

-- =========================================================
-- Map Pins Dropdown Menu (Shared)
-- =========================================================
local menuUpdateFuncs = {}
local function UpdateAllMenus()
    for _, func in ipairs(menuUpdateFuncs) do func() end
end

local function GetShapeLabel(style)
    if style == "dot" then
        return "Dots"
    elseif style == "circle" then
        return "Circle Icon"
    else
        return "Square Icon"
    end
end

local function CyclePinSize()
    local filters = GetFilters()
    local cur = filters.pinSize or 12
    local curIndex = 0
    for i, s in ipairs(PIN_SIZES) do
        if s == cur then
            curIndex = i
            break
        end
    end
    local nextIndex = (curIndex % #PIN_SIZES) + 1
    filters.pinSize = PIN_SIZES[nextIndex]
    UpdateAllMenus()
    if RefreshWorldMapPins then RefreshWorldMapPins() end
    if RefreshMinimapPins then RefreshMinimapPins(true) end
end

local function TogglePinStyle()
    local filters = GetFilters()
    local cur = filters.pinStyle or "dot"
    if cur == "dot" then
        filters.pinStyle = "circle"
    elseif cur == "circle" then
        filters.pinStyle = "square"
    else
        filters.pinStyle = "dot"
    end
    UpdateAllMenus()
    if RefreshWorldMapPins then RefreshWorldMapPins() end
    if RefreshMinimapPins then RefreshMinimapPins(true) end
end

local function ToggleColorByProf()
    local filters = GetFilters()
    filters.colorByProf = not (filters.colorByProf ~= false)
    UpdateAllMenus()
    if RefreshWorldMapPins then RefreshWorldMapPins() end
    if RefreshMinimapPins then RefreshMinimapPins(true) end
end

local function CreateMapPinsDropdown(parent, anchorFrame, anchorPoint, anchorRel, x, y, level)
    local optionsBtn = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    optionsBtn:SetSize(85, 22)
    optionsBtn:SetPoint(anchorPoint, anchorFrame, anchorRel, x, y)
    optionsBtn:SetText("Map Pins v")
    if level then optionsBtn:SetFrameLevel(level) end

    local optionsMenu = CreateFrame("Frame", nil, parent)
    optionsMenu:SetSize(185, 200)
    optionsMenu:SetPoint("TOPRIGHT", optionsBtn, "BOTTOMRIGHT", 0, 0)
    optionsMenu:SetFrameStrata("TOOLTIP")
    optionsMenu:SetToplevel(true)
    optionsMenu:SetFrameLevel(250)
    optionsMenu:EnableMouse(true)
    
    optionsMenu.solidBg = optionsMenu:CreateTexture(nil, "BACKGROUND", nil, -8)
    setTextureColor(optionsMenu.solidBg, 0.98, 0.95, 0.86, 1.0)
    optionsMenu.solidBg:SetAllPoints(optionsMenu)
    createBorder(optionsMenu, WINDOW_BORDER_COLOR, 2)
    optionsMenu:Hide()

    local menuItemPool = {}
    local function GetMenuItem(index)
        if not menuItemPool[index] then
            local btn = CreateFrame("Button", nil, optionsMenu)
            btn:SetSize(175, 20)

            btn.highlight = btn:CreateTexture(nil, "HIGHLIGHT")
            setTextureColor(btn.highlight, 0.85, 0.70, 0.40, 0.4)
            btn.highlight:SetAllPoints(btn)

            btn.text = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            btn.text:SetPoint("LEFT", btn, "LEFT", 6, 0)
            btn.text:SetPoint("RIGHT", btn, "RIGHT", -4, 0)
            btn.text:SetJustifyH("LEFT")
            btn.text:SetWordWrap(false)
            btn.text:SetTextColor(0.12, 0.09, 0.05)
            menuItemPool[index] = btn
        end
        return menuItemPool[index]
    end

    local function ToggleFilter(key)
        local filters = GetFilters()
        if filters[key] == false then
            filters[key] = true
        else
            filters[key] = false
        end
        UpdateAllMenus()
        if RefreshWorldMapPins then RefreshWorldMapPins() end
        if RefreshMinimapPins then RefreshMinimapPins(true) end
    end

    local currentDynamicCategories = {}

    local function ToggleAllFilters()
        local filters = GetFilters()
        
        local anyOn = false
        for _, cat in ipairs(currentDynamicCategories) do
            if filters["show_" .. cat.id] ~= false then
                anyOn = true
                break
            end
        end
        
        local newState = not anyOn
        for _, cat in ipairs(currentDynamicCategories) do
            filters["show_" .. cat.id] = newState
        end
        
        if newState then
            filters.showPins = true
            filters.showMinimapPins = true
        end
        UpdateAllMenus()
        if RefreshWorldMapPins then RefreshWorldMapPins() end
        if RefreshMinimapPins then RefreshMinimapPins(true) end
    end

    local function UpdateMenu()
        local filters = GetFilters()
        
        local options = {}
        local foundCategories = {}
        if DavesGatherDB and DavesGatherDB.nodes then
            for mapID, nodes in pairs(DavesGatherDB.nodes) do
                for _, node in ipairs(nodes) do
                    local prof = node.profession or "Gather"
                    if not foundCategories[prof] then
                        foundCategories[prof] = true
                        table.insert(options, { id = prof, name = prof })
                    end
                end
            end
        end
        table.sort(options, function(a, b) return a.name < b.name end)
        currentDynamicCategories = options
        
        local function GetText(key, label)
            return (filters[key] ~= false and "|cff008800[x]|r " or "|cff888888[ ]|r ") .. label
        end

        local totalItems = #options + 6
        optionsMenu:SetHeight(12 + (totalItems * 22))

        local activeIndex = 1
        
        -- World Map toggle
        local masterBtn = GetMenuItem(activeIndex)
        masterBtn:SetPoint("TOPLEFT", optionsMenu, "TOPLEFT", 5, -5)
        masterBtn.text:SetText(GetText("showPins", "World Map Pins"))
        masterBtn:SetScript("OnClick", function() ToggleFilter("showPins") end)
        masterBtn.text:SetTextColor(0.12, 0.09, 0.05)
        masterBtn:Show()
        activeIndex = activeIndex + 1

        -- Minimap toggle
        local minimapBtn = GetMenuItem(activeIndex)
        local yOffset = -5 - ((activeIndex - 1) * 22)
        minimapBtn:SetPoint("TOPLEFT", optionsMenu, "TOPLEFT", 5, yOffset)
        minimapBtn.text:SetText(GetText("showMinimapPins", "Minimap Pins"))
        minimapBtn:SetScript("OnClick", function() ToggleFilter("showMinimapPins") end)
        minimapBtn.text:SetTextColor(0.12, 0.09, 0.05)
        minimapBtn:Show()
        activeIndex = activeIndex + 1

        -- Pin Size toggle
        local curSize = filters.pinSize or 12
        local sizeBtn = GetMenuItem(activeIndex)
        local yOffset = -5 - ((activeIndex - 1) * 22)
        sizeBtn:SetPoint("TOPLEFT", optionsMenu, "TOPLEFT", 5, yOffset)
        sizeBtn.text:SetText("Size: |cff006600" .. (PIN_SIZE_LABELS[curSize] or (curSize .. "px")) .. "|r")
        sizeBtn:SetScript("OnClick", CyclePinSize)
        sizeBtn.text:SetTextColor(0.12, 0.09, 0.05)
        sizeBtn:Show()
        activeIndex = activeIndex + 1

        -- Pin Shape toggle
        local curStyle = filters.pinStyle or "dot"
        local shapeBtn = GetMenuItem(activeIndex)
        yOffset = -5 - ((activeIndex - 1) * 22)
        shapeBtn:SetPoint("TOPLEFT", optionsMenu, "TOPLEFT", 5, yOffset)
        shapeBtn.text:SetText("Shape: |cff006600" .. GetShapeLabel(curStyle) .. "|r")
        shapeBtn:SetScript("OnClick", TogglePinStyle)
        shapeBtn.text:SetTextColor(0.12, 0.09, 0.05)
        shapeBtn:Show()
        activeIndex = activeIndex + 1

        -- Category color toggle
        local curColor = (filters.colorByProf ~= false)
        local colorBtn = GetMenuItem(activeIndex)
        yOffset = -5 - ((activeIndex - 1) * 22)
        colorBtn:SetPoint("TOPLEFT", optionsMenu, "TOPLEFT", 5, yOffset)
        colorBtn.text:SetText((curColor and "|cff008800[x]|r " or "|cff888888[ ]|r ") .. "Category Colors")
        colorBtn:SetScript("OnClick", ToggleColorByProf)
        colorBtn.text:SetTextColor(0.12, 0.09, 0.05)
        colorBtn:Show()
        activeIndex = activeIndex + 1

        -- Dynamic Categories
        local anyOn = false
        for i, cat in ipairs(options) do
            yOffset = -5 - ((activeIndex - 1) * 22)
            local btn = GetMenuItem(activeIndex)
            btn:SetPoint("TOPLEFT", optionsMenu, "TOPLEFT", 5, yOffset)
            
            local filterKey = "show_" .. cat.id
            if filters[filterKey] ~= false then anyOn = true end
            
            btn.text:SetText(GetText(filterKey, cat.name))
            btn:SetScript("OnClick", function() ToggleFilter(filterKey) end)
            btn.text:SetTextColor(0.12, 0.09, 0.05)
            btn:Show()
            activeIndex = activeIndex + 1
        end
        
        -- Select All Toggle
        local allBtn = GetMenuItem(activeIndex)
        yOffset = -5 - ((activeIndex - 1) * 22)
        allBtn:SetPoint("TOPLEFT", optionsMenu, "TOPLEFT", 5, yOffset)
        allBtn.text:SetText(anyOn and "   [ Deselect Categories ]" or "   [ Select All Categories ]")
        allBtn:SetScript("OnClick", ToggleAllFilters)
        allBtn.text:SetTextColor(0.85, 0.70, 0.40)
        allBtn:Show()
        activeIndex = activeIndex + 1
        
        for i = activeIndex, #menuItemPool do
            menuItemPool[i]:Hide()
        end
    end
    table.insert(menuUpdateFuncs, UpdateMenu)

    local function CheckHoverStatus()
        if not optionsBtn:IsMouseOver() and not optionsMenu:IsMouseOver() then
            optionsMenu:Hide()
        end
    end

    optionsBtn:SetScript("OnClick", function()
        if optionsMenu:IsShown() then
            optionsMenu:Hide()
        else
            UpdateMenu()
            optionsMenu:Show()
        end
    end)

    optionsBtn:SetScript("OnEnter", function()
        UpdateMenu()
        optionsMenu:Show()
    end)
    optionsBtn:SetScript("OnLeave", function()
        C_Timer.After(0.35, CheckHoverStatus)
    end)
    
    optionsMenu:SetScript("OnLeave", function()
        C_Timer.After(0.35, CheckHoverStatus)
    end)
    return optionsBtn, optionsMenu
end

-- Hook up map pins dropdown to World Map safely
local worldMapDropdownBtn, worldMapDropdownMenu
local function InitWorldMapDropdown()
    if not WorldMapFrame then return end
    if worldMapDropdownBtn then return end
    InitWorldMapHooks()

    local anchor = WorldMapFrameMaximizeMinimizeButton or WorldMapFrameSizeDownButton or WorldMapFrameCloseButton
    local parent = anchor and anchor:GetParent() or WorldMapFrame
    if anchor then
        worldMapDropdownBtn, worldMapDropdownMenu = CreateMapPinsDropdown(parent, anchor, "RIGHT", "LEFT", -80, 0, 9000)
    elseif WorldMapFrame then
        worldMapDropdownBtn, worldMapDropdownMenu = CreateMapPinsDropdown(WorldMapFrame, WorldMapFrame, "TOPRIGHT", "TOPRIGHT", -145, -4, 9000)
    end

    if worldMapDropdownBtn then
        worldMapDropdownBtn:SetFrameStrata("TOOLTIP")
    end

    if WorldMapFrame.HookScript and worldMapDropdownMenu then
        WorldMapFrame:HookScript("OnHide", function() worldMapDropdownMenu:Hide() end)
        WorldMapFrame:HookScript("OnMouseDown", function() worldMapDropdownMenu:Hide() end)
    end
end

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:RegisterEvent("ADDON_LOADED")
initFrame:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == addonName then
            DavesGatherDB = DavesGatherDB or {}
            DavesGatherDB.nodes = DavesGatherDB.nodes or {}
            GetFilters()
        elseif arg1 == "Blizzard_WorldMap" then
            InitWorldMapDropdown()
        end
    elseif event == "PLAYER_LOGIN" then
        DavesGatherDB = DavesGatherDB or {}
        DavesGatherDB.nodes = DavesGatherDB.nodes or {}
        GetFilters()
        if WorldMapFrame then
            InitWorldMapDropdown()
        end
    end
end)

if EventUtil and EventUtil.ContinueOnAddOnLoaded then
    EventUtil.ContinueOnAddOnLoaded("Blizzard_WorldMap", InitWorldMapDropdown)
end

-- =========================================================
-- Gathering & Node Recording Logic
-- =========================================================
local function RecordGatheredNode(targetName, targetIcon, category)
    local mapID = C_Map.GetBestMapForUnit("player")
    if not mapID then return end

    local pos = C_Map.GetPlayerMapPosition(mapID, "player")
    if not pos then return end

    local x, y = pos:GetXY()
    if not x or not y or (x == 0 and y == 0) then return end

    local subZone = GetSubZoneText()
    if not subZone or subZone == "" then
        subZone = GetZoneText()
    end

    DavesGatherDB.nodes[mapID] = DavesGatherDB.nodes[mapID] or {}
    local zoneNodes = DavesGatherDB.nodes[mapID]

    local existing = nil
    for _, n in ipairs(zoneNodes) do
        local dx = n.x - x
        local dy = n.y - y
        local distSq = (dx * dx) + (dy * dy)
        if distSq < 0.0003 and n.name == targetName then
            existing = n
            break
        end
    end

    if existing then
        existing.count = (existing.count or 1) + 1
        existing.lastSeen = date("%m/%d/%y")
        existing.lastSeenTime = time()
        if (not existing.subZone or existing.subZone == "") and subZone then
            existing.subZone = subZone
        end
    else
        table.insert(zoneNodes, {
            name = targetName,
            icon = targetIcon or 134400,
            x = x,
            y = y,
            subZone = subZone or "Wilderness",
            profession = category or GATHER_SPELLS[lastGatherSpell] or "Gather",
            count = 1,
            firstSeen = date("%m/%d/%y"),
            lastSeenTime = time()
        })
    end

    RefreshWorldMapPins()
    if RefreshMinimapPins then RefreshMinimapPins(true) end
    if gatherWindow and gatherWindow:IsShown() then
        gatherWindow:RefreshList()
    end
end

-- =========================================================
-- Browser Window (Consolidated Item List)
-- =========================================================
local function BuildGatherWindow()
    local function UpdateNativeStyle()
        local isNative = DavesGatherDB and DavesGatherDB.filters and DavesGatherDB.filters.nativeTrackerStyle
        if not gatherWindow then return end

        if isNative then
            if gatherWindow.background then gatherWindow.background:Hide() end
            if gatherWindow.borders then for _, t in pairs(gatherWindow.borders) do t:Hide() end end
            if gatherWindow.header then
                if gatherWindow.header.background then gatherWindow.header.background:Hide() end
                if gatherWindow.header.borders then for _, t in pairs(gatherWindow.header.borders) do t:Hide() end end
            end
            if gatherWindow.filterBar then gatherWindow.filterBar:Hide() end
            if gatherWindow.scroll then gatherWindow.scroll:SetPoint("TOPLEFT", gatherWindow.header, "BOTTOMLEFT", 8, -6) end
            if gatherWindow.subTitle then gatherWindow.subTitle:Hide() end
        else
            if gatherWindow.background then gatherWindow.background:Show() end
            if gatherWindow.borders then for _, t in pairs(gatherWindow.borders) do t:Show() end end
            if gatherWindow.header then
                if gatherWindow.header.background then gatherWindow.header.background:Show() end
                if gatherWindow.header.borders then for _, t in pairs(gatherWindow.header.borders) do t:Show() end end
            end
            if gatherWindow.filterBar then gatherWindow.filterBar:Show() end
            if gatherWindow.scroll then gatherWindow.scroll:SetPoint("TOPLEFT", gatherWindow.filterBar, "BOTTOMLEFT", 8, -6) end
            if gatherWindow.subTitle then gatherWindow.subTitle:Show() end
        end

        for _, row in pairs(nodeRows) do
            if isNative then
                if row.bg then row.bg:Hide() end
                if row.highlight then row.highlight:Hide() end
                if row.borders then for _, t in pairs(row.borders) do t:Hide() end end
                if row.name then row.name:SetTextColor(1, 0.82, 0) end
                if row.locations then row.locations:SetTextColor(0.8, 0.8, 0.8) end
                if row.totalCount then row.totalCount:SetTextColor(0.8, 0.8, 0.8) end
                if row.category then row.category:SetTextColor(0.6, 0.6, 0.6) end
            else
                if row.bg then row.bg:Show() end
                if row.highlight then row.highlight:Show() end
                if row.borders then for _, t in pairs(row.borders) do t:Show() end end
                if row.name then row.name:SetTextColor(0.50, 0.22, 0.02) end
                if row.locations then row.locations:SetTextColor(0.18, 0.15, 0.10) end
                if row.totalCount then row.totalCount:SetTextColor(0.35, 0.25, 0.15) end
                if row.category then row.category:SetTextColor(0.45, 0.35, 0.25) end
            end
        end
    end
    local frame = CreateFrame("Frame", "DavesGatherFrame", UIParent)
    frame:SetSize(420, 500)
    frame:SetPoint("CENTER", UIParent, "CENTER", 50, 0)
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:SetClampedToScreen(true)
    applyWindowBackground(frame)
    frame.borders = createBorder(frame, WINDOW_BORDER_COLOR, 3)
    registerEscapeFrame("DavesGatherFrame")

    frame:SetScript("OnMouseDown", function() frame:Raise() end)

    -- Header Panel
    local header = CreateFrame("Frame", nil, frame)
    frame.header = header
    header:SetPoint("TOPLEFT", frame, "TOPLEFT", 4, -4)
    header:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -4)
    header:SetHeight(38)
    applyWindowBackground(header)
    header.borders = createBorder(header, WINDOW_BORDER_COLOR, 2)
    makeDraggableRegion(header, frame)

    local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", header, "TOPLEFT", 12, -6)
    title:SetText("Dave's Gather")
    title:SetTextColor(GOLD_TEXT_COLOR[1], GOLD_TEXT_COLOR[2], GOLD_TEXT_COLOR[3])

    frame.subTitle = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.subTitle:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 12, 5)
    frame.subTitle:SetTextColor(MUTED_GOLD_COLOR[1], MUTED_GOLD_COLOR[2], MUTED_GOLD_COLOR[3])

    local close = CreateFrame("Button", nil, header, "UIPanelCloseButton")
    close:SetPoint("RIGHT", header, "RIGHT", -6, 0)
    close:SetScript("OnClick", function() frame:Hide() end)

    local optionsBtn, optionsMenu = CreateMapPinsDropdown(frame, close, "RIGHT", "LEFT", -4, 0)
    optionsBtn:SetParent(header)
    
    local settingsBtn = CreateFrame("Button", nil, header, "UIPanelButtonTemplate")
    settingsBtn:SetSize(85, 22)
    settingsBtn:SetPoint("RIGHT", optionsBtn, "LEFT", -4, 0)
    settingsBtn:SetText("Settings v")
    
    local settingsMenu = CreateFrame("Frame", nil, header)
    settingsMenu:SetSize(185, 120)
    settingsMenu:SetPoint("TOPRIGHT", settingsBtn, "BOTTOMRIGHT", 0, -2)
    settingsMenu:SetFrameStrata("TOOLTIP")
    settingsMenu:SetToplevel(true)
    settingsMenu:SetFrameLevel(250)
    settingsMenu:EnableMouse(true)
    
    settingsMenu.solidBg = settingsMenu:CreateTexture(nil, "BACKGROUND", nil, -8)
    setTextureColor(settingsMenu.solidBg, 0.98, 0.95, 0.86, 1.0)
    settingsMenu.solidBg:SetAllPoints(settingsMenu)
    createBorder(settingsMenu, WINDOW_BORDER_COLOR, 2)
    settingsMenu:Hide()
    
    local function CreateSettingsItem(yOffset, onClick)
        local btn = CreateFrame("Button", nil, settingsMenu)
        btn:SetSize(175, 20)
        btn:SetPoint("TOPLEFT", settingsMenu, "TOPLEFT", 5, yOffset)
        btn.highlight = btn:CreateTexture(nil, "HIGHLIGHT")
        setTextureColor(btn.highlight, 0.85, 0.70, 0.40, 0.4)
        btn.highlight:SetAllPoints(btn)
        btn.text = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        btn.text:SetPoint("LEFT", btn, "LEFT", 6, 0)
        btn.text:SetPoint("RIGHT", btn, "RIGHT", -4, 0)
        btn.text:SetJustifyH("LEFT")
        btn.text:SetTextColor(0.12, 0.09, 0.05)
        btn:SetScript("OnClick", onClick)
        return btn
    end

    local toggleNative = CreateSettingsItem(-5, function()
        DavesGatherDB.filters = DavesGatherDB.filters or {}
        DavesGatherDB.filters.nativeTrackerStyle = not DavesGatherDB.filters.nativeTrackerStyle
        UpdateNativeStyle()
        if settingsMenu.updateText then settingsMenu.updateText() end
    end)

    local togglePinSize = CreateSettingsItem(-27, function()
        CyclePinSize()
        if settingsMenu.updateText then settingsMenu.updateText() end
    end)

    local togglePinShape = CreateSettingsItem(-49, function()
        TogglePinStyle()
        if settingsMenu.updateText then settingsMenu.updateText() end
    end)

    local togglePinColor = CreateSettingsItem(-71, function()
        ToggleColorByProf()
        if settingsMenu.updateText then settingsMenu.updateText() end
    end)

    StaticPopupDialogs["DAVESGATHER_CONFIRM_PURGE"] = {
        text = "Are you sure you want to delete ALL gathered item data?",
        button1 = "Yes",
        button2 = "No",
        OnAccept = function()
            DavesGatherDB.nodes = {}
            if RefreshWorldMapPins then RefreshWorldMapPins() end
            if RefreshMinimapPins then RefreshMinimapPins(true) end
            if gatherWindow and gatherWindow.RefreshList then
                gatherWindow:RefreshList()
            end
        end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
    }

    local purgeDataBtn = CreateSettingsItem(-93, function()
        settingsMenu:Hide()
        StaticPopup_Show("DAVESGATHER_CONFIRM_PURGE")
    end)
    purgeDataBtn.text:SetText("|cffcc0000[!] Purge Database|r")

    settingsMenu.updateText = function()
        local isNative = DavesGatherDB and DavesGatherDB.filters and DavesGatherDB.filters.nativeTrackerStyle
        toggleNative.text:SetText((isNative and "|cff008800[x]|r " or "|cff888888[ ]|r ") .. "Native Style")

        local filters = GetFilters()
        local curSize = filters.pinSize or 12
        togglePinSize.text:SetText("Pin Size: |cff006600" .. (PIN_SIZE_LABELS[curSize] or (curSize .. "px")) .. "|r")

        local curStyle = filters.pinStyle or "dot"
        togglePinShape.text:SetText("Pin Shape: |cff006600" .. GetShapeLabel(curStyle) .. "|r")

        local curColor = filters.colorByProf ~= false
        togglePinColor.text:SetText((curColor and "|cff008800[x]|r " or "|cff888888[ ]|r ") .. "Category Colors")
    end
    table.insert(menuUpdateFuncs, function() if settingsMenu and settingsMenu.updateText then settingsMenu.updateText() end end)

    local function CheckSettingsHover()
        if not settingsBtn:IsMouseOver() and not settingsMenu:IsMouseOver() then
            settingsMenu:Hide()
        end
    end

    settingsBtn:SetScript("OnClick", function()
        if settingsMenu:IsShown() then
            settingsMenu:Hide()
        else
            settingsMenu.updateText()
            settingsMenu:Show()
        end
    end)
    settingsBtn:SetScript("OnEnter", function()
        settingsMenu.updateText()
        settingsMenu:Show()
    end)
    settingsBtn:SetScript("OnLeave", function() C_Timer.After(0.35, CheckSettingsHover) end)
    settingsMenu:SetScript("OnLeave", function() C_Timer.After(0.35, CheckSettingsHover) end)

    frame:HookScript("OnHide", function() optionsMenu:Hide(); settingsMenu:Hide(); end)
    header:HookScript("OnMouseDown", function() optionsMenu:Hide(); settingsMenu:Hide(); end)

    -- Filter Bar
    local filterBar = CreateFrame("Frame", nil, frame)
    frame.filterBar = filterBar
    filterBar:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -4)
    filterBar:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, -4)
    filterBar:SetHeight(32)

    local zoneDropdownBtn = CreateFrame("Button", "DavesGatherZoneDropdownBtn", filterBar, "UIPanelButtonTemplate")
    zoneDropdownBtn:SetHeight(24)
    zoneDropdownBtn:SetPoint("LEFT", filterBar, "LEFT", 10, 0)

    local function SetZoneButtonText(text)
        local btnText = zoneDropdownBtn:GetFontString()
        if btnText then btnText:SetWordWrap(false) end
        zoneDropdownBtn:SetText(text)
        local textWidth = (btnText and btnText:GetStringWidth()) or 80
        zoneDropdownBtn:SetWidth(math.max(85, math.min(150, textWidth + 24)))
    end
    SetZoneButtonText("All Zones")

    local searchBox = CreateFrame("EditBox", "DavesGatherSearchBox", filterBar, "SearchBoxTemplate")
    local categoryDropdownBtn = CreateFrame("Button", "DavesGatherCategoryDropdownBtn", filterBar, "UIPanelButtonTemplate")
    categoryDropdownBtn:SetHeight(24)
    categoryDropdownBtn:SetPoint("LEFT", zoneDropdownBtn, "RIGHT", 4, 0)
    
    local function SetCategoryButtonText(text)
        local btnText = categoryDropdownBtn:GetFontString()
        if btnText then btnText:SetWordWrap(false) end
        categoryDropdownBtn:SetText(text)
        local textWidth = (btnText and btnText:GetStringWidth()) or 80
        categoryDropdownBtn:SetWidth(math.max(85, math.min(140, textWidth + 24)))
    end
    SetCategoryButtonText("All Categories")
    searchBox:SetHeight(24)
    searchBox:SetPoint("LEFT", categoryDropdownBtn, "RIGHT", 8, 0)
    searchBox:SetPoint("RIGHT", filterBar, "RIGHT", -10, 0)
    searchBox:SetAutoFocus(false)
    searchBox:SetMaxLetters(30)

    searchBox:SetScript("OnTextChanged", function(self)
        SearchBoxTemplate_OnTextChanged(self)
        currentSearchText = string.lower(strtrim(self:GetText() or ""))
        if frame.RefreshList then frame:RefreshList() end
    end)

    -- Zone Picker Pop-up Menu
    local zonePicker = CreateFrame("Frame", nil, frame)
    zonePicker:SetSize(210, 210)
    zonePicker:SetPoint("TOPLEFT", zoneDropdownBtn, "BOTTOMLEFT", 0, -2)
    zonePicker:SetFrameStrata("FULLSCREEN_DIALOG")
    zonePicker:SetToplevel(true)
    zonePicker:SetFrameLevel(250)
    zonePicker:EnableMouse(true)

    zonePicker.solidBg = zonePicker:CreateTexture(nil, "BACKGROUND", nil, -8)
    setTextureColor(zonePicker.solidBg, 0.98, 0.95, 0.86, 1.0)
    zonePicker.solidBg:SetAllPoints(zonePicker)
    createBorder(zonePicker, WINDOW_BORDER_COLOR, 2)
    zonePicker:Hide()

    local pickerScroll = CreateFrame("ScrollFrame", nil, zonePicker)
    pickerScroll:SetPoint("TOPLEFT", zonePicker, "TOPLEFT", 6, -6)
    pickerScroll:SetPoint("BOTTOMRIGHT", zonePicker, "BOTTOMRIGHT", -6, 6)
    pickerScroll:SetFrameLevel(zonePicker:GetFrameLevel() + 2)

    pickerScroll:EnableMouseWheel(true)
    pickerScroll:SetScript("OnMouseWheel", function(self, delta)
        local curY = self:GetVerticalScroll()
        local maxY = self:GetVerticalScrollRange()
        local newY = curY - (delta * 22)
        if newY < 0 then newY = 0 end
        if newY > maxY then newY = maxY end
        self:SetVerticalScroll(newY)
    end)

    local pickerContent = CreateFrame("Frame", nil, pickerScroll)
    pickerContent:SetSize(198, 1)
    pickerContent:SetFrameLevel(pickerScroll:GetFrameLevel() + 1)
    pickerScroll:SetScrollChild(pickerContent)

    local pickerButtons = {}

    local function CloseZonePicker()
        zonePicker:Hide()
    end

    local function OpenZonePicker()
        if zonePicker:IsShown() then
            return
        end

        zonePicker:SetFrameStrata("FULLSCREEN_DIALOG")
        zonePicker:SetFrameLevel(250)
        zonePicker:Raise()

        local options = {}
        table.insert(options, { id = "ALL", name = "All Zones" })

        local currentMapID = C_Map.GetBestMapForUnit("player")
        if currentMapID then
            local curInfo = C_Map.GetMapInfo(currentMapID)
            if curInfo and curInfo.name then
                table.insert(options, { id = currentMapID, name = "Current: " .. curInfo.name })
            end
        end

        local discovered = {}
        local allNodes = (DavesGatherDB and DavesGatherDB.nodes) or {}
        for mapID, nodes in pairs(allNodes) do
            if #nodes > 0 and mapID ~= currentMapID then
                local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
                if info and info.name then
                    table.insert(discovered, { id = mapID, name = info.name })
                end
            end
        end
        table.sort(discovered, function(a, b) return a.name < b.name end)

        for _, d in ipairs(discovered) do
            table.insert(options, d)
        end

        pickerContent:SetHeight(#options * 22)

        for i = 1, #options do
            local opt = options[i]
            local btn = pickerButtons[i]
            if not btn then
                btn = CreateFrame("Button", nil, pickerContent)
                btn:SetSize(198, 20)
                btn:SetFrameLevel(pickerContent:GetFrameLevel() + 1)

                btn.highlight = btn:CreateTexture(nil, "HIGHLIGHT")
                setTextureColor(btn.highlight, 0.85, 0.70, 0.40, 0.4)
                btn.highlight:SetAllPoints(btn)

                btn.text = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                btn.text:SetPoint("LEFT", btn, "LEFT", 6, 0)
                btn.text:SetPoint("RIGHT", btn, "RIGHT", -4, 0)
                btn.text:SetJustifyH("LEFT")
                btn.text:SetWordWrap(false)
                pickerButtons[i] = btn
            end

            btn:ClearAllPoints()
            btn:SetPoint("TOPLEFT", pickerContent, "TOPLEFT", 0, -(i - 1) * 22)
            btn.text:SetText(opt.name)

            if selectedMapID == opt.id then
                btn.text:SetTextColor(0.85, 0.40, 0.05)
            else
                btn.text:SetTextColor(0.12, 0.09, 0.05)
            end

            btn:SetScript("OnClick", function()
                selectedMapID = opt.id
                local btnText = zoneDropdownBtn:GetFontString()
                if btnText then btnText:SetWordWrap(false) end
                zoneDropdownBtn:SetText(opt.id == "ALL" and "All Zones" or opt.name)
                local textWidth = (btnText and btnText:GetStringWidth()) or 80
                zoneDropdownBtn:SetWidth(math.max(120, math.min(175, textWidth + 24)))
                CloseZonePicker()
                frame:RefreshList()
            end)

            btn:Show()
        end

        for i = #options + 1, #pickerButtons do
            pickerButtons[i]:Hide()
        end

        zonePicker:Show()
    end

    local function CheckHoverStatus()
        if not zoneDropdownBtn:IsMouseOver() and not zonePicker:IsMouseOver() then
            CloseZonePicker()
        end
    end

    zoneDropdownBtn:SetScript("OnClick", function()
        if zonePicker:IsShown() then
            CloseZonePicker()
        else
            OpenZonePicker()
        end
    end)
    zoneDropdownBtn:SetScript("OnEnter", OpenZonePicker)
    zoneDropdownBtn:SetScript("OnLeave", function() C_Timer.After(0.35, CheckHoverStatus) end)
    zonePicker:SetScript("OnLeave", function() C_Timer.After(0.35, CheckHoverStatus) end)

    -- Category Picker Pop-up Menu
    local categoryPicker = CreateFrame("Frame", nil, frame)
    categoryPicker:SetSize(160, 210)
    categoryPicker:SetPoint("TOPLEFT", categoryDropdownBtn, "BOTTOMLEFT", 0, -2)
    categoryPicker:SetFrameStrata("FULLSCREEN_DIALOG")
    categoryPicker:SetToplevel(true)
    categoryPicker:SetFrameLevel(250)
    categoryPicker:EnableMouse(true)

    categoryPicker.solidBg = categoryPicker:CreateTexture(nil, "BACKGROUND", nil, -8)
    setTextureColor(categoryPicker.solidBg, 0.98, 0.95, 0.86, 1.0)
    categoryPicker.solidBg:SetAllPoints(categoryPicker)
    createBorder(categoryPicker, WINDOW_BORDER_COLOR, 2)
    categoryPicker:Hide()

    local catPickerScroll = CreateFrame("ScrollFrame", nil, categoryPicker)
    catPickerScroll:SetPoint("TOPLEFT", categoryPicker, "TOPLEFT", 6, -6)
    catPickerScroll:SetPoint("BOTTOMRIGHT", categoryPicker, "BOTTOMRIGHT", -6, 6)
    catPickerScroll:SetFrameLevel(categoryPicker:GetFrameLevel() + 2)

    catPickerScroll:EnableMouseWheel(true)
    catPickerScroll:SetScript("OnMouseWheel", function(self, delta)
        local curY = self:GetVerticalScroll()
        local maxY = self:GetVerticalScrollRange()
        local newY = curY - (delta * 22)
        if newY < 0 then newY = 0 end
        if newY > maxY then newY = maxY end
        self:SetVerticalScroll(newY)
    end)

    local catPickerContent = CreateFrame("Frame", nil, catPickerScroll)
    catPickerContent:SetSize(148, 1)
    catPickerContent:SetFrameLevel(catPickerScroll:GetFrameLevel() + 1)
    catPickerScroll:SetScrollChild(catPickerContent)

    local catPickerButtons = {}

    local function CloseCategoryPicker()
        categoryPicker:Hide()
    end

    local function OpenCategoryPicker()
        if categoryPicker:IsShown() then
            return
        end

        categoryPicker:SetFrameStrata("FULLSCREEN_DIALOG")
        categoryPicker:SetFrameLevel(250)
        categoryPicker:Raise()

        local options = {
            { id = "ALL", name = "All Categories" }
        }

        local foundCategories = {}
        local allNodes = (DavesGatherDB and DavesGatherDB.nodes) or {}
        for mapID, nodes in pairs(allNodes) do
            for _, node in ipairs(nodes) do
                local prof = node.profession or "Gather"
                if not foundCategories[prof] then
                    foundCategories[prof] = true
                    table.insert(options, { id = prof, name = prof })
                end
            end
        end

        table.sort(options, function(a, b) 
            if a.id == "ALL" then return true end
            if b.id == "ALL" then return false end
            return a.name < b.name 
        end)

        catPickerContent:SetHeight(#options * 22)

        for i = 1, #options do
            local opt = options[i]
            local btn = catPickerButtons[i]
            if not btn then
                btn = CreateFrame("Button", nil, catPickerContent)
                btn:SetSize(148, 20)
                btn:SetFrameLevel(catPickerContent:GetFrameLevel() + 1)

                btn.highlight = btn:CreateTexture(nil, "HIGHLIGHT")
                setTextureColor(btn.highlight, 0.85, 0.70, 0.40, 0.4)
                btn.highlight:SetAllPoints(btn)

                btn.text = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                btn.text:SetPoint("LEFT", btn, "LEFT", 6, 0)
                btn.text:SetPoint("RIGHT", btn, "RIGHT", -4, 0)
                btn.text:SetJustifyH("LEFT")
                btn.text:SetWordWrap(false)
                catPickerButtons[i] = btn
            end

            btn:ClearAllPoints()
            btn:SetPoint("TOPLEFT", catPickerContent, "TOPLEFT", 0, -(i - 1) * 22)
            btn.text:SetText(opt.name)

            if selectedCategory == opt.id then
                btn.text:SetTextColor(0.85, 0.40, 0.05)
            else
                btn.text:SetTextColor(0.12, 0.09, 0.05)
            end

            btn:SetScript("OnClick", function()
                selectedCategory = opt.id
                SetCategoryButtonText(opt.id == "ALL" and "All Categories" or opt.name)
                CloseCategoryPicker()
                frame:RefreshList()
            end)

            btn:Show()
        end

        for i = #options + 1, #catPickerButtons do
            catPickerButtons[i]:Hide()
        end

        categoryPicker:Show()
    end

    local function CheckCatHoverStatus()
        if not categoryDropdownBtn:IsMouseOver() and not categoryPicker:IsMouseOver() then
            CloseCategoryPicker()
        end
    end

    categoryDropdownBtn:SetScript("OnClick", function()
        if categoryPicker:IsShown() then
            CloseCategoryPicker()
        else
            OpenCategoryPicker()
        end
    end)
    categoryDropdownBtn:SetScript("OnEnter", OpenCategoryPicker)
    categoryDropdownBtn:SetScript("OnLeave", function() C_Timer.After(0.35, CheckCatHoverStatus) end)
    categoryPicker:SetScript("OnLeave", function() C_Timer.After(0.35, CheckCatHoverStatus) end)

    frame:HookScript("OnHide", function() 
        CloseZonePicker()
        CloseCategoryPicker() 
    end)

    -- Scroll Area
    local scroll = CreateFrame("ScrollFrame", nil, frame)
    frame.scroll = scroll
    scroll:SetPoint("TOPLEFT", filterBar, "BOTTOMLEFT", 8, -6)
    scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -8, 12)
    scroll:HookScript("OnMouseDown", CloseZonePicker)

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
    content:SetSize(395, 1)
    scroll:SetScrollChild(content)

    frame.emptyText = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    frame.emptyText:SetPoint("CENTER", scroll, "CENTER", 0, 10)
    frame.emptyText:SetWidth(300)
    frame.emptyText:SetJustifyH("CENTER")
    frame.emptyText:SetText("No nodes found matching your criteria.")
    frame.emptyText:SetTextColor(MUTED_GOLD_COLOR[1], MUTED_GOLD_COLOR[2], MUTED_GOLD_COLOR[3])

    -- Row Constructor
    local function GetRow(index)
        if not nodeRows[index] then
            local row = CreateFrame("Button", nil, content)
            row:SetWidth(395)
            row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

            row.bg = row:CreateTexture(nil, "BACKGROUND")
            setTextureColor(row.bg, 0.98, 0.95, 0.86, 1.0)
            row.bg:SetAllPoints(row)
            row.borders = createBorder(row, { 0.55, 0.42, 0.25 }, 1)

            row.highlight = row:CreateTexture(nil, "HIGHLIGHT")
            setTextureColor(row.highlight, 1, 0.82, 0.30, 0.2)
            row.highlight:SetAllPoints(row)

            row.icon = row:CreateTexture(nil, "ARTWORK")
            row.icon:SetSize(34, 34)
            row.icon:SetPoint("TOPLEFT", row, "TOPLEFT", 8, -8)

            row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, 0)
            row.name:SetPoint("TOPRIGHT", row, "TOPRIGHT", -80, 0)
            row.name:SetJustifyH("LEFT")
            row.name:SetTextColor(0.50, 0.22, 0.02)

            row.totalCount = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            row.totalCount:SetPoint("TOPRIGHT", row, "TOPRIGHT", -10, -8)
            row.totalCount:SetTextColor(0.35, 0.25, 0.15)
            
            row.category = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.category:SetPoint("TOPRIGHT", row.totalCount, "BOTTOMRIGHT", 0, -2)
            row.category:SetTextColor(0.45, 0.35, 0.25)
            row.category:SetJustifyH("RIGHT")

            -- Locations block
            row.locations = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.locations:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -4)
            row.locations:SetWidth(320)
            row.locations:SetJustifyH("LEFT")
            row.locations:SetWordWrap(true)
            row.locations:SetSpacing(3)
            row.locations:SetTextColor(0.18, 0.15, 0.10)

            nodeRows[index] = row
        end
        return nodeRows[index]
    end

    function frame:RefreshList()
        -- Aggregate duplicate items into single entries with multiple locations
        local groupedMap = {}
        local allNodes = (DavesGatherDB and DavesGatherDB.nodes) or {}

        for mapID, nodes in pairs(allNodes) do
            if selectedMapID == "ALL" or selectedMapID == mapID then
                local mapInfo = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
                local zoneName = mapInfo and mapInfo.name or "Unknown Zone"

                for _, node in ipairs(nodes) do
                    local nodeName = node.name or "Unknown Node"
                    local subZone = node.subZone or "Wilderness"
                    local prof = node.profession or "Gather"

                    -- Category filter
                    local match = true
                    if selectedCategory ~= "ALL" then
                        if prof ~= selectedCategory then match = false end
                    end

                    -- Search text filtering
                    if match and currentSearchText ~= "" then
                        local lName = string.lower(nodeName)
                        local lSub = string.lower(subZone)
                        local lZone = string.lower(zoneName)
                        if not string.find(lName, currentSearchText, 1, true) and
                           not string.find(lSub, currentSearchText, 1, true) and
                           not string.find(lZone, currentSearchText, 1, true) then
                            match = false
                        end
                    end

                    if match then
                        if not groupedMap[nodeName] then
                            groupedMap[nodeName] = {
                                name = nodeName,
                                icon = node.icon or 134400,
                                profession = node.profession or "Gather",
                                totalCount = 0,
                                locationCounts = {}
                            }
                        end

                        local g = groupedMap[nodeName]
                        local count = node.count or 1
                        g.totalCount = g.totalCount + count

                        local locKey = zoneName .. "::" .. subZone
                        if not g.locationCounts[locKey] then
                            g.locationCounts[locKey] = {
                                zone = zoneName,
                                subZone = subZone,
                                count = count,
                                lastSeenTime = node.lastSeenTime or 0
                            }
                        else
                            g.locationCounts[locKey].count = g.locationCounts[locKey].count + count
                            g.locationCounts[locKey].lastSeenTime = math.max(g.locationCounts[locKey].lastSeenTime or 0, node.lastSeenTime or 0)
                        end
                    end
                end
            end
        end

        -- Convert map to sortable table
        local itemList = {}
        for _, item in pairs(groupedMap) do
            local locList = {}
            for _, loc in pairs(item.locationCounts) do
                table.insert(locList, loc)
            end
            table.sort(locList, function(a, b) if (a.lastSeenTime or 0) == (b.lastSeenTime or 0) then return a.count > b.count else return (a.lastSeenTime or 0) > (b.lastSeenTime or 0) end end)
            item.locations = locList
            table.insert(itemList, item)
        end

        table.sort(itemList, function(a, b) return a.name < b.name end)

        frame.subTitle:SetText(string.format("Tracking %d Unique Gathered Items", #itemList))

        if #itemList == 0 then
            frame.emptyText:Show()
        else
            frame.emptyText:Hide()
        end

        local currentY = 0
        for i = 1, #itemList do
            local itemData = itemList[i]
            local row = GetRow(i)
            row.itemData = itemData

            row.icon:SetTexture(itemData.icon)
            row.name:SetText(itemData.name)
            row.totalCount:SetText(string.format("|cffffd100x%d Total|r", itemData.totalCount))
            row.category:SetText(itemData.profession or "Gather")

            -- Build location string list
            local isExpanded = expandedItems[itemData.name]
            local locLines = {}
            for idx, loc in ipairs(itemData.locations) do
                if idx > 1 and not isExpanded then break end

                local prefix = "• "
                if idx == 1 and not isExpanded and #itemData.locations > 1 then
                    prefix = "• |cff4488ff[+]|r "
                elseif idx == 1 and isExpanded and #itemData.locations > 1 then
                    prefix = "• |cff884444[-]|r "
                end

                if selectedMapID == "ALL" then
                    table.insert(locLines, string.format("%s|cff664422%s:|r %s (|cff111111x%d|r)", prefix, loc.zone, loc.subZone, loc.count))
                else
                    table.insert(locLines, string.format("%s%s (|cff111111x%d|r)", prefix, loc.subZone, loc.count))
                end
            end

            row.locations:SetText(table.concat(locLines, "\n"))
            row.locations:SetWidth(320)

            -- Dynamically scale card height to fit all location lines
            local locHeight = row.locations:GetStringHeight() or 18
            local cardHeight = math.max(48, 12 + 18 + locHeight + 10)
            row:SetHeight(cardHeight)

            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -currentY)

            row:SetScript("OnClick", function(self, button)
                if button == "RightButton" and IsAltKeyDown() then
                    ExportGroupedNodeToDavesNotes(self.itemData)
                elseif button == "LeftButton" and IsShiftKeyDown() then
                    local getInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
                    local _, link = getInfo(self.itemData.name)
                    if link and ChatEdit_InsertLink then
                        ChatEdit_InsertLink(link)
                    end
                elseif button == "LeftButton" then
                    expandedItems[self.itemData.name] = not expandedItems[self.itemData.name]
                    frame:RefreshList()
                end
            end)

            row:SetScript("OnEnter", function(self)
                local getInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
                local _, link = getInfo(self.itemData.name)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                if link then
                    GameTooltip:SetHyperlink(link)
                else
                    GameTooltip:AddLine(self.itemData.name, 1, 1, 1)
                    GameTooltip:Show()
                end
            end)

            row:SetScript("OnLeave", function()
                GameTooltip:Hide()
            end)

            row:Show()
            currentY = currentY + cardHeight + 6
        end

        UpdateNativeStyle()
        content:SetHeight(math.max(1, currentY))

        for i = #itemList + 1, #nodeRows do
            nodeRows[i]:Hide()
        end
    end

    frame:Hide()
    gatherWindow = frame
    return frame
end

local function ToggleGatherWindow()
    GetFilters()
    if not gatherWindow then
        BuildGatherWindow()
    end

    if not gatherWindow then return end

    if gatherWindow:IsShown() then
        gatherWindow:Hide()
    else
        if gatherWindow.RefreshList then
            gatherWindow:RefreshList()
        end
        gatherWindow:Show()
        gatherWindow:Raise()
    end
end

_G.DavesGather_Toggle = ToggleGatherWindow

SLASH_DAVESGATHER1 = "/dgather"
SLASH_DAVESGATHER2 = "/davesgather"
SlashCmdList["DAVESGATHER"] = function(msg)
    ToggleGatherWindow()
end

if type(DavesMobileMenu_RegisterAddon) == "function" then
    DavesMobileMenu_RegisterAddon("DavesGather", "Dave's Gather", 134440, ToggleGatherWindow)
end
if type(DavesBags_RegisterMenuButton) == "function" then
    DavesBags_RegisterMenuButton("DavesGather", "Dave's Gather", 134440, ToggleGatherWindow, "Open gathering tracker and hotspot browser.")
end

-- =========================================================
-- Event Interception
-- =========================================================
local function GetSpellName(spellID)
    if not spellID then return nil end
    if C_Spell and C_Spell.GetSpellInfo then
        local spellInfo = C_Spell.GetSpellInfo(spellID)
        return spellInfo and spellInfo.name
    elseif GetSpellInfo then
        return GetSpellInfo(spellID)
    end
    return nil
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("UNIT_SPELLCAST_SENT")
eventFrame:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
eventFrame:RegisterEvent("LOOT_OPENED")
eventFrame:RegisterEvent("LOOT_READY")
eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
eventFrame:RegisterEvent("ZONE_CHANGED")
eventFrame:RegisterEvent("ZONE_CHANGED_INDOORS")

eventFrame:SetScript("OnEvent", function(self, event, unit, ...)
    if event == "UNIT_SPELLCAST_SENT" and unit == "player" then
        local target, castGUID, spellID = ...
        local spellName = GetSpellName(spellID)
        if spellName and GATHER_SPELLS[spellName] then
            lastGatherSpell = spellName
            lastGatherTime = GetTime()
        end

    elseif event == "UNIT_SPELLCAST_SUCCEEDED" and unit == "player" then
        local castGUID, spellID = ...
        local spellName = GetSpellName(spellID)
        if spellName and GATHER_SPELLS[spellName] then
            lastGatherTime = GetTime()
        end

    elseif event == "LOOT_OPENED" or event == "LOOT_READY" then
        local numItems = GetNumLootItems()
        for i = 1, numItems do
            local icon, name = GetLootSlotInfo(i)
            local link = GetLootSlotLink(i)
            
            -- If we have a valid item link, it's an item (ignoring raw coins which have no link)
            if name and link then
                local getInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
                local _, _, _, _, _, itemType, itemSubType = getInfo(link)
                
                local category = "Other"
                
                -- Preserve fishing as it's hard to distinguish purely by itemType
                if lastGatherSpell == "Fishing" then
                    category = "Fishing"
                -- Dynamically map standard sub-types to your UI categories
                elseif itemSubType == "Herb" then category = "Herbalism"
                elseif itemSubType == "Metal & Stone" then category = "Mining"
                elseif itemSubType == "Leather" then category = "Skinning"
                elseif itemSubType == "Cloth" then category = "Mob Drop"
                -- For everything else (weapons, armor, food, quest items, etc)
                elseif itemType then 
                    category = itemType
                end
                
                RecordGatheredNode(name, icon, category)
            end
        end
        
        -- Reset the gathering spell tracker since the loot window has been processed
        lastGatherSpell = nil

    elseif event == "ZONE_CHANGED_NEW_AREA" or event == "ZONE_CHANGED" or event == "ZONE_CHANGED_INDOORS" then
        RefreshWorldMapPins()
        if RefreshMinimapPins then RefreshMinimapPins(true) end
        if gatherWindow and gatherWindow:IsShown() then
            gatherWindow:RefreshList()
        end
    end
end)
