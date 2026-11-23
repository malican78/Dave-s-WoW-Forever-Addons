-- =========================================================
-- Dave's Auctioner - Core & Framework
-- =========================================================

local addonName, DA = ...
_G.DavesAuctioner = DA

-- Default Database
local function InitDB()
    DavesAuctionerDB = DavesAuctionerDB or {}
    DavesAuctionerDB.prices = DavesAuctionerDB.prices or {}
    DavesAuctionerDB.lastScanTime = DavesAuctionerDB.lastScanTime or 0
    DavesAuctionerDB.settings = DavesAuctionerDB.settings or {
        defaultDuration = 3, -- 3 = 24 hours
        autoUndercut = 1,    -- 1 copper
    }
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" and arg1 == addonName then
        InitDB()
        
        -- Register with Dave's Mobile Menu if present
        if type(DavesMobileMenu_RegisterAddon) == "function" then
            DavesMobileMenu_RegisterAddon("DavesAuctioner", "Dave's Auctioner", 133784, function()
                print("|cff00ff00Dave's Auctioner:|r Open any Auctioneer at an Auction House to trade!")
            end)
        end
    end
end)

-- Slash Commands
SLASH_DAVESAUCTIONER1 = "/dauction"
SLASH_DAVESAUCTIONER2 = "/da"
SlashCmdList["DAVESAUCTIONER"] = function(msg)
    local cmd = msg and msg:lower():match("^%s*(.-)%s*$")
    if cmd == "scan" then
        if DA.StartFullScan then DA.StartFullScan() end
    elseif cmd == "clear" then
        DavesAuctionerDB.prices = {}
        print("|cff00ff00Dave's Auctioner:|r Market price database cleared.")
    else
        print("|cff00ff00Dave's Auctioner 2.0|r commands:")
        print("  |cff00ff00/da scan|r - Start full market scan (when at AH)")
        print("  |cff00ff00/da clear|r - Clear cached price database")
    end
end

-- =========================================================
-- Currency Formatter
-- =========================================================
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
-- Smart Price Retriever (AH Cache -> Auctionator -> Fair Fallback)
-- =========================================================
function DA.GetPrice(itemID)
    if not itemID then return nil, false end
    
    -- 1. Check Dave's own scanned market prices
    if DavesAuctionerDB and DavesAuctionerDB.prices and DavesAuctionerDB.prices[itemID] and DavesAuctionerDB.prices[itemID] > 0 then
        return DavesAuctionerDB.prices[itemID], true
    end
    
    -- 2. Inter-addon bridge: Check Auctionator's database if installed
    if Auctionator and Auctionator.API and Auctionator.API.v1 and Auctionator.API.v1.GetAuctionPriceByItemID then
        local p = Auctionator.API.v1.GetAuctionPriceByItemID("DavesAuctioner", itemID)
        if p and p > 0 then
            DavesAuctionerDB.prices[itemID] = p
            return p, true
        end
    end
    
    -- 3. Fallback calculation for rare unlisted recipes, gear, or quest items
    local sellPrice, quality
    if C_Item and C_Item.GetItemInfo then
        local _, _, q, _, _, _, _, _, _, _, sp = C_Item.GetItemInfo(itemID)
        quality, sellPrice = q, sp
    elseif GetItemInfo then
        local _, _, q, _, _, _, _, _, _, _, sp = GetItemInfo(itemID)
        quality, sellPrice = q, sp
    end
    
    local fallback = nil
    if sellPrice and sellPrice > 0 then
        fallback = math.max(sellPrice * 3, 2000)
    elseif quality then
        if quality >= 4 then fallback = 250000      -- Epic: 25g
        elseif quality == 3 then fallback = 50000   -- Rare: 5g
        elseif quality == 2 then fallback = 10000   -- Uncommon: 1g
        elseif quality >= 1 then fallback = 2500    -- Common: 25s
        end
    else
        fallback = 5000 -- 50s
    end
    
    return fallback or 5000, false -- false denotes estimated/fallback price
end

