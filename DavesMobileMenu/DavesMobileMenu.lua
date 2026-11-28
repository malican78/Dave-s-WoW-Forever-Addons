local addonName, addon = ...

-- =========================================================
-- Theme & Color Palette (Matched to Dave's AddOns)
-- =========================================================
local WINDOW_COLOR = { 0.73, 0.60, 0.37 }
local WINDOW_BORDER_COLOR = { 0.48, 0.36, 0.22 }
local GOLD_TEXT_COLOR = { 1, 0.82, 0.30 }

-- Database Defaults
DavesMobileMenuDB = DavesMobileMenuDB or {}
if DavesMobileMenuDB.showMenu == nil then DavesMobileMenuDB.showMenu = true end
if DavesMobileMenuDB.x == nil then DavesMobileMenuDB.x = 0 end
if DavesMobileMenuDB.y == nil then DavesMobileMenuDB.y = -200 end
if DavesMobileMenuDB.orientation == nil then DavesMobileMenuDB.orientation = "HORIZONTAL" end
if DavesMobileMenuDB.collapseMode == nil then DavesMobileMenuDB.collapseMode = false end

-- Registry of installed launchers
local registeredButtons = {}
local activeDockButtons = {}
local isExpanded = true
local collapseTimer = nil
local RefreshMenuLayout
local ShowQuickMenu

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
    frame.background = frame:CreateTexture(nil, "BACKGROUND")
    frame.background:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Background")
    frame.background:SetAllPoints(frame)
    if frame.background.SetHorizTile then frame.background:SetHorizTile(true) end
    if frame.background.SetVertTile then frame.background:SetVertTile(true) end
end

-- =========================================================
-- Main Frame Setup
-- =========================================================
local MenuFrame = CreateFrame("Frame", "DavesMobileMenuFrame", UIParent)
MenuFrame:SetFrameStrata("HIGH")
MenuFrame:SetClampedToScreen(true)
MenuFrame:SetMovable(true)
MenuFrame:EnableMouse(true)
MenuFrame:RegisterForDrag("LeftButton")
applyWindowBackground(MenuFrame)
createBorder(MenuFrame, WINDOW_BORDER_COLOR, 2)

-- Dragging & Position Saving (Anchored TOPLEFT so expand/collapse never shifts the anchor icon!)
local function SaveAnchorPosition(frame)
    local left, top = frame:GetLeft(), frame:GetTop()
    if left and top then
        DavesMobileMenuDB.point = "TOPLEFT"
        DavesMobileMenuDB.relPoint = "BOTTOMLEFT"
        DavesMobileMenuDB.x = math.floor(left + 0.5)
        DavesMobileMenuDB.y = math.floor(top + 0.5)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", DavesMobileMenuDB.x, DavesMobileMenuDB.y)
    end
end

MenuFrame:SetScript("OnDragStart", function(self)
    self:StartMoving()
end)

MenuFrame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    SaveAnchorPosition(self)
end)

MenuFrame:SetScript("OnMouseUp", function(self, button)
    if button == "RightButton" and ShowQuickMenu then
        ShowQuickMenu(self)
    end
end)

local quickMenu

-- Hover Expand / Collapse Logic
local function IsMouseOverDock()
    if MenuFrame:IsMouseOver() then return true end
    if quickMenu and quickMenu:IsShown() and quickMenu:IsMouseOver() then return true end
    for _, btn in ipairs(activeDockButtons) do
        if btn:IsShown() and btn:IsMouseOver() then return true end
    end
    return false
end

local function ExpandDock()
    if collapseTimer then collapseTimer:Cancel(); collapseTimer = nil end
    if DavesMobileMenuDB.collapseMode and not isExpanded then
        isExpanded = true
        if RefreshMenuLayout then RefreshMenuLayout() end
    end
end

local function ScheduleCollapseDock()
    if not DavesMobileMenuDB.collapseMode then return end
    if collapseTimer then collapseTimer:Cancel() end
    collapseTimer = C_Timer.NewTimer(0.28, function()
        collapseTimer = nil
        if DavesMobileMenuDB.collapseMode and isExpanded and not IsMouseOverDock() then
            isExpanded = false
            if RefreshMenuLayout then RefreshMenuLayout() end
        end
    end)
end

MenuFrame:SetScript("OnEnter", ExpandDock)
MenuFrame:SetScript("OnLeave", ScheduleCollapseDock)

-- Layout Refresh
local BUTTON_SIZE = 28
local BUTTON_SPACING = 5
local PADDING = 6

