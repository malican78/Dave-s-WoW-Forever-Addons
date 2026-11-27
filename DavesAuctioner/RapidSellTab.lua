-- =========================================================
-- Dave's Auctioner 3.0 - Rapid Bag Sell Grid (Tackle-Box Style)
-- =========================================================

local addonName, DA = ...

local sellFrame
local bagListRows = {}
local compRows = {}
local sellableItems = {}
local selectedItem = nil
local selectedDuration = 2 -- 1=12h, 2=24h, 3=48h
local selectedCategory = "All"
local availableCategories = {} -- { { name = "Trade Goods", count = 5 }, ... }
local totalAuctionableCount = 0

function DA.InitRapidSellTab(parent)
    if sellFrame then return end

    sellFrame = CreateFrame("Frame", "DavesAuctionerRapidSellFrame", parent)
    sellFrame:SetPoint("TOPLEFT", parent, "TOPLEFT", 10, -52)
    sellFrame:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -10, 10)
    DA.RapidSellFrame = sellFrame

    -- =========================================================
    -- Left Pane: Auctionable Bag Queue (No Dragging Needed!)
    -- =========================================================
    local leftPane = CreateFrame("Frame", nil, sellFrame, "InsetFrameTemplate")
    leftPane:SetPoint("TOPLEFT", sellFrame, "TOPLEFT", 0, 0)
    leftPane:SetPoint("BOTTOMLEFT", sellFrame, "BOTTOMLEFT", 0, 0)
    leftPane:SetWidth(330)

    local leftHeader = leftPane:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    leftHeader:SetPoint("TOPLEFT", leftPane, "TOPLEFT", 12, -10)
    leftHeader:SetText("Auctionable Bag Items")
    leftHeader:SetTextColor(DA.GOLD_COLOR[1], DA.GOLD_COLOR[2], DA.GOLD_COLOR[3])

    local resetIgnoreBtn = CreateFrame("Button", nil, leftPane, "UIPanelButtonTemplate")
    resetIgnoreBtn:SetSize(92, 20)
    resetIgnoreBtn:SetPoint("TOPRIGHT", leftPane, "TOPRIGHT", -8, -7)
    resetIgnoreBtn:SetText("Reset Ignored")
    resetIgnoreBtn:SetScript("OnClick", function()
        DavesAuctionerDB.ignored = {}
        print("|cffffd100[Dave's Auctioner]|r Cleared all ignored bag items.")
        DA.RefreshRapidSellGrid()
    end)

    -- Category Filter Dropdown Button + Menu
    local leftScroll
    local filterBtn = CreateFrame("Button", nil, leftPane, "UIPanelButtonTemplate")
    filterBtn:SetSize(185, 22)
    filterBtn:SetPoint("TOPLEFT", leftHeader, "BOTTOMLEFT", -2, -6)
    filterBtn:SetText("Category: All  v")

    local filterMenu = CreateFrame("Frame", nil, leftPane, "BackdropTemplate")
    filterMenu:SetFrameStrata("DIALOG")
    filterMenu:SetPoint("TOPLEFT", filterBtn, "BOTTOMLEFT", 0, -2)
    filterMenu:SetWidth(205)
    filterMenu:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    filterMenu:SetBackdropColor(0.08, 0.08, 0.10, 0.97)
    filterMenu:SetBackdropBorderColor(0.48, 0.36, 0.22, 1)
    filterMenu:Hide()

    local filterMenuRows = {}
    local function UpdateFilterButtonText()
        local label = selectedCategory or "All"
        if #label > 16 then label = label:sub(1, 14) .. "..." end
        filterBtn:SetText("Category: " .. label .. "  v")
    end

    local function RebuildFilterMenu()
        for _, r in ipairs(filterMenuRows) do r:Hide() end

        local entries = { { name = "All", count = totalAuctionableCount } }
        local hasSelected = (selectedCategory == "All")
        for _, cat in ipairs(availableCategories) do
            table.insert(entries, cat)
            if cat.name == selectedCategory then hasSelected = true end
        end
        if not hasSelected and selectedCategory ~= "All" then
            table.insert(entries, { name = selectedCategory, count = 0 })
        end

        filterMenu:SetHeight(#entries * 22 + 10)
        for i, entry in ipairs(entries) do
            local row = filterMenuRows[i]
            if not row then
                row = CreateFrame("Button", nil, filterMenu)
                row:SetSize(195, 20)
                row.bg = row:CreateTexture(nil, "BACKGROUND")
                row.bg:SetAllPoints(row)
                row.hl = row:CreateTexture(nil, "HIGHLIGHT")
                row.hl:SetAllPoints(row)
                DA.SetTexColor(row.hl, 0.35, 0.28, 0.14, 0.45)
                row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.text:SetPoint("LEFT", row, "LEFT", 8, 0)
                row.text:SetJustifyH("LEFT")
                row.count = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.count:SetPoint("RIGHT", row, "RIGHT", -8, 0)
                filterMenuRows[i] = row
            end
            local isSel = (entry.name == selectedCategory)
            DA.SetTexColor(row.bg, isSel and 0.25 or 0, isSel and 0.20 or 0, isSel and 0.10 or 0, isSel and 0.85 or 0)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", filterMenu, "TOPLEFT", 5, -(5 + (i - 1) * 22))
            if isSel then
                row.text:SetText("|cffffd100" .. entry.name .. "|r")
                row.count:SetText("|cffffd100(" .. entry.count .. ")|r")
            else
                row.text:SetText(entry.name)
                row.count:SetText("|cffaaaaaa(" .. entry.count .. ")|r")
            end
            row:SetScript("OnClick", function()
                selectedCategory = entry.name
                UpdateFilterButtonText()
                filterMenu:Hide()
                if leftScroll then leftScroll:SetVerticalScroll(0) end
                DA.RefreshRapidSellGrid()
            end)
            row:Show()
        end
    end

    filterBtn:SetScript("OnClick", function()
        if filterMenu:IsShown() then
            filterMenu:Hide()
        else
            RebuildFilterMenu()
            filterMenu:Show()
        end
    end)

    sellFrame:HookScript("OnHide", function()
        filterMenu:Hide()
    end)

    local bagValueText = leftPane:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bagValueText:SetPoint("TOPLEFT", filterBtn, "BOTTOMLEFT", 2, -5)
    bagValueText:SetText("|cffaaaaaaRight-click any item to hide/ignore it|r")

    leftScroll = CreateFrame("ScrollFrame", nil, leftPane)
    leftScroll:SetPoint("TOPLEFT", leftPane, "TOPLEFT", 8, -74)
    leftScroll:SetPoint("BOTTOMRIGHT", leftPane, "BOTTOMRIGHT", -8, 8)
    local leftContent = CreateFrame("Frame", nil, leftScroll)
    leftContent:SetSize(310, 1)
    leftScroll:SetScrollChild(leftContent)
    leftScroll:EnableMouseWheel(true)
    leftScroll:SetScript("OnMouseWheel", function(self, delta)
        local maxY = math.max(0, leftContent:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(maxY, self:GetVerticalScroll() - delta * 30)))
    end)

    -- =========================================================
    -- Right Pane: Rapid Post Card & Live Competition
    -- =========================================================
    local rightPane = CreateFrame("Frame", nil, sellFrame, "InsetFrameTemplate")
    rightPane:SetPoint("TOPLEFT", leftPane, "TOPRIGHT", 10, 0)
    rightPane:SetPoint("BOTTOMRIGHT", sellFrame, "BOTTOMRIGHT", 0, 0)

    local hoveredOwner = nil
    local hoveredItem = nil

    local function ShowItemTooltip(owner, item)
        if not owner or not item or not IsShiftKeyDown() then
            GameTooltip:Hide()
            return
        end
        GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
        if item.bag ~= nil and item.slot ~= nil then
            GameTooltip:SetBagItem(item.bag, item.slot)
        elseif item.link then
            GameTooltip:SetHyperlink(item.link)
        elseif item.id then
            GameTooltip:SetItemByID(item.id)
        end
        GameTooltip:Show()
    end

    sellFrame:RegisterEvent("MODIFIER_STATE_CHANGED")
    sellFrame:SetScript("OnEvent", function(_, event)
        if event == "MODIFIER_STATE_CHANGED" and hoveredOwner and hoveredItem then
            if IsShiftKeyDown() then
                ShowItemTooltip(hoveredOwner, hoveredItem)
            else
                GameTooltip:Hide()
            end
        end
    end)

    sellFrame:HookScript("OnHide", function()
        hoveredOwner = nil
        hoveredItem = nil
        GameTooltip:Hide()
    end)

    local iconTex = rightPane:CreateTexture(nil, "ARTWORK")
    iconTex:SetSize(40, 40)
    iconTex:SetPoint("TOPLEFT", rightPane, "TOPLEFT", 14, -14)
    iconTex:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")

    local iconHover = CreateFrame("Frame", nil, rightPane)
    iconHover:SetAllPoints(iconTex)
    iconHover:EnableMouse(true)
    iconHover:SetScript("OnEnter", function(self)
        hoveredOwner = self
        hoveredItem = selectedItem
        ShowItemTooltip(self, selectedItem)
    end)
    iconHover:SetScript("OnLeave", function()
        hoveredOwner = nil
        hoveredItem = nil
        GameTooltip:Hide()
    end)

    local itemTitle = rightPane:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    itemTitle:SetPoint("TOPLEFT", iconTex, "TOPRIGHT", 10, -2)
    itemTitle:SetPoint("RIGHT", rightPane, "RIGHT", -12, 0)
    itemTitle:SetJustifyH("LEFT")
    itemTitle:SetText("|cff888888Select an item on the left|r")

    local itemSub = rightPane:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    itemSub:SetPoint("TOPLEFT", itemTitle, "BOTTOMLEFT", 0, -4)
    itemSub:SetText("|cffaaaaaa1-click Rapid Sell — auto-advances after posting!|r")

    -- Price Boxes (Gold / Silver / Copper)
    local priceLabel = rightPane:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    priceLabel:SetPoint("TOPLEFT", iconTex, "BOTTOMLEFT", 0, -14)
    priceLabel:SetText("Unit Buyout:")

    local function MakeBox(w)
        local eb = CreateFrame("EditBox", nil, rightPane, "InputBoxTemplate")
        eb:SetSize(w, 22)
        eb:SetAutoFocus(false)
        eb:SetNumeric(true)
        eb:SetFontObject("ChatFontNormal")
        return eb
    end

    local goldBox = MakeBox(52)
    goldBox:SetPoint("LEFT", priceLabel, "RIGHT", 10, 0)
    local gLbl = rightPane:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    gLbl:SetPoint("LEFT", goldBox, "RIGHT", 3, 0); gLbl:SetText("|cffffd700g|r")

    local silverBox = MakeBox(32)
    silverBox:SetPoint("LEFT", gLbl, "RIGHT", 8, 0); silverBox:SetMaxLetters(2)
    local sLbl = rightPane:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    sLbl:SetPoint("LEFT", silverBox, "RIGHT", 3, 0); sLbl:SetText("|cffc7c7cfs|r")

    local copperBox = MakeBox(32)
    copperBox:SetPoint("LEFT", sLbl, "RIGHT", 8, 0); copperBox:SetMaxLetters(2)
    local cLbl = rightPane:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    cLbl:SetPoint("LEFT", copperBox, "RIGHT", 3, 0); cLbl:SetText("|cffeda55fc|r")

    local function SetPriceBoxes(copper)
        copper = math.max(1, math.floor(copper or 0))
        local g = math.floor(copper / 10000)
        local s = math.floor((copper % 10000) / 100)
        local c = copper % 100
        goldBox:SetText(g > 0 and tostring(g) or "")
        silverBox:SetText(tostring(s))
        copperBox:SetText(tostring(c))
    end

    local function GetPriceBoxes()
        return ((tonumber(goldBox:GetText()) or 0) * 10000)
             + ((tonumber(silverBox:GetText()) or 0) * 100)
             + (tonumber(copperBox:GetText()) or 0)
    end

    -- Quantity & Duration Row
    local qtyLabel = rightPane:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    qtyLabel:SetPoint("TOPLEFT", priceLabel, "BOTTOMLEFT", 0, -16)
    qtyLabel:SetText("Quantity:")

    local qtyBox = MakeBox(44)
    qtyBox:SetPoint("LEFT", qtyLabel, "RIGHT", 10, 0)
    qtyBox:SetText("1")

    local durBtns = {}
    local durs = { { "12h", 1 }, { "24h", 2 }, { "48h", 3 } }
    local prevD = qtyBox
    for _, d in ipairs(durs) do
        local b = CreateFrame("Button", nil, rightPane, "UIPanelButtonTemplate")
        b:SetSize(44, 22)
        b:SetPoint("LEFT", prevD, "RIGHT", (prevD == qtyBox) and 18 or 4, 0)
        b:SetText(d[1])
        b:SetScript("OnClick", function()
            selectedDuration = d[2]
            for _, x in ipairs(durBtns) do x:UnlockHighlight() end
            b:LockHighlight()
        end)
        table.insert(durBtns, b)
        prevD = b
    end
    durBtns[2]:LockHighlight()

    -- Post Button
    local postBtn = CreateFrame("Button", "DavesAHRapidPostBtn", rightPane, "UIPanelButtonTemplate")
    postBtn:SetSize(190, 32)
    postBtn:SetPoint("TOPLEFT", qtyLabel, "BOTTOMLEFT", 0, -14)
    postBtn:SetText("Post Auction")

    -- Mini Live Competition List below Post Button
    local compTitle = rightPane:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    compTitle:SetPoint("TOPLEFT", postBtn, "BOTTOMLEFT", 0, -14)
    compTitle:SetText("Live Market Competition:")
    compTitle:SetTextColor(DA.GOLD_COLOR[1], DA.GOLD_COLOR[2], DA.GOLD_COLOR[3])

    local compScroll = CreateFrame("ScrollFrame", nil, rightPane)
    compScroll:SetPoint("TOPLEFT", compTitle, "BOTTOMLEFT", 0, -6)
    compScroll:SetPoint("BOTTOMRIGHT", rightPane, "BOTTOMRIGHT", -10, 10)
    local compContent = CreateFrame("Frame", nil, compScroll)
    compContent:SetSize(360, 1)
    compScroll:SetScrollChild(compContent)

    local function RenderCompetition(listings)
        for _, r in ipairs(compRows) do r:Hide() end
        if not listings or #listings == 0 then
            compTitle:SetText("Live Market Competition: |cffaaaaaa(None listed — monopoly!)|r")
            return
        end
        compTitle:SetText(string.format("Live Market Competition (%d):", #listings))
        compContent:SetHeight(#listings * 24)
        for i = 1, math.min(#listings, 15) do
            local l = listings[i]
            local row = compRows[i]
            if not row then
                row = CreateFrame("Frame", nil, compContent)
                row:SetSize(350, 22)
                row.bg = row:CreateTexture(nil, "BACKGROUND")
                row.bg:SetAllPoints(row)
                row.left = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.left:SetPoint("LEFT", row, "LEFT", 6, 0)
                row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.right:SetPoint("RIGHT", row, "RIGHT", -6, 0)
                compRows[i] = row
            end
            DA.SetTexColor(row.bg, i == 1 and 0.10 or 0.12, i == 1 and 0.30 or 0.12, i == 1 and 0.12 or 0.14, 0.75)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", compContent, "TOPLEFT", 0, -((i - 1) * 24))
            row.left:SetText(string.format("x%d  %s", l.count, l.owner or ""))
            row.right:SetText(DA.FormatMoney(l.unitPrice) .. " ea")
            row:Show()
        end
    end

    local function SelectSellItem(entry)
        selectedItem = entry
        if not entry then
            iconTex:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
            itemTitle:SetText("|cff888888All done! No more items selected.|r")
            itemSub:SetText("")
            RenderCompetition({})
            return
        end

        iconTex:SetTexture(entry.icon)
        itemTitle:SetText(string.format("|c%s%s|r", DA.GetQualityHex(entry.quality), entry.name))
        local price, isScanned = DA.GetPrice(entry.id)
        itemSub:SetText(string.format("In Bags: x%d  |  Market: %s%s", entry.count, DA.FormatMoney(price), isScanned and "" or " (Est)"))
        SetPriceBoxes(math.max(1, (price or 5000) - 1))
        qtyBox:SetText(tostring(entry.count))

        compTitle:SetText("Live Market Competition: |cffaaaaaaQuerying...|r")
        local loc = ItemLocation and ItemLocation:CreateFromBagAndSlot(entry.bag, entry.slot)
        DA.QueryItemCompetition(entry.id, loc, function(listings, low)
            RenderCompetition(listings)
            if low and low > 0 and selectedItem and selectedItem.id == entry.id then
                SetPriceBoxes(math.max(1, low - 1))
                itemSub:SetText(string.format("In Bags: x%d  |  Live Low: %s", entry.count, DA.FormatMoney(low)))
            end
        end)
    end

    function DA.RefreshRapidSellGrid()
        sellableItems = {}
        availableCategories = {}
        totalAuctionableCount = 0
        local catCounts = {}
        local totalBagAH = 0
        local ignored = (DavesAuctionerDB and DavesAuctionerDB.ignored) or {}

        for bag = 0, DA.GetMaxBagIndex() do
            local nSlots = C_Container.GetContainerNumSlots(bag) or 0
            for slot = 1, nSlots do
                local info = C_Container.GetContainerItemInfo(bag, slot)
                if info and info.itemID and info.itemID ~= 6948 and not ignored[info.itemID] then
                    local loc = ItemLocation and ItemLocation:CreateFromBagAndSlot(bag, slot)
                    local isBound = info.isBound or (loc and C_Item.IsBound and C_Item.IsBound(loc))
                    local questInfo = C_Container.GetContainerItemQuestInfo and C_Container.GetContainerItemQuestInfo(bag, slot)
                    local isQuest = questInfo and (questInfo.isQuestItem or (questInfo.questID and questInfo.questID > 0))
                    if not isBound and not isQuest and (info.quality or 1) > 0 then
                        local name, link, quality, _, _, itemType, _, _, _, icon, _, classID = DA.GetItemInfo(info.itemID)
                        if classID ~= 6 then -- skip arrows/bullets
                            local category = (itemType and itemType ~= "") and itemType or "Other"
                            totalAuctionableCount = totalAuctionableCount + 1
                            catCounts[category] = (catCounts[category] or 0) + 1

                            if selectedCategory == "All" or category == selectedCategory then
                                local p = DA.GetPrice(info.itemID) or 0
                                totalBagAH = totalBagAH + (p * (info.stackCount or 1))
                                table.insert(sellableItems, {
                                    bag = bag,
                                    slot = slot,
                                    id = info.itemID,
                                    name = name or ("Item #" .. info.itemID),
                                    link = link,
                                    quality = quality or info.quality or 1,
                                    icon = info.iconFileID or icon or DA.GetItemIcon(info.itemID),
                                    count = info.stackCount or 1,
                                    price = p,
                                    category = category,
                                })
                            end
                        end
                    end
                end
            end
        end

        for catName, cnt in pairs(catCounts) do
            table.insert(availableCategories, { name = catName, count = cnt })
        end
        table.sort(availableCategories, function(a, b) return a.name < b.name end)
        UpdateFilterButtonText()
        if filterMenu:IsShown() then RebuildFilterMenu() end

        table.sort(sellableItems, function(a, b) return (a.price * a.count) > (b.price * b.count) end)
        if selectedCategory == "All" then
            bagValueText:SetText(string.format("%d items  |  Est. Value: %s", #sellableItems, DA.FormatMoney(totalBagAH)))
        else
            bagValueText:SetText(string.format("%d %s  |  Est. Value: %s", #sellableItems, selectedCategory, DA.FormatMoney(totalBagAH)))
        end

        for _, r in ipairs(bagListRows) do r:Hide() end
        leftContent:SetHeight(math.max(1, #sellableItems * 28))

        for i, item in ipairs(sellableItems) do
            local row = bagListRows[i]
            if not row then
                row = CreateFrame("Button", nil, leftContent)
                row:SetSize(308, 26)
                row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
                row.bg = row:CreateTexture(nil, "BACKGROUND")
                row.bg:SetAllPoints(row)
                row.hl = row:CreateTexture(nil, "HIGHLIGHT")
                row.hl:SetAllPoints(row)
                DA.SetTexColor(row.hl, 0.35, 0.28, 0.14, 0.35)
                row.icon = row:CreateTexture(nil, "ARTWORK")
                row.icon:SetSize(20, 20)
                row.icon:SetPoint("LEFT", row, "LEFT", 4, 0)
                row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
                row.name:SetWidth(185)
                row.name:SetJustifyH("LEFT")
                row.name:SetWordWrap(false)
                row.price = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.price:SetPoint("RIGHT", row, "RIGHT", -6, 0)
                bagListRows[i] = row
            end

            local isSel = selectedItem and selectedItem.bag == item.bag and selectedItem.slot == item.slot
            DA.SetTexColor(row.bg, isSel and 0.25 or 0.11, isSel and 0.22 or 0.11, isSel and 0.12 or 0.13, isSel and 0.90 or 0.60)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", leftContent, "TOPLEFT", 0, -((i - 1) * 28))
            row.icon:SetTexture(item.icon)
            row.name:SetText(string.format("|c%s%s|r |cffaaaaaax%d|r", DA.GetQualityHex(item.quality), item.name, item.count))
            row.price:SetText(DA.FormatMoney(item.price))

            row.item = item
            row:SetScript("OnEnter", function(self)
                hoveredOwner = self
                hoveredItem = self.item
                ShowItemTooltip(self, self.item)
            end)
            row:SetScript("OnLeave", function()
                hoveredOwner = nil
                hoveredItem = nil
                GameTooltip:Hide()
            end)
            row:SetScript("OnClick", function(_, button)
                if button == "RightButton" then
                    DavesAuctionerDB.ignored[item.id] = true
                    print("|cffffd100[Dave's Auctioner]|r Ignored " .. item.name .. " from Rapid Sell.")
                    if selectedItem and selectedItem.id == item.id then selectedItem = nil end
                    DA.RefreshRapidSellGrid()
                else
                    SelectSellItem(item)
                    DA.RefreshRapidSellGrid()
                end
            end)
            row:Show()
        end

        if selectedItem then
            local stillVisible = false
            for _, it in ipairs(sellableItems) do
                if it.bag == selectedItem.bag and it.slot == selectedItem.slot then
                    stillVisible = true
                    break
                end
            end
            if not stillVisible then
                selectedItem = nil
            end
        end
        if not selectedItem then
            SelectSellItem(sellableItems[1])
        end
    end

    postBtn:SetScript("OnClick", function()
        if not selectedItem then return end
        local unitPrice = GetPriceBoxes()
        local qty = tonumber(qtyBox:GetText()) or selectedItem.count or 1
        local ok, err = DA.PostAuction(selectedItem.bag, selectedItem.slot, unitPrice, selectedDuration, qty)
        if ok then
            print(string.format("|cffffd100[Dave's Auctioner]|r Posted %dx %s for %s ea!", qty, selectedItem.link or selectedItem.name, DA.FormatMoney(unitPrice)))
            PlaySound(SOUNDKIT and SOUNDKIT.LOOT_WINDOW_COIN_SOUND or 120)
            selectedItem = nil
            C_Timer.After(0.35, DA.RefreshRapidSellGrid)
        else
            print("|cffffd100[Dave's Auctioner]|r Post failed: " .. tostring(err))
        end
    end)
end
