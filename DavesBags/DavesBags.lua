local addonName, addon = ...

-- =========================================================
-- Theme & Color Palette (Matched to Dave's Notes)
-- =========================================================
local WINDOW_BORDER_COLOR = { 0.48, 0.36, 0.22 }
local GOLD_TEXT_COLOR = { 1, 0.82, 0.30 }
local MUTED_GOLD_COLOR = { 0.95, 0.82, 0.48 }

local BUTTON_SIZE = 37
local BUTTON_SPACING = 4
local PADDING = 12
local HEADER_HEIGHT = 38
local FOOTER_HEIGHT = 32 -- Increased from 24 to fit suite shortcuts nicely
local SECTION_HEADER_HEIGHT = 18

-- View States
local isCategoryView = true
local isShowingBank = false

-- Forward Declarations
local UpdateBagGrid
local SellAllJunk
local UpdateBagActionsMenu
local UpdateBagWidget
local ToggleBagWidget
local UpdateBagSlotsDrawer
local ToggleCategoryManager
local ShowItemCategoryMenu
local HideItemCategoryMenu
local ToggleFarmingGoalsWindow
local UpdateFarmingGoals
local PromptSetFarmingGoal
local IsHudAmmoEnabled
local ToggleHudAmmo

-- Database Initialization
DavesBagsDB = DavesBagsDB or {}
DavesBagsDB.bankByChar = DavesBagsDB.bankByChar or {}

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
end

local function applyWindowBackground(frame)
    frame.darkBg = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    setTextureColor(frame.darkBg, 0.05, 0.04, 0.03, 1)
    frame.darkBg:SetAllPoints(frame)

    frame.background = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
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

local function FormatMoneyString(copper)
    if C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString then
        return C_CurrencyInfo.GetCoinTextureString(copper)
    elseif GetMoneyString then
        return GetMoneyString(copper, true)
    end

    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    local c = copper % 100
    return string.format("%dg %ds %dc", g, s, c)
end

-- =========================================================================
-- Dave's Bags: Trash Grays Core Logic & Confirmation Popup
-- =========================================================================
local function GetMaxBagIndex()
    if NUM_TOTAL_EQUIPPED_BAG_SLOTS then
        return NUM_TOTAL_EQUIPPED_BAG_SLOTS
    end
    return (Constants and Constants.InventoryConstants and Constants.InventoryConstants.NumBagSlots) or NUM_BAG_SLOTS or 4
end

local function DeleteAllGrayItems()
    local deletedCount = 0

    for bag = 0, GetMaxBagIndex() do
        local numSlots = C_Container.GetContainerNumSlots(bag)
        for slot = 1, numSlots do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and (info.quality == 0 or (Enum and Enum.ItemQuality and info.quality == Enum.ItemQuality.Poor)) and not info.isLocked then
                C_Container.PickupContainerItem(bag, slot)
                DeleteCursorItem()
                deletedCount = deletedCount + 1
            end
        end
    end

    if deletedCount > 0 then
        DEFAULT_CHAT_FRAME:AddMessage(string.format("|cff00ccff[Dave's Bags]|r Trashed %d gray item(s).", deletedCount))
    else
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ccff[Dave's Bags]|r No gray items found.")
    end
end

StaticPopupDialogs["DAVESBAGS_CONFIRM_TRASH_GRAYS"] = {
    text = "Are you sure you want to delete ALL gray items in your bags?\n|cffff2020This cannot be undone!|r",
    button1 = YES,
    button2 = NO,
    OnAccept = function()
        DeleteAllGrayItems()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

-- =========================================================
-- Main Frame Setup
-- =========================================================
local BagFrame = CreateFrame("Frame", "DavesBagsFrame", UIParent)
BagFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
BagFrame:SetSize(450, 480)
BagFrame:SetFrameStrata("DIALOG")
BagFrame:SetToplevel(true)
BagFrame:SetMovable(true)
BagFrame:SetResizable(true)
if BagFrame.SetResizeBounds then
    BagFrame:SetResizeBounds(360, 260, 960, 820)
elseif BagFrame.SetMinResize then
    BagFrame:SetMinResize(360, 260)
    BagFrame:SetMaxResize(960, 820)
end
BagFrame:EnableMouse(true)
BagFrame:SetClampedToScreen(true)
BagFrame:Hide()

applyWindowBackground(BagFrame)
createBorder(BagFrame, WINDOW_BORDER_COLOR, 3)
registerEscapeFrame("DavesBagsFrame")

BagFrame:SetScript("OnMouseDown", function()
    BagFrame:Raise()
end)

-- Scrollable Content Area (Supports Resizing + 2-Column Reflow)
local bagScroll = CreateFrame("ScrollFrame", "DavesBagsScrollFrame", BagFrame)
bagScroll:SetPoint("TOPLEFT", BagFrame, "TOPLEFT", PADDING - 2, -(HEADER_HEIGHT + 8))
bagScroll:SetPoint("BOTTOMRIGHT", BagFrame, "BOTTOMRIGHT", -(PADDING - 2), FOOTER_HEIGHT + 8)
bagScroll:EnableMouseWheel(true)

local bagContent = CreateFrame("Frame", "DavesBagsScrollContent", bagScroll)
bagContent:SetSize(420, 1)
bagScroll:SetScrollChild(bagContent)

bagScroll:SetScript("OnMouseWheel", function(self, delta)
    local maxY = math.max(0, bagContent:GetHeight() - self:GetHeight())
    local nextY = math.max(0, math.min(maxY, self:GetVerticalScroll() - delta * 38))
    self:SetVerticalScroll(nextY)
end)

-- Corner Resize Grip
local bagResizeGrip = CreateFrame("Button", nil, BagFrame)
bagResizeGrip:SetSize(16, 16)
bagResizeGrip:SetPoint("BOTTOMRIGHT", BagFrame, "BOTTOMRIGHT", -3, 3)
bagResizeGrip:SetFrameLevel(BagFrame:GetFrameLevel() + 25)
bagResizeGrip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
bagResizeGrip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
bagResizeGrip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
bagResizeGrip:SetScript("OnMouseDown", function(_, button)
    if button == "LeftButton" then
        BagFrame:Raise()
        BagFrame._isResizing = true
        BagFrame:StartSizing("BOTTOMRIGHT")
    end
end)
bagResizeGrip:SetScript("OnMouseUp", function()
    if BagFrame._isResizing then
        BagFrame._isResizing = false
        BagFrame:StopMovingOrSizing()
        DavesBagsDB.width = math.floor(BagFrame:GetWidth() + 0.5)
        DavesBagsDB.height = math.floor(BagFrame:GetHeight() + 0.5)
        if UpdateBagGrid then UpdateBagGrid() end
    end
end)

BagFrame:SetScript("OnSizeChanged", function(self)
    if self._isResizing and UpdateBagGrid then
        UpdateBagGrid()
    end
end)

-- Header Panel
local header = CreateFrame("Frame", nil, BagFrame)
header:SetPoint("TOPLEFT", BagFrame, "TOPLEFT", 4, -4)
header:SetPoint("TOPRIGHT", BagFrame, "TOPRIGHT", -4, -4)
header:SetHeight(HEADER_HEIGHT)
applyWindowBackground(header)
createBorder(header, WINDOW_BORDER_COLOR, 2)

header:EnableMouse(true)
header:RegisterForDrag("LeftButton")
header:SetScript("OnMouseDown", function() BagFrame:Raise() end)
header:SetScript("OnDragStart", function() BagFrame:Raise(); BagFrame:StartMoving() end)
header:SetScript("OnDragStop", function()
    BagFrame:StopMovingOrSizing()
    DavesBagsDB = DavesBagsDB or {}
    local point, _, relPoint, x, y = BagFrame:GetPoint()
    if point then
        DavesBagsDB.pos = { point = point, relPoint = relPoint or "CENTER", x = x or 0, y = y or 0 }
    end
end)

-- Title
local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("TOPLEFT", header, "TOPLEFT", 12, -6)
title:SetText("Dave's Bags")
title:SetTextColor(GOLD_TEXT_COLOR[1], GOLD_TEXT_COLOR[2], GOLD_TEXT_COLOR[3])

-- Free Slots / Capacity Label
local slotCountLabel = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
slotCountLabel:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 12, 5)
slotCountLabel:SetTextColor(MUTED_GOLD_COLOR[1], MUTED_GOLD_COLOR[2], MUTED_GOLD_COLOR[3])

-- Close Button
local closeBtn = CreateFrame("Button", nil, header, "UIPanelCloseButton")
closeBtn:SetPoint("RIGHT", header, "RIGHT", -6, 0)
closeBtn:SetScript("OnClick", function() BagFrame:Hide() end)

-- Actions Dropdown Menu Button
local menuBtn = CreateFrame("Button", "DavesBagsMenuBtn", header, "UIPanelButtonTemplate")
menuBtn:SetSize(74, 22)
menuBtn:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)
menuBtn:SetText("Actions v")

-- Equipped Bag Slots Drawer Toggle Button
local bagSlotsBtn = CreateFrame("Button", "DavesBagsSlotsToggleBtn", header)
bagSlotsBtn:SetSize(22, 22)
bagSlotsBtn:SetPoint("RIGHT", menuBtn, "LEFT", -5, 0)
bagSlotsBtn.icon = bagSlotsBtn:CreateTexture(nil, "ARTWORK")
bagSlotsBtn.icon:SetAllPoints(bagSlotsBtn)
bagSlotsBtn.icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_08")
bagSlotsBtn.border = bagSlotsBtn:CreateTexture(nil, "OVERLAY")
bagSlotsBtn.border:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
bagSlotsBtn.border:SetBlendMode("ADD")
bagSlotsBtn.border:SetAlpha(0.65)
bagSlotsBtn.border:SetPoint("TOPLEFT", bagSlotsBtn, -4, 4)
bagSlotsBtn.border:SetPoint("BOTTOMRIGHT", bagSlotsBtn, 4, -4)
bagSlotsBtn.highlight = bagSlotsBtn:CreateTexture(nil, "HIGHLIGHT")
setTextureColor(bagSlotsBtn.highlight, 1, 0.82, 0.30, 0.3)
bagSlotsBtn.highlight:SetAllPoints(bagSlotsBtn)

-- Pop-Out Equipped Bag Slots Drawer (Anchored cleanly above BagFrame)
local bagSlotsDrawer = CreateFrame("Frame", "DavesBagsEquippedDrawer", BagFrame)
bagSlotsDrawer:SetHeight(52)
bagSlotsDrawer:SetPoint("BOTTOMRIGHT", BagFrame, "TOPRIGHT", 0, 2)
bagSlotsDrawer:SetFrameStrata("DIALOG")
bagSlotsDrawer:SetFrameLevel(BagFrame:GetFrameLevel() + 15)
bagSlotsDrawer:EnableMouse(true)
applyWindowBackground(bagSlotsDrawer)
createBorder(bagSlotsDrawer, WINDOW_BORDER_COLOR, 2)
bagSlotsDrawer:Hide()

local drawerLabel = bagSlotsDrawer:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
drawerLabel:SetPoint("LEFT", bagSlotsDrawer, "LEFT", 10, 0)
drawerLabel:SetText("Equipped Bags:")
drawerLabel:SetTextColor(GOLD_TEXT_COLOR[1], GOLD_TEXT_COLOR[2], GOLD_TEXT_COLOR[3])

local equippedBagButtons = {}

local function GetBagInventorySlot(bagID)
    if C_Container and C_Container.ContainerIDToInventoryID then
        return C_Container.ContainerIDToInventoryID(bagID)
    elseif ContainerIDToInventoryID then
        return ContainerIDToInventoryID(bagID)
    end
    return nil
end

local function HandleEquippedBagInteraction(invSlot)
    if not invSlot then return end
    if CursorHasItem and CursorHasItem() then
        if PickupInventoryItem then
            PickupInventoryItem(invSlot)
        elseif PutItemInBag then
            PutItemInBag(invSlot)
        end
    else
        if PickupBagFromSlot then
            PickupBagFromSlot(invSlot)
        elseif PickupInventoryItem then
            PickupInventoryItem(invSlot)
        end
    end
    C_Timer.After(0.15, function()
        if UpdateBagSlotsDrawer then UpdateBagSlotsDrawer() end
        if UpdateBagGrid and BagFrame:IsShown() then UpdateBagGrid() end
        if UpdateBagWidget then UpdateBagWidget() end
    end)
end

UpdateBagSlotsDrawer = function()
    if not bagSlotsDrawer:IsShown() then return end

    local maxEquipBag = NUM_BAG_SLOTS or 4
    local slotSize = 36
    local spacing = 6
    local startX = 96

    for bagID = 1, maxEquipBag do
        local btn = equippedBagButtons[bagID]
        if not btn then
            btn = CreateFrame("Button", "DavesBagsEquipSlot" .. bagID, bagSlotsDrawer)
            btn:SetSize(slotSize, slotSize)
            btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            btn:RegisterForDrag("LeftButton")

            btn.bg = btn:CreateTexture(nil, "BACKGROUND")
            btn.bg:SetAllPoints(btn)
            btn.bg:SetTexture("Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag")

            btn.icon = btn:CreateTexture(nil, "ARTWORK")
            btn.icon:SetPoint("TOPLEFT", btn, "TOPLEFT", 2, -2)
            btn.icon:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)

            btn.border = btn:CreateTexture(nil, "OVERLAY")
            btn.border:SetTexture("Interface\\Buttons\\UI-Quickslot2")
            btn.border:SetPoint("TOPLEFT", btn, -10, 10)
            btn.border:SetPoint("BOTTOMRIGHT", btn, 10, -10)

            btn.sizeText = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
            btn.sizeText:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)

            btn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

            btn:SetScript("OnClick", function(self)
                HandleEquippedBagInteraction(self.invSlot)
            end)
            btn:SetScript("OnReceiveDrag", function(self)
                HandleEquippedBagInteraction(self.invSlot)
            end)
            btn:SetScript("OnDragStart", function(self)
                if self.invSlot then
                    if PickupBagFromSlot then
                        PickupBagFromSlot(self.invSlot)
                    elseif PickupInventoryItem then
                        PickupInventoryItem(self.invSlot)
                    end
                end
            end)
            btn:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                if self.invSlot and GetInventoryItemTexture("player", self.invSlot) then
                    GameTooltip:SetInventoryItem("player", self.invSlot)
                    GameTooltip:AddLine(" ")
                    GameTooltip:AddLine("Drop a new bag here to swap, or drag out to unequip.", 0.5, 0.8, 1)
                else
                    GameTooltip:SetText("Empty Bag Slot " .. self.bagID, 1, 0.82, 0.3)
                    GameTooltip:AddLine("Drop a bag here to equip it.", 0.5, 0.8, 1)
                end
                GameTooltip:Show()
            end)
            btn:SetScript("OnLeave", function()
                GameTooltip:Hide()
            end)

            equippedBagButtons[bagID] = btn
        end

        local invSlot = GetBagInventorySlot(bagID)
        btn.bagID = bagID
        btn.invSlot = invSlot

        btn:ClearAllPoints()
        btn:SetPoint("LEFT", bagSlotsDrawer, "LEFT", startX + ((bagID - 1) * (slotSize + spacing)), 0)

        local tex = invSlot and GetInventoryItemTexture("player", invSlot)
        if tex then
            btn.icon:SetTexture(tex)
            btn.icon:Show()
            local numSlots = C_Container.GetContainerNumSlots(bagID) or 0
            btn.sizeText:SetText(numSlots > 0 and tostring(numSlots) or "")
        else
            btn.icon:Hide()
            btn.sizeText:SetText("")
        end
        btn:Show()
    end

    local totalW = startX + (maxEquipBag * (slotSize + spacing)) + 6
    bagSlotsDrawer:SetWidth(totalW)
end

bagSlotsBtn:SetScript("OnClick", function()
    if bagSlotsDrawer:IsShown() then
        bagSlotsDrawer:Hide()
        bagSlotsBtn:UnlockHighlight()
    else
        bagSlotsDrawer:Show()
        bagSlotsBtn:LockHighlight()
        UpdateBagSlotsDrawer()
    end
end)

bagSlotsBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Equipped Bag Slots", GOLD_TEXT_COLOR[1], GOLD_TEXT_COLOR[2], GOLD_TEXT_COLOR[3])
    GameTooltip:AddLine("Click to show/hide your 4 equipped bag slots.", 0.9, 0.9, 0.9)
    GameTooltip:AddLine("Drag a new bag onto any slot to swap it.", 0.5, 0.8, 1)
    GameTooltip:Show()
end)

bagSlotsBtn:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)

-- Actions Dropdown Menu Frame
local bagActionsMenu = CreateFrame("Frame", nil, BagFrame)
bagActionsMenu:SetSize(200, 236)
bagActionsMenu:SetPoint("TOPRIGHT", menuBtn, "BOTTOMRIGHT", 0, 0)
bagActionsMenu:SetFrameStrata("FULLSCREEN_DIALOG")
bagActionsMenu:SetToplevel(true)
bagActionsMenu:SetFrameLevel(250)
bagActionsMenu:EnableMouse(true)

bagActionsMenu.solidBg = bagActionsMenu:CreateTexture(nil, "BACKGROUND", nil, -8)
setTextureColor(bagActionsMenu.solidBg, 0.98, 0.95, 0.86, 1.0)
bagActionsMenu.solidBg:SetAllPoints(bagActionsMenu)
createBorder(bagActionsMenu, WINDOW_BORDER_COLOR, 2)
bagActionsMenu:Hide()

local function CreateBagMenuItem(parent, yOffset, onClick)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(190, 20)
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
    function btn:SetText(t)
        self.text:SetText(t)
    end
    function btn:GetText()
        return self.text:GetText()
    end
    return btn
end

local categoryToggleBtn = CreateBagMenuItem(bagActionsMenu, -5, function()
    isCategoryView = not isCategoryView
    DavesBagsDB.isCategoryView = isCategoryView
    bagActionsMenu:Hide()
    UpdateBagGrid()
    UpdateBagActionsMenu()
end)

local bankToggleBtn = CreateBagMenuItem(bagActionsMenu, -27, function()
    isShowingBank = not isShowingBank
    bagActionsMenu:Hide()
    UpdateBagGrid()
    UpdateBagActionsMenu()
end)

local trashGraysBtn = CreateBagMenuItem(bagActionsMenu, -49, function()
    bagActionsMenu:Hide()
    StaticPopup_Show("DAVESBAGS_CONFIRM_TRASH_GRAYS")
end)

trashGraysBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("Trash Grays", 1, 1, 1)
    GameTooltip:AddLine("Permanently destroys all poor-quality (gray) items in your bags.", 1, 0.8, 0, true)
    GameTooltip:Show()
end)
trashGraysBtn:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)

local sellJunkBtn = CreateBagMenuItem(bagActionsMenu, -71, function()
    bagActionsMenu:Hide()
    if SellAllJunk then SellAllJunk() end
end)

local widgetToggleBtn = CreateBagMenuItem(bagActionsMenu, -93, function()
    bagActionsMenu:Hide()
    if ToggleBagWidget then ToggleBagWidget() end
    UpdateBagActionsMenu()
end)

local manageCategoriesBtn = CreateBagMenuItem(bagActionsMenu, -115, function()
    bagActionsMenu:Hide()
    if ToggleCategoryManager then ToggleCategoryManager() end
end)

local farmingGoalsBtn = CreateBagMenuItem(bagActionsMenu, -137, function()
    bagActionsMenu:Hide()
    if ToggleFarmingGoalsWindow then ToggleFarmingGoalsWindow() end
end)

local hudAmmoToggleBtn = CreateBagMenuItem(bagActionsMenu, -159, function()
    if ToggleHudAmmo then ToggleHudAmmo() end
    UpdateBagActionsMenu()
end)

local bagOpacityLabel = bagActionsMenu:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
bagOpacityLabel:SetPoint("TOP", bagActionsMenu, "TOP", 0, -184)
bagOpacityLabel:SetTextColor(0.12, 0.09, 0.05)
bagOpacityLabel:SetText("Background Opacity: 100%")

local okOpacitySlider, bagOpacitySlider = pcall(CreateFrame, "Slider", "DavesBagsOpacitySlider", bagActionsMenu, "OptionsSliderTemplate")
if not okOpacitySlider or not bagOpacitySlider then
    bagOpacitySlider = CreateFrame("Slider", "DavesBagsOpacitySlider", bagActionsMenu, "BackdropTemplate")
    bagOpacitySlider:SetOrientation("HORIZONTAL")
    bagOpacitySlider:SetHeight(16)
    bagOpacitySlider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    if bagOpacitySlider.SetBackdrop then
        bagOpacitySlider:SetBackdrop({
            bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
            edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
            tile = true, tileSize = 8, edgeSize = 8,
            insets = { left = 3, right = 3, top = 6, bottom = 6 },
        })
    end
end
bagOpacitySlider:SetPoint("TOP", bagActionsMenu, "TOP", 0, -202)
bagOpacitySlider:SetWidth(168)
bagOpacitySlider:SetMinMaxValues(0, 1)
bagOpacitySlider:SetValueStep(0.05)
bagOpacitySlider:SetObeyStepOnDrag(true)
if _G[bagOpacitySlider:GetName() .. "Low"] then
    _G[bagOpacitySlider:GetName() .. "Low"]:SetText("0%")
    _G[bagOpacitySlider:GetName() .. "Low"]:SetTextColor(0.25, 0.20, 0.12)
end
if _G[bagOpacitySlider:GetName() .. "High"] then
    _G[bagOpacitySlider:GetName() .. "High"]:SetText("100%")
    _G[bagOpacitySlider:GetName() .. "High"]:SetTextColor(0.25, 0.20, 0.12)
end
if _G[bagOpacitySlider:GetName() .. "Text"] then
    _G[bagOpacitySlider:GetName() .. "Text"]:SetText("")
end

local isDraggingOpacity = false
local ApplyBagBackgroundOpacity

bagOpacitySlider:SetScript("OnMouseDown", function() isDraggingOpacity = true end)
bagOpacitySlider:SetScript("OnMouseUp", function() isDraggingOpacity = false end)
bagOpacitySlider:SetScript("OnValueChanged", function(_, value)
    value = math.floor(value * 100 + 0.5) / 100
    DavesBagsDB = DavesBagsDB or {}
    DavesBagsDB.bgOpacity = value
    if ApplyBagBackgroundOpacity then
        ApplyBagBackgroundOpacity(value)
    end
end)

function UpdateBagActionsMenu()
    categoryToggleBtn.text:SetText(isCategoryView and "• Switch to: Slot View" or "• Switch to: Category View")
    bankToggleBtn.text:SetText(isShowingBank and "• View Bags" or "• View Bank")
    trashGraysBtn.text:SetText("• Trash Grays")

    local atMerchant = MerchantFrame and MerchantFrame:IsShown()
    if atMerchant then
        sellJunkBtn.text:SetText("|cff008800• Sell Junk (Vendor)|r")
        sellJunkBtn:Enable()
    else
        sellJunkBtn.text:SetText("|cff888888• Sell Junk (Vendor)|r")
        sellJunkBtn:Disable()
    end

    local widgetShown = DavesBagsDB and DavesBagsDB.widget and DavesBagsDB.widget.show ~= false
    widgetToggleBtn.text:SetText(widgetShown and "• Hide HUD Bar" or "• Show HUD Bar")
    manageCategoriesBtn.text:SetText("• Manage Categories...")
    farmingGoalsBtn.text:SetText("• Farming Goals")
    local ammoOn = IsHudAmmoEnabled and IsHudAmmoEnabled()
    hudAmmoToggleBtn.text:SetText(ammoOn and "|cff008800[x]|r Track Ammo on HUD" or "|cff888888[ ]|r Track Ammo on HUD")

    local alpha = (DavesBagsDB and DavesBagsDB.bgOpacity ~= nil) and DavesBagsDB.bgOpacity or 1.0
    bagOpacitySlider:SetValue(alpha)
    bagOpacityLabel:SetText(string.format("Background Opacity: %d%%", math.floor(alpha * 100 + 0.5)))
end

local function CheckBagActionsHover()
    if isDraggingOpacity then return end
    if not (bagActionsMenu:IsMouseOver() or menuBtn:IsMouseOver() or bagOpacitySlider:IsMouseOver()) then
        bagActionsMenu:Hide()
    end
end

menuBtn:SetScript("OnClick", function()
    if bagActionsMenu:IsShown() then
        bagActionsMenu:Hide()
    else
        UpdateBagActionsMenu()
        bagActionsMenu:Show()
    end
end)

menuBtn:SetScript("OnEnter", function()
    UpdateBagActionsMenu()
    bagActionsMenu:Show()
end)

menuBtn:SetScript("OnLeave", function()
    C_Timer.After(0.35, CheckBagActionsHover)
end)

bagActionsMenu:SetScript("OnLeave", function()
    C_Timer.After(0.35, CheckBagActionsHover)
end)

BagFrame:HookScript("OnHide", function()
    bagActionsMenu:Hide()
    if HideItemCategoryMenu then HideItemCategoryMenu() end
end)
BagFrame:HookScript("OnMouseDown", function()
    bagActionsMenu:Hide()
    if HideItemCategoryMenu then HideItemCategoryMenu() end
end)

-- =========================================================
-- Footer & Money Balance Display
-- =========================================================
local footer = CreateFrame("Frame", nil, BagFrame)
footer:SetPoint("BOTTOMLEFT", BagFrame, "BOTTOMLEFT", 4, 4)
footer:SetPoint("BOTTOMRIGHT", BagFrame, "BOTTOMRIGHT", -4, 4)
footer:SetHeight(FOOTER_HEIGHT)
applyWindowBackground(footer)
createBorder(footer, WINDOW_BORDER_COLOR, 2)

ApplyBagBackgroundOpacity = function(alpha)
    alpha = math.max(0, math.min(1, alpha or 1.0))
    for _, f in ipairs({ BagFrame, header, footer, bagSlotsDrawer }) do
        if f then
            if f.darkBg then f.darkBg:SetAlpha(alpha) end
            if f.background then f.background:SetAlpha(alpha) end
        end
    end
    if bagOpacityLabel then
        bagOpacityLabel:SetText(string.format("Background Opacity: %d%%", math.floor(alpha * 100 + 0.5)))
    end
end

local moneyText = footer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
moneyText:SetPoint("RIGHT", footer, "RIGHT", -10, 0)
moneyText:SetJustifyH("RIGHT")

local function UpdateMoneyDisplay()
    local copper = GetMoney() or 0
    moneyText:SetText(FormatMoneyString(copper))
end

