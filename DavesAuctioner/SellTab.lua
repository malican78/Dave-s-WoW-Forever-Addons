-- =========================================================
-- Dave's Auctioner - Quick Sell Tab
-- =========================================================

local addonName, DA = ...

local sellFrame
local currentItem = nil -- { bag = b, slot = s, id = id, link = link, name = name, icon = icon, count = count }
local selectedDuration = 3 -- 1=2h, 2=8h, 3=24h
local compRows = {}

function DA.InitSellTab(parent)
    if sellFrame then return end

    sellFrame = CreateFrame("Frame", "DavesAuctionerSellFrame", parent)
    sellFrame:SetPoint("TOPLEFT", parent, "TOPLEFT", 10, -48)
    sellFrame:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -10, 10)
    sellFrame:Show()

    -- =========================================================
    -- Left Side: Market Competition Panel
    -- =========================================================
    local compFrame = CreateFrame("Frame", nil, sellFrame, "InsetFrameTemplate")
    compFrame:SetPoint("TOPLEFT", sellFrame, "TOPLEFT", 0, 0)
    compFrame:SetPoint("BOTTOMLEFT", sellFrame, "BOTTOMLEFT", 0, 0)
    compFrame:SetWidth(360)

    local compTitle = compFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    compTitle:SetPoint("TOPLEFT", compFrame, "TOPLEFT", 15, -12)
    compTitle:SetText("Live Market Competition")

    local compInfo = compFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    compInfo:SetPoint("CENTER", compFrame, "CENTER", 0, 0)
    compInfo:SetText("Drop an item or Alt+Click from your bags\nto inspect live competition.")
    compInfo:SetJustifyH("CENTER")

    local compScroll = CreateFrame("ScrollFrame", nil, compFrame)
    compScroll:SetPoint("TOPLEFT", compFrame, "TOPLEFT", 8, -35)
    compScroll:SetPoint("BOTTOMRIGHT", compFrame, "BOTTOMRIGHT", -10, 8)

    local compContent = CreateFrame("Frame", nil, compScroll)
    compContent:SetSize(340, 1)
    compScroll:SetScrollChild(compContent)
    compScroll:Hide()

    compScroll:EnableMouseWheel(true)
    compScroll:SetScript("OnMouseWheel", function(self, delta)
        local curY = self:GetVerticalScroll()
        local maxY = math.max(0, compContent:GetHeight() - self:GetHeight())
        local newY = math.max(0, math.min(maxY, curY - (delta * 30)))
        self:SetVerticalScroll(newY)
    end)

    local function ClearCompetition()
        compInfo:Show()
        compScroll:Hide()
        for _, r in ipairs(compRows) do r:Hide() end
    end

    local function PopulateCompetition(listings)
        ClearCompetition()
        if not listings or #listings == 0 then
            compInfo:SetText("No active listings found on the Auction House.\nYou have a market monopoly!")
            compInfo:Show()
            return
        end

        compInfo:Hide()
        compScroll:Show()

        table.sort(listings, function(a, b)
            local unitA = (a.count > 0 and a.buyoutPrice > 0) and (a.buyoutPrice / a.count) or 99999999
            local unitB = (b.count > 0 and b.buyoutPrice > 0) and (b.buyoutPrice / b.count) or 99999999
            return unitA < unitB
        end)

        compContent:SetHeight(#listings * 28)
        local currentY = 0

        for i, data in ipairs(listings) do
            local row = compRows[i]
            if not row then
                row = CreateFrame("Frame", nil, compContent)
                row:SetSize(335, 26)

                row.bg = row:CreateTexture(nil, "BACKGROUND")
                row.bg:SetAllPoints()
                row.bg:SetColorTexture(0.12, 0.12, 0.12, 0.7)

                row.qty = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.qty:SetPoint("LEFT", row, "LEFT", 8, 0)
                row.qty:SetWidth(40)
                row.qty:SetJustifyH("LEFT")

                row.seller = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                row.seller:SetPoint("LEFT", row.qty, "RIGHT", 5, 0)
                row.seller:SetWidth(120)
                row.seller:SetJustifyH("LEFT")

                row.unitPrice = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.unitPrice:SetPoint("RIGHT", row, "RIGHT", -8, 0)
                row.unitPrice:SetJustifyH("RIGHT")

                table.insert(compRows, row)
            end

            row:SetPoint("TOPLEFT", compContent, "TOPLEFT", 5, currentY)
            row.qty:SetText("x" .. data.count)
            row.seller:SetText(data.owner or "Unknown")
            
            local unit = (data.count > 0 and data.buyoutPrice > 0) and math.floor(data.buyoutPrice / data.count) or data.minBid
            row.unitPrice:SetText(DA.FormatMoney(unit) .. " ea")

            -- Highlight the lowest market undercut target in subtle green
            if i == 1 then
                row.bg:SetColorTexture(0.08, 0.35, 0.08, 0.8)
            else
                row.bg:SetColorTexture(0.12, 0.12, 0.12, 0.7)
            end

            row:Show()
            currentY = currentY - 28
        end
    end

    -- =========================================================
    -- Right Side: Quick Sell Item Card & Controls
    -- =========================================================
    local sellCard = CreateFrame("Frame", nil, sellFrame, "InsetFrameTemplate")
    sellCard:SetPoint("TOPLEFT", compFrame, "TOPRIGHT", 10, 0)
    sellCard:SetPoint("BOTTOMRIGHT", sellFrame, "BOTTOMRIGHT", 0, 0)

    -- Item Drop Area (No missing template dependency)
    local dropSlot = CreateFrame("Button", "DavesAuctionerDropSlot", sellCard)
    dropSlot:SetSize(44, 44)
    dropSlot:SetPoint("TOPLEFT", sellCard, "TOPLEFT", 18, -18)

    local slotBg = dropSlot:CreateTexture(nil, "BACKGROUND")
    slotBg:SetAllPoints()
    slotBg:SetColorTexture(0.06, 0.06, 0.06, 0.8)

    dropSlot.icon = dropSlot:CreateTexture(nil, "ARTWORK")
    dropSlot.icon:SetPoint("TOPLEFT", dropSlot, "TOPLEFT", 2, -2)
    dropSlot.icon:SetPoint("BOTTOMRIGHT", dropSlot, "BOTTOMRIGHT", -2, 2)
    dropSlot.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")

    dropSlot.border = dropSlot:CreateTexture(nil, "OVERLAY")
    dropSlot.border:SetSize(62, 62)
    dropSlot.border:SetPoint("CENTER", dropSlot, "CENTER", 0, 0)
    dropSlot.border:SetTexture("Interface\\Buttons\\UI-Quickslot2")

    dropSlot:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

    local itemNameText = sellCard:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    itemNameText:SetPoint("TOPLEFT", dropSlot, "TOPRIGHT", 12, -2)
    itemNameText:SetPoint("RIGHT", sellCard, "RIGHT", -15, 0)
    itemNameText:SetJustifyH("LEFT")
    itemNameText:SetText("|cff888888Drop an item here|r")

    local itemSubText = sellCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    itemSubText:SetPoint("TOPLEFT", itemNameText, "BOTTOMLEFT", 0, -4)
    itemSubText:SetText("|cffaaaaaaAlt+Click any item in your bags to auto-fill|r")

    -- Market Low Badge
    local marketLabel = sellCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    marketLabel:SetPoint("TOPLEFT", dropSlot, "BOTTOMLEFT", 0, -20)
    marketLabel:SetText("Market Low:")

    local marketValue = sellCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    marketValue:SetPoint("LEFT", marketLabel, "RIGHT", 10, 0)
    marketValue:SetText("N/A")

    -- Pricing Inputs
    local priceTitle = sellCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    priceTitle:SetPoint("TOPLEFT", marketLabel, "BOTTOMLEFT", 0, -18)
    priceTitle:SetText("Unit Buyout Price:")

    -- Gold, Silver, Copper EditBoxes
    local function CreateMoneyBox(name, parentBox, width)
        local eb = CreateFrame("EditBox", name, sellCard, "InputBoxTemplate")
        eb:SetSize(width, 24)
        eb:SetAutoFocus(false)
        eb:SetNumeric(true)
        eb:SetMaxLetters(6)
        eb:SetFontObject("ChatFontNormal")
        return eb
    end

    local goldBox = CreateMoneyBox("DavesAH_GoldBox", sellCard, 55)
    goldBox:SetPoint("TOPLEFT", priceTitle, "BOTTOMLEFT", 5, -8)

    local goldLabel = sellCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    goldLabel:SetPoint("LEFT", goldBox, "RIGHT", 4, 0)
    goldLabel:SetText("|cffffd700g|r")

    local silverBox = CreateMoneyBox("DavesAH_SilverBox", sellCard, 35)
    silverBox:SetPoint("LEFT", goldLabel, "RIGHT", 10, 0)
    silverBox:SetMaxLetters(2)

    local silverLabel = sellCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    silverLabel:SetPoint("LEFT", silverBox, "RIGHT", 4, 0)
    silverLabel:SetText("|cffc7c7cfs|r")

    local copperBox = CreateMoneyBox("DavesAH_CopperBox", sellCard, 35)
    copperBox:SetPoint("LEFT", silverLabel, "RIGHT", 10, 0)
    copperBox:SetMaxLetters(2)

    local copperLabel = sellCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    copperLabel:SetPoint("LEFT", copperBox, "RIGHT", 4, 0)
    copperLabel:SetText("|cffeda55fc|r")

    local function GetInputtedUnitPrice()
        local g = tonumber(goldBox:GetText()) or 0
        local s = tonumber(silverBox:GetText()) or 0
        local c = tonumber(copperBox:GetText()) or 0
        return (g * 10000) + (s * 100) + c
    end

    local function SetInputtedUnitPrice(copperAmount)
        copperAmount = math.max(1, math.floor(copperAmount or 0))
        local g = math.floor(copperAmount / 10000)
        local s = math.floor((copperAmount % 10000) / 100)
        local c = copperAmount % 100
        goldBox:SetText(g > 0 and tostring(g) or "")
        silverBox:SetText(tostring(s))
        copperBox:SetText(tostring(c))
    end

    -- Stack Size & Stacks
    local stackTitle = sellCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    stackTitle:SetPoint("TOPLEFT", goldBox, "BOTTOMLEFT", -5, -18)
    stackTitle:SetText("Stack Size:")

    local stackSizeBox = CreateMoneyBox("DavesAH_StackSizeBox", sellCard, 45)
    stackSizeBox:SetPoint("LEFT", stackTitle, "RIGHT", 10, 0)
    stackSizeBox:SetText("1")

    local numStacksTitle = sellCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    numStacksTitle:SetPoint("LEFT", stackSizeBox, "RIGHT", 15, 0)
    numStacksTitle:SetText("Num Stacks:")

    local numStacksBox = CreateMoneyBox("DavesAH_NumStacksBox", sellCard, 45)
    numStacksBox:SetPoint("LEFT", numStacksTitle, "RIGHT", 10, 0)
    numStacksBox:SetText("1")

    local maxBtn = CreateFrame("Button", nil, sellCard, "UIPanelButtonTemplate")
    maxBtn:SetSize(45, 22)
    maxBtn:SetPoint("LEFT", numStacksBox, "RIGHT", 8, 0)
    maxBtn:SetText("Max")

    -- Duration Selector (2h / 8h / 24h)
    local durTitle = sellCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    durTitle:SetPoint("TOPLEFT", stackTitle, "BOTTOMLEFT", 0, -18)
    durTitle:SetText("Duration:")

    local durBtns = {}
    local durations = { { label = "2 Hours", val = 1 }, { label = "8 Hours", val = 2 }, { label = "24 Hours", val = 3 } }
    local prevDur = nil
    for _, d in ipairs(durations) do
        local btn = CreateFrame("Button", nil, sellCard, "UIPanelButtonTemplate")
        btn:SetSize(75, 22)
        if not prevDur then
            btn:SetPoint("LEFT", durTitle, "RIGHT", 10, 0)
        else
            btn:SetPoint("LEFT", prevDur, "RIGHT", 5, 0)
        end
        btn:SetText(d.label)
        btn:SetScript("OnClick", function()
            selectedDuration = d.val
            for _, b in ipairs(durBtns) do b:UnlockHighlight() end
            btn:LockHighlight()
        end)
        table.insert(durBtns, btn)
        prevDur = btn
    end
    durBtns[3]:LockHighlight() -- Default 24 hours

    -- Deposit & Total Summary
    local summaryText = sellCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    summaryText:SetPoint("TOPLEFT", durTitle, "BOTTOMLEFT", 0, -22)
    summaryText:SetText("Deposit: 0c  |  AH Cut (5%): 0c  |  Net Total: 0c")

    local function UpdateSummary()
        if not currentItem then
            summaryText:SetText("Deposit: 0c  |  AH Cut (5%): 0c  |  Net Total: 0c")
            return
        end
        local unitP = GetInputtedUnitPrice()
        local sSize = tonumber(stackSizeBox:GetText()) or 1
        local nStacks = tonumber(numStacksBox:GetText()) or 1
        local totalSale = unitP * sSize * nStacks
        local ahCut = math.floor(totalSale * 0.05)
        local net = totalSale - ahCut
        local deposit = math.floor(unitP * 0.05 * (selectedDuration == 1 and 1 or (selectedDuration == 2 and 2 or 4)))
        summaryText:SetText(string.format("Deposit: %s  |  AH Cut: %s  |  Net: %s", DA.FormatMoney(deposit), DA.FormatMoney(ahCut), DA.FormatMoney(net)))
    end

    goldBox:SetScript("OnTextChanged", UpdateSummary)
    silverBox:SetScript("OnTextChanged", UpdateSummary)
    copperBox:SetScript("OnTextChanged", UpdateSummary)
    stackSizeBox:SetScript("OnTextChanged", UpdateSummary)
    numStacksBox:SetScript("OnTextChanged", UpdateSummary)

    maxBtn:SetScript("OnClick", function()
        if not currentItem then return end
        local totalInBags = currentItem.count or 1
        local sSize = tonumber(stackSizeBox:GetText()) or 1
        if sSize <= 0 then sSize = 1 end
        local maxSt = math.max(1, math.floor(totalInBags / sSize))
        numStacksBox:SetText(tostring(maxSt))
        UpdateSummary()
    end)

    -- Big Post Button
    local postBtn = CreateFrame("Button", "DavesAuctionerPostBtn", sellCard, "UIPanelButtonTemplate")
    postBtn:SetSize(180, 36)
    postBtn:SetPoint("BOTTOM", sellCard, "BOTTOM", 0, 20)
    postBtn:SetText("Post Auction")

    -- =========================================================
    -- Item Selection & Drag/Drop Logic
    -- =========================================================
    local function SelectItem(bag, slot)
        if not bag or not slot then return end

        local itemID = nil
        if C_Container and C_Container.GetContainerItemID then
            itemID = C_Container.GetContainerItemID(bag, slot)
        elseif GetContainerItemID then
            itemID = GetContainerItemID(bag, slot)
        end

        if not itemID and C_Container and C_Container.GetContainerItemInfo then
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if type(info) == "table" and info.itemID then itemID = info.itemID end
        end

        if not itemID then return end

        local getItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
        local itemName, itemLink, itemQuality, _, _, _, _, _, _, itemTexture
        if getItemInfo then
            itemName, itemLink, itemQuality, _, _, _, _, _, _, itemTexture = getItemInfo(itemID)
        end
        local count = 1
        if C_Container and C_Container.GetContainerItemInfo then
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if type(info) == "table" and info.stackCount then count = info.stackCount end
        elseif GetContainerItemInfo then
            count = select(2, GetContainerItemInfo(bag, slot)) or 1
        end

        currentItem = {
            bag = bag,
            slot = slot,
            id = itemID,
            link = itemLink,
            name = itemName or ("Item #" .. itemID),
            icon = itemTexture or "Interface\\Icons\\INV_Misc_QuestionMark",
            count = count or 1,
        }

        -- Update UI
        dropSlot.icon:SetTexture(currentItem.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        local getQualityColor = (C_Item and C_Item.GetItemQualityColor) or GetItemQualityColor
        local hex = "ffffffff"
        if getQualityColor and itemQuality then
            local _, _, _, h = getQualityColor(itemQuality)
            if h then hex = h end
        elseif ITEM_QUALITY_COLORS and itemQuality and ITEM_QUALITY_COLORS[itemQuality] then
            hex = ITEM_QUALITY_COLORS[itemQuality].hex and ITEM_QUALITY_COLORS[itemQuality].hex:gsub("^|c", "") or "ffffffff"
        end
        itemNameText:SetText(string.format("|c%s%s|r", hex, currentItem.name))
        itemSubText:SetText(string.format("Carrying %dx in bags", currentItem.count))

        -- Price auto-undercut
        local price, isScanned = DA.GetPrice(itemID)
        if price and price > 0 then
            local undercut = math.max(1, price - 1)
            SetInputtedUnitPrice(undercut)
            marketValue:SetText(DA.FormatMoney(price) .. (isScanned and " |cff00ff00(AH)|r" or " |cffaaaaaa(Est)|r"))
        else
            SetInputtedUnitPrice(5000)
            marketValue:SetText("50s |cffaaaaaa(Est)|r")
        end

        stackSizeBox:SetText(tostring(currentItem.count))
        numStacksBox:SetText("1")
        UpdateSummary()

        -- Query live market competition
        compInfo:SetText("Querying live market competition...")
        compInfo:Show()
        compScroll:Hide()
        local loc = ItemLocation and ItemLocation:CreateFromBagAndSlot(bag, slot) or nil
        if DA.QueryItemCompetition then
            DA.QueryItemCompetition(itemID, loc, function(listings, lowestPrice)
                PopulateCompetition(listings)
                if lowestPrice and lowestPrice > 0 then
                    local undercut = math.max(1, lowestPrice - 1)
                    SetInputtedUnitPrice(undercut)
                    marketValue:SetText(DA.FormatMoney(lowestPrice) .. " |cff00ff00(Live AH)|r")
                    UpdateSummary()
                end
            end)
        end
    end

    DA.SelectBagItem = function(bag, slot)
        if DA.SetMode then DA.SetMode("SELL") end
        SelectItem(bag, slot)
    end

    DA.RefreshCurrentSellItem = function()
        if currentItem and currentItem.bag and currentItem.slot then
            SelectItem(currentItem.bag, currentItem.slot)
        end
    end

    -- =========================================================
    -- Drag & Drop Handlers (Robust cursor, bag tracking, and AH slot support)
    -- =========================================================
    local lastPickedBag, lastPickedSlot = nil, nil
    if C_Container and C_Container.PickupContainerItem then
        hooksecurefunc(C_Container, "PickupContainerItem", function(b, s)
            lastPickedBag, lastPickedSlot = b, s
        end)
    end
    if PickupContainerItem then
        hooksecurefunc("PickupContainerItem", function(b, s)
            lastPickedBag, lastPickedSlot = b, s
        end)
    end

    local function HandleItemDrop()
        if not CursorHasItem() then return end

        local bag, slot = nil, nil

        -- Method 1: Check C_Cursor API if available
        if C_Cursor and C_Cursor.GetCursorItem then
            local loc = C_Cursor.GetCursorItem()
            if loc and loc.GetBagAndSlot then
                local b, s = loc:GetBagAndSlot()
                if b and s then bag, slot = b, s end
            end
        end

        -- Method 2: Check our tracked last picked bag and slot
        if not bag and lastPickedBag and lastPickedSlot then
            bag, slot = lastPickedBag, lastPickedSlot
        end

        -- Method 3: Search bags by cursor item ID
        if not bag or not slot then
            local cursorType, itemID = GetCursorInfo()
            if cursorType == "item" and itemID then
                for b = 0, (NUM_BAG_SLOTS or 4) do
                    local nSlots = (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerNumSlots(b)) or (GetContainerNumSlots and GetContainerNumSlots(b) or 0)
                    for s = 1, nSlots do
                        local id = (C_Container and C_Container.GetContainerItemID and C_Container.GetContainerItemID(b, s)) or (GetContainerItemID and GetContainerItemID(b, s))
                        if id == itemID then
                            bag, slot = b, s
                            break
                        end
                    end
                    if bag then break end
                end
            end
        end

        ClearCursor()

        if bag and slot then
            SelectItem(bag, slot)
        end
    end

    dropSlot:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    dropSlot:SetScript("OnReceiveDrag", HandleItemDrop)
    dropSlot:SetScript("OnClick", function(self)
        if CursorHasItem() then
            HandleItemDrop()
        end
    end)

    -- Post Execution
    postBtn:SetScript("OnClick", function()
        if not currentItem then
            print("|cff00ff00Dave's Auctioner:|r Drop an item or Alt+Click an item from your bags first!")
            return
        end

        local unitPrice = GetInputtedUnitPrice()
        if unitPrice <= 0 then
            print("|cff00ff00Dave's Auctioner:|r Please enter a valid price!")
            return
        end

        local stackSize = tonumber(stackSizeBox:GetText()) or 1

        local success, err = DA.PostAuction(currentItem.bag, currentItem.slot, unitPrice, selectedDuration, stackSize)
        if success then
            print(string.format("|cff00ff00Dave's Auctioner:|r Posted %dx %s for %s ea!", stackSize, currentItem.link or currentItem.name, DA.FormatMoney(unitPrice)))
            PlaySound(SOUNDKIT and SOUNDKIT.LOOT_WINDOW_COIN_SOUND or 120)
            
            -- Reset UI
            currentItem = nil
            dropSlot.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
            itemNameText:SetText("|cff888888Drop an item here|r")
            itemSubText:SetText("|cffaaaaaaAlt+Click any item in your bags to auto-fill|r")
            marketValue:SetText("N/A")
            goldBox:SetText("")
            silverBox:SetText("")
            copperBox:SetText("")
            ClearCompetition()
            UpdateSummary()
        else
            print("|cff00ff00Dave's Auctioner:|r Post failed: " .. (err or "Unknown error"))
        end
    end)
end
