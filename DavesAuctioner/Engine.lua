-- =========================================================
-- Dave's Auctioner 3.0 - Modern AH Engine
-- =========================================================

local addonName, DA = ...

local engineFrame = CreateFrame("Frame")
local isFullScanning = false
local scanStartTime = 0

local isBagScanning = false
local bagScanQueue = {}
local currentBagItem = nil
local bagScanUpdated = 0
local bagScanTimeout = nil

local compCallback = nil
local compItemID = nil

local undercutQueue = {}
local isUndercutScanning = false
local currentUndercutKey = nil
local undercutResults = {} -- [itemID] = lowestMarketUnitPrice
local undercutTimeout = nil
local undercutDoneCallback = nil

local browseQueue = {}
local isBrowseScanning = false
local browseCollected = {}
local browseDoneCallback = nil
local browseTimeout = nil

function DA.GetMaxBagIndex()
    local maxBag = (Constants and Constants.InventoryConstants and Constants.InventoryConstants.NumBagSlots) or NUM_BAG_SLOTS or 4
    return NUM_TOTAL_EQUIPPED_BAG_SLOTS or (Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag) or maxBag
end

function DA.MakeItemKey(itemID, itemLoc)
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
-- Scan Cooldown Button State
-- =========================================================
function DA.UpdateScanButtonState()
    if not DA.ScanButton then return end
    if isFullScanning then
        DA.ScanButton:Disable()
        return
    end
    local lastScan = (DavesAuctionerDB and DavesAuctionerDB.lastScanTime) or 0
    local remaining = (15 * 60) - (time() - lastScan)
    if lastScan > 0 and remaining > 0 then
        DA.ScanButton:SetText(string.format("Scan (%02d:%02d)", math.floor(remaining / 60), remaining % 60))
        DA.ScanButton:Disable()
    else
        DA.ScanButton:SetText("Scan Market")
        DA.ScanButton:Enable()
    end
end

-- =========================================================
-- 1. Full Market Scan (ReplicateItems + Rolling Avg History)
-- =========================================================
local function ProcessReplicateBatch(startIndex, batchSize, totalCount, state)
    if not isFullScanning then return end
    local endIndex = math.min(startIndex + batchSize - 1, totalCount - 1)
    for i = startIndex, endIndex do
        local info = { C_AuctionHouse.GetReplicateItemInfo(i) }
        local count = info[3]
        local buyout = info[10]
        local itemID = info[17]
        if itemID and buyout and buyout > 0 and count and count > 0 then
            local unit = math.floor(buyout / count)
            if not state.lowest[itemID] or unit < state.lowest[itemID] then
                state.lowest[itemID] = unit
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
        local unique = 0
        for id, price in pairs(state.lowest) do
            DA.RecordPrice(id, price)
            unique = unique + 1
        end
        isFullScanning = false
        local elapsed = math.max(1, time() - scanStartTime)
        print(string.format("|cffffd100[Dave's Auctioner]|r Full Market Scan Complete! %d auctions (%d items) in %ds.", state.parsed, unique, elapsed))
        PlaySound(SOUNDKIT and SOUNDKIT.AUCTION_WINDOW_CLOSE or 847)
        DA.UpdateScanButtonState()
        if DA.RefreshRapidSellGrid then DA.RefreshRapidSellGrid() end
    end
end

function DA.StartFullScan()
    if isFullScanning then return end
    if not (AuctionHouseFrame and AuctionHouseFrame:IsShown()) then
        print("|cffffd100[Dave's Auctioner]|r Open the Auction House before starting a scan.")
        return
    end
    if not C_AuctionHouse or not C_AuctionHouse.ReplicateItems then
        DA.StartBagScan()
        return
    end
    local lastScan = (DavesAuctionerDB and DavesAuctionerDB.lastScanTime) or 0
    local remaining = (15 * 60) - (time() - lastScan)
    if lastScan > 0 and remaining > 0 then
        print(string.format("|cffffd100[Dave's Auctioner]|r Full Scan on cooldown (%02d:%02d left). Scanning bags instead!", math.floor(remaining / 60), remaining % 60))
        DA.StartBagScan()
        return
    end
    print("|cffffd100[Dave's Auctioner]|r Starting Full Market Scan...")
    isFullScanning = true
    scanStartTime = time()
    DavesAuctionerDB.lastScanTime = scanStartTime
    DA.UpdateScanButtonState()
    engineFrame:RegisterEvent("REPLICATE_ITEM_LIST_UPDATE")
    engineFrame:RegisterEvent("AUCTION_HOUSE_CLOSED")
    C_AuctionHouse.ReplicateItems()