-- =========================================================
-- Footer Menu Dock (Dave's Suite Shortcuts & Utilities)
-- =========================================================
local footerMenuButtons = {}
local activeFooterButtons = {}
local FOOTER_BTN_SIZE = 22
local FOOTER_BTN_SPACING = 5

function DavesBags_RegisterMenuButton(id, title, icon, toggleFunc, desc)
    for _, item in ipairs(footerMenuButtons) do
        if item.id == id then
            item.title = title
            item.icon = icon
            item.toggleFunc = toggleFunc
            item.desc = desc
            if BagFrame and BagFrame.UpdateFooterMenu then
                BagFrame:UpdateFooterMenu()
            end
            return
        end
    end

    table.insert(footerMenuButtons, {
        id = id,
        title = title,
        icon = icon,
        toggleFunc = toggleFunc,
        desc = desc
    })

    if BagFrame and BagFrame.UpdateFooterMenu then
        BagFrame:UpdateFooterMenu()
    end
end

-- Provide cross-addon compatibility with DavesMobileMenu
if not DavesMobileMenu_RegisterAddon then
    DavesMobileMenu_RegisterAddon = function(id, title, icon, toggleFunc, desc)
        if id ~= "DavesBags" then
            DavesBags_RegisterMenuButton(id, title, icon, toggleFunc, desc)
        end
    end
end

function BagFrame:UpdateFooterMenu()
    local leftOffset = 8
    for i = 1, #footerMenuButtons do
        local data = footerMenuButtons[i]
        local btn = activeFooterButtons[i]
        if not btn then
            btn = CreateFrame("Button", nil, footer)
            btn:SetSize(FOOTER_BTN_SIZE, FOOTER_BTN_SIZE)

            btn.icon = btn:CreateTexture(nil, "ARTWORK")
            btn.icon:SetAllPoints(btn)

            btn.border = btn:CreateTexture(nil, "OVERLAY")
            btn.border:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
            btn.border:SetBlendMode("ADD")
            btn.border:SetAlpha(0.6)
            btn.border:SetPoint("TOPLEFT", btn, -3, 3)
            btn.border:SetPoint("BOTTOMRIGHT", btn, 3, -3)

            btn.highlight = btn:CreateTexture(nil, "HIGHLIGHT")
            setTextureColor(btn.highlight, 1, 0.82, 0.30, 0.25)
            btn.highlight:SetAllPoints(btn)

            btn:SetScript("OnEnter", function(self)
                if not self.data then return end
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:AddLine(self.data.title, 1, 0.82, 0)
                if self.data.desc and self.data.desc ~= "" then
                    GameTooltip:AddLine(self.data.desc, 0.95, 0.82, 0.48)
                end
                GameTooltip:AddLine("<Click to Open>", 0.5, 0.8, 1)
                GameTooltip:Show()
            end)

            btn:SetScript("OnLeave", function()
                GameTooltip:Hide()
            end)

            btn:SetScript("OnClick", function(self)
                if self.data and type(self.data.toggleFunc) == "function" then
                    self.data.toggleFunc()
                end
            end)

            activeFooterButtons[i] = btn
        end

        btn.data = data
        btn.icon:SetTexture(data.icon or 134400)
        btn:ClearAllPoints()
        btn:SetPoint("LEFT", footer, "LEFT", leftOffset, 0)
        btn:Show()

        leftOffset = leftOffset + FOOTER_BTN_SIZE + FOOTER_BTN_SPACING
    end

    for i = #footerMenuButtons + 1, #activeFooterButtons do
        activeFooterButtons[i]:Hide()
    end
end

local function RegisterDefaultFooterAddons()
    local function isLoaded(name)
        if C_AddOns and C_AddOns.IsAddOnLoaded then
            return C_AddOns.IsAddOnLoaded(name)
        elseif IsAddOnLoaded then
            return IsAddOnLoaded(name)
        end
        return false
    end

    local function safeToggle(name, slashKey)
        if name == "DavesGather" and type(DavesGather_Toggle) == "function" then
            DavesGather_Toggle()
            return
        end
        if C_AddOns and C_AddOns.LoadAddOn and not (C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(name)) then
            pcall(C_AddOns.LoadAddOn, name)
        end
        if name == "DavesGather" and type(DavesGather_Toggle) == "function" then
            DavesGather_Toggle()
            return
        end
        if SlashCmdList and slashKey and SlashCmdList[slashKey] then
            SlashCmdList[slashKey]("")
        end
    end

    -- 1. Bag Cleanup / Auto-Sort
    DavesBags_RegisterMenuButton("SortBags", "Sort Bags", 133644, function()
        if InCombatLockdown and InCombatLockdown() then
            DEFAULT_CHAT_FRAME:AddMessage("|cffff3333[Dave's Bags]|r Cannot sort bags while in combat.")
            return
        end
        if C_Container and C_Container.SortBags then
            C_Container.SortBags()
        elseif SortBags then
            SortBags()
        end
    end, "Organize and defragment all bag slots.")

    -- 2. Dave's Notes
    if isLoaded("DavesNotes") or (SlashCmdList and SlashCmdList["DAVESNOTES"]) then
        DavesBags_RegisterMenuButton("DavesNotes", "Dave's Notes", 134331, function()
            safeToggle("DavesNotes", "DAVESNOTES")
        end, "Open notepad and journal.")
    end

    -- 3. Dave's Gather
    if isLoaded("DavesGather") or (SlashCmdList and SlashCmdList["DAVESGATHER"]) then
        DavesBags_RegisterMenuButton("DavesGather", "Dave's Gather", 134440, function()
            safeToggle("DavesGather", "DAVESGATHER")
        end, "Open gathering tracker and hotspot browser.")
    end

    -- 4. Dave's Quests
    if isLoaded("DavesQuests") or (SlashCmdList and SlashCmdList["DAVESQUESTS"]) then
        DavesBags_RegisterMenuButton("DavesQuests", "Dave's Quests", "Interface\\Icons\\INV_Misc_Book_08", function()
            safeToggle("DavesQuests", "DAVESQUESTS")
        end, "Open quest tracker.")
    end

    -- 5. Dave's Mobile Frames
    if isLoaded("DavesMobileFrames") or (SlashCmdList and SlashCmdList["DAVESMOBILEFRAMES"]) then
        DavesBags_RegisterMenuButton("DavesMobileFrames", "Dave's Mobile Frames", 132147, function()
            safeToggle("DavesMobileFrames", "DAVESMOBILEFRAMES")
        end, "Reset movable frame anchors.")
    end

    -- 6. Dave's Mobile Menu (if installed)
    if isLoaded("DavesMobileMenu") or (SlashCmdList and SlashCmdList["DAVESMOBILEMENU"]) then
        DavesBags_RegisterMenuButton("DavesMobileMenu", "Dave's Mobile Menu", 134939, function()
            safeToggle("DavesMobileMenu", "DAVESMOBILEMENU")
        end, "Toggle on-screen dock launcher.")
    end

    -- 7. Dave's Wallet
    if isLoaded("DavesWallet") or (SlashCmdList and SlashCmdList["DAVESWALLET"]) then
        DavesBags_RegisterMenuButton("DavesWallet", "Dave's Wallet", 133784, function()
            safeToggle("DavesWallet", "DAVESWALLET")
        end, "Track session incoming and outgoing gold/silver/copper.")
    end

    -- 8. Dave's Aggro
    if isLoaded("DavesAggro") or (SlashCmdList and SlashCmdList["DAVESAGGRO"]) then
        DavesBags_RegisterMenuButton("DavesAggro", "Dave's Aggro", 132090, function()
            safeToggle("DavesAggro", "DAVESAGGRO")
        end, "Configure player & pet threat glow alerts.")
    end

    -- 9. Dave's Tackle Box
    if isLoaded("DavesTackleBox") or (SlashCmdList and SlashCmdList["DAVESTACKLEBOX"]) then
        DavesBags_RegisterMenuButton("DavesTackleBox", "Dave's Tackle Box", "Interface\\Icons\\Trade_Fishing", function()
            safeToggle("DavesTackleBox", "DAVESTACKLEBOX")
        end, "Open fishing log, spots, and pole swapper.")
    end
end

function SellAllJunk()
    local totalProfit = 0
    local soldCount = 0

    for bagID = 0, GetMaxBagIndex() do
        local numSlots = C_Container.GetContainerNumSlots(bagID)
        for slotID = 1, numSlots do
            local containerInfo = C_Container.GetContainerItemInfo(bagID, slotID)
            if containerInfo and not containerInfo.isLocked then
                if (containerInfo.quality == 0 or (Enum.ItemQuality and containerInfo.quality == Enum.ItemQuality.Poor)) then
                    local getItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
                    local itemPrice = (getItemInfo and select(11, getItemInfo(containerInfo.itemID))) or 0
                    if itemPrice > 0 then
                        C_Container.UseContainerItem(bagID, slotID)
                        totalProfit = totalProfit + (itemPrice * (containerInfo.stackCount or 1))
                        soldCount = soldCount + 1
                    end
                end
            end
        end
    end

    if soldCount > 0 and totalProfit > 0 then
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ff00[Dave's Bags]|r Sold " .. soldCount .. " junk items for " .. FormatMoneyString(totalProfit) .. ".")
    elseif soldCount == 0 then
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ff00[Dave's Bags]|r No grey items to sell.")
    end
end

-- =========================================================
-- Bank Snapshot Caching (Per-Character)
-- =========================================================
local function GetBankContainers()
    local containers = {}
    if Enum and Enum.BagIndex and Enum.BagIndex.CharacterBankTab_1 then
        local firstTab = Enum.BagIndex.CharacterBankTab_1
        local lastTab = Enum.BagIndex.CharacterBankTab_6 or (firstTab + 5)
        for bagID = firstTab, lastTab do
            table.insert(containers, bagID)
        end
        if #containers > 0 then
            return containers
        end
    end

    local bankContainer = (Enum and Enum.BagIndex and Enum.BagIndex.Bank) or BANK_CONTAINER or -1
    table.insert(containers, bankContainer)

    local firstBankBag = GetMaxBagIndex() + 1
    local numBankSlots = (Constants and Constants.InventoryConstants and Constants.InventoryConstants.NumBankBagSlots) or NUM_BANKBAGSLOTS or 7
    for bagID = firstBankBag, firstBankBag + numBankSlots - 1 do
        table.insert(containers, bagID)
    end
    return containers
end

local function GetCharacterKey()
    local name, realm = UnitName("player"), GetRealmName()
    return (name or "Unknown") .. "-" .. (realm or "Unknown")
end

local function GetCharacterBankData()
    DavesBagsDB = DavesBagsDB or {}
    DavesBagsDB.bankByChar = DavesBagsDB.bankByChar or {}
    local key = GetCharacterKey()
    if not DavesBagsDB.bankByChar[key] then
        DavesBagsDB.bankByChar[key] = {
            cache = {},
            totalSlots = 0,
            freeSlots = 0,
            lastUpdated = nil,
        }
    end
    return DavesBagsDB.bankByChar[key]
end

local function CacheBankItems()
    local cache = {}
    local total = 0
    local free = 0

    for _, bagID in ipairs(GetBankContainers()) do
        local numSlots = C_Container.GetContainerNumSlots(bagID)
        if numSlots and numSlots > 0 then
            local numFree = C_Container.GetContainerNumFreeSlots(bagID)
            free = free + (numFree or 0)

            for slotID = 1, numSlots do
                total = total + 1
                local info = C_Container.GetContainerItemInfo(bagID, slotID)
                local link = C_Container.GetContainerItemLink(bagID, slotID)

                if info then
                    local itemID = info.itemID
                    if not itemID and link then
                        itemID = tonumber(link:match("item:(%d+)"))
                    end
                    local isBound = info.isBound
                    if isBound == nil and ItemLocation and C_Item and C_Item.IsBound then
                        local loc = ItemLocation:CreateFromBagAndSlot(bagID, slotID)
                        if loc and C_Item.DoesItemExist(loc) then
                            isBound = C_Item.IsBound(loc)
                        end
                    end
                    table.insert(cache, {
                        bagID = bagID,
                        slotID = slotID,
                        link = link,
                        iconFileID = info.iconFileID,
                        stackCount = info.stackCount,
                        quality = info.quality,
                        itemID = itemID,
                        isBound = isBound,
                        hasItem = true
                    })
                else
                    table.insert(cache, {
                        bagID = bagID,
                        slotID = slotID,
                        hasItem = false
                    })
                end
            end
        end
    end

    local charBank = GetCharacterBankData()
    charBank.cache = cache
    charBank.totalSlots = total
    charBank.freeSlots = free
    charBank.lastUpdated = date("%m/%d/%y %H:%M")
end

-- =========================================================
-- Dave's Notes Item Exporter
-- =========================================================
local function ExportItemToDavesNotes(link, info)
    if type(DavesNotes_AddItemInfo) ~= "function" then
        DEFAULT_CHAT_FRAME:AddMessage("|cffff3333[Dave's Bags]|r Dave's Notes addon is not loaded.")
        return false
    end

    if not link or not info then return false end

    local getItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local itemName, _, itemQuality, itemLevel, reqLevel, itemType, itemSubType, _, equipSlot, _, sellPrice
    if getItemInfo then
        itemName, _, itemQuality, itemLevel, reqLevel, itemType, itemSubType, _, equipSlot, _, sellPrice = getItemInfo(link)
    end
    local titleText = itemName or "Item Note"

    local details = {}
    table.insert(details, "Item: " .. link)
    if info.stackCount and info.stackCount > 1 then
        table.insert(details, "Count: " .. info.stackCount)
    end
    if itemLevel and itemLevel > 1 then
        table.insert(details, "iLvl: " .. itemLevel)
    end
    if itemType then
        local typeStr = itemType
        if itemSubType and itemSubType ~= "" then
            typeStr = typeStr .. " (" .. itemSubType .. ")"
        end
        table.insert(details, "Type: " .. typeStr)
    end
    if sellPrice and sellPrice > 0 then
        table.insert(details, "Sell Price: " .. FormatMoneyString(sellPrice))
    end

    local contentText = table.concat(details, "\n")
    local action = DavesNotes_AddItemInfo(titleText, contentText)

    if action == "inserted" then
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ff00[Dave's Bags]|r Inserted " .. link .. " into active note.")
    else
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ff00[Dave's Bags]|r Created note for " .. link .. ".")
    end
    return true
end

-- =========================================================
-- Category Header Labels Pool
-- =========================================================
local categoryHeaders = {}

local function GetCategoryHeader(index)
    if not categoryHeaders[index] then
        local fs = bagContent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetTextColor(GOLD_TEXT_COLOR[1], GOLD_TEXT_COLOR[2], GOLD_TEXT_COLOR[3])
        fs:SetJustifyH("LEFT")
        categoryHeaders[index] = fs
    end
    return categoryHeaders[index]
end

-- =========================================================
-- Item Button Factory
-- =========================================================
local itemButtons = {}
local bagParents = {}

local function GetBagParent(bagID)
    bagID = bagID or 0
    if not bagParents[bagID] then
        local p = CreateFrame("Frame", nil, bagContent)
        p:SetAllPoints(bagContent)
        p:SetID(bagID)
        bagParents[bagID] = p
    end
    return bagParents[bagID]
end

local function CreateBagButton(index)
    local btn = CreateFrame("ItemButton", "DavesBagsItemSlot" .. index, GetBagParent(0), "ContainerFrameItemButtonTemplate")
    btn:SetSize(BUTTON_SIZE, BUTTON_SIZE)
    btn:SetFrameLevel(bagContent:GetFrameLevel() + 2)
    btn:EnableMouse(true)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    if not btn.SetBagID then
        btn.SetBagID = function(self, bagID)
            self.bagID = bagID
        end
    end
    if not btn.GetBagID then
        btn.GetBagID = function(self)
            return self.bagID or (self:GetParent() and self:GetParent():GetID()) or 0
        end
    end

    btn:HookScript("PreClick", function(self, button)
        if button == "RightButton" and (IsAltKeyDown() or IsControlKeyDown()) then
            local bagID = self:GetBagID()
            local slotID = self:GetID()
            local itemID = self._cachedInfo and self._cachedInfo.itemID
            local link = self._cachedLink
            local info = self._cachedInfo
            if not itemID and bagID and slotID and slotID > 0 then
                info = C_Container.GetContainerItemInfo(bagID, slotID)
                if info then
                    itemID = info.itemID
                    link = link or info.hyperlink or (C_Container.GetContainerItemLink and C_Container.GetContainerItemLink(bagID, slotID))
                end
            end
            if itemID and ShowItemCategoryMenu then
                ShowItemCategoryMenu(self, itemID, link, info)
                if not (InCombatLockdown and InCombatLockdown()) then
                    self._prevSlotID = slotID
                    self:SetID(0)
                end
                return
            end
        end

        if isShowingBank and not (BankFrame and BankFrame:IsShown()) then
            if not (InCombatLockdown and InCombatLockdown()) then
                self._prevSlotID = self:GetID()
                self:SetID(0)
            end
            return
        end
    end)

    btn:HookScript("OnClick", function(self, button)
        if self._prevSlotID and not (InCombatLockdown and InCombatLockdown()) then
            self:SetID(self._prevSlotID)
            self._prevSlotID = nil
        end
    end)

    btn:HookScript("OnEnter", function(self)
        if isShowingBank and not (BankFrame and BankFrame:IsShown()) and self._cachedLink then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink(self._cachedLink)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("<Bank Snapshot (Cached)>", 0.7, 0.7, 0.7)
            GameTooltip:Show()
        end
    end)

    if btn.NewItemTexture then btn.NewItemTexture:Hide() end
    if btn.flashAnim then btn.flashAnim:Stop() end
    if btn.newitemglowAnim then btn.newitemglowAnim:Stop() end
    if btn.BattlepayItemTexture then btn.BattlepayItemTexture:Hide() end

    return btn
end

-- =========================================================
-- Category Evaluation Order
-- =========================================================
local CATEGORY_ORDER = {
    "Soulbound Equipment",
    "Equipment (BoE)",
    "Consumables",
    "Trade Goods",
    "Quest",
    "Junk",
    "Miscellaneous",
    "Ammo (Normal Bags)",
    "Ammo / Quiver",
    "Reagent Bag",
    "Empty Slots"
}

-- =========================================================
-- Custom Categories Storage, Manager & Context Menu
-- =========================================================
local function EnsureCustomCategoryDB()
    DavesBagsDB = DavesBagsDB or {}
    DavesBagsDB.customCategories = DavesBagsDB.customCategories or {}
    DavesBagsDB.itemCategories = DavesBagsDB.itemCategories or {}
end

local function IsBuiltInCategory(name)
    local lower = string.lower(name or "")
    for _, cat in ipairs(CATEGORY_ORDER) do
        if string.lower(cat) == lower then return true end
    end
    return false
end

local function GetEffectiveCategoryOrder()
    EnsureCustomCategoryDB()
    local order = {}
    local seen = {}
    for _, cat in ipairs(DavesBagsDB.customCategories) do
        if cat and cat ~= "" and not seen[cat] then
            table.insert(order, cat)
            seen[cat] = true
        end
    end
    for _, cat in ipairs(CATEGORY_ORDER) do
        if not seen[cat] then
            table.insert(order, cat)
            seen[cat] = true
        end
    end
    return order
end

local RefreshCategoryManager

local function AddCustomCategory(rawName)
    EnsureCustomCategoryDB()
    local name = (rawName or ""):match("^%s*(.-)%s*$")
    if name == "" then return false, "Category name cannot be empty." end
    if IsBuiltInCategory(name) then return false, "That is already a built-in category." end
    local lower = string.lower(name)
    for _, existing in ipairs(DavesBagsDB.customCategories) do
        if string.lower(existing) == lower then
            return false, "Category '" .. existing .. "' already exists."
        end
    end
    table.insert(DavesBagsDB.customCategories, name)
    if RefreshCategoryManager then RefreshCategoryManager() end
    if UpdateBagGrid and BagFrame:IsShown() then UpdateBagGrid() end
    return true, name
end

local function DeleteCustomCategory(catName)
    EnsureCustomCategoryDB()
    for i, existing in ipairs(DavesBagsDB.customCategories) do
        if existing == catName then
            table.remove(DavesBagsDB.customCategories, i)
            break
        end
    end
    for itemID, assigned in pairs(DavesBagsDB.itemCategories) do
        if assigned == catName then
            DavesBagsDB.itemCategories[itemID] = nil
        end
    end
    if RefreshCategoryManager then RefreshCategoryManager() end
    if UpdateBagGrid and BagFrame:IsShown() then UpdateBagGrid() end
end

local function AssignItemToCategory(itemID, catName)
    if not itemID then return end
    EnsureCustomCategoryDB()
    DavesBagsDB.itemCategories[itemID] = catName
    if RefreshCategoryManager then RefreshCategoryManager() end
    if UpdateBagGrid and BagFrame:IsShown() then UpdateBagGrid() end
end

local pendingAssignItemID = nil

StaticPopupDialogs["DAVESBAGS_NEW_CATEGORY"] = {
    text = "Enter a name for the new custom category:",
    button1 = OKAY or "Create",
    button2 = CANCEL or "Cancel",
    hasEditBox = true,
    maxLetters = 32,
    OnShow = function(self)
        local editBox = self.editBox or _G[self:GetName() .. "EditBox"]
        if editBox then
            editBox:SetText("")
            editBox:SetFocus()
        end
    end,
    OnAccept = function(self)
        local editBox = self.editBox or _G[self:GetName() .. "EditBox"]
        local text = editBox and editBox:GetText() or ""
        local ok, result = AddCustomCategory(text)
        if ok then
            if pendingAssignItemID then
                AssignItemToCategory(pendingAssignItemID, result)
                DEFAULT_CHAT_FRAME:AddMessage("|cff00ccff[Dave's Bags]|r Created category |cffffd100" .. result .. "|r and assigned item.")
            else
                DEFAULT_CHAT_FRAME:AddMessage("|cff00ccff[Dave's Bags]|r Created category |cffffd100" .. result .. "|r.")
            end
        elseif result then
            DEFAULT_CHAT_FRAME:AddMessage("|cffff4444[Dave's Bags]|r " .. result)
        end
        pendingAssignItemID = nil
    end,
    OnCancel = function()
        pendingAssignItemID = nil
    end,
    EditBoxOnEnterPressed = function(self)
        local parent = self:GetParent()
        local btn1 = (parent and parent.button1) or (parent and _G[parent:GetName() .. "Button1"])
        if btn1 and btn1:IsEnabled() then btn1:Click() end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

-- Compact Ctrl+Right-Click Item Category Assignment Menu
local itemCatMenu = CreateFrame("Frame", "DavesBagsItemCategoryMenu", UIParent)
itemCatMenu:SetSize(210, 60)
itemCatMenu:SetFrameStrata("FULLSCREEN_DIALOG")
itemCatMenu:SetToplevel(true)
itemCatMenu:SetFrameLevel(260)
itemCatMenu:SetClampedToScreen(true)
itemCatMenu:EnableMouse(true)
itemCatMenu.solidBg = itemCatMenu:CreateTexture(nil, "BACKGROUND", nil, -8)
setTextureColor(itemCatMenu.solidBg, 0.98, 0.95, 0.86, 1.0)
itemCatMenu.solidBg:SetAllPoints(itemCatMenu)
createBorder(itemCatMenu, WINDOW_BORDER_COLOR, 2)
itemCatMenu:Hide()

itemCatMenu.headerText = itemCatMenu:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
itemCatMenu.headerText:SetPoint("TOPLEFT", itemCatMenu, "TOPLEFT", 8, -7)
itemCatMenu.headerText:SetPoint("TOPRIGHT", itemCatMenu, "TOPRIGHT", -8, -7)
itemCatMenu.headerText:SetJustifyH("LEFT")
itemCatMenu.headerText:SetWordWrap(false)
itemCatMenu.headerText:SetTextColor(0.35, 0.22, 0.06)

local itemCatMenuRows = {}

HideItemCategoryMenu = function()
    if itemCatMenu then itemCatMenu:Hide() end
end

local function GetItemCatMenuRow(index)
    if not itemCatMenuRows[index] then
        local btn = CreateFrame("Button", nil, itemCatMenu)
        btn:SetSize(198, 20)
        btn.highlight = btn:CreateTexture(nil, "HIGHLIGHT")
        setTextureColor(btn.highlight, 0.85, 0.70, 0.40, 0.4)
        btn.highlight:SetAllPoints(btn)
        btn.text = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        btn.text:SetPoint("LEFT", btn, "LEFT", 6, 0)
        btn.text:SetPoint("RIGHT", btn, "RIGHT", -6, 0)
        btn.text:SetJustifyH("LEFT")
        btn.text:SetWordWrap(false)
        btn.text:SetTextColor(0.12, 0.09, 0.05)
        itemCatMenuRows[index] = btn
    end
    return itemCatMenuRows[index]
end

ShowItemCategoryMenu = function(anchor, itemID, itemLink, itemInfo)
    EnsureCustomCategoryDB()
    bagActionsMenu:Hide()

    local getItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local itemName = (getItemInfo and getItemInfo(itemLink or itemID)) or ("Item #" .. tostring(itemID))
    itemCatMenu.headerText:SetText(itemName)

    local currentCat = DavesBagsDB.itemCategories[itemID]
    local rowIndex = 0
    local y = -24

    local function AddRow(label, onClick)
        rowIndex = rowIndex + 1
        local btn = GetItemCatMenuRow(rowIndex)
        btn:ClearAllPoints()
        btn:SetPoint("TOPLEFT", itemCatMenu, "TOPLEFT", 6, y)
        btn.text:SetText(label)
        btn:SetScript("OnClick", function()
            itemCatMenu:Hide()
            if onClick then onClick() end
        end)
        btn:Show()
        y = y - 21
    end

    for _, catName in ipairs(DavesBagsDB.customCategories) do
        local prefix = (currentCat == catName) and "|cff008800[x]|r " or "|cff888888[ ]|r "
        AddRow(prefix .. catName, function()
            AssignItemToCategory(itemID, catName)
        end)
    end

    AddRow("|cff0055aa+ New Category...|r", function()
        pendingAssignItemID = itemID
        StaticPopup_Show("DAVESBAGS_NEW_CATEGORY")
    end)

    if currentCat then
        AddRow("|cffaa2222• Reset Category to Default|r", function()
            AssignItemToCategory(itemID, nil)
        end)
    end

    AddRow("|cff007744• Set Farming Goal...|r", function()
        if PromptSetFarmingGoal then
            PromptSetFarmingGoal(itemID, itemLink)
        end
    end)

    -- Pin / Unpin from HUD Bar
    local isPinned = false
    if DavesBagsDB and DavesBagsDB.widget and DavesBagsDB.widget.pinned then
        for _, pid in ipairs(DavesBagsDB.widget.pinned) do
            if pid == itemID then isPinned = true; break end
        end
    end
    if isPinned then
        AddRow("|cff886600• Unpin from HUD Bar|r", function()
            if DavesBagsDB and DavesBagsDB.widget and DavesBagsDB.widget.pinned then
                for i, pid in ipairs(DavesBagsDB.widget.pinned) do
                    if pid == itemID then
                        table.remove(DavesBagsDB.widget.pinned, i)
                        break
                    end
                end
                if UpdateBagWidget then UpdateBagWidget() end
            end
        end)
    else
        AddRow("|cff555500• Pin to HUD Bar|r", function()
            DavesBagsDB = DavesBagsDB or {}
            DavesBagsDB.widget = DavesBagsDB.widget or {}
            DavesBagsDB.widget.pinned = DavesBagsDB.widget.pinned or {}
            table.insert(DavesBagsDB.widget.pinned, itemID)
            if UpdateBagWidget then UpdateBagWidget() end
        end)
    end

    -- Send to Dave's Notes (if installed)
    if type(DavesNotes_AddItemInfo) == "function" and itemLink then
        AddRow("|cff663399• Send to Dave's Notes|r", function()
            ExportItemToDavesNotes(itemLink, itemInfo or { stackCount = 1 })
        end)
    end

    for i = rowIndex + 1, #itemCatMenuRows do
        itemCatMenuRows[i]:Hide()
    end

    itemCatMenu:SetHeight(math.abs(y) + 6)
    itemCatMenu:ClearAllPoints()
    itemCatMenu:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 4, 0)
    itemCatMenu:Show()
    itemCatMenu:Raise()
end

-- Custom Categories Manager Window
local catManagerFrame = nil
local catManagerRows = {}

RefreshCategoryManager = function()
    if not catManagerFrame or not catManagerFrame:IsShown() then return end
    EnsureCustomCategoryDB()

    local counts = {}
    for _, assigned in pairs(DavesBagsDB.itemCategories) do
        counts[assigned] = (counts[assigned] or 0) + 1
    end

    local cats = DavesBagsDB.customCategories
    local y = -4
    for i, catName in ipairs(cats) do
        local row = catManagerRows[i]
        if not row then
            row = CreateFrame("Frame", nil, catManagerFrame.listContent)
            row:SetSize(236, 24)
            row.bg = row:CreateTexture(nil, "BACKGROUND")
            setTextureColor(row.bg, 1, 1, 1, 0.05)
            row.bg:SetAllPoints(row)

            row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.label:SetPoint("LEFT", row, "LEFT", 6, 0)
            row.label:SetPoint("RIGHT", row, "RIGHT", -32, 0)
            row.label:SetJustifyH("LEFT")
            row.label:SetWordWrap(false)

            row.delBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
            row.delBtn:SetSize(24, 20)
            row.delBtn:SetPoint("RIGHT", row, "RIGHT", -2, 0)
            row.delBtn:SetText("X")
            catManagerRows[i] = row
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", catManagerFrame.listContent, "TOPLEFT", 0, y)
        local n = counts[catName] or 0
        row.label:SetText(string.format("|cffffd100%s|r |cffaaaaaa(%d %s)|r", catName, n, n == 1 and "item" or "items"))
        row.delBtn:SetScript("OnClick", function()
            DeleteCustomCategory(catName)
        end)
        row:Show()
        y = y - 27
    end

    for i = #cats + 1, #catManagerRows do
        catManagerRows[i]:Hide()
    end

    if #cats == 0 then
        catManagerFrame.emptyText:Show()
    else
        catManagerFrame.emptyText:Hide()
    end
    catManagerFrame.listContent:SetHeight(math.max(1, math.abs(y) + 4))
end

ToggleCategoryManager = function()
    EnsureCustomCategoryDB()
    if not catManagerFrame then
        local f = CreateFrame("Frame", "DavesBagsCategoryManager", UIParent)
        f:SetSize(280, 300)
        f:SetPoint("CENTER", UIParent, "CENTER", 140, 20)
        f:SetFrameStrata("DIALOG")
        f:SetToplevel(true)
        f:SetMovable(true)
        f:EnableMouse(true)
        f:SetClampedToScreen(true)
        applyWindowBackground(f)
        createBorder(f, WINDOW_BORDER_COLOR, 3)
        registerEscapeFrame("DavesBagsCategoryManager")

        local h = CreateFrame("Frame", nil, f)
        h:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -4)
        h:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -4)
        h:SetHeight(30)
        applyWindowBackground(h)
        createBorder(h, WINDOW_BORDER_COLOR, 2)
        h:EnableMouse(true)
        h:RegisterForDrag("LeftButton")
        h:SetScript("OnDragStart", function() f:Raise(); f:StartMoving() end)
        h:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)

        local hTitle = h:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        hTitle:SetPoint("LEFT", h, "LEFT", 10, 0)
        hTitle:SetText("Custom Categories")
        hTitle:SetTextColor(GOLD_TEXT_COLOR[1], GOLD_TEXT_COLOR[2], GOLD_TEXT_COLOR[3])

        local hClose = CreateFrame("Button", nil, h, "UIPanelCloseButton")
        hClose:SetPoint("RIGHT", h, "RIGHT", -2, 0)
        hClose:SetScript("OnClick", function() f:Hide() end)

        local inputBox = CreateFrame("EditBox", "DavesBagsCategoryInput", f, "InputBoxTemplate")
        inputBox:SetSize(176, 22)
        inputBox:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -44)
        inputBox:SetAutoFocus(false)
        inputBox:SetMaxLetters(32)

        local addBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        addBtn:SetSize(64, 22)
        addBtn:SetPoint("LEFT", inputBox, "RIGHT", 8, 0)
        addBtn:SetText("Add")

        local function SubmitNewCat()
            local ok, result = AddCustomCategory(inputBox:GetText())
            if ok then
                inputBox:SetText("")
                inputBox:ClearFocus()
            elseif result then
                DEFAULT_CHAT_FRAME:AddMessage("|cffff4444[Dave's Bags]|r " .. result)
            end
        end
        addBtn:SetScript("OnClick", SubmitNewCat)
        inputBox:SetScript("OnEnterPressed", SubmitNewCat)
        inputBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

        local scroll = CreateFrame("ScrollFrame", nil, f)
        scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -76)
        scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 34)
        scroll:EnableMouseWheel(true)

        local content = CreateFrame("Frame", nil, scroll)
        content:SetSize(240, 1)
        scroll:SetScrollChild(content)
        scroll:SetScript("OnMouseWheel", function(self, delta)
            local maxY = math.max(0, content:GetHeight() - self:GetHeight())
            local nextY = math.max(0, math.min(maxY, self:GetVerticalScroll() - delta * 26))
            self:SetVerticalScroll(nextY)
        end)
        f.listContent = content

        local emptyText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        emptyText:SetPoint("CENTER", scroll, "CENTER", 0, 10)
        emptyText:SetTextColor(0.7, 0.7, 0.7)
        emptyText:SetText("No custom categories yet.\nType a name above and click Add.")
        f.emptyText = emptyText

        local tip = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tip:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 12, 10)
        tip:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 10)
        tip:SetTextColor(MUTED_GOLD_COLOR[1], MUTED_GOLD_COLOR[2], MUTED_GOLD_COLOR[3])
        tip:SetText("Tip: Alt+Right-Click any item to assign it.")

        catManagerFrame = f
        f:Hide()
    end

    if catManagerFrame:IsShown() then
        catManagerFrame:Hide()
    else
        catManagerFrame:Show()
        catManagerFrame:Raise()
        RefreshCategoryManager()
    end
