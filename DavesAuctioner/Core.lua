-- =========================================================
-- Dave's Auctioner 3.0 - Core & Tackle-Box Master UI
-- =========================================================

local addonName, DA = ...
_G.DavesAuctioner = DA

-- Theme Colors (Matched to Dave's Tackle Box / Dave's Suite)
DA.BORDER_COLOR = { 0.48, 0.36, 0.22 }
DA.GOLD_COLOR = { 1, 0.82, 0.30 }
DA.MUTED_GOLD = { 0.95, 0.82, 0.48 }

function DA.SetTexColor(tex, r, g, b, a)
    tex:SetTexture("Interface\\Buttons\\WHITE8X8")
    tex:SetVertexColor(r, g, b, a or 1)
end

function DA.CreateBorder(frame, color, thickness)
    thickness = thickness or 2
    color = color or DA.BORDER_COLOR
    local sides = {
        { "TOPLEFT", "TOPRIGHT", true },
        { "BOTTOMLEFT", "BOTTOMRIGHT", true },
        { "TOPLEFT", "BOTTOMLEFT", false },
        { "TOPRIGHT", "BOTTOMRIGHT", false },
    }
    for _, s in ipairs(sides) do
        local t = frame:CreateTexture(nil, "BORDER")
        DA.SetTexColor(t, color[1], color[2], color[3], 1)
        t:SetPoint(s[1], frame, s[1])
        t:SetPoint(s[2], frame, s[2])
        if s[3] then t:SetHeight(thickness) else t:SetWidth(thickness) end
    end
end

function DA.ApplyBackdrop(frame)
    local bg = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    bg:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Background")
    bg:SetAllPoints(frame)
    if bg.SetHorizTile then bg:SetHorizTile(true) end
    if bg.SetVertTile then bg:SetVertTile(true) end
    frame._bg = bg
end

-- Safe Item Info Helpers (Modern 11.x / 12.x / Forever 1.60.1)
function DA.GetItemInfo(item)
    if C_Item and C_Item.GetItemInfo then return C_Item.GetItemInfo(item) end
    if GetItemInfo then return GetItemInfo(item) end
    return nil
end

function DA.GetItemIcon(itemID)
    if C_Item and C_Item.GetItemIconByID then return C_Item.GetItemIconByID(itemID) end
    if GetItemIcon then return GetItemIcon(itemID) end
    return "Interface\\Icons\\INV_Misc_QuestionMark"
end

function DA.GetQualityHex(quality)
    if not quality then return "ffffffff" end
    local fn = (C_Item and C_Item.GetItemQualityColor) or GetItemQualityColor
    if fn then
        local _, _, _, hex = fn(quality)
        if hex then return hex end
    end
    return "ffffffff"
end

function DA.FormatMoney(copper)
    if not copper or copper == 0 then return "|cffeda55f0c|r" end
    copper = math.floor(copper)
    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    local c = copper % 100
    local str = ""
    if g > 0 then str = str .. "|cffffd700" .. g .. "g|r " end
    if s > 0 then str = str .. "|cffc7c7cf" .. s .. "s|r " end
    if c > 0 or str == "" then str = str .. "|cffeda55f" .. c .. "c|r" end
    return str:match("^%s*(.-)%s*$")
end

-- =========================================================
-- Database Initialization
-- =========================================================
local function InitDB()
    DavesAuctionerDB = DavesAuctionerDB or {}
    DavesAuctionerDB.prices = DavesAuctionerDB.prices or {}
    DavesAuctionerDB.avgPrices = DavesAuctionerDB.avgPrices or {}
    DavesAuctionerDB.ignored = DavesAuctionerDB.ignored or {}
    DavesAuctionerDB.lastScanTime = DavesAuctionerDB.lastScanTime or 0
    if not DavesAuctionerDB.shoppingLists or #DavesAuctionerDB.shoppingLists == 0 then
        DavesAuctionerDB.shoppingLists = {
            { name = "Consumables & Mats", items = { "Linen Cloth", "Copper Ore", "Healing Potion" } },
            { name = "Recipes & Gear",     items = { "Recipe:", "Pattern:", "Formula:" } },
        }
    end
end

function DA.RecordPrice(itemID, unitPrice)
    if not itemID or not unitPrice or unitPrice <= 0 then return end
    InitDB()
    unitPrice = math.floor(unitPrice)
    DavesAuctionerDB.prices[itemID] = unitPrice
    local oldAvg = DavesAuctionerDB.avgPrices[itemID]
    if oldAvg and oldAvg > 0 then
        DavesAuctionerDB.avgPrices[itemID] = math.floor((oldAvg * 0.70) + (unitPrice * 0.30))
    else
        DavesAuctionerDB.avgPrices[itemID] = unitPrice
    end
end