-- Master Hub Icon (shown in Single-Icon Hover Mode)
local hubBtn = CreateFrame("Button", "DavesMobileMenuHubBtn", MenuFrame)
hubBtn:SetSize(BUTTON_SIZE, BUTTON_SIZE)
hubBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
hubBtn:RegisterForDrag("LeftButton")

hubBtn.icon = hubBtn:CreateTexture(nil, "ARTWORK")
hubBtn.icon:SetAllPoints(hubBtn)
hubBtn.icon:SetTexture("Interface\\Icons\\INV_Misc_Gear_01")

hubBtn.border = hubBtn:CreateTexture(nil, "OVERLAY")
hubBtn.border:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
hubBtn.border:SetBlendMode("ADD")
hubBtn.border:SetAlpha(0.75)
hubBtn.border:SetPoint("TOPLEFT", hubBtn, -4, 4)
hubBtn.border:SetPoint("BOTTOMRIGHT", hubBtn, 4, -4)

hubBtn.highlight = hubBtn:CreateTexture(nil, "HIGHLIGHT")
setTextureColor(hubBtn.highlight, 1, 0.82, 0.30, 0.3)
hubBtn.highlight:SetAllPoints(hubBtn)

hubBtn:SetScript("OnDragStart", function() MenuFrame:StartMoving() end)
hubBtn:SetScript("OnDragStop", function()
    MenuFrame:StopMovingOrSizing()
    SaveAnchorPosition(MenuFrame)
end)
hubBtn:SetScript("OnEnter", function(self)
    ExpandDock()
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Dave's Mobile Menu", 1, 0.82, 0)
    GameTooltip:AddLine("Hover to expand  |  Drag to move", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("Right-Click for layout options", 0.65, 0.85, 1)
    GameTooltip:Show()
end)
hubBtn:SetScript("OnLeave", function()
    GameTooltip:Hide()
    ScheduleCollapseDock()
end)
hubBtn:SetScript("OnClick", function(self, button)
    if button == "RightButton" and ShowQuickMenu then
        ShowQuickMenu(self)
    else
        if DavesMobileMenuDB.collapseMode then
            isExpanded = not isExpanded
            RefreshMenuLayout()
        end
    end
end)

RefreshMenuLayout = function()
    local count = #registeredButtons
    local isVertical = (DavesMobileMenuDB.orientation == "VERTICAL")
    local collapseMode = DavesMobileMenuDB.collapseMode and true or false
    local showAll = (not collapseMode) or isExpanded

    -- Ensure TOPLEFT anchor before changing size so the icon stays stationary
    if MenuFrame:GetLeft() and MenuFrame:GetTop() then
        SaveAnchorPosition(MenuFrame)
    end

    local totalSlots = 0
    if collapseMode then
        hubBtn:ClearAllPoints()
        hubBtn:SetPoint("TOPLEFT", MenuFrame, "TOPLEFT", PADDING, -PADDING)
        hubBtn:Show()
        totalSlots = showAll and (count + 1) or 1
    else
        hubBtn:Hide()
        totalSlots = math.max(1, count)
    end

    local longSide = PADDING + (totalSlots * BUTTON_SIZE) + (math.max(0, totalSlots - 1) * BUTTON_SPACING) + PADDING
    local shortSide = BUTTON_SIZE + (PADDING * 2)

    if isVertical then
        MenuFrame:SetSize(shortSide, math.max(shortSide, longSide))
    else
        MenuFrame:SetSize(math.max(shortSide, longSide), shortSide)
    end

    local startOffset = collapseMode and 1 or 0

    for i = 1, count do
        local data = registeredButtons[i]
        local btn = activeDockButtons[i]
        if not btn then
            btn = CreateFrame("Button", nil, MenuFrame)
            btn:SetSize(BUTTON_SIZE, BUTTON_SIZE)
            btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            btn:RegisterForDrag("LeftButton")

            btn.icon = btn:CreateTexture(nil, "ARTWORK")
            btn.icon:SetAllPoints(btn)

            btn.border = btn:CreateTexture(nil, "OVERLAY")
            btn.border:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
            btn.border:SetBlendMode("ADD")
            btn.border:SetAlpha(0.6)
            btn.border:SetPoint("TOPLEFT", btn, -4, 4)
            btn.border:SetPoint("BOTTOMRIGHT", btn, 4, -4)

            btn.highlight = btn:CreateTexture(nil, "HIGHLIGHT")
            setTextureColor(btn.highlight, 1, 0.82, 0.30, 0.25)
            btn.highlight:SetAllPoints(btn)

            btn:SetScript("OnDragStart", function() MenuFrame:StartMoving() end)
            btn:SetScript("OnDragStop", function()
                MenuFrame:StopMovingOrSizing()
                SaveAnchorPosition(MenuFrame)
            end)

            btn:SetScript("OnEnter", function(self)
                ExpandDock()
                if not self.data then return end
                local isVert = (DavesMobileMenuDB and DavesMobileMenuDB.orientation == "VERTICAL")
                GameTooltip:SetOwner(self, isVert and "ANCHOR_RIGHT" or "ANCHOR_TOP")
                GameTooltip:AddLine(self.data.title, 1, 0.82, 0)
                GameTooltip:AddLine("Left-Click to toggle  |  Right-Click for menu options", 0.7, 0.7, 0.7)
                GameTooltip:Show()
            end)

            btn:SetScript("OnLeave", function()
                GameTooltip:Hide()
                ScheduleCollapseDock()
            end)

            activeDockButtons[i] = btn
        end

        btn.data = data
        btn.icon:SetTexture(data.icon or 134400)
        btn:ClearAllPoints()
        local slotIndex = (i - 1) + startOffset
        local offset = PADDING + (slotIndex * (BUTTON_SIZE + BUTTON_SPACING))
        if isVertical then
            btn:SetPoint("TOPLEFT", MenuFrame, "TOPLEFT", PADDING, -offset)
        else
            btn:SetPoint("TOPLEFT", MenuFrame, "TOPLEFT", offset, -PADDING)
        end

        btn:SetScript("OnClick", function(self, mouseBtn)
            if mouseBtn == "RightButton" then
                if ShowQuickMenu then ShowQuickMenu(self) end
                return
            end
            if self.data and type(self.data.toggleFunc) == "function" then
                self.data.toggleFunc()
            end
        end)

        if showAll then
            btn:Show()
        else
            btn:Hide()
        end
    end

    for i = count + 1, #activeDockButtons do
        activeDockButtons[i]:Hide()
    end

    if DavesMobileMenuDB.showMenu then
        MenuFrame:Show()
    else
        MenuFrame:Hide()
    end
end

-- =========================================================
-- Quick Right-Click Context Menu (Orientation & Hover Mode)
-- =========================================================
ShowQuickMenu = function(anchor)
    if not quickMenu then
        quickMenu = CreateFrame("Frame", "DavesMobileMenuQuickMenu", UIParent, "BackdropTemplate")
        quickMenu:SetSize(210, 96)
        quickMenu:SetFrameStrata("FULLSCREEN_DIALOG")
        quickMenu:SetClampedToScreen(true)
        quickMenu:SetBackdrop({
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        quickMenu:SetBackdropColor(0.08, 0.08, 0.10, 0.97)
        quickMenu:SetBackdropBorderColor(WINDOW_BORDER_COLOR[1], WINDOW_BORDER_COLOR[2], WINDOW_BORDER_COLOR[3], 1)

        local function MakeOpt(yOff, onClick)
            local b = CreateFrame("Button", nil, quickMenu)
            b:SetSize(196, 22)
            b:SetPoint("TOPLEFT", quickMenu, "TOPLEFT", 7, yOff)
            b.hl = b:CreateTexture(nil, "HIGHLIGHT")
            b.hl:SetAllPoints(b)
            setTextureColor(b.hl, 0.35, 0.28, 0.14, 0.45)
            b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            b.text:SetPoint("LEFT", b, "LEFT", 6, 0)
            b:SetScript("OnClick", function()
                onClick()
                quickMenu:Hide()
            end)
            return b
        end

        quickMenu.orientBtn = MakeOpt(-8, function()
            DavesMobileMenuDB.orientation = (DavesMobileMenuDB.orientation == "VERTICAL") and "HORIZONTAL" or "VERTICAL"
            RefreshMenuLayout()
        end)

        quickMenu.collapseBtn = MakeOpt(-32, function()
            DavesMobileMenuDB.collapseMode = not DavesMobileMenuDB.collapseMode
            isExpanded = not DavesMobileMenuDB.collapseMode
            RefreshMenuLayout()
        end)

        quickMenu.resetBtn = MakeOpt(-56, function()
            DavesMobileMenuDB.point = "CENTER"
            DavesMobileMenuDB.relPoint = "CENTER"
            DavesMobileMenuDB.x = 0
            DavesMobileMenuDB.y = -200
            MenuFrame:ClearAllPoints()
            MenuFrame:SetPoint("CENTER", UIParent, "CENTER", 0, -200)
            RefreshMenuLayout()
        end)

        quickMenu:SetScript("OnLeave", function()
            C_Timer.After(0.4, function()
                if quickMenu:IsShown() and not quickMenu:IsMouseOver() then
                    quickMenu:Hide()
                end
            end)
        end)
    end

    if quickMenu:IsShown() then
        quickMenu:Hide()
        return
    end

    local isVert = (DavesMobileMenuDB.orientation == "VERTICAL")
    quickMenu.orientBtn.text:SetText("Layout: |cffffd100" .. (isVert and "Vertical" or "Horizontal") .. "|r (Click to switch)")
    quickMenu.collapseBtn.text:SetText((DavesMobileMenuDB.collapseMode and "|cff44ff44[x]|r " or "|cff888888[ ]|r ") .. "Single-Icon Hover Expand")
    quickMenu.resetBtn.text:SetText("|cffaaaaaaReset Position|r")

    quickMenu:ClearAllPoints()
    quickMenu:SetPoint("BOTTOMLEFT", anchor or MenuFrame, "TOPLEFT", 0, 6)
    quickMenu:Show()
end

-- =========================================================
-- Public Addon Registration Function
-- =========================================================
function DavesMobileMenu_RegisterAddon(id, title, icon, toggleFunc)
    for _, item in ipairs(registeredButtons) do
        if item.id == id then
            item.title = title
            item.icon = icon
            item.toggleFunc = toggleFunc
            RefreshMenuLayout()
            return
        end
    end

    table.insert(registeredButtons, {
        id = id,
        title = title,
        icon = icon,
        toggleFunc = toggleFunc
    })

    RefreshMenuLayout()
end

--- =========================================================
-- Built-In Registrations for Dave's AddOns (Dynamic Check)
-- =========================================================
local function RegisterDefaultAddons()
    local function isLoaded(name)
        if C_AddOns and C_AddOns.IsAddOnLoaded then
            return C_AddOns.IsAddOnLoaded(name)
        elseif IsAddOnLoaded then
            return IsAddOnLoaded(name)
        end
        return false
    end

    -- 1. Dave's Notes (Only shows if DavesNotes is active)
    if isLoaded("DavesNotes") then
        DavesMobileMenu_RegisterAddon("DavesNotes", "Dave's Notes", 134331, function()
            if SlashCmdList and SlashCmdList["DAVESNOTES"] then
                SlashCmdList["DAVESNOTES"]("")
            end
        end)
    end

    -- 2. Dave's Bags (Only shows if DavesBags is active)
    if isLoaded("DavesBags") then
        DavesMobileMenu_RegisterAddon("DavesBags", "Dave's Bags", "Interface\\Icons\\INV_Misc_Bag_08", function()
            if SlashCmdList and SlashCmdList["DAVESBAGS"] then
                SlashCmdList["DAVESBAGS"]("")
            end
        end)
    end

    -- 3. Dave's Gather (Only shows if DavesGather is active)
    if isLoaded("DavesGather") then
        DavesMobileMenu_RegisterAddon("DavesGather", "Dave's Gather", 134440, function()
            if type(DavesGather_Toggle) == "function" then
                DavesGather_Toggle()
            elseif SlashCmdList and SlashCmdList["DAVESGATHER"] then
                SlashCmdList["DAVESGATHER"]("")
            end
        end)
    end

    -- 4. Dave's Quests (Only shows if DavesQuests is active)
    if isLoaded("DavesQuests") then
        DavesMobileMenu_RegisterAddon("DavesQuests", "Dave's Quests", "Interface\\Icons\\INV_Misc_Book_08", function()
            if SlashCmdList and SlashCmdList["DAVESQUESTS"] then
                SlashCmdList["DAVESQUESTS"]("")
            end
        end)
    end

    -- 5. Dave's Pac (Only shows if DavesPac is active)
    if isLoaded("DavesPac") then
        DavesMobileMenu_RegisterAddon("DavesPac", "Dave's Pac", 133872, function()
            if SlashCmdList and SlashCmdList["DAVESPAC"] then
                SlashCmdList["DAVESPAC"]("")
            end
        end)
    end

    -- 6. Dave's Wallet (Only shows if DavesWallet is active)
    if isLoaded("DavesWallet") then
        DavesMobileMenu_RegisterAddon("DavesWallet", "Dave's Wallet", 133784, function()
            if SlashCmdList and SlashCmdList["DAVESWALLET"] then
                SlashCmdList["DAVESWALLET"]("")
            end
        end)
    end

    -- 7. Dave's Auctioner (Only shows if DavesAuctioner is active)
    if isLoaded("DavesAuctioner") then
        DavesMobileMenu_RegisterAddon("DavesAuctioner", "Dave's Auctioner", "Interface\\Icons\\INV_Hammer_04", function()
            print("|cff00ff00Dave's Auctioner:|r Open any Auctioneer at an Auction House to trade!")
        end)
    end

    -- 8. Dave's Aggro (Only shows if DavesAggro is active)
    if isLoaded("DavesAggro") then
        DavesMobileMenu_RegisterAddon("DavesAggro", "Dave's Aggro", 132090, function()
            if SlashCmdList and SlashCmdList["DAVESAGGRO"] then
                SlashCmdList["DAVESAGGRO"]("")
            end
        end)
    end

    -- 9. Dave's Tackle Box (Only shows if DavesTackleBox is active)
    if isLoaded("DavesTackleBox") then
        DavesMobileMenu_RegisterAddon("DavesTackleBox", "Dave's Tackle Box", "Interface\\Icons\\Trade_Fishing", function()
            if SlashCmdList and SlashCmdList["DAVESTACKLEBOX"] then
                SlashCmdList["DAVESTACKLEBOX"]("")
            end
        end)
    end

    -- 10. Dave's SpellCheck (Only shows if DavesSpellCheck is active)
    if isLoaded("DavesSpellCheck") then
        DavesMobileMenu_RegisterAddon("DavesSpellCheck", "Dave's SpellCheck", "Interface\\Icons\\INV_Misc_Book_09", function()
            if SlashCmdList and SlashCmdList["DAVESSPELLCHECK"] then
                SlashCmdList["DAVESSPELLCHECK"]("")
            end
        end)
    end
end

-- =========================================================
-- Modern WoW Options Menu Integration
-- =========================================================
local function BuildSettingsPanel()
    local panel = CreateFrame("Frame", "DavesMobileMenuSettingsPanel")
    panel.name = "Dave's Mobile Menu"

    local header = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    header:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -16)
    header:SetText("Dave's Mobile Menu Configuration")

    local desc = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    desc:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -8)
    desc:SetText("Configure the on-screen utility dock for all Dave's AddOns.")

    -- Checkbox: Show / Hide Menu
    local checkTemplate = "UICheckButtonTemplate"
    local checkBtn = CreateFrame("CheckButton", "DavesMobileMenuShowCheck", panel, checkTemplate)
    checkBtn:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", -2, -16)

    local checkText = _G[checkBtn:GetName() .. "Text"]
    if not checkText then
        checkText = checkBtn:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        checkText:SetPoint("LEFT", checkBtn, "RIGHT", 4, 1)
        checkBtn.text = checkText
    end
    checkText:SetText("Display On-Screen Menu")

    checkBtn:SetScript("OnShow", function(self)
        self:SetChecked(DavesMobileMenuDB.showMenu)
    end)

    checkBtn:SetScript("OnClick", function(self)
        local isChecked = self:GetChecked()
        DavesMobileMenuDB.showMenu = isChecked
        if isChecked then
            MenuFrame:Show()
        else
            MenuFrame:Hide()
        end
    end)

    -- Checkbox: Vertical Orientation
    local vertCheck = CreateFrame("CheckButton", "DavesMobileMenuVertCheck", panel, checkTemplate)
    vertCheck:SetPoint("TOPLEFT", checkBtn, "BOTTOMLEFT", 0, -10)
    local vertText = _G[vertCheck:GetName() .. "Text"] or vertCheck:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    vertText:SetPoint("LEFT", vertCheck, "RIGHT", 4, 1)
    vertText:SetText("Vertical Layout (Unchecked = Horizontal)")
    vertCheck:SetScript("OnShow", function(self)
        self:SetChecked(DavesMobileMenuDB.orientation == "VERTICAL")
    end)
    vertCheck:SetScript("OnClick", function(self)
        DavesMobileMenuDB.orientation = self:GetChecked() and "VERTICAL" or "HORIZONTAL"
        RefreshMenuLayout()
    end)

    -- Checkbox: Single-Icon Hover Expand Mode
    local collapseCheck = CreateFrame("CheckButton", "DavesMobileMenuCollapseCheck", panel, checkTemplate)
    collapseCheck:SetPoint("TOPLEFT", vertCheck, "BOTTOMLEFT", 0, -10)
    local collapseText = _G[collapseCheck:GetName() .. "Text"] or collapseCheck:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    collapseText:SetPoint("LEFT", collapseCheck, "RIGHT", 4, 1)
    collapseText:SetText("Single-Icon Mode (Expand on Mouse-Over)")
    collapseCheck:SetScript("OnShow", function(self)
        self:SetChecked(DavesMobileMenuDB.collapseMode and true or false)
    end)
    collapseCheck:SetScript("OnClick", function(self)
        DavesMobileMenuDB.collapseMode = self:GetChecked() and true or false
        isExpanded = not DavesMobileMenuDB.collapseMode
        RefreshMenuLayout()
    end)

    -- Reset Position Button
    local resetBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    resetBtn:SetSize(130, 24)
    resetBtn:SetPoint("TOPLEFT", collapseCheck, "BOTTOMLEFT", 0, -16)
    resetBtn:SetText("Reset Position")
    resetBtn:SetScript("OnClick", function()
        DavesMobileMenuDB.point = "CENTER"
        DavesMobileMenuDB.relPoint = "CENTER"
        DavesMobileMenuDB.x = 0
        DavesMobileMenuDB.y = -200
        MenuFrame:ClearAllPoints()
        MenuFrame:SetPoint("CENTER", UIParent, "CENTER", 0, -200)
    end)

    -- Modern Settings API registration
    if Settings and Settings.RegisterCanvasLayoutCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, "Dave's Mobile Menu")
        Settings.RegisterAddOnCategory(category)
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end
end

