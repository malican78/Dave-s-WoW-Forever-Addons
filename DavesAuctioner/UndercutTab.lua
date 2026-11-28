-- =========================================================
-- Dave's Auctioner 3.0 - Undercut Checker & 1-Click Cancel
-- =========================================================

local addonName, DA = ...

local undercutFrame
local ownedRows = {}
local ownedAuctions = {}
local marketLowMap = {}

function DA.InitUndercutTab(parent)
    if undercutFrame then return end

    undercutFrame = CreateFrame("Frame", "DavesAuctionerUndercutFrame", parent)
    undercutFrame:SetPoint("TOPLEFT", parent, "TOPLEFT", 10, -52)
    undercutFrame:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -10, 10)
    undercutFrame:Hide()
    DA.UndercutFrame = undercutFrame

    -- Top Control Strip
    local topBar = CreateFrame("Frame", nil, undercutFrame, "InsetFrameTemplate")
    topBar:SetPoint("TOPLEFT", undercutFrame, "TOPLEFT", 0, 0)
    topBar:SetPoint("TOPRIGHT", undercutFrame, "TOPRIGHT", 0, 0)
    topBar:SetHeight(42)

    local checkBtn = CreateFrame("Button", nil, topBar, "UIPanelButtonTemplate")
    checkBtn:SetSize(130, 24)
    checkBtn:SetPoint("LEFT", topBar, "LEFT", 12, 0)
    checkBtn:SetText("Check Undercuts")

    local cancelNextBtn = CreateFrame("Button", nil, topBar, "UIPanelButtonTemplate")
    cancelNextBtn:SetSize(145, 24)
    cancelNextBtn:SetPoint("LEFT", checkBtn, "RIGHT", 8, 0)
    cancelNextBtn:SetText("Cancel Next Undercut")
    cancelNextBtn:Disable()

    local statusLabel = topBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    statusLabel:SetPoint("LEFT", cancelNextBtn, "RIGHT", 14, 0)
    statusLabel:SetText("Click 'Check Undercuts' to scan your active auctions.")

    -- Main List Pane
    local listPane = CreateFrame("Frame", nil, undercutFrame, "InsetFrameTemplate")
    listPane:SetPoint("TOPLEFT", topBar, "BOTTOMLEFT", 0, -8)
    listPane:SetPoint("BOTTOMRIGHT", undercutFrame, "BOTTOMRIGHT", 0, 0)

    local scroll = CreateFrame("ScrollFrame", nil, listPane)
    scroll:SetPoint("TOPLEFT", listPane, "TOPLEFT", 8, -10)
    scroll:SetPoint("BOTTOMRIGHT", listPane, "BOTTOMRIGHT", -8, 8)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(720, 1)
    scroll:SetScrollChild(content)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local maxY = math.max(0, content:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(maxY, self:GetVerticalScroll() - delta * 30)))
    end)

    local function RenderOwned()
        for _, r in ipairs(ownedRows) do r:Hide() end
        local undercutCount = 0
        local activeList = {}
        for _, a in ipairs(ownedAuctions) do
            if a.status == 0 then table.insert(activeList, a) end
        end

        content:SetHeight(math.max(1, #activeList * 30))

        for i, auc in ipairs(activeList) do
            local row = ownedRows[i]
            if not row then
                row = CreateFrame("Frame", nil, content)
                row:SetSize(710, 28)
                row.bg = row:CreateTexture(nil, "BACKGROUND")
                row.bg:SetAllPoints(row)
                row.icon = row:CreateTexture(nil, "ARTWORK")
                row.icon:SetSize(20, 20)
                row.icon:SetPoint("LEFT", row, "LEFT", 6, 0)
                row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.name:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
                row.name:SetWidth(230)
                row.name:SetJustifyH("LEFT")
                row.name:SetWordWrap(false)
                row.yours = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.yours:SetPoint("LEFT", row.name, "RIGHT", 10, 0)
                row.yours:SetWidth(130)
                row.status = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.status:SetPoint("LEFT", row.yours, "RIGHT", 10, 0)
                row.status:SetWidth(180)
                row.cancelBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
                row.cancelBtn:SetSize(68, 22)
                row.cancelBtn:SetPoint("RIGHT", row, "RIGHT", -6, 0)
                row.cancelBtn:SetText("Cancel")
                ownedRows[i] = row
            end

            local itemID = auc.itemKey and auc.itemKey.itemID
            local name = (itemID and DA.GetItemInfo(itemID)) or ("Item #" .. tostring(itemID or "?"))
            local icon = (itemID and DA.GetItemIcon(itemID)) or "Interface\\Icons\\INV_Misc_QuestionMark"
            local qty = auc.quantity or 1
            local isCommodity = (C_AuctionHouse and C_AuctionHouse.GetItemCommodityStatus and itemID and Enum and Enum.ItemCommodityStatus and C_AuctionHouse.GetItemCommodityStatus(itemID) == Enum.ItemCommodityStatus.Commodity)
            local yourUnit = isCommodity and (auc.buyoutAmount or 0) or math.floor((auc.buyoutAmount or 0) / math.max(1, qty))
            local marketLow = itemID and marketLowMap[itemID]
            local isUndercut = marketLow and marketLow > 0 and marketLow < yourUnit
            auc._isUndercut = isUndercut
            if isUndercut then undercutCount = undercutCount + 1 end

            DA.SetTexColor(row.bg, isUndercut and 0.32 or 0.12, isUndercut and 0.10 or 0.12, isUndercut and 0.10 or 0.14, 0.75)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -((i - 1) * 30))
            row.icon:SetTexture(icon)
            row.name:SetText(string.format("%s |cffaaaaaax%d|r", name, qty))
            row.yours:SetText("Yours: " .. DA.FormatMoney(yourUnit))
            if isUndercut then
                row.status:SetText("|cffff4444UNDERCUT!|r Low: " .. DA.FormatMoney(marketLow))
            elseif marketLow then
                row.status:SetText("|cff44ff44CHEAPEST|r")
            else
                row.status:SetText("|cffaaaaaaNot scanned yet|r")
            end

            row.cancelBtn:SetScript("OnClick", function()
                if C_AuctionHouse and C_AuctionHouse.CancelAuction and auc.auctionID then
                    C_AuctionHouse.CancelAuction(auc.auctionID)
                    auc.status = 2
                    RenderOwned()
                end
            end)
            row:Show()
        end

        if undercutCount > 0 then
            cancelNextBtn:Enable()
            statusLabel:SetText(string.format("|cffff5555%d undercut auction(s) found!|r Click 'Cancel Next Undercut'.", undercutCount))
        else
            cancelNextBtn:Disable()
            statusLabel:SetText(string.format("Showing %d active auction(s). %s", #activeList, next(marketLowMap) and "|cff44ff44All cheapest!|r" or ""))
        end
    end

    local ownedEvent = CreateFrame("Frame")
    ownedEvent:RegisterEvent("OWNED_AUCTIONS_UPDATED")
    ownedEvent:SetScript("OnEvent", function()
        ownedAuctions = {}
        if C_AuctionHouse and C_AuctionHouse.GetNumOwnedAuctions then
            local n = C_AuctionHouse.GetNumOwnedAuctions() or 0
            for i = 1, n do
                local info = C_AuctionHouse.GetOwnedAuctionInfo(i)
                if info then table.insert(ownedAuctions, info) end
            end
        end
        if undercutFrame:IsShown() then RenderOwned() end
    end)

    function DA.RefreshUndercuts()
        if C_AuctionHouse and C_AuctionHouse.QueryOwnedAuctions then
            C_AuctionHouse.QueryOwnedAuctions({})
        end
        RenderOwned()
    end

    checkBtn:SetScript("OnClick", function()
        statusLabel:SetText("Scanning live prices for your active auctions...")
        DA.StartUndercutScan(ownedAuctions, function(results)
            marketLowMap = results or {}
            RenderOwned()
        end)
    end)

    cancelNextBtn:SetScript("OnClick", function()
        if not (C_AuctionHouse and C_AuctionHouse.CancelAuction) then return end
        for _, auc in ipairs(ownedAuctions) do
            if auc.status == 0 and auc._isUndercut and auc.auctionID then
                C_AuctionHouse.CancelAuction(auc.auctionID)
                auc.status = 2
                RenderOwned()
                return
            end
        end
    end)
end