function DA.GetPrice(itemID)
    if not itemID then return nil, false, nil end
    InitDB()
    local avg = DavesAuctionerDB.avgPrices[itemID]
    if DavesAuctionerDB.prices[itemID] and DavesAuctionerDB.prices[itemID] > 0 then
        return DavesAuctionerDB.prices[itemID], true, avg
    end
    if Auctionator and Auctionator.API and Auctionator.API.v1 and Auctionator.API.v1.GetAuctionPriceByItemID then
        local p = Auctionator.API.v1.GetAuctionPriceByItemID("DavesAuctioner", itemID)
        if p and p > 0 then
            DA.RecordPrice(itemID, p)
            return p, true, DavesAuctionerDB.avgPrices[itemID]
        end
    end
    local _, _, quality, _, _, _, _, _, _, _, sellPrice = DA.GetItemInfo(itemID)
    local fb = nil
    if sellPrice and sellPrice > 0 then
        fb = math.max(sellPrice * 3, 2000)
    elseif quality then
        if quality >= 4 then fb = 250000
        elseif quality == 3 then fb = 50000
        elseif quality == 2 then fb = 10000
        elseif quality >= 1 then fb = 2500
        end
    end
    return fb or 5000, false, avg
end

-- =========================================================
-- Startup & Slash Commands
-- =========================================================
local bootFrame = CreateFrame("Frame")
bootFrame:RegisterEvent("ADDON_LOADED")
bootFrame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == addonName then
        InitDB()
        if type(DavesMobileMenu_RegisterAddon) == "function" then
            DavesMobileMenu_RegisterAddon("DavesAuctioner", "Dave's Auctioner", "Interface\\Icons\\INV_Hammer_04", function()
                print("|cffffd100[Dave's Auctioner]|r Open any Auctioneer to use Rapid Sell, Undercut Checker & Shopping Lists!")
            end)
        end
    end
end)

SLASH_DAVESAUCTIONER1 = "/dauction"
SLASH_DAVESAUCTIONER2 = "/da"
SlashCmdList["DAVESAUCTIONER"] = function(msg)
    local cmd = msg and msg:lower():match("^%s*(.-)%s*$")
    if cmd == "scan" then
        if DA.StartFullScan then DA.StartFullScan() end
    elseif cmd == "clear" then
        InitDB()
        DavesAuctionerDB.prices = {}
        DavesAuctionerDB.avgPrices = {}
        print("|cffffd100[Dave's Auctioner]|r Market price database cleared.")
    else
        print("|cffffd100[Dave's Auctioner 3.0]|r Commands: |cffffffff/da scan|r | |cffffffff/da clear|r")
    end
end

-- =========================================================
-- Master Tackle-Box-Styled AH Tab Frame
-- =========================================================
local ahFrame = CreateFrame("Frame")
ahFrame:RegisterEvent("AUCTION_HOUSE_SHOW")
ahFrame:RegisterEvent("AUCTION_HOUSE_CLOSED")