end

local function CategorizeItem(info)
    -- Keep all Quiver / Ammo Pouch slots (filled AND empty) in their own dedicated section
    if info and info.isAmmoBag then
        return "Ammo / Quiver"
    end
    -- Keep all Reagent / Specialty Profession Bag slots (filled AND empty) in their own dedicated section
    if info and info.isReagentBag then
        return "Reagent Bag"
    end
    if not info or not info.hasItem then
        return "Empty Slots"
    end
    if not info.itemID and not info.link then
        return "Empty Slots"
    end

    -- Check user-assigned Custom Category first
    if info.itemID and DavesBagsDB and DavesBagsDB.itemCategories then
        local customCat = DavesBagsDB.itemCategories[info.itemID]
        if customCat then
            return customCat
        end
    end

    local itemIdentifier = info.itemID or info.link

    -- 1) Check Junk (Poor quality)
    local quality = info.quality
    if quality == nil and itemIdentifier then
        local getItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
        if getItemInfo then
            quality = select(3, getItemInfo(itemIdentifier))
        end
    end
    if quality and (quality == 0 or (Enum.ItemQuality and quality == Enum.ItemQuality.Poor)) then
        return "Junk"
    end

    -- 2) Check Quest items (from quest flag or quest ID)
    if info.isQuestItem then
        return "Quest"
    end

    local itemClassID, itemType

    -- Primary: instant client-side lookup
    if C_Item and C_Item.GetItemInfoInstant then
        local _, it, _, _, _, clID = C_Item.GetItemInfoInstant(itemIdentifier)
        itemClassID = clID
        itemType = it
    elseif GetItemInfoInstant then
        local _, it, _, _, _, clID = GetItemInfoInstant(itemIdentifier)
        itemClassID = clID
        itemType = it
    end

    -- Fallback: standard item info if instant lookup didn't yield classID
    if itemClassID == nil then
        local getItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
        if getItemInfo then
            local _, _, _, _, _, it, _, _, _, _, _, clID = getItemInfo(itemIdentifier)
            if clID ~= nil then
                itemClassID = clID
                itemType = itemType or it
            end
        end
    end

    -- Strict numeric class matching (Blizzard Standard IDs)
    if itemClassID ~= nil then
        -- Class 2 = Weapon, Class 4 = Armor (Equipment)
        if itemClassID == 2 or itemClassID == 4 then
            return info.isBound and "Soulbound Equipment" or "Equipment (BoE)"
        -- Class 0 = Consumables (Potions, Flasks, Food, Bandages)
        elseif itemClassID == 0 then
            return "Consumables"
        -- Class 7 = Trade Goods, 5 = Reagents, 9 = Recipes, 3 = Gems, 8 = Item Enhancements, 19 = Profession
        elseif itemClassID == 7 or itemClassID == 5 or itemClassID == 9 or itemClassID == 3 or itemClassID == 8 or itemClassID == 19 then
            return "Trade Goods"
        -- Class 6 = Projectile (Arrows / Bullets in regular bags)
        elseif itemClassID == 6 then
            return "Ammo (Normal Bags)"
        -- Class 12 = Quest items
        elseif itemClassID == 12 then
            return "Quest"
        end
    end

    -- Secondary fallback by localized itemType string if numeric classID was unavailable
    if itemType then
        if itemType == "Armor" or itemType == "Weapon" then
            return info.isBound and "Soulbound Equipment" or "Equipment (BoE)"
        elseif itemType == "Consumable" then
            return "Consumables"
        elseif itemType == "Tradeskill" or itemType == "Trade Goods" or itemType == "Recipe" or itemType == "Gem" or itemType == "Item Enhancement" or itemType == "Profession" or itemType == "Reagent" then
            return "Trade Goods"
        elseif itemType == "Projectile" then
            return "Ammo (Normal Bags)"
        elseif itemType == "Quest" then
            return "Quest"
        end
    end

    return "Miscellaneous"