-- =========================================================
-- Initialization
-- =========================================================
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:SetScript("OnEvent", function()
    -- Ensure SavedVariables defaults exist after disk load
    DavesMobileMenuDB = DavesMobileMenuDB or {}
    if DavesMobileMenuDB.showMenu == nil then DavesMobileMenuDB.showMenu = true end
    if DavesMobileMenuDB.x == nil then DavesMobileMenuDB.x = 0 end
    if DavesMobileMenuDB.y == nil then DavesMobileMenuDB.y = -200 end
    if DavesMobileMenuDB.orientation == nil then DavesMobileMenuDB.orientation = "HORIZONTAL" end
    if DavesMobileMenuDB.collapseMode == nil then DavesMobileMenuDB.collapseMode = false end

    -- Restore saved position
    local pt = DavesMobileMenuDB.point or "CENTER"
    local rpt = DavesMobileMenuDB.relPoint or "CENTER"
    local x = DavesMobileMenuDB.x or 0
    local y = DavesMobileMenuDB.y or -200
    MenuFrame:ClearAllPoints()
    MenuFrame:SetPoint(pt, UIParent, rpt, x, y)

    isExpanded = not (DavesMobileMenuDB.collapseMode and true or false)
    RegisterDefaultAddons()
    BuildSettingsPanel()
    RefreshMenuLayout()
end)

