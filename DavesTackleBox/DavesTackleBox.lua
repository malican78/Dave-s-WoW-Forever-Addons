-- =========================================================
-- Dave's Tackle Box - Fishing Tracker, Pins & Gear Swapper
-- =========================================================

local addonName, addon = ...

-- Theme Colors (Matched to Dave's AddOns Suite)
local WINDOW_BORDER_COLOR = { 0.48, 0.36, 0.22 }
local GOLD_TEXT_COLOR = { 1, 0.82, 0.30 }
local MUTED_GOLD_COLOR = { 0.95, 0.82, 0.48 }
local AQUA_COLOR = { 0.20, 0.82, 1.00 }

-- Classic / Forever Lures ordered best -> basic
local LURES = {
    { id = 6533, name = "Aquadynamic Fish Attractor", bonus = 100 },
    { id = 6532, name = "Bright Baubles",             bonus = 75 },
    { id = 7307, name = "Flesh Eating Worm",          bonus = 75 },
    { id = 6530, name = "Nightcrawlers",              bonus = 50 },
    { id = 6529, name = "Shiny Bauble",               bonus = 25 },
}

-- Known Fishing Pole itemIDs (plus automatic subclass 20 detection)
local KNOWN_POLES = {
    [19970] = 35, -- Arcanite Fishing Pole
    [19022] = 25, -- Nat Pagle's Extreme Angler FC-5000
    [6367]  = 20, -- Big Iron Fishing Pole
    [6366]  = 15, -- Darkwood Fishing Pole
    [6365]  = 5,  -- Strong Fishing Pole
    [12225] = 3,  -- Blump Family Fishing Pole
    [6256]  = 0,  -- Fishing Pole
}

local sessionCatches = 0
local mainFrame = nil
local miniBar = nil
local worldMapPins = {}
local minimapPins = {}
local RefreshMainWindow, RefreshMiniBar, RefreshWorldMapPins, RefreshMinimapPins

-- =========================================================
-- Safe Modern/Classic API Helpers
-- =========================================================
local function SafeGetItemInfo(item)
    if C_Item and C_Item.GetItemInfo then
        return C_Item.GetItemInfo(item)
    elseif GetItemInfo then
        return GetItemInfo(item)
    end
    return nil
end

local function SafeGetItemInfoInstant(item)
    if C_Item and C_Item.GetItemInfoInstant then
        return C_Item.GetItemInfoInstant(item)
    elseif GetItemInfoInstant then
        return GetItemInfoInstant(item)
    end
    return nil
end

local function SafeGetItemCount(itemID)
    if C_Item and C_Item.GetItemCount then
        return C_Item.GetItemCount(itemID, false) or 0
    elseif GetItemCount then
        return GetItemCount(itemID, false) or 0
    end
    return 0
end

local function SafeGetItemIcon(itemID)
    if C_Item and C_Item.GetItemIconByID then
        return C_Item.GetItemIconByID(itemID)
    elseif GetItemIcon then
        return GetItemIcon(itemID)
    end
    return "Interface\\Icons\\INV_Misc_Fish_02"
end

local function GetMaxBagIndex()
    local maxBag = (Constants and Constants.InventoryConstants and Constants.InventoryConstants.NumBagSlots) or NUM_BAG_SLOTS or 4
    return NUM_TOTAL_EQUIPPED_BAG_SLOTS or (Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag) or maxBag
end

-- =========================================================
-- Theme Helpers
-- =========================================================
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

local function applyWindowBackground(frame)
    frame.background = frame:CreateTexture(nil, "BACKGROUND")
    frame.background:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Background")
    frame.background:SetAllPoints(frame)
    if frame.background.SetHorizTile then frame.background:SetHorizTile(true) end
    if frame.background.SetVertTile then frame.background:SetVertTile(true) end
end

-- =========================================================
-- Database Initialization
-- =========================================================
local function InitDB()
    DavesTackleBoxDB = DavesTackleBoxDB or {}
    DavesTackleBoxDB.spots = DavesTackleBoxDB.spots or {}         -- array of { mapID, x, y, zone, subZone, total, fish = { [itemID] = count } }
    DavesTackleBoxDB.fishNames = DavesTackleBoxDB.fishNames or {} -- [itemID] = name
    DavesTackleBoxDB.savedMainHand = DavesTackleBoxDB.savedMainHand or nil
    DavesTackleBoxDB.savedOffHand = DavesTackleBoxDB.savedOffHand or nil
    if DavesTackleBoxDB.showMapPins == nil then DavesTackleBoxDB.showMapPins = true end
    if DavesTackleBoxDB.showMinimapPins == nil then DavesTackleBoxDB.showMinimapPins = true end
    if DavesTackleBoxDB.rightClickReel == nil then DavesTackleBoxDB.rightClickReel = true end
    DavesTackleBoxDB.bar = DavesTackleBoxDB.bar or {
        show = true,
        point = "CENTER",
        relPoint = "CENTER",
        x = 0,
        y = -285,
    }
end

-- =========================================================
-- Fishing Pole & Weapon Swapper
-- =========================================================
local function IsItemFishingPole(itemID)
    if not itemID then return false end
    if KNOWN_POLES[itemID] ~= nil then return true end
    local _, _, _, _, _, classID, subClassID = SafeGetItemInfoInstant(itemID)
    -- Weapon (2), Fishing Pole (20)
    if classID == 2 and subClassID == 20 then
        return true
    end
    local _, _, _, _, _, _, subType = SafeGetItemInfo(itemID)
    if subType and type(subType) == "string" and subType:lower():find("fishing") then
        return true
    end
    return false
end

local function IsFishingPoleEquipped()
    local mhID = GetInventoryItemID("player", 16)
    return IsItemFishingPole(mhID), mhID
end

local function FindBestFishingPoleInBags()
    local bestBag, bestSlot, bestID, bestScore = nil, nil, nil, -1
    for bag = 0, GetMaxBagIndex() do
        local nSlots = (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerNumSlots(bag)) or 0
        for slot = 1, nSlots do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID and IsItemFishingPole(info.itemID) then
                local score = KNOWN_POLES[info.itemID] or ((info.quality or 1) * 10)
                if score > bestScore then
                    bestScore = score
                    bestBag, bestSlot, bestID = bag, slot, info.itemID
                end
            end
        end
    end
    return bestBag, bestSlot, bestID
end

local function EquipItemFromBagsToSlot(targetItemID, invSlot)
    if not targetItemID then return false end
    for bag = 0, GetMaxBagIndex() do
        local nSlots = (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerNumSlots(bag)) or 0
        for slot = 1, nSlots do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID == targetItemID then
                ClearCursor()
                C_Container.PickupContainerItem(bag, slot)
                if EquipCursorItem then
                    EquipCursorItem(invSlot)
                else
                    PickupInventoryItem(invSlot)
                end
                ClearCursor()
                return true
            end
        end
    end
    if C_Item and C_Item.EquipItemByName then
        C_Item.EquipItemByName(targetItemID, invSlot)
        return true
    elseif EquipItemByName then
        EquipItemByName(targetItemID, invSlot)
        return true
    end
    return false
end

local function ToggleFishingGear()
    InitDB()
    local hasPole = IsFishingPoleEquipped()

    if not hasPole then
        -- Save current weapons before equipping fishing pole
        local mhID = GetInventoryItemID("player", 16)
        local ohID = GetInventoryItemID("player", 17)
        if mhID and not IsItemFishingPole(mhID) then
            DavesTackleBoxDB.savedMainHand = mhID
            DavesTackleBoxDB.savedOffHand = ohID
        end

        local bag, slot, poleID = FindBestFishingPoleInBags()
        if not poleID then
            DEFAULT_CHAT_FRAME:AddMessage("|cff33ccff[Dave's Tackle Box]|r No fishing pole found in your bags!")
            return
        end

        ClearCursor()
        C_Container.PickupContainerItem(bag, slot)
        if EquipCursorItem then
            EquipCursorItem(16)
        else
            PickupInventoryItem(16)
        end
        ClearCursor()

        local poleName = SafeGetItemInfo(poleID) or "Fishing Pole"
        DEFAULT_CHAT_FRAME:AddMessage("|cff33ccff[Dave's Tackle Box]|r Equipped |cffffd100" .. poleName .. "|r — happy fishing!")
    else
        -- Swap back to saved combat weapons
        local mhID = DavesTackleBoxDB.savedMainHand
        local ohID = DavesTackleBoxDB.savedOffHand
        if not mhID then
            DEFAULT_CHAT_FRAME:AddMessage("|cff33ccff[Dave's Tackle Box]|r No saved weapon found to re-equip.")
            return
        end

        local okMH = EquipItemFromBagsToSlot(mhID, 16)
        if ohID then
            C_Timer.After(0.15, function()
                EquipItemFromBagsToSlot(ohID, 17)
                if RefreshMiniBar then RefreshMiniBar() end
            end)
        end

        local mhName = SafeGetItemInfo(mhID) or "Weapon"
        if okMH then
            DEFAULT_CHAT_FRAME:AddMessage("|cff33ccff[Dave's Tackle Box]|r Re-equipped |cffffd100" .. mhName .. "|r!")
        else
            DEFAULT_CHAT_FRAME:AddMessage("|cff33ccff[Dave's Tackle Box]|r Could not find saved weapon (" .. mhName .. ") in your bags.")
        end
    end

    C_Timer.After(0.25, function()
        if RefreshMiniBar then RefreshMiniBar() end
        if RefreshMainWindow then RefreshMainWindow() end
    end)
end

local function FindBestLureInBags()
    for _, lure in ipairs(LURES) do
        local cnt = SafeGetItemCount(lure.id)
        if cnt > 0 then
            return lure, cnt
        end
    end
    return nil, 0
end

-- =========================================================
-- Catch & Location Logging (IsFishingLoot)
-- =========================================================
local function RecordFishingLoot()
    if not IsFishingLoot or not IsFishingLoot() then return end
    InitDB()

    local numLoot = GetNumLootItems and GetNumLootItems() or 0
    if numLoot == 0 then return end

    local zone = (GetRealZoneText and GetRealZoneText()) or (GetZoneText and GetZoneText()) or "Unknown Zone"
    local subZone = (GetSubZoneText and GetSubZoneText()) or ""
    if subZone == "" then subZone = zone end

    local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local x, y = 0, 0
    if mapID and C_Map.GetPlayerMapPosition then
        local pos = C_Map.GetPlayerMapPosition(mapID, "player")
        if pos then
            x, y = pos:GetXY()
        end
    end

    -- Find existing spot within ~3.5% map distance (or same zone/subzone)
    local targetSpot = nil
    for _, spot in ipairs(DavesTackleBoxDB.spots) do
        if spot.mapID == mapID and spot.subZone == subZone then
            local dx = (spot.x or 0) - x
            local dy = (spot.y or 0) - y
            if (dx * dx + dy * dy) <= (0.035 * 0.035) then
                targetSpot = spot
                break
            end
        end
    end

    if not targetSpot then
        targetSpot = {
            mapID = mapID,
            x = x,
            y = y,
            zone = zone,
            subZone = subZone,
            total = 0,
            fish = {},
        }
        table.insert(DavesTackleBoxDB.spots, targetSpot)
    end

    local loggedAny = false
    for i = 1, numLoot do
        local link = GetLootSlotLink and GetLootSlotLink(i)
        local _, lootName, qty = GetLootSlotInfo(i)
        if link then
            local itemID = tonumber(link:match("item:(%d+)"))
            if itemID then
                local addQty = (qty and qty > 0) and qty or 1
                targetSpot.fish[itemID] = (targetSpot.fish[itemID] or 0) + addQty
                targetSpot.total = (targetSpot.total or 0) + addQty
                DavesTackleBoxDB.fishNames[itemID] = lootName or SafeGetItemInfo(itemID) or ("Item #" .. itemID)
                sessionCatches = sessionCatches + addQty
                loggedAny = true
            end
        end
    end

    if loggedAny then
        if RefreshMiniBar then RefreshMiniBar() end
        if RefreshMainWindow and mainFrame and mainFrame:IsShown() then RefreshMainWindow() end
        if RefreshWorldMapPins then RefreshWorldMapPins() end
        if RefreshMinimapPins then RefreshMinimapPins() end
    end
end

-- =========================================================
-- World Map & Minimap Pins
-- =========================================================
local function PopulateSpotTooltip(spot)
    GameTooltip:AddLine(string.format("%s - %s", spot.zone or "Zone", spot.subZone or "Spot"), AQUA_COLOR[1], AQUA_COLOR[2], AQUA_COLOR[3])
    GameTooltip:AddLine(string.format("Coords: %.1f, %.1f  |  Total Catches: %d", (spot.x or 0) * 100, (spot.y or 0) * 100, spot.total or 0), 0.85, 0.85, 0.85)
    GameTooltip:AddLine(" ")

    local sorted = {}
    for itemID, cnt in pairs(spot.fish or {}) do
        table.insert(sorted, { id = itemID, count = cnt })
    end
    table.sort(sorted, function(a, b) return a.count > b.count end)

    local total = math.max(1, spot.total or 1)
    for i = 1, math.min(8, #sorted) do
        local entry = sorted[i]
        local name = DavesTackleBoxDB.fishNames[entry.id] or SafeGetItemInfo(entry.id) or ("Item #" .. entry.id)
        local pct = (entry.count / total) * 100
        GameTooltip:AddDoubleLine("  " .. name, string.format("%d (%.0f%%)", entry.count, pct), 1, 1, 1, 0.4, 0.9, 1)
    end
end

RefreshWorldMapPins = function()
    for _, pin in ipairs(worldMapPins) do pin:Hide() end
    if not DavesTackleBoxDB or not DavesTackleBoxDB.showMapPins then return end
    if not WorldMapFrame or not WorldMapFrame:IsShown() or not WorldMapFrame.GetCanvas then return end

    local mapID = WorldMapFrame:GetMapID()
    local canvas = WorldMapFrame:GetCanvas()
    if not mapID or not canvas then return end

    local w, h = canvas:GetWidth(), canvas:GetHeight()
    if not w or w <= 0 or not h or h <= 0 then return end

    local idx = 0
    for _, spot in ipairs(DavesTackleBoxDB.spots) do
        if spot.mapID == mapID and spot.x and spot.y and (spot.x > 0 or spot.y > 0) then
            idx = idx + 1
            local pin = worldMapPins[idx]
            if not pin then
                pin = CreateFrame("Button", nil, canvas)
                pin:SetSize(12, 12)
                pin:SetFrameStrata("HIGH")

                pin.dot = pin:CreateTexture(nil, "OVERLAY")
                pin.dot:SetAllPoints(pin)
                pin.dot:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMaskSmall")
                pin.dot:SetVertexColor(AQUA_COLOR[1], AQUA_COLOR[2], AQUA_COLOR[3], 0.95)

                pin:SetScript("OnEnter", function(self)
                    if not self.spot then return end
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    PopulateSpotTooltip(self.spot)
                    GameTooltip:Show()
                end)
                pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
                worldMapPins[idx] = pin
            end

            pin.spot = spot
            pin:SetParent(canvas)
            pin:ClearAllPoints()
            pin:SetPoint("CENTER", canvas, "TOPLEFT", spot.x * w, -spot.y * h)
            pin:Show()
        end
    end
end

RefreshMinimapPins = function()
    for _, pin in ipairs(minimapPins) do pin:Hide() end
    if not DavesTackleBoxDB or not DavesTackleBoxDB.showMinimapPins then return end
    if not Minimap or not Minimap:IsShown() then return end

    local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if not mapID or not C_Map.GetPlayerMapPosition then return end
    local pos = C_Map.GetPlayerMapPosition(mapID, "player")
    if not pos then return end
    local px, py = pos:GetXY()

    local radius = (Minimap:GetWidth() or 140) * 0.48
    local mapScale = 1600 -- Approximate Classic minimap zoom projection
    local idx = 0

    for _, spot in ipairs(DavesTackleBoxDB.spots) do
        if spot.mapID == mapID and spot.x and spot.y then
            local dx = (spot.x - px) * mapScale
            local dy = (py - spot.y) * mapScale
            local dist = math.sqrt(dx * dx + dy * dy)
            if dist <= radius then
                idx = idx + 1
                local pin = minimapPins[idx]
                if not pin then
                    pin = CreateFrame("Button", nil, Minimap)
                    pin:SetSize(9, 9)
                    pin:SetFrameLevel(Minimap:GetFrameLevel() + 5)

                    pin.dot = pin:CreateTexture(nil, "OVERLAY")
                    pin.dot:SetAllPoints(pin)
                    pin.dot:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMaskSmall")
                    pin.dot:SetVertexColor(AQUA_COLOR[1], AQUA_COLOR[2], AQUA_COLOR[3], 0.95)

                    pin:SetScript("OnEnter", function(self)
                        if not self.spot then return end
                        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
                        PopulateSpotTooltip(self.spot)
                        GameTooltip:Show()
                    end)
                    pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
                    minimapPins[idx] = pin
                end

                pin.spot = spot
                pin:ClearAllPoints()
                pin:SetPoint("CENTER", Minimap, "CENTER", dx, dy)
                pin:Show()
            end
        end
    end
end

-- =========================================================
-- Floating Mini Fishing Bar (Pole Swap, Cast, Lure, Log, Counter)
-- =========================================================
local function CreateMiniBar()
    if miniBar then return miniBar end

    local bar = CreateFrame("Frame", "DavesTackleBoxMiniBar", UIParent)
    bar:SetSize(185, 38)
    bar:SetFrameStrata("HIGH")
    bar:SetClampedToScreen(true)
    bar:SetMovable(true)
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    applyWindowBackground(bar)
    createBorder(bar, WINDOW_BORDER_COLOR, 2)

    bar:SetScript("OnDragStart", function(self)
        if InCombatLockdown and InCombatLockdown() then return end
        self:StartMoving()
    end)
    bar:SetScript("OnDragStop", function(self)
        if InCombatLockdown and InCombatLockdown() then return end
        self:StopMovingOrSizing()
        InitDB()
        local pt, _, relPt, x, y = self:GetPoint()
        DavesTackleBoxDB.bar.point = pt
        DavesTackleBoxDB.bar.relPoint = relPt
        DavesTackleBoxDB.bar.x = x
        DavesTackleBoxDB.bar.y = y
    end)

    local function MakeBarBtn(name, xOffset, template, iconTex)
        local btn = CreateFrame("Button", name, bar, template)
        btn:SetSize(26, 26)
        btn:SetPoint("LEFT", bar, "LEFT", xOffset, 0)
        btn.icon = btn:CreateTexture(nil, "ARTWORK")
        btn.icon:SetAllPoints(btn)
        btn.icon:SetTexture(iconTex)
        btn.border = btn:CreateTexture(nil, "OVERLAY")
        btn.border:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
        btn.border:SetBlendMode("ADD")
        btn.border:SetAlpha(0.6)
        btn.border:SetPoint("TOPLEFT", btn, -4, 4)
        btn.border:SetPoint("BOTTOMRIGHT", btn, 4, -4)
        btn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        return btn
    end

    -- 1. Swap Pole / Weapons Button
    local swapBtn = MakeBarBtn("DavesTackleSwapBtn", 6, nil, "Interface\\Icons\\INV_Fishingpole_02")
    swapBtn:SetScript("OnClick", ToggleFishingGear)
    swapBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        if IsFishingPoleEquipped() then
            GameTooltip:SetText("Re-Equip Weapons", GOLD_TEXT_COLOR[1], GOLD_TEXT_COLOR[2], GOLD_TEXT_COLOR[3])
            GameTooltip:AddLine("Click to swap back to your saved combat weapon(s).", 0.9, 0.9, 0.9)
        else
            GameTooltip:SetText("Equip Fishing Pole", AQUA_COLOR[1], AQUA_COLOR[2], AQUA_COLOR[3])
            GameTooltip:AddLine("Saves your current weapon(s) and equips your best pole.", 0.9, 0.9, 0.9)
        end
        GameTooltip:Show()
    end)
    swapBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    bar.swapBtn = swapBtn

    -- 2. Cast Fishing Button (Secure)
    local castBtn = MakeBarBtn("DavesTackleCastBtn", 38, "SecureActionButtonTemplate", "Interface\\Icons\\Trade_Fishing")
    castBtn:SetAttribute("type", "spell")
    castBtn:SetAttribute("spell", "Fishing")
    castBtn:SetAttribute("useOnKeyDown", false)
    castBtn:RegisterForClicks("AnyUp")
    castBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Cast Fishing", AQUA_COLOR[1], AQUA_COLOR[2], AQUA_COLOR[3])
        GameTooltip:AddLine("Click to cast your line!", 0.9, 0.9, 0.9)
        GameTooltip:Show()
    end)
    castBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    bar.castBtn = castBtn

    -- 3. Apply Best Lure Button (Secure Macro)
    local lureBtn = MakeBarBtn("DavesTackleLureBtn", 70, "SecureActionButtonTemplate", "Interface\\Icons\\INV_Misc_Orb_03")
    lureBtn:SetAttribute("type", "macro")
    lureBtn:SetAttribute("useOnKeyDown", false)
    lureBtn:RegisterForClicks("AnyUp")
    lureBtn.countText = lureBtn:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    lureBtn.countText:SetPoint("BOTTOMRIGHT", lureBtn, "BOTTOMRIGHT", -1, 1)
    lureBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        local lure, cnt = FindBestLureInBags()
        if lure then
            GameTooltip:SetText("Apply Lure: " .. lure.name, AQUA_COLOR[1], AQUA_COLOR[2], AQUA_COLOR[3])
            GameTooltip:AddLine(string.format("+%d Fishing  |  %d in bags", lure.bonus, cnt), 0.9, 0.9, 0.9)
            GameTooltip:AddLine("Click to apply to your equipped fishing pole.", 0.5, 0.9, 1)
        else
            GameTooltip:SetText("No Lures in Bags", 1, 0.4, 0.4)
            GameTooltip:AddLine("Carry Shiny Bauble, Nightcrawlers, or Bright Baubles.", 0.8, 0.8, 0.8)
        end
        GameTooltip:Show()
    end)
    lureBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    bar.lureBtn = lureBtn

    -- 4. Open Tackle Box Window Button
    local logBtn = MakeBarBtn("DavesTackleLogBtn", 102, nil, "Interface\\Icons\\INV_Box_01")
    logBtn:SetScript("OnClick", function()
        if mainFrame and mainFrame:IsShown() then
            mainFrame:Hide()
        else
            if not mainFrame then addon.CreateMainWindow() end
            RefreshMainWindow()
            mainFrame:Show()
        end
    end)
    logBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Open Dave's Tackle Box", GOLD_TEXT_COLOR[1], GOLD_TEXT_COLOR[2], GOLD_TEXT_COLOR[3])
        GameTooltip:AddLine("Browse fishing spots, catch rates, and fish lookup.", 0.9, 0.9, 0.9)
        GameTooltip:Show()
    end)
    logBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- 5. Session Catch Counter
    local fishIcon = bar:CreateTexture(nil, "ARTWORK")
    fishIcon:SetSize(16, 16)
    fishIcon:SetPoint("LEFT", logBtn, "RIGHT", 8, 0)
    fishIcon:SetTexture("Interface\\Icons\\INV_Misc_Fish_02")

    local catchText = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    catchText:SetPoint("LEFT", fishIcon, "RIGHT", 4, 0)
    catchText:SetText("0")
    bar.catchText = catchText

    miniBar = bar
    return bar