end

-- =========================================================
-- Grid Update & Layout
-- =========================================================
function UpdateBagGrid()
    local totalSlots = 0
    local freeSlots = 0
    local rawSlots = {}

    if not isShowingBank then
        title:SetText(isCategoryView and "Dave's Bags" or "Dave's Bags (Slot View)")
        local reagentBagID = (NUM_TOTAL_EQUIPPED_BAG_SLOTS and NUM_TOTAL_EQUIPPED_BAG_SLOTS >= 5 and Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag) or nil
        for bagID = 0, GetMaxBagIndex() do
            local numSlots = C_Container.GetContainerNumSlots(bagID)
            local numFree, bagType = C_Container.GetContainerNumFreeSlots(bagID)
            local isAmmoBag = (bagType == 1 or bagType == 2)
            local isReagentBag = (reagentBagID ~= nil and bagID == reagentBagID) or (bagType ~= nil and bagType >= 8)
            freeSlots = freeSlots + (numFree or 0)

            for slotID = 1, numSlots do
                totalSlots = totalSlots + 1
                local info = C_Container.GetContainerItemInfo(bagID, slotID)
                local link = info and (info.hyperlink or (C_Container.GetContainerItemLink and C_Container.GetContainerItemLink(bagID, slotID)) or (GetContainerItemLink and GetContainerItemLink(bagID, slotID)))
                local itemID = info and info.itemID
                if not itemID and link then
                    itemID = tonumber(link:match("item:(%d+)"))
                end

                local questInfo = C_Container.GetContainerItemQuestInfo and C_Container.GetContainerItemQuestInfo(bagID, slotID)
                local isQuestItem = questInfo and (questInfo.isQuestItem or (questInfo.questID and questInfo.questID > 0))

                local isBound = info and info.isBound
                if info and isBound == nil and ItemLocation and C_Item and C_Item.IsBound then
                    local loc = ItemLocation:CreateFromBagAndSlot(bagID, slotID)
                    if loc and C_Item.DoesItemExist(loc) then
                        isBound = C_Item.IsBound(loc)
                    end
                end

                table.insert(rawSlots, {
                    bagID = bagID,
                    slotID = slotID,
                    hasItem = (info ~= nil),
                    iconFileID = info and info.iconFileID,
                    stackCount = info and info.stackCount,
                    quality = info and info.quality,
                    isLocked = info and info.isLocked,
                    itemID = itemID,
                    link = link,
                    isQuestItem = isQuestItem,
                    isBound = isBound,
                    isAmmoBag = isAmmoBag,
                    isReagentBag = isReagentBag
                })
            end
        end
        slotCountLabel:SetText(string.format("%d / %d slots free", freeSlots, totalSlots))
    else
        local charBank = GetCharacterBankData()
        local updatedText = charBank.lastUpdated and (" (" .. charBank.lastUpdated .. ")") or ""
        title:SetText("Dave's Bank" .. updatedText)

        local cache = charBank.cache or {}
        totalSlots = #cache
        freeSlots = charBank.freeSlots or 0
        rawSlots = cache

        if totalSlots == 0 then
            slotCountLabel:SetText("No bank cache yet. Visit a banker.")
        else
            slotCountLabel:SetText(string.format("%d / %d slots free", freeSlots, totalSlots))
        end
    end

    for i = #itemButtons + 1, totalSlots do
        itemButtons[i] = CreateBagButton(i)
    end

    for _, fs in ipairs(categoryHeaders) do
        fs:Hide()
    end

    local frameWidth = BagFrame:GetWidth()
    if not frameWidth or frameWidth < 360 then
        frameWidth = (DavesBagsDB and DavesBagsDB.width) or 450
        BagFrame:SetWidth(frameWidth)
    end
    local availWidth = math.max(320, frameWidth - ((PADDING - 2) * 2))
    bagContent:SetWidth(availWidth)

    local buttonIndex = 1
    local contentHeight = 1

    if not isCategoryView then
        local filledSlots = {}
        local emptySlots = {}

        for _, item in ipairs(rawSlots) do
            if item.hasItem then
                table.insert(filledSlots, item)
            else
                table.insert(emptySlots, item)
            end
        end

        local orderedSlots = {}
        for _, item in ipairs(filledSlots) do table.insert(orderedSlots, item) end
        for _, item in ipairs(emptySlots) do table.insert(orderedSlots, item) end

        local slotCols = math.max(4, math.floor((availWidth + BUTTON_SPACING) / (BUTTON_SIZE + BUTTON_SPACING)))
        local rows = math.max(1, math.ceil(totalSlots / slotCols))
        contentHeight = (rows * BUTTON_SIZE) + ((rows - 1) * BUTTON_SPACING) + 6

        for i = 1, totalSlots do
            local item = orderedSlots[i]
            local btn = itemButtons[i]
            local bagID = item.bagID or 0
            if not (InCombatLockdown and InCombatLockdown()) then
                local targetParent = GetBagParent(bagID)
                if btn:GetParent() ~= targetParent then
                    btn:SetParent(targetParent)
                end
                btn:SetID(item.slotID or 0)
            end
            if btn.SetBagID then
                btn:SetBagID(bagID)
            else
                btn.bagID = bagID
            end

            btn._cachedLink = item.link
            btn._cachedInfo = item

            local col = (i - 1) % slotCols
            local row = math.floor((i - 1) / slotCols)
            local x = 2 + (col * (BUTTON_SIZE + BUTTON_SPACING))
            local y = -2 - (row * (BUTTON_SIZE + BUTTON_SPACING))

            btn:ClearAllPoints()
            btn:SetPoint("TOPLEFT", bagContent, "TOPLEFT", x, y)

            if item.hasItem then
                SetItemButtonTexture(btn, item.iconFileID)
                SetItemButtonCount(btn, item.stackCount)
                SetItemButtonDesaturated(btn, item.isLocked)

                if item.quality and item.quality > 1 and btn.IconBorder then
                    local r, g, b = 1, 1, 1
                    if C_Item and C_Item.GetItemQualityColor then
                        r, g, b = C_Item.GetItemQualityColor(item.quality)
                    elseif GetItemQualityColor then
                        r, g, b = GetItemQualityColor(item.quality)
                    end
                    btn.IconBorder:SetVertexColor(r, g, b, 1)
                    btn.IconBorder:Show()
                elseif btn.IconBorder then
                    btn.IconBorder:Hide()
                end
            else
                SetItemButtonTexture(btn, nil)
                SetItemButtonCount(btn, 0)
                if btn.IconBorder then btn.IconBorder:Hide() end
            end

            if btn.NewItemTexture then btn.NewItemTexture:Hide() end
            if btn.flashAnim and btn.flashAnim:IsPlaying() then btn.flashAnim:Stop() end
            if btn.newitemglowAnim and btn.newitemglowAnim:IsPlaying() then btn.newitemglowAnim:Stop() end
            if btn.BattlepayItemTexture then btn.BattlepayItemTexture:Hide() end

            btn:Show()
        end
    else
        local activeOrder = GetEffectiveCategoryOrder()
        local groups = {}
        for _, cat in ipairs(activeOrder) do groups[cat] = {} end

        for _, item in ipairs(rawSlots) do
            local cat = CategorizeItem(item) or "Miscellaneous"
            if not groups[cat] then
                cat = "Miscellaneous"
            end
            table.insert(groups[cat], item)
        end

        -- Sort Ammo / Quiver and Reagent Bag so filled stacks appear before empty slots
        for _, specialCat in ipairs({ "Ammo / Quiver", "Reagent Bag" }) do
            if groups[specialCat] and #groups[specialCat] > 1 then
                table.sort(groups[specialCat], function(a, b)
                    if a.hasItem ~= b.hasItem then
                        return a.hasItem
                    end
                    return (a.slotID or 0) < (b.slotID or 0)
                end)
            end
        end

        -- 2-Column Balanced Category Layout (adapts automatically to resized width!)
        local COL_GAP = 14
        local colWidth = math.floor((availWidth - COL_GAP - 4) / 2)
        local slotsPerCol = math.max(3, math.floor((colWidth + BUTTON_SPACING) / (BUTTON_SIZE + BUTTON_SPACING)))
        local colX = { 2, 2 + colWidth + COL_GAP }
        local colY = { 2, 2 }
        local headerIdx = 1

        for _, catName in ipairs(activeOrder) do
            local itemsInCat = groups[catName]
            if #itemsInCat > 0 then
                local colIdx = (colY[1] <= colY[2]) and 1 or 2
                local baseX = colX[colIdx]
                local curY = colY[colIdx]

                local catLabel = GetCategoryHeader(headerIdx)
                headerIdx = headerIdx + 1
                catLabel:ClearAllPoints()
                catLabel:SetPoint("TOPLEFT", bagContent, "TOPLEFT", baseX + 2, -curY)
                catLabel:SetWidth(colWidth - 4)
                catLabel:SetWordWrap(false)
                catLabel:SetText(string.format("%s (%d)", catName, #itemsInCat))
                catLabel:Show()

                curY = curY + SECTION_HEADER_HEIGHT

                for idx, item in ipairs(itemsInCat) do
                    local btn = itemButtons[buttonIndex]
                    local bagID = item.bagID or 0
                    if not (InCombatLockdown and InCombatLockdown()) then
                        local targetParent = GetBagParent(bagID)
                        if btn:GetParent() ~= targetParent then
                            btn:SetParent(targetParent)
                        end
                        btn:SetID(item.slotID or 0)
                    end
                    if btn.SetBagID then
                        btn:SetBagID(bagID)
                    else
                        btn.bagID = bagID
                    end

                    btn._cachedLink = item.link
                    btn._cachedInfo = item

                    local col = (idx - 1) % slotsPerCol
                    local row = math.floor((idx - 1) / slotsPerCol)
                    local x = baseX + (col * (BUTTON_SIZE + BUTTON_SPACING))
                    local y = -curY - (row * (BUTTON_SIZE + BUTTON_SPACING))

                    btn:ClearAllPoints()
                    btn:SetPoint("TOPLEFT", bagContent, "TOPLEFT", x, y)

                    if item.hasItem then
                        SetItemButtonTexture(btn, item.iconFileID)
                        SetItemButtonCount(btn, item.stackCount)
                        SetItemButtonDesaturated(btn, item.isLocked)

                        if item.quality and item.quality > 1 and btn.IconBorder then
                            local r, g, b = 1, 1, 1
                            if C_Item and C_Item.GetItemQualityColor then
                                r, g, b = C_Item.GetItemQualityColor(item.quality)
                            elseif GetItemQualityColor then
                                r, g, b = GetItemQualityColor(item.quality)
                            end
                            btn.IconBorder:SetVertexColor(r, g, b, 1)
                            btn.IconBorder:Show()
                        elseif btn.IconBorder then
                            btn.IconBorder:Hide()
                        end
                    else
                        SetItemButtonTexture(btn, nil)
                        SetItemButtonCount(btn, 0)
                        if btn.IconBorder then btn.IconBorder:Hide() end
                    end

                    if btn.NewItemTexture then btn.NewItemTexture:Hide() end
                    if btn.flashAnim and btn.flashAnim:IsPlaying() then btn.flashAnim:Stop() end
                    if btn.newitemglowAnim and btn.newitemglowAnim:IsPlaying() then btn.newitemglowAnim:Stop() end
                    if btn.BattlepayItemTexture then btn.BattlepayItemTexture:Hide() end

                    btn:Show()
                    buttonIndex = buttonIndex + 1
                end

                local catRows = math.ceil(#itemsInCat / slotsPerCol)
                colY[colIdx] = curY + (catRows * BUTTON_SIZE) + ((catRows - 1) * BUTTON_SPACING) + 10
            end
        end

        contentHeight = math.max(colY[1], colY[2]) + 4
    end

    bagContent:SetHeight(math.max(1, contentHeight))

    -- Auto-fit initial height until the user manually resizes
    if not BagFrame._isResizing then
        local desiredW = (DavesBagsDB and DavesBagsDB.width) or 450
        local desiredH = (DavesBagsDB and DavesBagsDB.height) or math.max(280, math.min(600, contentHeight + HEADER_HEIGHT + FOOTER_HEIGHT + 24))
        BagFrame:SetSize(desiredW, desiredH)
    end

    local maxScroll = math.max(0, bagContent:GetHeight() - bagScroll:GetHeight())
    if bagScroll:GetVerticalScroll() > maxScroll then
        bagScroll:SetVerticalScroll(maxScroll)
    end

    for i = totalSlots + 1, #itemButtons do
        itemButtons[i]:Hide()
    end

    UpdateMoneyDisplay()
end

-- =========================================================
-- Event Handling (General, Merchant, Bank, Money)
-- =========================================================
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("BAG_UPDATE")
eventFrame:RegisterEvent("BAG_UPDATE_DELAYED")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_MONEY")
eventFrame:RegisterEvent("MERCHANT_SHOW")
eventFrame:RegisterEvent("MERCHANT_CLOSED")
eventFrame:RegisterEvent("BANKFRAME_OPENED")
eventFrame:RegisterEvent("BANKFRAME_CLOSED")
eventFrame:RegisterEvent("PLAYERBANKSLOTS_CHANGED")
eventFrame:RegisterEvent("UNIT_INVENTORY_CHANGED")
eventFrame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")

local isBankOpen = false

eventFrame:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        local loadedAddon = ...
        if loadedAddon == addonName then
            DavesBagsDB = DavesBagsDB or {}
            DavesBagsDB.bankByChar = DavesBagsDB.bankByChar or {}
            if DavesBagsDB.isCategoryView ~= nil then
                isCategoryView = DavesBagsDB.isCategoryView
            else
                isCategoryView = true
                DavesBagsDB.isCategoryView = true
            end
            if DavesBagsDB.pos and DavesBagsDB.pos.point then
                BagFrame:ClearAllPoints()
                BagFrame:SetPoint(
                    DavesBagsDB.pos.point,
                    UIParent,
                    DavesBagsDB.pos.relPoint or "CENTER",
                    DavesBagsDB.pos.x or 0,
                    DavesBagsDB.pos.y or 0
                )
            end
            if ApplyBagBackgroundOpacity then
                ApplyBagBackgroundOpacity(DavesBagsDB.bgOpacity ~= nil and DavesBagsDB.bgOpacity or 1.0)
            end
        end
    end
    if event == "PLAYER_ENTERING_WORLD" or event == "ADDON_LOADED" then
        RegisterDefaultFooterAddons()
        if BagFrame and BagFrame.UpdateFooterMenu then
            BagFrame:UpdateFooterMenu()
        end
        UpdateMoneyDisplay()
        UpdateBagActionsMenu()
        if UpdateBagWidget then UpdateBagWidget() end
        if UpdateFarmingGoals then UpdateFarmingGoals(true) end

    elseif event == "PLAYER_MONEY" then
        UpdateMoneyDisplay()

    elseif event == "BANKFRAME_OPENED" then
        isBankOpen = true
        CacheBankItems()
        if not BagFrame:IsShown() then
            UpdateBagGrid()
            BagFrame:Show()
            BagFrame:Raise()
        elseif isShowingBank then
            UpdateBagGrid()
        end
        UpdateBagActionsMenu()
        if UpdateFarmingGoals then UpdateFarmingGoals(false) end

    elseif event == "PLAYERBANKSLOTS_CHANGED" then
        if isBankOpen then
            CacheBankItems()
            if isShowingBank and BagFrame:IsShown() then
                UpdateBagGrid()
            end
            if UpdateFarmingGoals then UpdateFarmingGoals(false) end
        end

    elseif event == "BANKFRAME_CLOSED" then
        if isBankOpen then
            CacheBankItems()
        end
        isBankOpen = false

        if BagFrame:IsShown() and not (MerchantFrame and MerchantFrame:IsShown()) then
            isShowingBank = false
            BagFrame:Hide()
        end
        UpdateBagActionsMenu()

    elseif event == "BAG_UPDATE_DELAYED" or event == "UNIT_INVENTORY_CHANGED" or event == "PLAYER_EQUIPMENT_CHANGED" then
        if isBankOpen and event == "BAG_UPDATE_DELAYED" then
            CacheBankItems()
        end
        if BagFrame:IsShown() and event == "BAG_UPDATE_DELAYED" then
            UpdateBagGrid()
        end
        if UpdateBagSlotsDrawer then UpdateBagSlotsDrawer() end
        if UpdateBagWidget then UpdateBagWidget() end
        if UpdateFarmingGoals then UpdateFarmingGoals(false) end

    elseif event == "MERCHANT_SHOW" then
        if not BagFrame:IsShown() then
            isShowingBank = false
            UpdateBagGrid()
            BagFrame:Show()
            BagFrame:Raise()
        end
        UpdateBagActionsMenu()

    elseif event == "MERCHANT_CLOSED" then
        UpdateBagActionsMenu()

    elseif BagFrame:IsShown() then
        UpdateBagGrid()
    end
end)

-- =========================================================
-- Toggle Logic & Instant Zero-Flicker Suppression Hooks
-- =========================================================
local function SuppressFrame(frame)
    if not frame or frame._davesBagsHooked then return end
    frame._davesBagsHooked = true

    frame:HookScript("OnShow", function(self)
        if not InCombatLockdown() then
            self:Hide()
        else
            self:SetAlpha(0)
        end
    end)

    if frame:IsShown() and not InCombatLockdown() then
        frame:Hide()
    end
end

local function InitializeBagSuppression()
    if ContainerFrameCombinedBags then
        SuppressFrame(ContainerFrameCombinedBags)
    end

    if NUM_CONTAINER_FRAMES then
        for i = 1, NUM_CONTAINER_FRAMES do
            local f = _G["ContainerFrame" .. i]
            if f then
                SuppressFrame(f)
            end
        end
    end
end

local lastToggleTime = 0

local function ToggleUnifiedBag()
    local now = GetTime and GetTime() or 0
    if now > 0 and (now - lastToggleTime) < 0.05 then
        return
    end
    lastToggleTime = now

    if BagFrame:IsShown() then
        BagFrame:Hide()
    else
        isShowingBank = false
        UpdateBagActionsMenu()
        UpdateBagGrid()
        if BagFrame and BagFrame.UpdateFooterMenu then
            BagFrame:UpdateFooterMenu()
        end
        BagFrame:Show()
        BagFrame:Raise()
    end
end

local function HandleSlashCommands(msg)
    msg = (msg or ""):match("^%s*(.-)%s*$"):lower()
    if msg == "category" or msg == "categories" or msg == "cat" then
        isCategoryView = true
        DavesBagsDB.isCategoryView = true
        if not BagFrame:IsShown() then
            ToggleUnifiedBag()
        else
            UpdateBagGrid()
            UpdateBagActionsMenu()
        end
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ccff[Dave's Bags]|r Switched to Category View.")
    elseif msg == "slot" or msg == "slots" then
        isCategoryView = false
        DavesBagsDB.isCategoryView = false
        if not BagFrame:IsShown() then
            ToggleUnifiedBag()
        else
            UpdateBagGrid()
            UpdateBagActionsMenu()
        end
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ccff[Dave's Bags]|r Switched to Slot View.")
    elseif msg == "reset" then
        isCategoryView = true
        DavesBagsDB.isCategoryView = true
        if not BagFrame:IsShown() then
            ToggleUnifiedBag()
        else
            UpdateBagGrid()
            UpdateBagActionsMenu()
        end
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ccff[Dave's Bags]|r Reset to Category View.")
    elseif msg == "widget" then
        if ToggleBagWidget then ToggleBagWidget() end
    elseif msg == "goals" or msg == "goal" or msg == "farm" then
        if ToggleFarmingGoalsWindow then ToggleFarmingGoalsWindow() end
    elseif msg == "ammo" then
        if ToggleHudAmmo then ToggleHudAmmo() end
    elseif msg == "widget reset" then
        DavesBagsDB.widget = DavesBagsDB.widget or {}
        DavesBagsDB.widget.show = true
        DavesBagsDB.widget.point = "CENTER"
        DavesBagsDB.widget.relPoint = "CENTER"
        DavesBagsDB.widget.x = 0
        DavesBagsDB.widget.y = -245
        DavesBagsDB.widget.scale = 1.0
        if DavesBagsWidgetFrame then
            DavesBagsWidgetFrame:SetScale(1.0)
            DavesBagsWidgetFrame:ClearAllPoints()
            DavesBagsWidgetFrame:SetPoint("CENTER", UIParent, "CENTER", 0, -245)
            DavesBagsWidgetFrame:Show()
        end
        if UpdateBagWidget then UpdateBagWidget() end
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ccff[Dave's Bags]|r HUD Bar position reset.")
    elseif msg == "help" then
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ccff[Dave's Bags]|r Commands:")
        DEFAULT_CHAT_FRAME:AddMessage("  |cffffd100/dbags|r - Toggle bags window")
        DEFAULT_CHAT_FRAME:AddMessage("  |cffffd100/dbags widget|r - Show/hide on-screen HUD bar")
        DEFAULT_CHAT_FRAME:AddMessage("  |cffffd100/dbags widget reset|r - Reset HUD bar position")
        DEFAULT_CHAT_FRAME:AddMessage("  |cffffd100/dbags category|r - Switch to Category View")
        DEFAULT_CHAT_FRAME:AddMessage("  |cffffd100/dbags slots|r - Switch to Slot View")
        DEFAULT_CHAT_FRAME:AddMessage("  |cffffd100/dbags reset|r - Reset to default Category View")
    else
        ToggleUnifiedBag()
    end
end

SLASH_DAVESBAGS1 = "/dbags"
SLASH_DAVESBAGS2 = "/davesbags"
SlashCmdList["DAVESBAGS"] = HandleSlashCommands

hooksecurefunc("ToggleBackpack", function()
    ToggleUnifiedBag()
end)

hooksecurefunc("ToggleAllBags", function()
    ToggleUnifiedBag()
end)

hooksecurefunc("OpenAllBags", function()
    if not BagFrame:IsShown() then
        ToggleUnifiedBag()
    end
end)

if MainMenuBarBackpackButton then
    MainMenuBarBackpackButton:HookScript("OnClick", function(self, button)
        if button == "LeftButton" then
            ToggleUnifiedBag()
        end
    end)
end

if BagBarExpandButton then
    BagBarExpandButton:HookScript("OnClick", function()
        ToggleUnifiedBag()
    end)
end

InitializeBagSuppression()

-- =========================================================
-- Tooltip Integrations (Dave's Gather & Dave's Quests)
-- =========================================================
local TOOLTIP_CHECK = "|TInterface\\RAIDFRAME\\ReadyCheck-Ready:14:14:0:0|t"
local TOOLTIP_NEED  = "|TInterface\\Buttons\\UI-CheckBox-Up:13:13:0:0|t"

local function AppendDavesSuiteTooltipInfo(tooltip, data)
    if not tooltip or tooltip:IsForbidden() then return end

    local itemName = nil
    if data and data.lines and data.lines[1] then
        itemName = data.lines[1].leftText
    end

    if not itemName then return end

    -- 1. Dave's Quests Requirement Check
    if type(DavesQuests_GetItemQuestRequirements) == "function" then
        local questReqs = DavesQuests_GetItemQuestRequirements(itemName)
        if questReqs and #questReqs > 0 then
            tooltip:AddLine(" ")
            tooltip:AddLine("Active Quest Requirement (Dave's Quests):", 1, 0.82, 0.30)
            for _, req in ipairs(questReqs) do
                local icon = req.finished and (TOOLTIP_CHECK .. " |cff00cc00") or (TOOLTIP_NEED .. " |cffffd100")
                tooltip:AddLine(string.format(" %s[%d] %s:|r |cffffffff%s|r", icon, req.questLevel, req.questTitle, req.objectiveText), 0.95, 0.85, 0.65)
            end
        end
    end

    -- 2. Dave's Gather Hotspot Check
    if type(DavesGather_GetLocationsForItem) == "function" then
        local locations = DavesGather_GetLocationsForItem(itemName)
        if locations and #locations > 0 then
            tooltip:AddLine(" ")
            tooltip:AddLine("Gather Locations (Dave's Gather):", 1, 0.82, 0.30)
            local maxShow = math.min(3, #locations)
            for i = 1, maxShow do
                local loc = locations[i]
                tooltip:AddLine(string.format(" • %s: %s (|cffffd100x%d|r)", loc.zone, loc.subZone, loc.count), 0.90, 0.85, 0.70)
            end
            if #locations > maxShow then
                tooltip:AddLine(string.format("   ...and %d more spots (see /dgather)", #locations - maxShow), 0.6, 0.6, 0.6)
            end
        end
    end
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, AppendDavesSuiteTooltipInfo)
else
    GameTooltip:HookScript("OnTooltipSetItem", function(self)
        local _, link = self:GetItem()
        if link then
            local getItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
            local name = getItemInfo and getItemInfo(link)
            if name then
                AppendDavesSuiteTooltipInfo(self, { lines = { { leftText = name } } })
            end
        end
    end)
end


-- =========================================================
-- On-Screen Bag Status HUD Widget (Horizontal Bar + Pinned Items)
-- =========================================================
local WIDGET_ICON_SIZE = 18
local WIDGET_PADDING = 7
local WIDGET_GAP = 10
local WIDGET_HEIGHT = 30

local CLASS_REAGENTS = {
    WARLOCK = {
        { id = 6265, name = "Soul Shard", alwaysShow = true, lowWarn = 3 },
    },
    MAGE = {
        { id = 17031, name = "Rune of Teleportation", lowWarn = 2 },
        { id = 17032, name = "Rune of Portals", lowWarn = 2 },
        { id = 17020, name = "Arcane Powder", lowWarn = 5 },
    },
    ROGUE = {
        { id = 5140, name = "Flash Powder", lowWarn = 2 },
        { id = 5530, name = "Blinding Powder", lowWarn = 2 },
        { id = 7676, name = "Thistle Tea", lowWarn = 2 },
    },
    PRIEST = {
        { id = 17029, name = "Sacred Candle", lowWarn = 5 },
        { id = 17028, name = "Holy Candle", lowWarn = 5 },
    },
    PALADIN = {
        { id = 17033, name = "Symbol of Divinity", lowWarn = 1 },
        { id = 21177, name = "Symbol of Kings", lowWarn = 10 },
    },
    SHAMAN = {
        { id = 17030, name = "Ankh", lowWarn = 1 },
        { id = 17057, name = "Shiny Fish Scales", lowWarn = 2 },
        { id = 17058, name = "Fish Oil", lowWarn = 2 },
    },
    DRUID = {
        { id = 17021, name = "Wild Berries", lowWarn = 5 },
        { id = 17026, name = "Wild Thornroot", lowWarn = 5 },
        { id = 17038, name = "Ironwood Seed", lowWarn = 1 },
        { id = 17037, name = "Hornbeam Seed", lowWarn = 1 },
        { id = 17036, name = "Ashwood Seed", lowWarn = 1 },
        { id = 17035, name = "Stranglethorn Seed", lowWarn = 1 },
        { id = 17034, name = "Maple Seed", lowWarn = 1 },
    },
}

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
    return "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function SafeGetItemInfo(itemID)
    if C_Item and C_Item.GetItemInfo then
        return C_Item.GetItemInfo(itemID)
    elseif GetItemInfo then
        return GetItemInfo(itemID)
    end
    return nil
end

local function EnsureWidgetDB()
    DavesBagsDB = DavesBagsDB or {}
    DavesBagsDB.widget = DavesBagsDB.widget or {}
    if DavesBagsDB.widget.show == nil then DavesBagsDB.widget.show = true end
    if DavesBagsDB.widget.point == nil then DavesBagsDB.widget.point = "CENTER" end
    if DavesBagsDB.widget.relPoint == nil then DavesBagsDB.widget.relPoint = "CENTER" end
    if DavesBagsDB.widget.x == nil then DavesBagsDB.widget.x = 0 end
    if DavesBagsDB.widget.y == nil then DavesBagsDB.widget.y = -245 end
    if DavesBagsDB.widget.scale == nil then DavesBagsDB.widget.scale = 1.0 end
    DavesBagsDB.widget.pinned = DavesBagsDB.widget.pinned or {}
end

local WidgetFrame = CreateFrame("Frame", "DavesBagsWidgetFrame", UIParent)
WidgetFrame:SetFrameStrata("HIGH")
WidgetFrame:SetClampedToScreen(true)
WidgetFrame:SetMovable(true)
WidgetFrame:EnableMouse(true)
WidgetFrame:EnableMouseWheel(true)
WidgetFrame:RegisterForDrag("LeftButton")
WidgetFrame:SetSize(120, WIDGET_HEIGHT)
applyWindowBackground(WidgetFrame)
createBorder(WidgetFrame, WINDOW_BORDER_COLOR, 2)

local function ApplyWidgetScale(newScale)
    EnsureWidgetDB()
    newScale = math.max(0.6, math.min(2.0, newScale))
    newScale = math.floor(newScale * 100 + 0.5) / 100
    DavesBagsDB.widget.scale = newScale
    WidgetFrame:SetScale(newScale)
end

-- Bottom-Right Resize Grip (Drag to smoothly scale the HUD bar)
local resizeGrip = CreateFrame("Button", nil, WidgetFrame)
resizeGrip:SetSize(12, 12)
resizeGrip:SetPoint("BOTTOMRIGHT", WidgetFrame, "BOTTOMRIGHT", -1, 1)
resizeGrip:SetFrameLevel(WidgetFrame:GetFrameLevel() + 10)
resizeGrip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
resizeGrip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
resizeGrip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")

local isResizingWidget = false
local resizeStartX, resizeStartY, resizeStartScale = 0, 0, 1.0

resizeGrip:SetScript("OnMouseDown", function(self, button)
    if button == "LeftButton" then
        isResizingWidget = true
        resizeStartX, resizeStartY = GetCursorPosition()
        resizeStartScale = WidgetFrame:GetScale() or 1.0
        self:SetScript("OnUpdate", function()
            if not isResizingWidget then return end
            local curX, curY = GetCursorPosition()
            local delta = ((curX - resizeStartX) + (resizeStartY - curY)) / 180
            ApplyWidgetScale(resizeStartScale + delta)
        end)
    end
end)

resizeGrip:SetScript("OnMouseUp", function(self)
    if isResizingWidget then
        isResizingWidget = false
        self:SetScript("OnUpdate", nil)
    end
end)

resizeGrip:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Resize HUD Bar", GOLD_TEXT_COLOR[1], GOLD_TEXT_COLOR[2], GOLD_TEXT_COLOR[3])
    GameTooltip:AddLine("Drag to scale (0.6x - 2.0x)", 0.85, 0.85, 0.85)
    GameTooltip:AddLine("Or Shift+MouseWheel anywhere on the bar.", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end)

resizeGrip:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)

WidgetFrame:SetScript("OnMouseWheel", function(self, delta)
    if IsShiftKeyDown() then
        ApplyWidgetScale((self:GetScale() or 1.0) + (delta * 0.05))
    end
end)

WidgetFrame:SetScript("OnDragStart", function(self)
    self:StartMoving()
end)

WidgetFrame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    EnsureWidgetDB()
    local point, _, relPoint, x, y = self:GetPoint()
    DavesBagsDB.widget.point = point
    DavesBagsDB.widget.relPoint = relPoint
    DavesBagsDB.widget.x = x
    DavesBagsDB.widget.y = y
end)

local function PinCursorItemToWidget()
    if not CursorHasItem or not CursorHasItem() then return false end
    local itemID = nil

    if C_Cursor and C_Cursor.GetCursorItem then
        local loc = C_Cursor.GetCursorItem()
        if loc and C_Item and C_Item.GetItemID then
            itemID = C_Item.GetItemID(loc)
        end
    end
    if not itemID and GetCursorInfo then
        local infoType, id = GetCursorInfo()
        if infoType == "item" and id then
            itemID = id
        end
    end

    ClearCursor()

    if not itemID then return false end
    EnsureWidgetDB()

    for _, existingID in ipairs(DavesBagsDB.widget.pinned) do
        if existingID == itemID then
            DEFAULT_CHAT_FRAME:AddMessage("|cff00ccff[Dave's Bags]|r Item is already pinned to the HUD bar.")
            return true
        end
    end

    table.insert(DavesBagsDB.widget.pinned, itemID)
    local name = SafeGetItemInfo(itemID) or ("Item #" .. itemID)
    DEFAULT_CHAT_FRAME:AddMessage("|cff00ccff[Dave's Bags]|r Pinned |cffffd100" .. name .. "|r to the HUD bar. (Right-click it to unpin)")
    UpdateBagWidget()
    return true
end

local function UnpinItemFromWidget(itemID)
    EnsureWidgetDB()
    for i, id in ipairs(DavesBagsDB.widget.pinned) do
        if id == itemID then
            table.remove(DavesBagsDB.widget.pinned, i)
            local name = SafeGetItemInfo(itemID) or ("Item #" .. itemID)
            DEFAULT_CHAT_FRAME:AddMessage("|cff00ccff[Dave's Bags]|r Unpinned |cffffd100" .. name .. "|r from the HUD bar.")
            UpdateBagWidget()
            return
        end
    end
end

WidgetFrame:SetScript("OnReceiveDrag", function()
    PinCursorItemToWidget()
end)

local function CollectBagMetrics()
    local normalFree, normalTotal = 0, 0
    local specialBags = {}
    local perBag = {}
    local ammoCount = 0
    local ammoIcon = nil
    local ammoName = nil
    local junkCount = 0
    local junkCopper = 0

    for bag = 0, GetMaxBagIndex() do
        local numSlots = C_Container.GetContainerNumSlots(bag) or 0
        if numSlots > 0 then
            local freeSlots, bagType = C_Container.GetContainerNumFreeSlots(bag)
            freeSlots = freeSlots or 0
            bagType = bagType or 0

            if bagType == 0 then
                normalFree = normalFree + freeSlots
                normalTotal = normalTotal + numSlots
                table.insert(perBag, {
                    name = (bag == 0) and "Backpack" or ("Bag " .. bag),
                    free = freeSlots,
                    total = numSlots,
                })
            else
                local label = "Specialty Bag"
                if bagType == 1 or bagType == 2 then label = "Quiver / Ammo"
                elseif bagType == 4 then label = "Soul Bag"
                elseif bagType == 8 then label = "Leatherworking Bag"
                elseif bagType == 16 then label = "Inscription Bag"
                elseif bagType == 32 then label = "Herb Bag"
                elseif bagType == 64 then label = "Enchanting Bag"
                elseif bagType == 128 then label = "Engineering Bag"
                elseif bagType == 512 then label = "Gem Bag"
                elseif bagType == 1024 then label = "Mining Bag"
                end
                table.insert(specialBags, { name = label, free = freeSlots, total = numSlots })
            end

            for slot = 1, numSlots do
                local info = C_Container.GetContainerItemInfo(bag, slot)
                if info and info.itemID then
                    local stack = info.stackCount or 1
                    local name, _, quality, _, _, _, _, _, _, icon, sellPrice, classID = SafeGetItemInfo(info.itemID)
                    if (info.quality == 0 or quality == 0) and sellPrice and sellPrice > 0 then
                        junkCount = junkCount + stack
                        junkCopper = junkCopper + (sellPrice * stack)
                    end
                    -- Projectile (Class 6: Arrows & Bullets)
                    if classID == 6 then
                        ammoCount = ammoCount + stack
                        if not ammoIcon then
                            ammoIcon = info.iconFileID or icon
                            ammoName = name or "Ammo"
                        end
                    end
                end
            end
        end
    end

    -- Also check equipped Ammo slot if player has ammo equipped
    if GetInventorySlotInfo and GetInventoryItemID then
        local ammoSlot = GetInventorySlotInfo("AmmoSlot")
        if ammoSlot then
            local equippedAmmoID = GetInventoryItemID("player", ammoSlot)
            if equippedAmmoID then
                local equippedCount = (GetInventoryItemCount and GetInventoryItemCount("player", ammoSlot)) or 0
                if equippedCount > 0 and ammoCount == 0 then
                    ammoCount = equippedCount
                end
                if not ammoIcon then
                    ammoIcon = SafeGetItemIcon(equippedAmmoID)
                    ammoName = SafeGetItemInfo(equippedAmmoID) or "Ammo"
                end
            end
        end
    end

    return {
        normalFree = normalFree,
        normalTotal = normalTotal,
        perBag = perBag,
        specialBags = specialBags,
        ammoCount = ammoCount,
        ammoIcon = ammoIcon,
        ammoName = ammoName,
        junkCount = junkCount,
        junkCopper = junkCopper,
    }
end

local lastMetrics = nil

local function ShowWidgetTooltip(owner, hoveredSegment)
    if not lastMetrics then return end
    GameTooltip:SetOwner(owner, "ANCHOR_TOP")
    GameTooltip:SetText("Dave's Bags Status", GOLD_TEXT_COLOR[1], GOLD_TEXT_COLOR[2], GOLD_TEXT_COLOR[3])

    -- Bag space breakdown
    GameTooltip:AddLine(" ")
    GameTooltip:AddDoubleLine("Normal Bag Space:", string.format("%d / %d free", lastMetrics.normalFree, lastMetrics.normalTotal), 1, 0.82, 0.30, 1, 1, 1)
    for _, b in ipairs(lastMetrics.perBag) do
        GameTooltip:AddDoubleLine("  " .. b.name, string.format("%d / %d free", b.free, b.total), 0.85, 0.85, 0.85, 0.9, 0.9, 0.9)
    end
    for _, sb in ipairs(lastMetrics.specialBags) do
        GameTooltip:AddDoubleLine("  " .. sb.name, string.format("%d / %d free", sb.free, sb.total), 0.65, 0.85, 1.0, 0.85, 0.95, 1.0)
    end

    if lastMetrics.ammoCount > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddDoubleLine(lastMetrics.ammoName or "Ammo:", tostring(lastMetrics.ammoCount), 1, 0.82, 0.30, 1, 1, 1)
    end

    if lastMetrics.junkCopper > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddDoubleLine(string.format("Gray Junk (%d):", lastMetrics.junkCount), FormatMoneyString(lastMetrics.junkCopper), 0.7, 0.7, 0.7, 1, 1, 1)
    end

    if hoveredSegment and hoveredSegment.isPinned then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Pinned: " .. (hoveredSegment.label or "Item"), 0.4, 1, 0.4)
        GameTooltip:AddLine("Right-Click this icon to unpin.", 0.8, 0.8, 0.8)
    end

    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Left-Click: Open Dave's Bags  |  Drag Bar: Move", 0.65, 0.65, 0.65)
    GameTooltip:AddLine("Drag Corner / Shift+Scroll: Resize  |  Drop Item: Pin", 0.65, 0.65, 0.65)
    GameTooltip:Show()
end

local widgetSegments = {}

local function GetOrCreateSegment(index)
    local seg = widgetSegments[index]
    if not seg then
        seg = CreateFrame("Button", nil, WidgetFrame)
        seg:SetHeight(WIDGET_ICON_SIZE + 4)
        seg:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        seg:RegisterForDrag("LeftButton")

        seg.icon = seg:CreateTexture(nil, "ARTWORK")
        seg.icon:SetSize(WIDGET_ICON_SIZE, WIDGET_ICON_SIZE)
        seg.icon:SetPoint("LEFT", seg, "LEFT", 0, 0)

        seg.text = seg:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        seg.text:SetPoint("LEFT", seg.icon, "RIGHT", 4, 0)

        seg.highlight = seg:CreateTexture(nil, "HIGHLIGHT")
        setTextureColor(seg.highlight, 1, 0.82, 0.30, 0.20)
        seg.highlight:SetAllPoints(seg)

        seg:SetScript("OnDragStart", function() WidgetFrame:StartMoving() end)
        seg:SetScript("OnDragStop", function()
            WidgetFrame:StopMovingOrSizing()
            EnsureWidgetDB()
            local point, _, relPoint, x, y = WidgetFrame:GetPoint()
            DavesBagsDB.widget.point = point
            DavesBagsDB.widget.relPoint = relPoint
            DavesBagsDB.widget.x = x
            DavesBagsDB.widget.y = y
        end)
        seg:SetScript("OnReceiveDrag", function()
            PinCursorItemToWidget()
        end)
        seg:SetScript("OnClick", function(self, button)
            if CursorHasItem and CursorHasItem() then
                PinCursorItemToWidget()
                return
            end
            if button == "RightButton" and self.isPinned and self.pinnedItemID then
                UnpinItemFromWidget(self.pinnedItemID)
            else
                ToggleUnifiedBag()
            end
        end)
        seg:SetScript("OnEnter", function(self)
            ShowWidgetTooltip(self, self)
        end)
        seg:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        seg:EnableMouseWheel(true)
        seg:SetScript("OnMouseWheel", function(_, delta)
            if IsShiftKeyDown() then
                ApplyWidgetScale((WidgetFrame:GetScale() or 1.0) + (delta * 0.05))
            end
        end)

        widgetSegments[index] = seg
    end
    return seg
end

UpdateBagWidget = function()
    EnsureWidgetDB()

    if not DavesBagsDB.widget.show then
        WidgetFrame:Hide()
        return
    end

    if not WidgetFrame._positioned then
        WidgetFrame:SetScale(DavesBagsDB.widget.scale or 1.0)
        WidgetFrame:ClearAllPoints()
        WidgetFrame:SetPoint(
            DavesBagsDB.widget.point,
            UIParent,
            DavesBagsDB.widget.relPoint,
            DavesBagsDB.widget.x,
            DavesBagsDB.widget.y
        )
        WidgetFrame._positioned = true
    end

    local metrics = CollectBagMetrics()
    lastMetrics = metrics

    local entries = {}

    -- 1. Bag Free Space (Always first)
    local freeColor = "|cff55ff55"
    if metrics.normalFree <= 2 then
        freeColor = "|cffff4444"
    elseif metrics.normalFree <= 6 then
        freeColor = "|cffffd100"
    end
    table.insert(entries, {
        icon = "Interface\\Icons\\INV_Misc_Bag_08",
        text = string.format("%s%d|r|cffaaaaaa/%d|r", freeColor, metrics.normalFree, metrics.normalTotal),
        label = "Bag Space",
    })

    -- 2. Ammo (Toggled on/off per character via Actions menu or /dbags ammo)
    local _, playerClass = UnitClass("player")
    if IsHudAmmoEnabled and IsHudAmmoEnabled() then
        local ammoColor = "|cffffffff"
        if metrics.ammoCount < 50 then
            ammoColor = "|cffff4444"
        elseif metrics.ammoCount < 200 then
            ammoColor = "|cffffd100"
        end
        table.insert(entries, {
            icon = metrics.ammoIcon or "Interface\\Icons\\INV_Ammo_Arrow_02",
            text = ammoColor .. tostring(metrics.ammoCount) .. "|r",
            label = metrics.ammoName or "Ammo",
        })
    end

    -- 3. Class-Specific Reagents
    local classList = playerClass and CLASS_REAGENTS[playerClass]
    local shownIDs = {}
    if classList then
        for _, reagent in ipairs(classList) do
            local cnt = SafeGetItemCount(reagent.id)
            if cnt > 0 or reagent.alwaysShow then
                local col = "|cffffffff"
                if cnt == 0 then
                    col = "|cffff4444"
                elseif reagent.lowWarn and cnt <= reagent.lowWarn then
                    col = "|cffffd100"
                end
                table.insert(entries, {
                    icon = SafeGetItemIcon(reagent.id),
                    text = col .. tostring(cnt) .. "|r",
                    label = reagent.name,
                })
                shownIDs[reagent.id] = true
            end
        end
    end

    -- 4. Custom Pinned Items
    for _, itemID in ipairs(DavesBagsDB.widget.pinned) do
        if not shownIDs[itemID] then
            local cnt = SafeGetItemCount(itemID)
            local col = (cnt == 0) and "|cffff4444" or "|cff88eeff"
            local itemName = SafeGetItemInfo(itemID) or ("Item #" .. itemID)
            table.insert(entries, {
                icon = SafeGetItemIcon(itemID),
                text = col .. tostring(cnt) .. "|r",
                label = itemName,
                isPinned = true,
                pinnedItemID = itemID,
            })
        end
    end

    -- Layout all active segments horizontally
    local xOffset = WIDGET_PADDING
    for i, entry in ipairs(entries) do
        local seg = GetOrCreateSegment(i)
        seg.icon:SetTexture(entry.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        seg.text:SetText(entry.text)
        seg.label = entry.label
        seg.isPinned = entry.isPinned
        seg.pinnedItemID = entry.pinnedItemID

        local textW = math.max(14, math.ceil(seg.text:GetStringWidth() or 20))
        local segW = WIDGET_ICON_SIZE + 4 + textW + 2
        seg:SetWidth(segW)
        seg:ClearAllPoints()
        seg:SetPoint("LEFT", WidgetFrame, "LEFT", xOffset, 0)
        seg:Show()

        xOffset = xOffset + segW + WIDGET_GAP
    end

    for i = #entries + 1, #widgetSegments do
        widgetSegments[i]:Hide()
    end

    local totalW = math.max(76, xOffset - WIDGET_GAP + WIDGET_PADDING + 12)
    WidgetFrame:SetSize(totalW, WIDGET_HEIGHT)
    WidgetFrame:Show()
end

IsHudAmmoEnabled = function()
    EnsureWidgetDB()
    DavesBagsDB.widget.showAmmoByChar = DavesBagsDB.widget.showAmmoByChar or {}
    return DavesBagsDB.widget.showAmmoByChar[GetCharacterKey()] == true
end

ToggleHudAmmo = function()
    EnsureWidgetDB()
    DavesBagsDB.widget.showAmmoByChar = DavesBagsDB.widget.showAmmoByChar or {}
    local key = GetCharacterKey()
    local nextState = not (DavesBagsDB.widget.showAmmoByChar[key] == true)
    DavesBagsDB.widget.showAmmoByChar[key] = nextState
    if UpdateBagWidget then UpdateBagWidget() end
    DEFAULT_CHAT_FRAME:AddMessage("|cff00ccff[Dave's Bags]|r HUD Ammo tracking: " .. (nextState and "|cff55ff55ON|r" or "|cffff5555OFF|r"))
end

ToggleBagWidget = function()
    EnsureWidgetDB()
    DavesBagsDB.widget.show = not DavesBagsDB.widget.show
    if DavesBagsDB.widget.show then
        UpdateBagWidget()
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ccff[Dave's Bags]|r On-screen HUD bar shown.")
    else
        WidgetFrame:Hide()
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ccff[Dave's Bags]|r On-screen HUD bar hidden. Type /dbags widget to show it again.")
    end
end

WidgetFrame:SetScript("OnEnter", function(self)
    ShowWidgetTooltip(self, nil)
end)
WidgetFrame:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)
WidgetFrame:SetScript("OnMouseUp", function(self, button)
    if CursorHasItem and CursorHasItem() then
        PinCursorItemToWidget()
    elseif button == "LeftButton" then
        ToggleUnifiedBag()
    end
end)

-- =========================================================
-- Dedicated Farming Goals Window (Bags + Cached Bank + Alerts)
-- =========================================================
local function EnsureFarmingGoalsDB()
    DavesBagsDB = DavesBagsDB or {}
    DavesBagsDB.farmingGoals = DavesBagsDB.farmingGoals or {}
    if DavesBagsDB.showGoalsWindow == nil then DavesBagsDB.showGoalsWindow = false end
    DavesBagsDB.goalsPos = DavesBagsDB.goalsPos or { point = "CENTER", relPoint = "CENTER", x = 260, y = 40 }
end

local function GetBagAndBankItemCount(itemID)
    if not itemID then return 0, 0, 0 end
    local bagCount = SafeGetItemCount(itemID)
    local bankCount = 0
    local charBank = GetCharacterBankData()
    if charBank and charBank.cache then
        for _, slot in ipairs(charBank.cache) do
            if slot.hasItem and slot.itemID == itemID then
                bankCount = bankCount + (slot.stackCount or 1)
            end
        end
    end
    return (bagCount + bankCount), bagCount, bankCount
end

-- Goal-Reached On-Screen Toast Banner
local goalToastFrame = CreateFrame("Frame", "DavesBagsGoalToast", UIParent)
goalToastFrame:SetSize(340, 48)
goalToastFrame:SetPoint("TOP", UIParent, "TOP", 0, -150)
goalToastFrame:SetFrameStrata("FULLSCREEN_DIALOG")
goalToastFrame:EnableMouse(false)
applyWindowBackground(goalToastFrame)
createBorder(goalToastFrame, { 0.25, 0.90, 0.40 }, 2)
goalToastFrame:Hide()

goalToastFrame.icon = goalToastFrame:CreateTexture(nil, "ARTWORK")
goalToastFrame.icon:SetSize(32, 32)
goalToastFrame.icon:SetPoint("LEFT", goalToastFrame, "LEFT", 10, 0)

goalToastFrame.title = goalToastFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
goalToastFrame.title:SetPoint("TOPLEFT", goalToastFrame.icon, "TOPRIGHT", 10, -1)
goalToastFrame.title:SetTextColor(0.30, 1.0, 0.45)

goalToastFrame.sub = goalToastFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
goalToastFrame.sub:SetPoint("BOTTOMLEFT", goalToastFrame.icon, "BOTTOMRIGHT", 10, 2)

local goalToastTimer = nil

local function ShowGoalReachedAlert(itemID, itemName, total, goal)
    if PlaySound then
        local soundID = (SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_COMPLETE) or 878
        pcall(PlaySound, soundID, "Master")
    end

    goalToastFrame.icon:SetTexture(SafeGetItemIcon(itemID))
    goalToastFrame.title:SetText("Farming Goal Reached!")
    goalToastFrame.sub:SetText(string.format("%s  (|cff55ff55%d / %d|r)", itemName, total, goal))
    local w = math.max(260, math.max(goalToastFrame.title:GetStringWidth() or 180, goalToastFrame.sub:GetStringWidth() or 180) + 64)
    goalToastFrame:SetWidth(w)
    goalToastFrame:SetAlpha(1)
    goalToastFrame:Show()
    goalToastFrame:Raise()

    if goalToastTimer then goalToastTimer:Cancel() end
    goalToastTimer = C_Timer.NewTimer(4.0, function()
        goalToastTimer = nil
        goalToastFrame:Hide()
    end)

    DEFAULT_CHAT_FRAME:AddMessage(string.format("|cff55ff55[Dave's Bags]|r Farming Goal Reached: |cffffd100%s|r (%d / %d)!", itemName, total, goal))
end

local function SetOrUpdateFarmingGoal(itemID, targetAmount)
    if not itemID or not targetAmount or targetAmount <= 0 then return end
    EnsureFarmingGoalsDB()
    targetAmount = math.floor(targetAmount)

    local total = GetBagAndBankItemCount(itemID)
    local found = nil
    for _, entry in ipairs(DavesBagsDB.farmingGoals) do
        if entry.itemID == itemID then
            entry.goal = targetAmount
            entry.completed = (total >= targetAmount)
            found = entry
            break
        end
    end
    if not found then
        table.insert(DavesBagsDB.farmingGoals, {
            itemID = itemID,
            goal = targetAmount,
            completed = (total >= targetAmount),
        })
    end

    DavesBagsDB.showGoalsWindow = true
    local itemName = SafeGetItemInfo(itemID) or ("Item #" .. itemID)
    DEFAULT_CHAT_FRAME:AddMessage(string.format("|cff00ccff[Dave's Bags]|r Farming goal set: |cffffd100%s|r (%d / %d).", itemName, total, targetAmount))
    if UpdateFarmingGoals then UpdateFarmingGoals(true) end
end

local function RemoveFarmingGoal(itemID)
    EnsureFarmingGoalsDB()
    for i, entry in ipairs(DavesBagsDB.farmingGoals) do
        if entry.itemID == itemID then
            table.remove(DavesBagsDB.farmingGoals, i)
            break
        end
    end
    if UpdateFarmingGoals then UpdateFarmingGoals(true) end
end

local pendingGoalItemID = nil

StaticPopupDialogs["DAVESBAGS_SET_FARM_GOAL"] = {
    text = "Set farming goal quantity for:\n|cffffd100%s|r",
    button1 = OKAY or "Set Goal",
    button2 = CANCEL or "Cancel",
    hasEditBox = true,
    maxLetters = 6,
    OnShow = function(self)
        local editBox = self.editBox or _G[self:GetName() .. "EditBox"]
        if editBox then
            local existing = ""
            if pendingGoalItemID and DavesBagsDB and DavesBagsDB.farmingGoals then
                for _, e in ipairs(DavesBagsDB.farmingGoals) do
                    if e.itemID == pendingGoalItemID then
                        existing = tostring(e.goal or "")
                        break
                    end
                end
            end
            editBox:SetText(existing ~= "" and existing or "20")
            editBox:HighlightText()
            editBox:SetFocus()
        end
    end,
    OnAccept = function(self)
        local editBox = self.editBox or _G[self:GetName() .. "EditBox"]
        local num = tonumber(editBox and editBox:GetText() or "")
        if num and num > 0 and pendingGoalItemID then
            SetOrUpdateFarmingGoal(pendingGoalItemID, num)
        else
            DEFAULT_CHAT_FRAME:AddMessage("|cffff4444[Dave's Bags]|r Please enter a valid positive number.")
        end
        pendingGoalItemID = nil
    end,
    OnCancel = function()
        pendingGoalItemID = nil
    end,
    EditBoxOnEnterPressed = function(self)
        local parent = self:GetParent()
        local btn1 = (parent and parent.button1) or (parent and _G[parent:GetName() .. "Button1"])
        if btn1 and btn1:IsEnabled() then btn1:Click() end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

PromptSetFarmingGoal = function(itemID, itemLink)
    if not itemID then return end
    pendingGoalItemID = itemID
    local name = SafeGetItemInfo(itemLink or itemID) or ("Item #" .. tostring(itemID))
    StaticPopup_Show("DAVESBAGS_SET_FARM_GOAL", name)
end

local function HandleGoalWindowDrop()
    if not CursorHasItem or not CursorHasItem() then return false end
    local itemID = nil
    if C_Cursor and C_Cursor.GetCursorItem then
        local loc = C_Cursor.GetCursorItem()
        if loc and C_Item and C_Item.GetItemID then
            itemID = C_Item.GetItemID(loc)
        end
    end
    if not itemID and GetCursorInfo then
        local infoType, id = GetCursorInfo()
        if infoType == "item" and id then
            itemID = id
        end
    end
    ClearCursor()
    if itemID then
        PromptSetFarmingGoal(itemID)
        return true
    end
    return false
end

local goalsFrame = CreateFrame("Frame", "DavesBagsFarmingGoalsFrame", UIParent)
goalsFrame:SetSize(256, 86)
goalsFrame:SetPoint("CENTER", UIParent, "CENTER", 260, 40)
goalsFrame:SetFrameStrata("MEDIUM")
goalsFrame:SetClampedToScreen(true)
goalsFrame:SetMovable(true)
goalsFrame:EnableMouse(true)
applyWindowBackground(goalsFrame)
createBorder(goalsFrame, WINDOW_BORDER_COLOR, 2)
goalsFrame:Hide()

local goalsHeader = CreateFrame("Frame", nil, goalsFrame)
goalsHeader:SetPoint("TOPLEFT", goalsFrame, "TOPLEFT", 2, -2)
goalsHeader:SetPoint("TOPRIGHT", goalsFrame, "TOPRIGHT", -2, -2)
goalsHeader:SetHeight(24)
applyWindowBackground(goalsHeader)
createBorder(goalsHeader, WINDOW_BORDER_COLOR, 1)
goalsHeader:EnableMouse(true)
goalsHeader:RegisterForDrag("LeftButton")
goalsHeader:SetScript("OnDragStart", function() goalsFrame:Raise(); goalsFrame:StartMoving() end)
goalsHeader:SetScript("OnDragStop", function()
    goalsFrame:StopMovingOrSizing()
    EnsureFarmingGoalsDB()
    local pt, _, relPt, x, y = goalsFrame:GetPoint()
    if pt then
        DavesBagsDB.goalsPos = {
            point = pt,
            relPoint = relPt or "CENTER",
            x = math.floor((x or 0) + 0.5),
            y = math.floor((y or 0) + 0.5),
        }
    end
end)

local goalsTitle = goalsHeader:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
goalsTitle:SetPoint("LEFT", goalsHeader, "LEFT", 8, 0)
goalsTitle:SetText("Farming Goals (Bags + Bank)")
goalsTitle:SetTextColor(GOLD_TEXT_COLOR[1], GOLD_TEXT_COLOR[2], GOLD_TEXT_COLOR[3])

local goalsCloseBtn = CreateFrame("Button", nil, goalsHeader, "UIPanelCloseButton")
goalsCloseBtn:SetSize(22, 22)
goalsCloseBtn:SetPoint("RIGHT", goalsHeader, "RIGHT", 0, 0)
goalsCloseBtn:SetScript("OnClick", function()
    EnsureFarmingGoalsDB()
    DavesBagsDB.showGoalsWindow = false
    goalsFrame:Hide()
end)

local goalsEmptyText = goalsFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
goalsEmptyText:SetPoint("CENTER", goalsFrame, "CENTER", 0, -10)
goalsEmptyText:SetWidth(232)
goalsEmptyText:SetTextColor(0.75, 0.75, 0.75)
goalsEmptyText:SetText("Drop an item here or Alt+Right-Click\nany bag item to set a farming goal.")

goalsFrame:SetScript("OnReceiveDrag", HandleGoalWindowDrop)
goalsFrame:SetScript("OnMouseUp", function()
    if CursorHasItem and CursorHasItem() then
        HandleGoalWindowDrop()
    end
end)

local goalRows = {}

local function GetOrCreateGoalRow(index)
    if not goalRows[index] then
        local row = CreateFrame("Button", nil, goalsFrame)
        row:SetSize(240, 32)
        row:EnableMouse(true)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        row.bg = row:CreateTexture(nil, "BACKGROUND")
        setTextureColor(row.bg, 1, 1, 1, 0.04)
        row.bg:SetAllPoints(row)

        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(24, 24)
        row.icon:SetPoint("LEFT", row, "LEFT", 4, 0)

        row.nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.nameText:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 6, 0)
        row.nameText:SetPoint("TOPRIGHT", row, "TOPRIGHT", -26, 0)
        row.nameText:SetJustifyH("LEFT")
        row.nameText:SetWordWrap(false)

        row.bar = CreateFrame("StatusBar", nil, row)
        row.bar:SetHeight(11)
        row.bar:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 6, 0)
        row.bar:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -26, 0)
        row.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
        row.bar:SetMinMaxValues(0, 100)
        row.bar.bg = row.bar:CreateTexture(nil, "BACKGROUND")
        setTextureColor(row.bar.bg, 0.12, 0.10, 0.08, 0.90)
        row.bar.bg:SetAllPoints(row.bar)

        row.countText = row.bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.countText:SetPoint("CENTER", row.bar, "CENTER", 0, 0)

        row.delBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        row.delBtn:SetSize(20, 20)
        row.delBtn:SetPoint("RIGHT", row, "RIGHT", -2, 0)
        row.delBtn:SetText("X")

        row:SetScript("OnReceiveDrag", HandleGoalWindowDrop)
        row:SetScript("OnClick", function(self)
            if CursorHasItem and CursorHasItem() then
                HandleGoalWindowDrop()
                return
            end
            if self.itemID then
                PromptSetFarmingGoal(self.itemID)
            end
        end)
        row:SetScript("OnEnter", function(self)
            if not self.itemID then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(self.itemName or "Item", GOLD_TEXT_COLOR[1], GOLD_TEXT_COLOR[2], GOLD_TEXT_COLOR[3])
            GameTooltip:AddDoubleLine("In Bags:", tostring(self.bagCount or 0), 0.9, 0.9, 0.9, 1, 1, 1)
            GameTooltip:AddDoubleLine("In Bank (Cached):", tostring(self.bankCount or 0), 0.9, 0.9, 0.9, 0.65, 0.85, 1)
            local rem = math.max(0, (self.goal or 0) - (self.total or 0))
            if rem == 0 then
                GameTooltip:AddDoubleLine("Progress:", string.format("%d / %d (Complete!)", self.total or 0, self.goal or 0), 0.3, 1, 0.4, 0.3, 1, 0.4)
            else
                GameTooltip:AddDoubleLine("Progress:", string.format("%d / %d (%d left)", self.total or 0, self.goal or 0, rem), 1, 0.82, 0.3, 1, 1, 1)
            end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Click row to edit goal  |  Drop item to add", 0.65, 0.65, 0.65)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)

        goalRows[index] = row
    end
    return goalRows[index]
end

UpdateFarmingGoals = function(silent)
    EnsureFarmingGoalsDB()

    if not goalsFrame._positioned and DavesBagsDB.goalsPos then
        local p = DavesBagsDB.goalsPos
        goalsFrame:ClearAllPoints()
        goalsFrame:SetPoint(p.point or "CENTER", UIParent, p.relPoint or "CENTER", p.x or 260, p.y or 40)
        goalsFrame._positioned = true
    end

    local goals = DavesBagsDB.farmingGoals

    -- Always check for goal completion even if the window is hidden
    for _, entry in ipairs(goals) do
        local total = GetBagAndBankItemCount(entry.itemID)
        if total >= entry.goal then
            if not entry.completed then
                entry.completed = true
                if not silent then
                    local itemName = SafeGetItemInfo(entry.itemID) or ("Item #" .. tostring(entry.itemID))
                    ShowGoalReachedAlert(entry.itemID, itemName, total, entry.goal)
                end
            end
        else
            entry.completed = false
        end
    end

    if not DavesBagsDB.showGoalsWindow then
        goalsFrame:Hide()
        return
    end

    local y = -30
    for i, entry in ipairs(goals) do
        local row = GetOrCreateGoalRow(i)
        local total, bagCnt, bankCnt = GetBagAndBankItemCount(entry.itemID)
        local itemName = SafeGetItemInfo(entry.itemID) or ("Item #" .. tostring(entry.itemID))
        local pct = math.min(100, math.floor((total / math.max(1, entry.goal)) * 100))
        local done = (total >= entry.goal)

        row.itemID = entry.itemID
        row.itemName = itemName
        row.total = total
        row.bagCount = bagCnt
        row.bankCount = bankCnt
        row.goal = entry.goal

        row.icon:SetTexture(SafeGetItemIcon(entry.itemID))
        row.nameText:SetText(done and ("|cff55ff55" .. itemName .. "|r") or itemName)
        row.bar:SetValue(pct)
        if done then
            row.bar:SetStatusBarColor(0.20, 0.85, 0.35, 0.95)
            row.countText:SetText(string.format("|cffccffcc%d / %d (Done!)|r", total, entry.goal))
        else
            row.bar:SetStatusBarColor(0.20, 0.65, 0.95, 0.90)
            row.countText:SetText(string.format("%d / %d", total, entry.goal))
        end

        row.delBtn:SetScript("OnClick", function()
            RemoveFarmingGoal(entry.itemID)
        end)

        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", goalsFrame, "TOPLEFT", 8, y)
        row:Show()
        y = y - 36
    end

    for i = #goals + 1, #goalRows do
        goalRows[i]:Hide()
    end

    if #goals == 0 then
        goalsEmptyText:Show()
        goalsFrame:SetHeight(86)
    else
        goalsEmptyText:Hide()
        goalsFrame:SetHeight(math.abs(y) + 6)
    end
    goalsFrame:Show()
end

ToggleFarmingGoalsWindow = function()
    EnsureFarmingGoalsDB()
    DavesBagsDB.showGoalsWindow = not DavesBagsDB.showGoalsWindow
    if DavesBagsDB.showGoalsWindow then
        UpdateFarmingGoals(true)
        goalsFrame:Raise()
    else
        goalsFrame:Hide()
    end
end