SLASH_DAVESMOBILEMENU1 = "/dmenu"
SLASH_DAVESMOBILEMENU2 = "/davesmenu"
SlashCmdList["DAVESMOBILEMENU"] = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    if msg == "vertical" or msg == "v" then
        DavesMobileMenuDB.orientation = "VERTICAL"
        RefreshMenuLayout()
        print("|cffffd100[Dave's Mobile Menu]|r Switched to Vertical layout.")
        return
    elseif msg == "horizontal" or msg == "h" then
        DavesMobileMenuDB.orientation = "HORIZONTAL"
        RefreshMenuLayout()
        print("|cffffd100[Dave's Mobile Menu]|r Switched to Horizontal layout.")
        return
    elseif msg == "collapse" or msg == "hover" then
        DavesMobileMenuDB.collapseMode = not DavesMobileMenuDB.collapseMode
        isExpanded = not DavesMobileMenuDB.collapseMode
        RefreshMenuLayout()
        print("|cffffd100[Dave's Mobile Menu]|r Single-Icon Hover Mode: " .. (DavesMobileMenuDB.collapseMode and "ON" or "OFF"))
        return
    end
    DavesMobileMenuDB.showMenu = not DavesMobileMenuDB.showMenu
    if DavesMobileMenuDB.showMenu then
        MenuFrame:Show()
    else
        MenuFrame:Hide()
    end
end