-- =========================================================
-- Master Frame & Tab Integration
-- =========================================================
local ahFrame = CreateFrame("Frame")
ahFrame:RegisterEvent("AUCTION_HOUSE_SHOW")
ahFrame:RegisterEvent("AUCTION_HOUSE_CLOSED")

ahFrame:SetScript("OnEvent", function(self, event)
    if event == "AUCTION_HOUSE_SHOW" then
        local parent = AuctionFrame or AuctionHouseFrame
        if not parent or DA.MasterFrame then return end
        
        -- Master Content Frame (Opaque dark canvas that covers native sub-panels)
        local master = CreateFrame("Frame", "DavesAuctionerMasterFrame", parent)
        master:SetPoint("TOPLEFT", parent, "TOPLEFT", 14, -30)
        master:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -34, 38)
        master:SetFrameStrata("HIGH")
        master:SetFrameLevel(parent:GetFrameLevel() + 50)
        master:Hide()
        DA.MasterFrame = master

        -- Solid opaque background so native AH elements never bleed through
        local bg = master:CreateTexture(nil, "BACKGROUND", nil, -8)
        bg:SetAllPoints()
        bg:SetColorTexture(0.08, 0.08, 0.08, 1.0)

        -- Header Bar
        local header = CreateFrame("Frame", nil, master)
        header:SetPoint("TOPLEFT", master, "TOPLEFT", 0, 0)
        header:SetPoint("TOPRIGHT", master, "TOPRIGHT", 0, 0)
        header:SetHeight(42)

        local headerBg = header:CreateTexture(nil, "BACKGROUND")
        headerBg:SetAllPoints()
        headerBg:SetColorTexture(0.12, 0.12, 0.12, 1.0)
        
        local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("LEFT", header, "LEFT", 10, 0)
        title:SetText("|cff00ff00Dave's|r Auctioner")

        -- Mode Switch: Sell Mode
        local sellBtn = CreateFrame("Button", "DavesAuctionerSellModeBtn", header, "UIPanelButtonTemplate")
        sellBtn:SetSize(85, 24)
        sellBtn:SetPoint("LEFT", title, "RIGHT", 25, 0)
        sellBtn:SetText("Quick Sell")

        -- Mode Switch: Buy Mode
        local buyBtn = CreateFrame("Button", "DavesAuctionerBuyModeBtn", header, "UIPanelButtonTemplate")
        buyBtn:SetSize(85, 24)
        buyBtn:SetPoint("LEFT", sellBtn, "RIGHT", 6, 0)
        buyBtn:SetText("Search & Buy")

        -- Scan Market Button (Full server replication with cooldown)
        local scanBtn = CreateFrame("Button", "DavesAuctionerFullScanBtn", header, "UIPanelButtonTemplate")
        scanBtn:SetSize(95, 24)
        scanBtn:SetPoint("RIGHT", header, "RIGHT", -10, 0)
        scanBtn:SetText("Scan Market")
        DA.ScanButton = scanBtn

        -- Scan Bags Button (No cooldown! Scans items currently in bags)
        local scanBagsBtn = CreateFrame("Button", "DavesAuctionerScanBagsBtn", header, "UIPanelButtonTemplate")
        scanBagsBtn:SetSize(85, 24)
        scanBagsBtn:SetPoint("RIGHT", scanBtn, "LEFT", -6, 0)
        scanBagsBtn:SetText("Scan Bags")
        DA.ScanBagsButton = scanBagsBtn

        scanBagsBtn:SetScript("OnClick", function()
            if DA.StartBagScan then
                DA.StartBagScan()
            end
        end)

        -- Cooldown Updater on Header
        local tickerTime = 0
        header:SetScript("OnUpdate", function(self, elapsed)
            tickerTime = tickerTime + elapsed
            if tickerTime > 1.0 then
                tickerTime = 0
                if DA.UpdateScanButtonState then
                    DA.UpdateScanButtonState()
                end
            end
        end)

        scanBtn:SetScript("OnClick", function()
            if DA.StartFullScan then
                DA.StartFullScan()
            end
        end)

        -- Mode Switch Logic
        function DA.SetMode(mode)
            if mode == "SELL" then
                sellBtn:LockHighlight()
                buyBtn:UnlockHighlight()
                if DavesAuctionerSellFrame then DavesAuctionerSellFrame:Show() end
                if DavesAuctionerBuyFrame then DavesAuctionerBuyFrame:Hide() end
            else
                buyBtn:LockHighlight()
                sellBtn:UnlockHighlight()
                if DavesAuctionerSellFrame then DavesAuctionerSellFrame:Hide() end
                if DavesAuctionerBuyFrame then DavesAuctionerBuyFrame:Show() end
            end
        end

        sellBtn:SetScript("OnClick", function() DA.SetMode("SELL") end)
        buyBtn:SetScript("OnClick", function() DA.SetMode("BUY") end)

        master:SetScript("OnShow", function()
            DA.SetMode("SELL")
            if DA.UpdateScanButtonState then DA.UpdateScanButtonState() end
        end)

        -- Create Bottom Tab (Clean attachment)
        local tabBtn = CreateFrame("Button", "DavesAuctionerTab", parent, "UIPanelButtonTemplate")
        tabBtn:SetSize(90, 24)
        tabBtn:SetText("Dave's AH")
        
        if parent.AuctionsTab then
            tabBtn:SetPoint("LEFT", parent.AuctionsTab, "RIGHT", 5, 0)
        elseif _G[parent:GetName() .. "Tab3"] then
            tabBtn:SetPoint("LEFT", _G[parent:GetName() .. "Tab3"], "RIGHT", 5, 0)
        else
            tabBtn:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 260, -28)
        end

        tabBtn:SetScript("OnClick", function()
            if master:IsShown() then
                master:Hide()
                tabBtn:UnlockHighlight()
                if parent.BuyTab then parent.BuyTab:Click() end
                return
            end
            
            -- Hide ALL native Modern & Classic AH views so nothing bleeds through
            if AuctionFrameBrowse then AuctionFrameBrowse:Hide() end
            if AuctionFrameBid then AuctionFrameBid:Hide() end
            if AuctionFrameAuctions then AuctionFrameAuctions:Hide() end
            if parent.BrowseResultsFrame then parent.BrowseResultsFrame:Hide() end
            if parent.ItemSellFrame then parent.ItemSellFrame:Hide() end
            if parent.CommoditiesSellFrame then parent.CommoditiesSellFrame:Hide() end
            if parent.AuctionsFrame then parent.AuctionsFrame:Hide() end
            if parent.ItemBuyFrame then parent.ItemBuyFrame:Hide() end
            if parent.CommoditiesBuyFrame then parent.CommoditiesBuyFrame:Hide() end
            if parent.SearchBar then parent.SearchBar:Hide() end
            if parent.CategoriesList then parent.CategoriesList:Hide() end
            
            tabBtn:LockHighlight()
            master:Show()
        end)

        -- Hook native tabs so Dave's view hides and unlocks highlight when clicked
        for i = 1, 4 do
            local tab = _G[parent:GetName() .. "Tab" .. i]
            if tab and tab ~= tabBtn then
                tab:HookScript("OnClick", function()
                    if master:IsShown() then
                        master:Hide()
                        tabBtn:UnlockHighlight()
                    end
                end)
            end
        end
        if parent.BuyTab then parent.BuyTab:HookScript("OnClick", function() if master:IsShown() then master:Hide(); tabBtn:UnlockHighlight() end end) end
        if parent.SellTab then parent.SellTab:HookScript("OnClick", function() if master:IsShown() then master:Hide(); tabBtn:UnlockHighlight() end end) end
        if parent.AuctionsTab then parent.AuctionsTab:HookScript("OnClick", function() if master:IsShown() then master:Hide(); tabBtn:UnlockHighlight() end end) end

        -- Initialize Sub-Panels
        if DA.InitSellTab then DA.InitSellTab(master) end
        if DA.InitBuyTab then DA.InitBuyTab(master) end
    end
end)
