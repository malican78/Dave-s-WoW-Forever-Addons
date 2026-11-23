-- =========================================================
-- Dave's Auctioner - Modern AH Engine (C_AuctionHouse)
-- =========================================================

local addonName, DA = ...

local engineFrame = CreateFrame("Frame")
local isFullScanning = false
local scanStartTime = 0

local isBagScanning = false
local bagScanQueue = {}
local currentBagScanItem = nil
local bagScanUpdated = 0
local bagScanTimeout = nil

local competitionCallback = nil
local competitionItemID = nil
local browseCallback = nil

-- =========================================================
-- Bag Helper
-- =========================================================
function DA.GetMaxBagIndex()
    local maxBag = (Constants and Constants.InventoryConstants and Constants.InventoryConstants.NumBagSlots) or NUM_BAG_SLOTS or 4
    return NUM_TOTAL_EQUIPPED_BAG_SLOTS or (Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag) or maxBag
end

local function MakeKey(itemID, itemLoc)
    if itemLoc and C_AuctionHouse and C_AuctionHouse.GetItemKeyFromItem then
        local ok, key = pcall(C_AuctionHouse.GetItemKeyFromItem, itemLoc)
        if ok and key then return key end
    end
    if C_AuctionHouse and C_AuctionHouse.MakeItemKey then
        return C_AuctionHouse.MakeItemKey(itemID)
    end
    return { itemID = itemID, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
end

-- =========================================================
-- Market Scan Button State & Cooldown Handler
-- =========================================================
function DA.UpdateScanButtonState()
    if not DA.ScanButton then return end

    if isFullScanning then
        DA.ScanButton:SetText("Scanning...")
        DA.ScanButton:Disable()
        return
    end

    local lastScan = (DavesAuctionerDB and DavesAuctionerDB.lastScanTime) or 0
    local elapsed = time() - lastScan
    local remaining = (15 * 60) - elapsed

    if lastScan > 0 and remaining > 0 then
        local m = math.floor(remaining / 60)
        local s = remaining % 60
        DA.ScanButton:SetText(string.format("Scan (%02d:%02d)", m, s))
        DA.ScanButton:Disable()
    else
        DA.ScanButton:SetText("Scan Market")
        DA.ScanButton:Enable()
    end
end

-- =========================================================
-- 1-Click Full Market Scan (C_AuctionHouse.ReplicateItems)
-- =========================================================
local function ProcessReplicateBatch(startIndex, batchSize, totalCount, state)
    if not isFullScanning then return end

    local endIndex = math.min(startIndex + batchSize - 1, totalCount - 1)
    for i = startIndex, endIndex do
        local info = { C_AuctionHouse.GetReplicateItemInfo(i) }
        local count = info[3]
        local buyoutPrice = info[10]
        local itemID = info[17]

        if itemID and buyoutPrice and buyoutPrice > 0 and count and count > 0 then
            local unitPrice = math.floor(buyoutPrice / count)
            if not state.lowest[itemID] or unitPrice < state.lowest[itemID] then
                state.lowest[itemID] = unitPrice
            end
            state.parsed = state.parsed + 1
        end
    end

    if endIndex + 1 < totalCount then
        local pct = math.floor(((endIndex + 1) / totalCount) * 100)
        if DA.ScanButton then DA.ScanButton:SetText("Scan " .. pct .. "%") end
        C_Timer.After(0.01, function()
            ProcessReplicateBatch(endIndex + 1, batchSize, totalCount, state)
        end)
    else
        -- Merge into SavedVariables
        local uniqueCount = 0
        for id, price in pairs(state.lowest) do
            DavesAuctionerDB.prices[id] = price
            uniqueCount = uniqueCount + 1
        end

        isFullScanning = false
        local elapsed = math.max(1, time() - scanStartTime)
        print(string.format("|cff00ff00Dave's Auctioner:|r Full Market Scan Complete! Indexed %d auctions across %d unique items in %ds.", state.parsed, uniqueCount, elapsed))
        PlaySound(SOUNDKIT and SOUNDKIT.AUCTION_WINDOW_CLOSE or 847)
        DA.UpdateScanButtonState()

        if DA.RefreshCurrentSellItem then
            DA.RefreshCurrentSellItem()
        end
    end
end

function DA.StartFullScan()
    if isFullScanning then
        print("|cff00ff00Dave's Auctioner:|r Full Market Scan already in progress...")
        return
    end

    if not C_AuctionHouse or not C_AuctionHouse.ReplicateItems then
        print("|cff00ff00Dave's Auctioner:|r Full Market Scan API unavailable. Running Bag Scan instead.")
        DA.StartBagScan()
        return
    end

    local lastScan = (DavesAuctionerDB and DavesAuctionerDB.lastScanTime) or 0
    local remaining = (15 * 60) - (time() - lastScan)
    if lastScan > 0 and remaining > 0 then
        local m = math.floor(remaining / 60)
        local s = remaining % 60
        print(string.format("|cff00ff00Dave's Auctioner:|r Market scan is on 15m cooldown (%02d:%02d left). Running Bag Scan instead!", m, s))
        DA.StartBagScan()
        return
    end

    print("|cff00ff00Dave's Auctioner:|r Starting Full Market Scan... requesting auction catalog from server.")
    isFullScanning = true
    scanStartTime = time()
    DavesAuctionerDB.lastScanTime = scanStartTime
    DA.UpdateScanButtonState()

    engineFrame:RegisterEvent("REPLICATE_ITEM_LIST_UPDATE")
    engineFrame:RegisterEvent("AUCTION_HOUSE_CLOSED")
    C_AuctionHouse.ReplicateItems()
end

-- =========================================================
-- Zero-Cooldown Bag Scan (C_AuctionHouse.SendSearchQuery)
-- =========================================================
local function ProcessNextBagScanItem()
    if not isBagScanning then return end

    if bagScanTimeout then
        bagScanTimeout:Cancel()
        bagScanTimeout = nil
    end

    if #bagScanQueue == 0 then
        isBagScanning = false
        currentBagScanItem = nil
        print(string.format("|cff00ff00Dave's Auctioner:|r Live Bag Scan Complete! Updated %d items.", bagScanUpdated))
        PlaySound(SOUNDKIT and SOUNDKIT.AUCTION_WINDOW_CLOSE or 847)
        if DA.ScanBagsButton then
            DA.ScanBagsButton:SetText("Scan Bags")
            DA.ScanBagsButton:Enable()
        end
        if DA.RefreshCurrentSellItem then
            DA.RefreshCurrentSellItem()
        end
        return
    end

    currentBagScanItem = table.remove(bagScanQueue, 1)
    if DA.ScanBagsButton then
        DA.ScanBagsButton:SetText(string.format("Bags (%d)", #bagScanQueue + 1))
    end

    local itemKey = MakeKey(currentBagScanItem.id, currentBagScanItem.loc)
    currentBagScanItem.key = itemKey

    engineFrame:RegisterEvent("COMMODITY_SEARCH_RESULTS_UPDATED")
    engineFrame:RegisterEvent("ITEM_SEARCH_RESULTS_UPDATED")
    engineFrame:RegisterEvent("AUCTION_HOUSE_CLOSED")

    local ok = pcall(function()
        C_AuctionHouse.SendSearchQuery(itemKey, {}, false)
    end)

    if not ok then
        C_Timer.After(0.05, ProcessNextBagScanItem)
        return
    end

    bagScanTimeout = C_Timer.NewTimer(1.2, function()
        if isBagScanning and currentBagScanItem then
            -- Unlisted item (e.g. rare recipe): ensure fallback valuation is stored
            if not DavesAuctionerDB.prices[currentBagScanItem.id] or DavesAuctionerDB.prices[currentBagScanItem.id] <= 0 then
                local fb = DA.GetPrice(currentBagScanItem.id)
                if fb and fb > 0 then
                    DavesAuctionerDB.prices[currentBagScanItem.id] = fb
                    bagScanUpdated = bagScanUpdated + 1
                end
            end
            ProcessNextBagScanItem()
        end
    end)
end

function DA.StartBagScan()
    if isBagScanning then
        print("|cff00ff00Dave's Auctioner:|r Bag scan already in progress...")
        return
    end
    if not C_AuctionHouse or not C_AuctionHouse.SendSearchQuery then
        print("|cff00ff00Dave's Auctioner:|r Auction House search API not available.")
        return
    end

    local found = {}
    for bag = 0, DA.GetMaxBagIndex() do
        local nSlots = (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerNumSlots(bag)) or (GetContainerNumSlots and GetContainerNumSlots(bag) or 0)
        for slot = 1, nSlots do
            local id = (C_Container and C_Container.GetContainerItemID and C_Container.GetContainerItemID(bag, slot)) or (GetContainerItemID and GetContainerItemID(bag, slot))
            if not id and C_Container and C_Container.GetContainerItemInfo then
                local info = C_Container.GetContainerItemInfo(bag, slot)
                if type(info) == "table" and info.itemID then id = info.itemID end
            end
            if id and not found[id] then
                local loc = ItemLocation and ItemLocation:CreateFromBagAndSlot(bag, slot) or nil
                -- Skip soulbound items that cannot be auctioned
                local isBound = loc and C_Item and C_Item.IsBound and C_Item.IsBound(loc)
                if not isBound then
                    found[id] = { id = id, loc = loc }
                end
            end
        end
    end

    bagScanQueue = {}
    for _, item in pairs(found) do
        table.insert(bagScanQueue, item)
    end

    if #bagScanQueue == 0 then
        print("|cff00ff00Dave's Auctioner:|r No auctionable items found in your bags.")
        return
    end

    print(string.format("|cff00ff00Dave's Auctioner:|r Starting Live Bag Scan (%d auctionable items)...", #bagScanQueue))
    isBagScanning = true
    bagScanUpdated = 0
    if DA.ScanBagsButton then
        DA.ScanBagsButton:Disable()
    end
    ProcessNextBagScanItem()
end

-- =========================================================
-- Live Competition Search (For Quick Sell Panel)
-- =========================================================
function DA.QueryItemCompetition(itemID, itemLoc, callback)
    if not itemID or not C_AuctionHouse or not C_AuctionHouse.SendSearchQuery then
        if callback then callback({}) end
        return
    end

    competitionItemID = itemID
    competitionCallback = callback

    local itemKey = MakeKey(itemID, itemLoc)
    engineFrame:RegisterEvent("COMMODITY_SEARCH_RESULTS_UPDATED")
    engineFrame:RegisterEvent("ITEM_SEARCH_RESULTS_UPDATED")

    pcall(function()
        C_AuctionHouse.SendSearchQuery(itemKey, {}, false)
    end)
end

-- =========================================================
-- Search & Buy Browse Query (C_AuctionHouse.SendBrowseQuery)
-- =========================================================
function DA.QueryBrowse(searchString, callback)
    if not searchString or searchString == "" or not C_AuctionHouse or not C_AuctionHouse.SendBrowseQuery then
        if callback then callback({}) end
        return
    end

    browseCallback = callback
    engineFrame:RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

    local query = {
        searchString = searchString,
        sorts = {},
        filters = {},
        itemClassFilters = {},
    }
    C_AuctionHouse.SendBrowseQuery(query)
end

-- =========================================================
-- Event Dispatcher
-- =========================================================
local function ExtractListings(event, arg1, targetItemID)
    local listings = {}
    local lowestPrice = nil

    if event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
        local itemID = arg1 or targetItemID
        local num = (C_AuctionHouse.GetNumCommoditySearchResults and C_AuctionHouse.GetNumCommoditySearchResults(itemID)) or 0
        for i = 1, math.min(num, 50) do
            local r = C_AuctionHouse.GetCommoditySearchResultInfo(itemID, i)
            if r and r.unitPrice and r.unitPrice > 0 then
                if not lowestPrice or r.unitPrice < lowestPrice then
                    lowestPrice = r.unitPrice
                end
                table.insert(listings, {
                    count = r.quantity or 1,
                    unitPrice = r.unitPrice,
                    buyoutPrice = r.unitPrice * (r.quantity or 1),
                    owner = (r.owners and r.owners[1]) or "Commodity",
                })
            end
        end
    elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
        local key = (type(arg1) == "table" and arg1) or MakeKey(targetItemID)
        local num = 0
        pcall(function()
            num = C_AuctionHouse.GetNumItemSearchResults(key) or 0
        end)
        for i = 1, math.min(num, 50) do
            local r = C_AuctionHouse.GetItemSearchResultInfo(key, i)
            if r then
                local p = (r.buyoutAmount and r.buyoutAmount > 0 and r.buyoutAmount)
                       or (r.bidAmount and r.bidAmount > 0 and r.bidAmount)
                       or (r.minBid and r.minBid > 0 and r.minBid)
                if p and p > 0 then
                    local qty = r.quantity or 1
                    local unit = math.floor(p / qty)
                    if not lowestPrice or unit < lowestPrice then
                        lowestPrice = unit
                    end
                    table.insert(listings, {
                        count = qty,
                        unitPrice = unit,
                        buyoutPrice = p,
                        owner = (r.owners and r.owners[1]) or "Player",
                    })
                end
            end
        end
    end

    return listings, lowestPrice
end

engineFrame:SetScript("OnEvent", function(self, event, arg1, ...)
    if event == "AUCTION_HOUSE_CLOSED" then
        if isFullScanning then
            isFullScanning = false
            print("|cff00ff00Dave's Auctioner:|r Full Market Scan aborted (AH closed).")
            DA.UpdateScanButtonState()
        end
        if isBagScanning then
            isBagScanning = false
            bagScanQueue = {}
            if bagScanTimeout then bagScanTimeout:Cancel(); bagScanTimeout = nil end
            if DA.ScanBagsButton then
                DA.ScanBagsButton:SetText("Scan Bags")
                DA.ScanBagsButton:Enable()
            end
            print("|cff00ff00Dave's Auctioner:|r Bag Scan aborted (AH closed).")
        end
        competitionCallback = nil
        browseCallback = nil

    elseif event == "REPLICATE_ITEM_LIST_UPDATE" then
        if not isFullScanning then return end
        engineFrame:UnregisterEvent("REPLICATE_ITEM_LIST_UPDATE")

        local total = C_AuctionHouse.GetNumReplicateItems() or 0
        if total == 0 then
            isFullScanning = false
            print("|cff00ff00Dave's Auctioner:|r Full Market Scan returned 0 items.")
            DA.UpdateScanButtonState()
            return
        end

        ProcessReplicateBatch(0, 500, total, { lowest = {}, parsed = 0 })

    elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" or event == "ITEM_SEARCH_RESULTS_UPDATED" then
        local eventItemID = (type(arg1) == "table" and arg1.itemID) or (type(arg1) == "number" and arg1) or nil

        -- Handle Bag Scan
        if isBagScanning and currentBagScanItem and (not eventItemID or eventItemID == currentBagScanItem.id) then
            local _, lowestPrice = ExtractListings(event, arg1, currentBagScanItem.id)
            if lowestPrice and lowestPrice > 0 then
                DavesAuctionerDB.prices[currentBagScanItem.id] = lowestPrice
                bagScanUpdated = bagScanUpdated + 1
            else
                if not DavesAuctionerDB.prices[currentBagScanItem.id] or DavesAuctionerDB.prices[currentBagScanItem.id] <= 0 then
                    local fb = DA.GetPrice(currentBagScanItem.id)
                    if fb and fb > 0 then
                        DavesAuctionerDB.prices[currentBagScanItem.id] = fb
                        bagScanUpdated = bagScanUpdated + 1
                    end
                end
            end

            if bagScanTimeout then bagScanTimeout:Cancel(); bagScanTimeout = nil end
            C_Timer.After(0.15, ProcessNextBagScanItem)
        end

        -- Handle Quick Sell Live Competition
        if competitionCallback and competitionItemID and (not eventItemID or eventItemID == competitionItemID) then
            local listings, lowestPrice = ExtractListings(event, arg1, competitionItemID)
            if lowestPrice and lowestPrice > 0 then
                DavesAuctionerDB.prices[competitionItemID] = lowestPrice
            end
            local cb = competitionCallback
            competitionCallback = nil
            cb(listings, lowestPrice)
        end

    elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" then
        if browseCallback and C_AuctionHouse and C_AuctionHouse.GetBrowseResults then
            local raw = C_AuctionHouse.GetBrowseResults() or {}
            local cb = browseCallback
            browseCallback = nil
            cb(raw)
        end
    end
end)

-- =========================================================
-- Modern AH Posting Engine (C_AuctionHouse)
-- =========================================================
function DA.PostAuction(foundBag, foundSlot, unitPrice, duration, stackSize)
    if not foundBag or not foundSlot then
        return false, "Invalid bag or slot location."
    end
    if not ItemLocation or not C_AuctionHouse then
        return false, "Modern Auction House API unavailable."
    end

    local itemLoc = ItemLocation:CreateFromBagAndSlot(foundBag, foundSlot)
    if not C_Item or not C_Item.DoesItemExist(itemLoc) then
        return false, "Item no longer exists in that bag slot."
    end

    local isCommodity = false
    if C_AuctionHouse.GetItemCommodityStatus then
        isCommodity = (C_AuctionHouse.GetItemCommodityStatus(itemLoc) == Enum.ItemCommodityStatus.Commodity)
    end

    local price = math.max(1, math.floor(unitPrice))
    local qty = math.max(1, math.floor(stackSize or 1))
    local dur = duration or 2 -- 1=Short, 2=Medium, 3=Long

    if isCommodity then
        local needsConfirm = C_AuctionHouse.PostCommodity(itemLoc, dur, qty, price)
        if needsConfirm and AuctionHouseFrame and AuctionHouseFrame.CommoditiesSellFrame and AuctionHouseFrame.CommoditiesSellFrame.CachePendingPost then
            AuctionHouseFrame.CommoditiesSellFrame:CachePendingPost(itemLoc, dur, qty, price)
        end
        return true
    else
        -- CRITICAL: Pass nil for startingBid so buyout-only items never trigger ERR_AUCTION_INTERNAL_ERROR
        local buyout = price * qty
        local needsConfirm = C_AuctionHouse.PostItem(itemLoc, dur, qty, nil, buyout)
        if needsConfirm and AuctionHouseFrame and AuctionHouseFrame.ItemSellFrame and AuctionHouseFrame.ItemSellFrame.CachePendingPost then
            AuctionHouseFrame.ItemSellFrame:CachePendingPost(itemLoc, dur, qty, nil, buyout)
        end
        return true
    end
end

-- =========================================================
-- Alt-Click Bag Hooking (Native Bags + Dave's Bags)
-- =========================================================
local bagHooksInitialized = false
local function SetupBagHooks()
    if bagHooksInitialized then return end
    bagHooksInitialized = true

    if type(ContainerFrameItemButton_OnClick) == "function" then
        hooksecurefunc("ContainerFrameItemButton_OnClick", function(self, button)
            local bag = (self.GetBagID and self:GetBagID()) or (self:GetParent() and self:GetParent():GetID())
            local slot = self.GetID and self:GetID()
            if bag and slot and IsAltKeyDown() and DA.MasterFrame and DA.MasterFrame:IsShown() then
                if DA.SelectBagItem then DA.SelectBagItem(bag, slot) end
            end
        end)
    end

    -- Dave's Bags Integration
    C_Timer.After(1.0, function()
        for i = 1, 250 do
            local btn = _G["DavesBagsItemSlot" .. i]
            if btn and btn.HookScript then
                btn:HookScript("OnClick", function(self, button)
                    if IsAltKeyDown() and DA.MasterFrame and DA.MasterFrame:IsShown() then
                        local bag = self.GetBagID and self:GetBagID()
                        local slot = self.GetID and self:GetID()
                        if bag and slot and DA.SelectBagItem then
                            DA.SelectBagItem(bag, slot)
                        end
                    end
                end)
            end
        end
    end)
end

local hookInitFrame = CreateFrame("Frame")
hookInitFrame:RegisterEvent("PLAYER_LOGIN")
hookInitFrame:SetScript("OnEvent", SetupBagHooks)