end

RefreshMiniBar = function()
    InitDB()
    if not miniBar then CreateMiniBar() end

    if not InCombatLockdown() then
        if not miniBar._positioned then
            miniBar:ClearAllPoints()
            miniBar:SetPoint(
                DavesTackleBoxDB.bar.point or "CENTER",
                UIParent,
                DavesTackleBoxDB.bar.relPoint or "CENTER",
                DavesTackleBoxDB.bar.x or 0,
                DavesTackleBoxDB.bar.y or -285
            )
            miniBar._positioned = true
        end

        if not DavesTackleBoxDB.bar.show then
            miniBar:Hide()
            return
        end
        miniBar:Show()
    elseif not DavesTackleBoxDB.bar.show then
        return
    end

    -- Update Swap button icon (show saved weapon icon when pole is equipped!)
    local hasPole = IsFishingPoleEquipped()
    if hasPole then
        local mhIcon = DavesTackleBoxDB.savedMainHand and SafeGetItemIcon(DavesTackleBoxDB.savedMainHand) or "Interface\\Icons\\INV_Sword_04"
        miniBar.swapBtn.icon:SetTexture(mhIcon)
    else
        miniBar.swapBtn.icon:SetTexture("Interface\\Icons\\INV_Fishingpole_02")
    end

    -- Update Lure macro button (only modify secure attributes out of combat)
    local lure, cnt = FindBestLureInBags()
    if lure then
        miniBar.lureBtn.icon:SetTexture(SafeGetItemIcon(lure.id))
        miniBar.lureBtn.icon:SetDesaturated(false)
        miniBar.lureBtn.countText:SetText(tostring(cnt))
        if not InCombatLockdown() then
            miniBar.lureBtn:SetAttribute("macrotext", string.format("/use item:%d\n/use 16", lure.id))
        end
    else
        miniBar.lureBtn.icon:SetTexture("Interface\\Icons\\INV_Misc_Orb_03")
        miniBar.lureBtn.icon:SetDesaturated(true)
        miniBar.lureBtn.countText:SetText("0")
        if not InCombatLockdown() then
            miniBar.lureBtn:SetAttribute("macrotext", "")
        end
    end

    miniBar.catchText:SetText(string.format("|cff55ddff%d|r", sessionCatches))