end

-- =========================================================
-- 2. Bag Scan (Zero Cooldown)
-- =========================================================
local function ProcessNextBagItem()
    if not isBagScanning then return end
    if bagScanTimeout then bagScanTimeout:Cancel(); bagScanTimeout = nil end

    if #bagScanQueue == 0 then
        isBagScanning = false
        currentBagItem = nil
        print(string.format("|cffffd100[Dave's Auctioner]|r Bag Scan Complete! Updated %d items.", bagScanUpdated))
        if DA.ScanBagsButton then
            DA.ScanBagsButton:SetText("Scan Bags")
            DA.ScanBagsButton:Enable()
        end
        if DA.RefreshRapidSellGrid then DA.RefreshRapidSellGrid() end
        return
    end

    currentBagItem = table.remove(bagScanQueue, 1)
    if DA.ScanBagsButton then DA.ScanBagsButton:SetText(string.format("Bags (%d)", #bagScanQueue + 1)) end

    local key = DA.MakeItemKey(currentBagItem.id, currentBagItem.loc)
    engineFrame:RegisterEvent("COMMODITY_SEARCH_RESULTS_UPDATED")
    engineFrame:RegisterEvent("ITEM_SEARCH_RESULTS_UPDATED")
    engineFrame:RegisterEvent("AUCTION_HOUSE_CLOSED")

    pcall(C_AuctionHouse.SendSearchQuery, key, {}, false)

    bagScanTimeout = C_Timer.NewTimer(1.2, function()
        if isBagScanning and currentBagItem then
            ProcessNextBagItem()
        end
    end)
end

function DA.StartBagScan()
    if isBagScanning or not C_AuctionHouse or not C_AuctionHouse.SendSearchQuery then return end
    local found = {}
    for bag = 0, DA.GetMaxBagIndex() do
        local nSlots = C_Container.GetContainerNumSlots(bag) or 0
        for slot = 1, nSlots do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID and not found[info.itemID] then
                local loc = ItemLocation and ItemLocation:CreateFromBagAndSlot(bag, slot)
                local isBound = info.isBound or (loc and C_Item.IsBound and C_Item.IsBound(loc))
                if not isBound then
                    found[info.itemID] = { id = info.itemID, loc = loc }
                end
            end
        end
    end

    bagScanQueue = {}
    for _, v in pairs(found) do table.insert(bagScanQueue, v) end
    if #bagScanQueue == 0 then
        print("|cffffd100[Dave's Auctioner]|r No auctionable items in bags.")
        return
    end
    isBagScanning = true
    bagScanUpdated = 0
    if DA.ScanBagsButton then DA.ScanBagsButton:Disable() end
    ProcessNextBagItem()
end

-- =========================================================
-- 3. Live Competition Query (Rapid Sell)
-- =========================================================
function DA.QueryItemCompetition(itemID, itemLoc, callback)
    if not itemID or not C_AuctionHouse or not C_AuctionHouse.SendSearchQuery then
        if callback then callback({}, nil) end
        return
    end
    compItemID = itemID
    compCallback = callback
    engineFrame:RegisterEvent("COMMODITY_SEARCH_RESULTS_UPDATED")
    engineFrame:RegisterEvent("ITEM_SEARCH_RESULTS_UPDATED")
    pcall(C_AuctionHouse.SendSearchQuery, DA.MakeItemKey(itemID, itemLoc), {}, false)
end

-- =========================================================
-- 4. Undercut Checker Engine
-- =========================================================
local function ProcessNextUndercutKey()
    if not isUndercutScanning then return end
    if undercutTimeout then undercutTimeout:Cancel(); undercutTimeout = nil end

    if #undercutQueue == 0 then
        isUndercutScanning = false
        currentUndercutKey = nil
        if undercutDoneCallback then
            local cb = undercutDoneCallback
            undercutDoneCallback = nil
            cb(undercutResults)
        end
        return
    end

    currentUndercutKey = table.remove(undercutQueue, 1)
    engineFrame:RegisterEvent("COMMODITY_SEARCH_RESULTS_UPDATED")
    engineFrame:RegisterEvent("ITEM_SEARCH_RESULTS_UPDATED")
    pcall(C_AuctionHouse.SendSearchQuery, currentUndercutKey, {}, false)

    undercutTimeout = C_Timer.NewTimer(1.2, function()
        if isUndercutScanning then ProcessNextUndercutKey() end
    end)
end

function DA.StartUndercutScan(ownedList, callback)
    if isUndercutScanning or not C_AuctionHouse or not C_AuctionHouse.SendSearchQuery then return end
    local seen = {}
    undercutQueue = {}
    undercutResults = {}
    for _, auc in ipairs(ownedList) do
        if auc.itemKey and auc.itemKey.itemID and not seen[auc.itemKey.itemID] and auc.status == 0 then
            seen[auc.itemKey.itemID] = true
            table.insert(undercutQueue, auc.itemKey)
        end
    end
    if #undercutQueue == 0 then
        if callback then callback({}) end
        return
    end
    isUndercutScanning = true
    undercutDoneCallback = callback
    ProcessNextUndercutKey()
end

-- =========================================================
-- 5. Shopping List Multi-Query Scanner
-- =========================================================
local function ProcessNextBrowseTerm()
    if not isBrowseScanning then return end
    if browseTimeout then browseTimeout:Cancel(); browseTimeout = nil end

    if #browseQueue == 0 then
        isBrowseScanning = false
        if browseDoneCallback then
            local cb = browseDoneCallback
            browseDoneCallback = nil
            cb(browseCollected)
        end
        return
    end

    local term = table.remove(browseQueue, 1)
    engineFrame:RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    C_AuctionHouse.SendBrowseQuery({
        searchString = term,
        sorts = {},
        filters = {},
        itemClassFilters = {},
    })

    browseTimeout = C_Timer.NewTimer(1.5, function()
        if isBrowseScanning then ProcessNextBrowseTerm() end
    end)
end

function DA.StartShoppingListScan(terms, callback)
    if isBrowseScanning or not C_AuctionHouse or not C_AuctionHouse.SendBrowseQuery then return end
    browseQueue = {}
    browseCollected = {}
    for _, t in ipairs(terms or {}) do
        if t and t ~= "" then table.insert(browseQueue, t) end
    end
    if #browseQueue == 0 then
        if callback then callback({}) end
        return
    end
    isBrowseScanning = true
    browseDoneCallback = callback
    ProcessNextBrowseTerm()
end

-- =========================================================
-- 6. Modern AH Posting & Canceling
-- =========================================================
function DA.PostAuction(bag, slot, unitPrice, duration, stackSize)
    if not bag or not slot or not ItemLocation or not C_AuctionHouse then
        return false, "Auction API unavailable."
    end
    local loc = ItemLocation:CreateFromBagAndSlot(bag, slot)
    if not C_Item or not C_Item.DoesItemExist(loc) then
        return false, "Item no longer in bag."
    end

    local isCommodity = C_AuctionHouse.GetItemCommodityStatus and (C_AuctionHouse.GetItemCommodityStatus(loc) == Enum.ItemCommodityStatus.Commodity)
    local price = math.max(1, math.floor(unitPrice))
    local qty = math.max(1, math.floor(stackSize or 1))
    local dur = duration or 2

    if isCommodity then
        local confirm = C_AuctionHouse.PostCommodity(loc, dur, qty, price)
        if confirm and AuctionHouseFrame and AuctionHouseFrame.CommoditiesSellFrame and AuctionHouseFrame.CommoditiesSellFrame.CachePendingPost then
            AuctionHouseFrame.CommoditiesSellFrame:CachePendingPost(loc, dur, qty, price)
        end
        return true
    else
        -- Pass nil for startingBid so buyout-only items never trigger ERR_AUCTION_INTERNAL_ERROR
        local buyout = price * qty
        local confirm = C_AuctionHouse.PostItem(loc, dur, qty, nil, buyout)
        if confirm and AuctionHouseFrame and AuctionHouseFrame.ItemSellFrame and AuctionHouseFrame.ItemSellFrame.CachePendingPost then
            AuctionHouseFrame.ItemSellFrame:CachePendingPost(loc, dur, qty, nil, buyout)
        end
        return true
    end
end

-- =========================================================
-- Event Dispatcher
-- =========================================================
local function ExtractListings(event, arg1, targetItemID)
    local listings = {}
    local lowest = nil
    if event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
        local id = arg1 or targetItemID
        local num = (C_AuctionHouse.GetNumCommoditySearchResults and C_AuctionHouse.GetNumCommoditySearchResults(id)) or 0
        for i = 1, math.min(num, 30) do
            local r = C_AuctionHouse.GetCommoditySearchResultInfo(id, i)
            if r and r.unitPrice and r.unitPrice > 0 then
                if not lowest or r.unitPrice < lowest then lowest = r.unitPrice end
                table.insert(listings, { count = r.quantity or 1, unitPrice = r.unitPrice, owner = (r.owners and r.owners[1]) or "Commodity" })
            end
        end
    elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
        local key = (type(arg1) == "table" and arg1) or DA.MakeItemKey(targetItemID)
        local num = 0
        pcall(function() num = C_AuctionHouse.GetNumItemSearchResults(key) or 0 end)
        for i = 1, math.min(num, 30) do
            local r = C_AuctionHouse.GetItemSearchResultInfo(key, i)
            if r then
                local p = (r.buyoutAmount and r.buyoutAmount > 0 and r.buyoutAmount) or (r.bidAmount and r.bidAmount > 0 and r.bidAmount) or (r.minBid and r.minBid > 0 and r.minBid)
                if p and p > 0 then
                    local qty = r.quantity or 1
                    local unit = math.floor(p / qty)
                    if not lowest or unit < lowest then lowest = unit end
                    table.insert(listings, { count = qty, unitPrice = unit, owner = (r.owners and r.owners[1]) or "Player" })
                end
            end
        end
    end
    return listings, lowest
end

engineFrame:SetScript("OnEvent", function(_, event, arg1)
    if event == "AUCTION_HOUSE_CLOSED" then
        isFullScanning = false
        isBagScanning = false
        isUndercutScanning = false
        isBrowseScanning = false
        if bagScanTimeout then bagScanTimeout:Cancel(); bagScanTimeout = nil end
        if undercutTimeout then undercutTimeout:Cancel(); undercutTimeout = nil end
        if browseTimeout then browseTimeout:Cancel(); browseTimeout = nil end
        if DA.ScanBagsButton then DA.ScanBagsButton:SetText("Scan Bags"); DA.ScanBagsButton:Enable() end
        DA.UpdateScanButtonState()

    elseif event == "REPLICATE_ITEM_LIST_UPDATE" then
        if not isFullScanning then return end
        engineFrame:UnregisterEvent("REPLICATE_ITEM_LIST_UPDATE")
        local total = C_AuctionHouse.GetNumReplicateItems() or 0
        if total == 0 then
            isFullScanning = false
            DA.UpdateScanButtonState()
            return
        end
        ProcessReplicateBatch(0, 500, total, { lowest = {}, parsed = 0 })

    elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" or event == "ITEM_SEARCH_RESULTS_UPDATED" then
        local evID = (type(arg1) == "table" and arg1.itemID) or (type(arg1) == "number" and arg1) or nil

        if isBagScanning and currentBagItem and (not evID or evID == currentBagItem.id) then
            local _, low = ExtractListings(event, arg1, currentBagItem.id)
            if low and low > 0 then
                DA.RecordPrice(currentBagItem.id, low)
                bagScanUpdated = bagScanUpdated + 1
            end
            if bagScanTimeout then bagScanTimeout:Cancel(); bagScanTimeout = nil end
            C_Timer.After(0.12, ProcessNextBagItem)
        end

        if isUndercutScanning and currentUndercutKey and (not evID or evID == currentUndercutKey.itemID) then
            local _, low = ExtractListings(event, arg1, currentUndercutKey.itemID)
            if low and low > 0 then
                undercutResults[currentUndercutKey.itemID] = low
                DA.RecordPrice(currentUndercutKey.itemID, low)
            end
            if undercutTimeout then undercutTimeout:Cancel(); undercutTimeout = nil end
            C_Timer.After(0.12, ProcessNextUndercutKey)
        end

        if compCallback and compItemID and (not evID or evID == compItemID) then
            local listings, low = ExtractListings(event, arg1, compItemID)
            if low and low > 0 then DA.RecordPrice(compItemID, low) end
            local cb = compCallback
            compCallback = nil
            cb(listings, low)
        end

    elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" then
        if isBrowseScanning and C_AuctionHouse.GetBrowseResults then
            local raw = C_AuctionHouse.GetBrowseResults() or {}
            for _, entry in ipairs(raw) do
                table.insert(browseCollected, entry)
            end
            if browseTimeout then browseTimeout:Cancel(); browseTimeout = nil end
            C_Timer.After(0.15, ProcessNextBrowseTerm)
        end
    end
end)