ahFrame:SetScript("OnEvent", function(_, event)
    if event == "AUCTION_HOUSE_CLOSED" then
        if DA.MasterFrame then DA.MasterFrame:Hide() end
        if DA.TabButton then DA.TabButton:UnlockHighlight() end
        return
    end

    if event == "AUCTION_HOUSE_SHOW" then
        local parent = AuctionHouseFrame or AuctionFrame
        if not parent or DA.MasterFrame then return end

        local master = CreateFrame("Frame", "DavesAuctionerMasterFrame", parent)
        master:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, -26)
        master:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -12, 34)
        master:SetFrameStrata("HIGH")
        master:SetFrameLevel(parent:GetFrameLevel() + 50)
        master:EnableMouse(true)
        DA.ApplyBackdrop(master)
        DA.CreateBorder(master, DA.BORDER_COLOR, 2)
        master:Hide()
        DA.MasterFrame = master

        -- Header Bar (40px, Tackle-Box Style)
        local header = CreateFrame("Frame", nil, master)
        header:SetPoint("TOPLEFT", master, "TOPLEFT", 4, -4)
        header:SetPoint("TOPRIGHT", master, "TOPRIGHT", -4, -4)
        header:SetHeight(40)
        DA.ApplyBackdrop(header)
        DA.CreateBorder(header, DA.BORDER_COLOR, 2)

        local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("LEFT", header, "LEFT", 12, 0)
        title:SetText("|cffffd100Dave's|r Auctioner")

        -- 3 Focused Superpower Tabs
        local tabSell = CreateFrame("Button", nil, header, "UIPanelButtonTemplate")
        tabSell:SetSize(96, 24)
        tabSell:SetPoint("LEFT", title, "RIGHT", 20, 0)
        tabSell:SetText("Rapid Sell")

        local tabUndercut = CreateFrame("Button", nil, header, "UIPanelButtonTemplate")
        tabUndercut:SetSize(102, 24)
        tabUndercut:SetPoint("LEFT", tabSell, "RIGHT", 6, 0)
        tabUndercut:SetText("Undercuts")

        local tabShop = CreateFrame("Button", nil, header, "UIPanelButtonTemplate")
        tabShop:SetSize(108, 24)
        tabShop:SetPoint("LEFT", tabUndercut, "RIGHT", 6, 0)
        tabShop:SetText("Shopping Lists")

        -- Right Side: Scan Market + Scan Bags
        local scanBtn = CreateFrame("Button", "DavesAuctionerFullScanBtn", header, "UIPanelButtonTemplate")
        scanBtn:SetSize(102, 24)
        scanBtn:SetPoint("RIGHT", header, "RIGHT", -10, 0)
        scanBtn:SetText("Scan Market")
        scanBtn:SetScript("OnClick", function() if DA.StartFullScan then DA.StartFullScan() end end)
        DA.ScanButton = scanBtn

        local scanBagsBtn = CreateFrame("Button", "DavesAuctionerScanBagsBtn", header, "UIPanelButtonTemplate")
        scanBagsBtn:SetSize(86, 24)
        scanBagsBtn:SetPoint("RIGHT", scanBtn, "LEFT", -6, 0)
        scanBagsBtn:SetText("Scan Bags")
        scanBagsBtn:SetScript("OnClick", function() if DA.StartBagScan then DA.StartBagScan() end end)
        DA.ScanBagsButton = scanBagsBtn

        local ticker = 0
        header:SetScript("OnUpdate", function(_, elapsed)
            ticker = ticker + elapsed
            if ticker >= 1.0 then
                ticker = 0
                if DA.UpdateScanButtonState then DA.UpdateScanButtonState() end
            end
        end)

        -- Mode Switching
        function DA.SetMode(mode)
            tabSell:UnlockHighlight()
            tabUndercut:UnlockHighlight()
            tabShop:UnlockHighlight()
            if DA.RapidSellFrame then DA.RapidSellFrame:Hide() end
            if DA.UndercutFrame then DA.UndercutFrame:Hide() end
            if DA.ShoppingFrame then DA.ShoppingFrame:Hide() end

            if mode == "UNDERCUT" then
                tabUndercut:LockHighlight()
                if DA.UndercutFrame then DA.UndercutFrame:Show() end
                if DA.RefreshUndercuts then DA.RefreshUndercuts() end
            elseif mode == "SHOP" then
                tabShop:LockHighlight()
                if DA.ShoppingFrame then DA.ShoppingFrame:Show() end
                if DA.RefreshShoppingUI then DA.RefreshShoppingUI() end
            else
                tabSell:LockHighlight()
                if DA.RapidSellFrame then DA.RapidSellFrame:Show() end
                if DA.RefreshRapidSellGrid then DA.RefreshRapidSellGrid() end
            end
        end

        tabSell:SetScript("OnClick", function() DA.SetMode("SELL") end)
        tabUndercut:SetScript("OnClick", function() DA.SetMode("UNDERCUT") end)
        tabShop:SetScript("OnClick", function() DA.SetMode("SHOP") end)

        master:SetScript("OnShow", function()
            DA.SetMode("SELL")
            if DA.UpdateScanButtonState then DA.UpdateScanButtonState() end
        end)

        -- Bottom Tab Button on Blizzard AH
        local tabBtn = CreateFrame("Button", "DavesAuctionerTab", parent, "UIPanelButtonTemplate")
        tabBtn:SetSize(96, 24)
        tabBtn:SetText("Dave's AH")
        if parent.AuctionsTab then
            tabBtn:SetPoint("LEFT", parent.AuctionsTab, "RIGHT", 6, 0)
        elseif _G[parent:GetName() .. "Tab3"] then
            tabBtn:SetPoint("LEFT", _G[parent:GetName() .. "Tab3"], "RIGHT", 6, 0)
        else
            tabBtn:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 260, -28)
        end
        DA.TabButton = tabBtn

        local function HideNativePanels()
            if parent.BrowseResultsFrame then parent.BrowseResultsFrame:Hide() end
            if parent.ItemSellFrame then parent.ItemSellFrame:Hide() end
            if parent.CommoditiesSellFrame then parent.CommoditiesSellFrame:Hide() end
            if parent.AuctionsFrame then parent.AuctionsFrame:Hide() end
            if parent.ItemBuyFrame then parent.ItemBuyFrame:Hide() end
            if parent.CommoditiesBuyFrame then parent.CommoditiesBuyFrame:Hide() end
            if parent.SearchBar then parent.SearchBar:Hide() end
            if parent.CategoriesList then parent.CategoriesList:Hide() end
        end

        tabBtn:SetScript("OnClick", function()
            if master:IsShown() then
                master:Hide()
                tabBtn:UnlockHighlight()
                if parent.BuyTab then parent.BuyTab:Click() end
                return
            end
            HideNativePanels()
            tabBtn:LockHighlight()
            master:Show()
        end)

        if parent.BuyTab then parent.BuyTab:HookScript("OnClick", function() master:Hide(); tabBtn:UnlockHighlight() end) end
        if parent.SellTab then parent.SellTab:HookScript("OnClick", function() master:Hide(); tabBtn:UnlockHighlight() end) end
        if parent.AuctionsTab then parent.AuctionsTab:HookScript("OnClick", function() master:Hide(); tabBtn:UnlockHighlight() end) end

        -- Build the 3 Sub-Tabs
        if DA.InitRapidSellTab then DA.InitRapidSellTab(master) end
        if DA.InitUndercutTab then DA.InitUndercutTab(master) end
        if DA.InitShoppingTab then DA.InitShoppingTab(master) end
    end
end)