end

-- =========================================================
-- Main Dave's Tackle Box Window (By Location / By Fish)
-- =========================================================
local activeTab = "LOCATION" -- "LOCATION" or "FISH"
local selectedKey = nil
local leftRows = {}
local rightRows = {}

function addon.CreateMainWindow()
    if mainFrame then return mainFrame end

    local f = CreateFrame("Frame", "DavesTackleBoxFrame", UIParent)
    f:SetSize(560, 420)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(true)
    applyWindowBackground(f)
    createBorder(f, WINDOW_BORDER_COLOR, 3)

    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)

    UISpecialFrames = UISpecialFrames or {}
    table.insert(UISpecialFrames, "DavesTackleBoxFrame")

    -- Header
    local header = CreateFrame("Frame", nil, f)
    header:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -4)
    header:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -4)
    header:SetHeight(40)
    applyWindowBackground(header)
    createBorder(header, WINDOW_BORDER_COLOR, 2)

    local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("LEFT", header, "LEFT", 12, 0)
    title:SetText("|cff33ccffDave's|r Tackle Box")
    title:SetTextColor(GOLD_TEXT_COLOR[1], GOLD_TEXT_COLOR[2], GOLD_TEXT_COLOR[3])

    local closeBtn = CreateFrame("Button", nil, header, "UIPanelCloseButton")
    closeBtn:SetPoint("RIGHT", header, "RIGHT", -4, 0)
    closeBtn:SetScript("OnClick", function() f:Hide() end)

    local swapBtn = CreateFrame("Button", nil, header, "UIPanelButtonTemplate")
    swapBtn:SetSize(115, 22)
    swapBtn:SetPoint("RIGHT", closeBtn, "LEFT", -6, 0)
    swapBtn:SetText("Equip Pole")
    swapBtn:SetScript("OnClick", ToggleFishingGear)
    f.swapBtn = swapBtn

    local pinsBtn = CreateFrame("Button", nil, header, "UIPanelButtonTemplate")
    pinsBtn:SetSize(88, 22)
    pinsBtn:SetPoint("RIGHT", swapBtn, "LEFT", -6, 0)
    pinsBtn:SetText("Pins: ON")
    pinsBtn:SetScript("OnClick", function()
        DavesTackleBoxDB.showMapPins = not DavesTackleBoxDB.showMapPins
        DavesTackleBoxDB.showMinimapPins = DavesTackleBoxDB.showMapPins
        RefreshMainWindow()
        RefreshWorldMapPins()
        RefreshMinimapPins()
    end)
    f.pinsBtn = pinsBtn

    local barBtn = CreateFrame("Button", nil, header, "UIPanelButtonTemplate")
    barBtn:SetSize(82, 22)
    barBtn:SetPoint("RIGHT", pinsBtn, "LEFT", -6, 0)
    barBtn:SetText("Bar: ON")
    barBtn:SetScript("OnClick", function()
        DavesTackleBoxDB.bar.show = not DavesTackleBoxDB.bar.show
        RefreshMiniBar()
        RefreshMainWindow()
    end)
    f.barBtn = barBtn

    -- Tabs Row
    local locTab = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    locTab:SetSize(110, 24)
    locTab:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 6, -8)
    locTab:SetText("By Location")
    f.locTab = locTab

    local fishTab = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    fishTab:SetSize(110, 24)
    fishTab:SetPoint("LEFT", locTab, "RIGHT", 6, 0)
    fishTab:SetText("By Fish")
    f.fishTab = fishTab

    local statsLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    statsLabel:SetPoint("RIGHT", f, "TOPRIGHT", -14, -56)
    statsLabel:SetTextColor(MUTED_GOLD_COLOR[1], MUTED_GOLD_COLOR[2], MUTED_GOLD_COLOR[3])
    f.statsLabel = statsLabel

    locTab:SetScript("OnClick", function()
        activeTab = "LOCATION"
        selectedKey = nil
        RefreshMainWindow()
    end)
    fishTab:SetScript("OnClick", function()
        activeTab = "FISH"
        selectedKey = nil
        RefreshMainWindow()
    end)

    -- Left List Panel
    local leftPane = CreateFrame("Frame", nil, f, "InsetFrameTemplate")
    leftPane:SetPoint("TOPLEFT", locTab, "BOTTOMLEFT", 0, -8)
    leftPane:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 10, 10)
    leftPane:SetWidth(215)

    local leftScroll = CreateFrame("ScrollFrame", nil, leftPane)
    leftScroll:SetPoint("TOPLEFT", leftPane, "TOPLEFT", 6, -6)
    leftScroll:SetPoint("BOTTOMRIGHT", leftPane, "BOTTOMRIGHT", -6, 6)
    local leftContent = CreateFrame("Frame", nil, leftScroll)
    leftContent:SetSize(200, 1)
    leftScroll:SetScrollChild(leftContent)
    leftScroll:EnableMouseWheel(true)
    leftScroll:SetScript("OnMouseWheel", function(self, delta)
        local maxY = math.max(0, leftContent:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(maxY, self:GetVerticalScroll() - delta * 26)))
    end)
    f.leftContent = leftContent

    -- Right Details Panel
    local rightPane = CreateFrame("Frame", nil, f, "InsetFrameTemplate")
    rightPane:SetPoint("TOPLEFT", leftPane, "TOPRIGHT", 8, 0)
    rightPane:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 10)

    local rightTitle = rightPane:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    rightTitle:SetPoint("TOPLEFT", rightPane, "TOPLEFT", 12, -10)
    rightTitle:SetTextColor(GOLD_TEXT_COLOR[1], GOLD_TEXT_COLOR[2], GOLD_TEXT_COLOR[3])
    f.rightTitle = rightTitle

    local rightScroll = CreateFrame("ScrollFrame", nil, rightPane)
    rightScroll:SetPoint("TOPLEFT", rightPane, "TOPLEFT", 8, -32)
    rightScroll:SetPoint("BOTTOMRIGHT", rightPane, "BOTTOMRIGHT", -8, 8)
    local rightContent = CreateFrame("Frame", nil, rightScroll)
    rightContent:SetSize(300, 1)
    rightScroll:SetScrollChild(rightContent)
    rightScroll:EnableMouseWheel(true)
    rightScroll:SetScript("OnMouseWheel", function(self, delta)
        local maxY = math.max(0, rightContent:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(maxY, self:GetVerticalScroll() - delta * 26)))
    end)
    f.rightContent = rightContent

    f:Hide()
    mainFrame = f
    return f
