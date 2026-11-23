-- =========================================================
-- Dave's Auctioner - Search & Buy Tab (Modern AH)
-- =========================================================

local addonName, DA = ...

local buyFrame
local resultRows = {}

function DA.InitBuyTab(parent)
    if buyFrame then return end

    buyFrame = CreateFrame("Frame", "DavesAuctionerBuyFrame", parent)
    buyFrame:SetPoint("TOPLEFT", parent, "TOPLEFT", 10, -48)
    buyFrame:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -10, 10)
    buyFrame:Hide()

    -- Search Bar Container
    local searchContainer = CreateFrame("Frame", nil, buyFrame, "InsetFrameTemplate")
    searchContainer:SetPoint("TOPLEFT", buyFrame, "TOPLEFT", 0, 0)
    searchContainer:SetPoint("TOPRIGHT", buyFrame, "TOPRIGHT", 0, 0)
    searchContainer:SetHeight(45)

    local searchBox = CreateFrame("EditBox", "DavesAH_SearchBox", searchContainer, "InputBoxTemplate")
    searchBox:SetSize(260, 24)
    searchBox:SetPoint("LEFT", searchContainer, "LEFT", 15, 0)
    searchBox:SetAutoFocus(false)
    searchBox:SetFontObject("ChatFontNormal")

    local searchBtn = CreateFrame("Button", nil, searchContainer, "UIPanelButtonTemplate")
    searchBtn:SetSize(80, 24)
    searchBtn:SetPoint("LEFT", searchBox, "RIGHT", 10, 0)
    searchBtn:SetText("Search")

    local statusText = searchContainer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    statusText:SetPoint("LEFT", searchBtn, "RIGHT", 15, 0)
    statusText:SetText("Type an item name and press Enter.")

    -- Results List
    local listFrame = CreateFrame("Frame", nil, buyFrame, "InsetFrameTemplate")
    listFrame:SetPoint("TOPLEFT", searchContainer, "BOTTOMLEFT", 0, -8)
    listFrame:SetPoint("BOTTOMRIGHT", buyFrame, "BOTTOMRIGHT", 0, 0)

    local colItem = listFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    colItem:SetPoint("TOPLEFT", listFrame, "TOPLEFT", 45, -10)
    colItem:SetText("Item")

    local colQty = listFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    colQty:SetPoint("LEFT", colItem, "LEFT", 310, 0)
    colQty:SetText("Available")

    local colPrice = listFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    colPrice:SetPoint("LEFT", colQty, "LEFT", 120, 0)
    colPrice:SetText("Min Price")

    local scrollFrame = CreateFrame("ScrollFrame", nil, listFrame)
    scrollFrame:SetPoint("TOPLEFT", listFrame, "TOPLEFT", 8, -30)
    scrollFrame:SetPoint("BOTTOMRIGHT", listFrame, "BOTTOMRIGHT", -10, 8)

    local content = CreateFrame("Frame", nil, scrollFrame)
    content:SetSize(720, 1)
    scrollFrame:SetScrollChild(content)

    scrollFrame:EnableMouseWheel(true)
    scrollFrame:SetScript("OnMouseWheel", function(self, delta)
        local curY = self:GetVerticalScroll()
        local maxY = math.max(0, content:GetHeight() - self:GetHeight())
        local newY = math.max(0, math.min(maxY, curY - (delta * 32)))
        self:SetVerticalScroll(newY)
    end)

    local function ClearResults()
        for _, r in ipairs(resultRows) do r:Hide() end
    end

    local function PopulateResults(browseResults)
        ClearResults()
        if not browseResults or #browseResults == 0 then
            statusText:SetText("No auctions found matching your search.")
            return
        end

        local displayCount = math.min(#browseResults, 50)
        statusText:SetText(string.format("Found %d items.", #browseResults))

        content:SetHeight(displayCount * 32)
        local currentY = 0

        for i = 1, displayCount do
            local data = browseResults[i]
            local row = resultRows[i]
            if not row then
                row = CreateFrame("Frame", nil, content)
                row:SetSize(710, 30)

                row.bg = row:CreateTexture(nil, "BACKGROUND")
                row.bg:SetAllPoints()
                row.bg:SetColorTexture(0.12, 0.12, 0.12, 0.7)

                row.icon = row:CreateTexture(nil, "ARTWORK")
                row.icon:SetSize(22, 22)
                row.icon:SetPoint("LEFT", row, "LEFT", 5, 0)

                row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                row.name:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
                row.name:SetWidth(280)
                row.name:SetJustifyH("LEFT")

                row.qty = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.qty:SetPoint("LEFT", row.name, "RIGHT", 15, 0)
                row.qty:SetWidth(80)
                row.qty:SetJustifyH("LEFT")

                row.price = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.price:SetPoint("LEFT", row.qty, "RIGHT", 20, 0)
                row.price:SetWidth(150)
                row.price:SetJustifyH("RIGHT")

                row.buyBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
                row.buyBtn:SetSize(80, 22)
                row.buyBtn:SetPoint("RIGHT", row, "RIGHT", -6, 0)
                row.buyBtn:SetText("Inspect")

                table.insert(resultRows, row)
            end

            local itemID = data.itemKey and data.itemKey.itemID
            local itemName, itemIcon = "Item #" .. tostring(itemID or "?"), "Interface\\Icons\\INV_Misc_QuestionMark"
            if itemID then
                local getItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
                if getItemInfo then
                    local n, _, _, _, _, _, _, _, _, tex = getItemInfo(itemID)
                    if n then itemName = n end
                    if tex then itemIcon = tex end
                end
            end

            row:SetPoint("TOPLEFT", content, "TOPLEFT", 5, currentY)
            row.icon:SetTexture(itemIcon)
            row.name:SetText(itemName)
            row.qty:SetText("x" .. (data.totalQuantity or 1))
            row.price:SetText(DA.FormatMoney(data.minPrice or 0))

            row.buyBtn:SetScript("OnClick", function()
                if DA.MasterFrame then DA.MasterFrame:Hide() end
                if AuctionHouseFrame and AuctionHouseFrame.SelectBrowseResult then
                    AuctionHouseFrame:SelectBrowseResult(data)
                end
            end)

            row:Show()
            currentY = currentY - 32
        end
    end

    local function ExecuteSearch()
        local query = searchBox:GetText():match("^%s*(.-)%s*$")
        if not query or query == "" then return end
        searchBox:ClearFocus()
        statusText:SetText("Searching Auction House for '" .. query .. "'...")
        if DA.QueryBrowse then
            DA.QueryBrowse(query, function(results)
                PopulateResults(results)
            end)
        end
    end

    searchBtn:SetScript("OnClick", ExecuteSearch)
    searchBox:SetScript("OnEnterPressed", ExecuteSearch)
end