end

RefreshMainWindow = function()
    InitDB()
    if not mainFrame then return end

    mainFrame.swapBtn:SetText(IsFishingPoleEquipped() and "Re-Equip Weapon" or "Equip Pole")
    mainFrame.pinsBtn:SetText(DavesTackleBoxDB.showMapPins and "Pins: ON" or "Pins: OFF")
    mainFrame.barBtn:SetText(DavesTackleBoxDB.bar.show and "Bar: ON" or "Bar: OFF")

    if activeTab == "LOCATION" then
        mainFrame.locTab:LockHighlight()
        mainFrame.fishTab:UnlockHighlight()
    else
        mainFrame.fishTab:LockHighlight()
        mainFrame.locTab:UnlockHighlight()
    end

    -- Aggregate stats across all logged spots
    local totalAllCatches = 0
    local byLocation = {} -- [locKey] = { label, total, fish = { [id] = cnt } }
    local byFish = {}     -- [itemID] = { id, name, total, locs = { [locKey] = cnt } }

    for _, spot in ipairs(DavesTackleBoxDB.spots) do
        local locKey = string.format("%s - %s", spot.zone or "Unknown", spot.subZone or "Spot")
        byLocation[locKey] = byLocation[locKey] or { key = locKey, total = 0, fish = {} }
        for itemID, cnt in pairs(spot.fish or {}) do
            byLocation[locKey].fish[itemID] = (byLocation[locKey].fish[itemID] or 0) + cnt
            byLocation[locKey].total = byLocation[locKey].total + cnt
            totalAllCatches = totalAllCatches + cnt

            local fname = DavesTackleBoxDB.fishNames[itemID] or SafeGetItemInfo(itemID) or ("Item #" .. itemID)
            byFish[itemID] = byFish[itemID] or { id = itemID, name = fname, total = 0, locs = {} }
            byFish[itemID].locs[locKey] = (byFish[itemID].locs[locKey] or 0) + cnt
            byFish[itemID].total = byFish[itemID].total + cnt
        end
    end

    mainFrame.statsLabel:SetText(string.format("Spots: %d  |  Total Catches: %d  |  Session: %d", #DavesTackleBoxDB.spots, totalAllCatches, sessionCatches))

    -- Build Left List
    local leftItems = {}
    if activeTab == "LOCATION" then
        for _, data in pairs(byLocation) do table.insert(leftItems, data) end
        table.sort(leftItems, function(a, b) return a.key < b.key end)
    else
        for _, data in pairs(byFish) do table.insert(leftItems, data) end
        table.sort(leftItems, function(a, b) return a.total > b.total end)
    end

    if not selectedKey and #leftItems > 0 then
        selectedKey = (activeTab == "LOCATION") and leftItems[1].key or leftItems[1].id
    end

    for _, r in ipairs(leftRows) do r:Hide() end
    mainFrame.leftContent:SetHeight(math.max(1, #leftItems * 26))

    for i, item in ipairs(leftItems) do
        local row = leftRows[i]
        if not row then
            row = CreateFrame("Button", nil, mainFrame.leftContent)
            row:SetSize(198, 24)
            row.bg = row:CreateTexture(nil, "BACKGROUND")
            row.bg:SetAllPoints(row)
            row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.text:SetPoint("LEFT", row, "LEFT", 6, 0)
            row.text:SetPoint("RIGHT", row, "RIGHT", -6, 0)
            row.text:SetJustifyH("LEFT")
            row.text:SetWordWrap(false)
            leftRows[i] = row
        end

        local itemKey = (activeTab == "LOCATION") and item.key or item.id
        local isSel = (itemKey == selectedKey)
        setTextureColor(row.bg, isSel and 0.25 or 0.10, isSel and 0.45 or 0.10, isSel and 0.55 or 0.12, isSel and 0.85 or 0.5)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", mainFrame.leftContent, "TOPLEFT", 2, -((i - 1) * 26))
        if activeTab == "LOCATION" then
            row.text:SetText(string.format("%s |cffaaaaaa(%d)|r", item.key, item.total))
        else
            row.text:SetText(string.format("%s |cff55ddff(x%d)|r", item.name, item.total))
        end
        row:SetScript("OnClick", function()
            selectedKey = itemKey
            RefreshMainWindow()
        end)
        row:Show()
    end

    -- Build Right Details List
    for _, r in ipairs(rightRows) do r:Hide() end
    local details = {}

    if #leftItems == 0 then
        mainFrame.rightTitle:SetText("No catches logged yet — cast your line!")
        return
    end

    if activeTab == "LOCATION" and byLocation[selectedKey] then
        local locData = byLocation[selectedKey]
        mainFrame.rightTitle:SetText(string.format("%s (%d catches)", locData.key, locData.total))
        for itemID, cnt in pairs(locData.fish) do
            local fname = DavesTackleBoxDB.fishNames[itemID] or SafeGetItemInfo(itemID) or ("Item #" .. itemID)
            table.insert(details, {
                icon = SafeGetItemIcon(itemID),
                label = fname,
                right = string.format("%d  |cff55ddff(%.0f%%)|r", cnt, (cnt / math.max(1, locData.total)) * 100),
                sortVal = cnt,
            })
        end
    elseif activeTab == "FISH" and byFish[selectedKey] then
        local fishData = byFish[selectedKey]
        mainFrame.rightTitle:SetText(string.format("%s (Caught %dx)", fishData.name, fishData.total))
        for locKey, cnt in pairs(fishData.locs) do
            local locTotal = (byLocation[locKey] and byLocation[locKey].total) or cnt
            table.insert(details, {
                icon = SafeGetItemIcon(fishData.id),
                label = locKey,
                right = string.format("%d  |cff55ddff(%.0f%% rate)|r", cnt, (cnt / math.max(1, locTotal)) * 100),
                sortVal = cnt,
            })
        end
    end

    table.sort(details, function(a, b) return a.sortVal > b.sortVal end)
    mainFrame.rightContent:SetHeight(math.max(1, #details * 28))

    for i, d in ipairs(details) do
        local row = rightRows[i]
        if not row then
            row = CreateFrame("Frame", nil, mainFrame.rightContent)
            row:SetSize(298, 26)
            row.bg = row:CreateTexture(nil, "BACKGROUND")
            row.bg:SetAllPoints(row)
            setTextureColor(row.bg, 0.12, 0.12, 0.14, 0.65)

            row.icon = row:CreateTexture(nil, "ARTWORK")
            row.icon:SetSize(20, 20)
            row.icon:SetPoint("LEFT", row, "LEFT", 4, 0)

            row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.label:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
            row.label:SetWidth(180)
            row.label:SetJustifyH("LEFT")
            row.label:SetWordWrap(false)

            row.rightText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.rightText:SetPoint("RIGHT", row, "RIGHT", -6, 0)
            row.rightText:SetJustifyH("RIGHT")

            rightRows[i] = row
        end

        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", mainFrame.rightContent, "TOPLEFT", 0, -((i - 1) * 28))
        row.icon:SetTexture(d.icon)
        row.label:SetText(d.label)
        row.rightText:SetText(d.right)
        row:Show()
    end
end

-- =========================================================
-- Events, Map Hooks & Slash Commands
-- =========================================================
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("LOOT_OPENED")
eventFrame:RegisterEvent("BAG_UPDATE_DELAYED")
eventFrame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
eventFrame:RegisterEvent("PLAYER_LOGOUT")
eventFrame:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START")
eventFrame:RegisterEvent("UNIT_SPELLCAST_CHANNEL_STOP")

-- =========================================================
-- Right-Click Anywhere to Reel In (Soft-Target Interact)
-- =========================================================
local reelBindOwner = CreateFrame("Frame")
local isReelBound = false
local pendingReelClear = false
local savedSoftInteract = nil
local savedSoftInteractRange = nil

local function GetLocalizedFishingName()
    if C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(7620)
        if info and info.name then return info.name end
    elseif GetSpellInfo then
        local name = GetSpellInfo(7620)
        if name then return name end
    end
    return "Fishing"
end

local function IsPlayerFishingChannel(spellID)
    local fishName = GetLocalizedFishingName()
    if spellID then
        local sName
        if C_Spell and C_Spell.GetSpellInfo then
            local info = C_Spell.GetSpellInfo(spellID)
            sName = info and info.name
        elseif GetSpellInfo then
            sName = GetSpellInfo(spellID)
        end
        if sName and (sName == fishName or sName == "Fishing") then
            return true
        end
    end
    if UnitChannelInfo then
        local chanName = UnitChannelInfo("player")
        if chanName and (chanName == fishName or chanName == "Fishing") then
            return true
        end
    end
    return false
end

local function SafeGetCVar(name)
    if C_CVar and C_CVar.GetCVar then
        local ok, val = pcall(C_CVar.GetCVar, name)
        if ok then return val end
    elseif GetCVar then
        local ok, val = pcall(GetCVar, name)
        if ok then return val end
    end
    return nil
end

local function SafeSetCVar(name, value)
    if C_CVar and C_CVar.SetCVar then
        pcall(C_CVar.SetCVar, name, tostring(value))
    elseif SetCVar then
        pcall(SetCVar, name, tostring(value))
    end
end

local function EnableRightClickReel()
    InitDB()
    if not DavesTackleBoxDB.rightClickReel then return end
    if InCombatLockdown and InCombatLockdown() then return end

    if not isReelBound then
        savedSoftInteract = SafeGetCVar("SoftTargetInteract")
        savedSoftInteractRange = SafeGetCVar("SoftTargetInteractRange")
        SafeSetCVar("SoftTargetInteract", "3")
        SafeSetCVar("SoftTargetInteractRange", "30")
        SetOverrideBinding(reelBindOwner, true, "BUTTON2", "INTERACTTARGET")
        isReelBound = true
        pendingReelClear = false
    end
end

local function DisableRightClickReel()
    if not isReelBound and not pendingReelClear then return end
    if InCombatLockdown and InCombatLockdown() then
        pendingReelClear = true
        return
    end

    ClearOverrideBindings(reelBindOwner)
    if savedSoftInteract ~= nil then
        SafeSetCVar("SoftTargetInteract", savedSoftInteract)
        savedSoftInteract = nil
    end
    if savedSoftInteractRange ~= nil then
        SafeSetCVar("SoftTargetInteractRange", savedSoftInteractRange)
        savedSoftInteractRange = nil
    end
    isReelBound = false
    pendingReelClear = false
end

local minimapTicker = 0
eventFrame:SetScript("OnUpdate", function(_, elapsed)
    minimapTicker = minimapTicker + elapsed
    if minimapTicker >= 0.5 then
        minimapTicker = 0
        if DavesTackleBoxDB and DavesTackleBoxDB.showMinimapPins then
            RefreshMinimapPins()
        end
    end
end)

local worldMapHooked = false

eventFrame:SetScript("OnEvent", function(self, event, arg1, arg2, arg3)
    if event == "ADDON_LOADED" and arg1 == addonName then
        InitDB()
        CreateMiniBar()
        RefreshMiniBar()

        if WorldMapFrame and not worldMapHooked then
            worldMapHooked = true
            WorldMapFrame:HookScript("OnShow", RefreshWorldMapPins)
            if WorldMapFrame.SetMapID then
                hooksecurefunc(WorldMapFrame, "SetMapID", RefreshWorldMapPins)
            end
        end

        if type(DavesMobileMenu_RegisterAddon) == "function" then
            DavesMobileMenu_RegisterAddon("DavesTackleBox", "Dave's Tackle Box", "Interface\\Icons\\Trade_Fishing", function()
                if not mainFrame then addon.CreateMainWindow() end
                if mainFrame:IsShown() then mainFrame:Hide() else RefreshMainWindow(); mainFrame:Show() end
            end)
        end
    elseif event == "UNIT_SPELLCAST_CHANNEL_START" then
        if arg1 == "player" and IsPlayerFishingChannel(arg3) then
            EnableRightClickReel()
        end
    elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" then
        if arg1 == "player" then
            DisableRightClickReel()
        end
    elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_LOGOUT" then
        DisableRightClickReel()
    elseif event == "LOOT_OPENED" then
        DisableRightClickReel()
        RecordFishingLoot()
    elseif event == "PLAYER_ENTERING_WORLD" or event == "BAG_UPDATE_DELAYED" or event == "PLAYER_EQUIPMENT_CHANGED" or event == "ZONE_CHANGED_NEW_AREA" or event == "PLAYER_REGEN_ENABLED" then
        if event == "PLAYER_REGEN_ENABLED" and pendingReelClear then
            DisableRightClickReel()
        end
        RefreshMiniBar()
        if mainFrame and mainFrame:IsShown() then RefreshMainWindow() end
        RefreshWorldMapPins()
        RefreshMinimapPins()
    end
end)

SLASH_DAVESTACKLEBOX1 = "/dtackle"
SLASH_DAVESTACKLEBOX2 = "/dfish"
SlashCmdList["DAVESTACKLEBOX"] = function(msg)
    local cmd = msg and msg:lower():match("^%s*(.-)%s*$")
    if cmd == "swap" then
        ToggleFishingGear()
    elseif cmd == "reel" or cmd == "rightclick" then
        InitDB()
        DavesTackleBoxDB.rightClickReel = not DavesTackleBoxDB.rightClickReel
        if not DavesTackleBoxDB.rightClickReel then
            DisableRightClickReel()
        end
        DEFAULT_CHAT_FRAME:AddMessage("|cff33ccff[Dave's Tackle Box]|r Right-click anywhere to reel: " .. (DavesTackleBoxDB.rightClickReel and "|cff55ff55ON|r" or "|cffff5555OFF|r"))
    elseif cmd == "bar" then
        InitDB()
        DavesTackleBoxDB.bar.show = not DavesTackleBoxDB.bar.show
        RefreshMiniBar()
    elseif cmd == "reset" then
        InitDB()
        DavesTackleBoxDB.bar.show = true
        DavesTackleBoxDB.bar.point = "CENTER"
        DavesTackleBoxDB.bar.relPoint = "CENTER"
        DavesTackleBoxDB.bar.x = 0
        DavesTackleBoxDB.bar.y = -285
        if miniBar then
            miniBar._positioned = false
            RefreshMiniBar()
        end
        DEFAULT_CHAT_FRAME:AddMessage("|cff33ccff[Dave's Tackle Box]|r Mini bar position reset.")
    else
        if not mainFrame then addon.CreateMainWindow() end
        if mainFrame:IsShown() then
            mainFrame:Hide()
        else
            RefreshMainWindow()
            mainFrame:Show()
        end
    end
end


-- =========================================================
-- Minimap Button (Toggle Mini Fishing Bar + Drag Around Rim)
-- =========================================================
local minimapBtn = CreateFrame("Button", "DavesTackleBoxMinimapBtn", Minimap)
minimapBtn:SetSize(32, 32)
minimapBtn:SetFrameLevel(8)
minimapBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
minimapBtn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

local mmIcon = minimapBtn:CreateTexture(nil, "BACKGROUND")
mmIcon:SetSize(20, 20)
mmIcon:SetPoint("TOPLEFT", 6, -6)
mmIcon:SetTexture("Interface\\Icons\\Trade_Fishing")

local mmBorder = minimapBtn:CreateTexture(nil, "OVERLAY")
mmBorder:SetSize(54, 54)
mmBorder:SetPoint("TOPLEFT", 0, 0)
mmBorder:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

local function UpdateMinimapButtonPosition()
    InitDB()
    local angle = math.rad(DavesTackleBoxDB.minimapAngle or 230)
    local radius = (Minimap:GetWidth() / 2) + (minimapBtn:GetWidth() / 2)
    local x = math.cos(angle) * radius
    local y = math.sin(angle) * radius
    minimapBtn:ClearAllPoints()
    minimapBtn:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

minimapBtn:SetScript("OnClick", function(self, button)
    if button == "RightButton" then return end
    InitDB()
    if IsShiftKeyDown() then
        if not mainFrame then addon.CreateMainWindow() end
        if mainFrame:IsShown() then
            mainFrame:Hide()
        else
            RefreshMainWindow()
            mainFrame:Show()
        end
    else
        DavesTackleBoxDB.bar.show = not DavesTackleBoxDB.bar.show
        RefreshMiniBar()
        if mainFrame and mainFrame:IsShown() then RefreshMainWindow() end
    end
end)

minimapBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Dave's Tackle Box", AQUA_COLOR[1], AQUA_COLOR[2], AQUA_COLOR[3])
    GameTooltip:AddLine("Left-Click: Toggle Fishing Bar", 1, 1, 1)
    GameTooltip:AddLine("Shift + Left-Click: Open Tackle Box Log", 0.85, 0.85, 0.85)
    GameTooltip:AddLine("Right-Click & Drag: Move around minimap", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end)

minimapBtn:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)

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
        DavesTackleBoxDB.minimapAngle = angle
        UpdateMinimapButtonPosition()
    end
end)

local mmLoader = CreateFrame("Frame")
mmLoader:RegisterEvent("PLAYER_LOGIN")
mmLoader:SetScript("OnEvent", function()
    UpdateMinimapButtonPosition()
end)
