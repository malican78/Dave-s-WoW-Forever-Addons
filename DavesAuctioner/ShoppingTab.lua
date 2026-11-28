-- =========================================================
-- Dave's Auctioner 3.0 - Custom Shopping Lists & Deal Finder
-- =========================================================

local addonName, DA = ...

local shopFrame
local listRows = {}
local resultRows = {}
local selectedListIdx = 1
local currentResults = {}

local function ParseNoteLines(text)
    if type(DavesNotes_ParseShoppingItems) == "function" then
        return DavesNotes_ParseShoppingItems(text)
    end
    local items, seen = {}, {}
    if type(text) ~= "string" then return items end
    for rawLine in text:gmatch("[^\r\n]+") do
        local line = rawLine:match("^%s*(.-)%s*$") or ""
        line = line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        line = line:gsub("^[%-%*]+%s*", ""):gsub("^%d+%s*[xX]%s+", ""):gsub("%s+[xX]%d+$", "")
        line = line:match("^%s*(.-)%s*$") or ""
        if line ~= "" and not seen[line:lower()] then
            seen[line:lower()] = true
            table.insert(items, line)
        end
    end
    return items
end

-- Public Cross-Addon API (called by Dave's Notes "Send to AH")
function DavesAuctioner_ImportShoppingList(listName, items)
    if type(DavesAuctionerDB) ~= "table" then DavesAuctionerDB = {} end
    if type(DavesAuctionerDB.shoppingLists) ~= "table" then DavesAuctionerDB.shoppingLists = {} end

    local name = (type(listName) == "string" and listName:match("^%s*(.-)%s*$")) or ""
    if name == "" then name = "Imported Note" end

    local cleanItems = {}
    if type(items) == "table" then
        for _, v in ipairs(items) do
            if type(v) == "string" and v ~= "" then
                table.insert(cleanItems, v)
            end
        end
    end

    local lowerName = name:lower()
    local action = "created"
    local targetIdx = nil
    for i, lst in ipairs(DavesAuctionerDB.shoppingLists) do
        if lst.name and lst.name:lower() == lowerName then
            lst.items = cleanItems
            targetIdx = i
            action = "updated"
            break
        end
    end

    if not targetIdx then
        table.insert(DavesAuctionerDB.shoppingLists, { name = name, items = cleanItems })
        targetIdx = #DavesAuctionerDB.shoppingLists
    end

    selectedListIdx = targetIdx
    currentResults = {}
    if DA.RefreshShoppingUI then DA.RefreshShoppingUI() end
    return action, #cleanItems
end

function DA.InitShoppingTab(parent)
    if shopFrame then return end

    shopFrame = CreateFrame("Frame", "DavesAuctionerShoppingFrame", parent)
    shopFrame:SetPoint("TOPLEFT", parent, "TOPLEFT", 10, -52)
    shopFrame:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -10, 10)
    shopFrame:Hide()
    DA.ShoppingFrame = shopFrame

    -- Left Pane: Named Shopping Lists
    local leftPane = CreateFrame("Frame", nil, shopFrame, "InsetFrameTemplate")
    leftPane:SetPoint("TOPLEFT", shopFrame, "TOPLEFT", 0, 0)
    leftPane:SetPoint("BOTTOMLEFT", shopFrame, "BOTTOMLEFT", 0, 0)
    leftPane:SetWidth(210)

    local newListBox = CreateFrame("EditBox", nil, leftPane, "InputBoxTemplate")
    newListBox:SetSize(130, 22)
    newListBox:SetPoint("TOPLEFT", leftPane, "TOPLEFT", 12, -10)
    newListBox:SetAutoFocus(false)
    newListBox:SetFontObject("ChatFontNormal")

    local addListBtn = CreateFrame("Button", nil, leftPane, "UIPanelButtonTemplate")
    addListBtn:SetSize(54, 22)
    addListBtn:SetPoint("LEFT", newListBox, "RIGHT", 6, 0)
    addListBtn:SetText("+ List")
    addListBtn:SetScript("OnClick", function()
        local name = (newListBox:GetText() or ""):match("^%s*(.-)%s*$")
        if name == "" then name = "List " .. (#DavesAuctionerDB.shoppingLists + 1) end
        table.insert(DavesAuctionerDB.shoppingLists, { name = name, items = {} })
        selectedListIdx = #DavesAuctionerDB.shoppingLists
        newListBox:SetText("")
        newListBox:ClearFocus()
        DA.RefreshShoppingUI()
    end)

    local importNoteBtn = CreateFrame("Button", nil, leftPane, "UIPanelButtonTemplate")
    importNoteBtn:SetSize(190, 22)
    importNoteBtn:SetPoint("TOPLEFT", newListBox, "BOTTOMLEFT", -2, -6)
    importNoteBtn:SetText("Import from Notes  v")

    local noteMenu = CreateFrame("Frame", nil, leftPane, "BackdropTemplate")
    noteMenu:SetFrameStrata("DIALOG")
    noteMenu:SetPoint("TOPLEFT", importNoteBtn, "BOTTOMLEFT", 0, -2)
    noteMenu:SetWidth(215)
    noteMenu:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    noteMenu:SetBackdropColor(0.08, 0.08, 0.10, 0.97)
    noteMenu:SetBackdropBorderColor(0.48, 0.36, 0.22, 1)
    noteMenu:Hide()

    local noteMenuRows = {}
    local function RebuildNoteMenu()
        for _, r in ipairs(noteMenuRows) do r:Hide() end
        local notes = (type(DavesNotes_GetNotes) == "function" and DavesNotes_GetNotes())
            or (DavesNotesDB and DavesNotesDB.notes)
            or {}

        if #notes == 0 then
            noteMenu:SetHeight(34)
            local row = noteMenuRows[1]
            if not row then
                row = CreateFrame("Button", nil, noteMenu)
                row:SetSize(205, 22)
                row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.text:SetPoint("LEFT", row, "LEFT", 8, 0)
                row.count = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.count:SetPoint("RIGHT", row, "RIGHT", -8, 0)
                noteMenuRows[1] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", noteMenu, "TOPLEFT", 5, -6)
            row.text:SetText("|cff888888No Dave's Notes found|r")
            row.count:SetText("")
            row:SetScript("OnClick", function() noteMenu:Hide() end)
            row:Show()
            return
        end

        noteMenu:SetHeight(#notes * 22 + 10)
        for i, note in ipairs(notes) do
            local row = noteMenuRows[i]
            if not row then
                row = CreateFrame("Button", nil, noteMenu)
                row:SetSize(205, 20)
                row.hl = row:CreateTexture(nil, "HIGHLIGHT")
                row.hl:SetAllPoints(row)
                DA.SetTexColor(row.hl, 0.35, 0.28, 0.14, 0.45)
                row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.text:SetPoint("LEFT", row, "LEFT", 8, 0)
                row.text:SetWidth(155)
                row.text:SetJustifyH("LEFT")
                row.text:SetWordWrap(false)
                row.count = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.count:SetPoint("RIGHT", row, "RIGHT", -8, 0)
                noteMenuRows[i] = row
            end
            local parsed = ParseNoteLines(note.text)
            local nTitle = (note.title and note.title ~= "") and note.title or ("Note " .. i)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", noteMenu, "TOPLEFT", 5, -(5 + (i - 1) * 22))
            row.text:SetText(nTitle)
            row.count:SetText(string.format("|cffaaaaaa(%d)|r", #parsed))
            row:SetScript("OnClick", function()
                noteMenu:Hide()
                if #parsed == 0 then
                    print("|cffffd100[Dave's Auctioner]|r Note '" .. nTitle .. "' has no item lines to import.")
                    return
                end
                local action, cnt = DavesAuctioner_ImportShoppingList(nTitle, parsed)
                print(string.format("|cffffd100[Dave's Auctioner]|r %s shopping list '%s' (%d items) from Dave's Notes.", action == "updated" and "Updated" or "Imported", nTitle, cnt))
            end)
            row:Show()
        end
    end

    importNoteBtn:SetScript("OnClick", function()
        if noteMenu:IsShown() then
            noteMenu:Hide()
        else
            RebuildNoteMenu()
            noteMenu:Show()
        end
    end)

    shopFrame:HookScript("OnHide", function()
        noteMenu:Hide()
    end)

    local leftScroll = CreateFrame("ScrollFrame", nil, leftPane)
    leftScroll:SetPoint("TOPLEFT", leftPane, "TOPLEFT", 6, -68)
    leftScroll:SetPoint("BOTTOMRIGHT", leftPane, "BOTTOMRIGHT", -6, 8)
    leftScroll:EnableMouseWheel(true)
    local leftContent = CreateFrame("Frame", nil, leftScroll)
    leftContent:SetSize(195, 1)
    leftScroll:SetScrollChild(leftContent)
    leftScroll:SetScript("OnMouseWheel", function(self, delta)
        local maxY = math.max(0, leftContent:GetHeight() - self:GetHeight())
        local nextY = math.max(0, math.min(maxY, self:GetVerticalScroll() - delta * 28))
        self:SetVerticalScroll(nextY)
    end)

    -- Right Pane: Active List Terms + Scan Results with Deal %
    local rightPane = CreateFrame("Frame", nil, shopFrame, "InsetFrameTemplate")
    rightPane:SetPoint("TOPLEFT", leftPane, "TOPRIGHT", 10, 0)
    rightPane:SetPoint("BOTTOMRIGHT", shopFrame, "BOTTOMRIGHT", 0, 0)

    local termBox = CreateFrame("EditBox", nil, rightPane, "InputBoxTemplate")
    termBox:SetSize(185, 22)
    termBox:SetPoint("TOPLEFT", rightPane, "TOPLEFT", 14, -10)
    termBox:SetAutoFocus(false)
    termBox:SetFontObject("ChatFontNormal")

    local addTermBtn = CreateFrame("Button", nil, rightPane, "UIPanelButtonTemplate")
    addTermBtn:SetSize(74, 22)
    addTermBtn:SetPoint("LEFT", termBox, "RIGHT", 6, 0)
    addTermBtn:SetText("+ Add Item")

    local scanListBtn = CreateFrame("Button", nil, rightPane, "UIPanelButtonTemplate")
    scanListBtn:SetSize(96, 22)
    scanListBtn:SetPoint("LEFT", addTermBtn, "RIGHT", 8, 0)
    scanListBtn:SetText("Scan List")

    local delListBtn = CreateFrame("Button", nil, rightPane, "UIPanelButtonTemplate")
    delListBtn:SetSize(78, 22)
    delListBtn:SetPoint("RIGHT", rightPane, "RIGHT", -10, 0)
    delListBtn:SetPoint("TOP", scanListBtn, "TOP", 0, 0)
    delListBtn:SetText("Delete List")

    local termsLabel = rightPane:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    termsLabel:SetPoint("TOPLEFT", termBox, "BOTTOMLEFT", -2, -8)
    termsLabel:SetPoint("RIGHT", rightPane, "RIGHT", -12, 0)
    termsLabel:SetJustifyH("LEFT")
    termsLabel:SetTextColor(DA.MUTED_GOLD[1], DA.MUTED_GOLD[2], DA.MUTED_GOLD[3])

    local rightScroll = CreateFrame("ScrollFrame", nil, rightPane)
    rightScroll:SetPoint("TOPLEFT", termsLabel, "BOTTOMLEFT", 0, -8)
    rightScroll:SetPoint("BOTTOMRIGHT", rightPane, "BOTTOMRIGHT", -8, 8)
    local rightContent = CreateFrame("Frame", nil, rightScroll)
    rightContent:SetSize(490, 1)
    rightScroll:SetScrollChild(rightContent)
    rightScroll:EnableMouseWheel(true)
    rightScroll:SetScript("OnMouseWheel", function(self, delta)
        local maxY = math.max(0, rightContent:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(maxY, self:GetVerticalScroll() - delta * 30)))
    end)

    local function RenderResults()
        for _, r in ipairs(resultRows) do r:Hide() end
        local count = math.min(#currentResults, 45)
        rightContent:SetHeight(math.max(1, count * 30))

        for i = 1, count do
            local data = currentResults[i]
            local row = resultRows[i]
            if not row then
                row = CreateFrame("Frame", nil, rightContent)
                row:SetSize(485, 28)
                row.bg = row:CreateTexture(nil, "BACKGROUND")
                row.bg:SetAllPoints(row)
                row.icon = row:CreateTexture(nil, "ARTWORK")
                row.icon:SetSize(20, 20)
                row.icon:SetPoint("LEFT", row, "LEFT", 4, 0)
                row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
                row.name:SetWidth(200)
                row.name:SetJustifyH("LEFT")
                row.name:SetWordWrap(false)
                row.price = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.price:SetPoint("LEFT", row.name, "RIGHT", 8, 0)
                row.price:SetWidth(165)
                row.price:SetJustifyH("RIGHT")
                row.buyBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
                row.buyBtn:SetSize(64, 22)
                row.buyBtn:SetPoint("RIGHT", row, "RIGHT", -4, 0)
                row.buyBtn:SetText("Inspect")
                resultRows[i] = row
            end

            local itemID = data.itemKey and data.itemKey.itemID
            local name = (itemID and DA.GetItemInfo(itemID)) or ("Item #" .. tostring(itemID or "?"))
            local icon = (itemID and DA.GetItemIcon(itemID)) or "Interface\\Icons\\INV_Misc_QuestionMark"
            local minP = data.minPrice or 0
            local avgP = itemID and DavesAuctionerDB.avgPrices and DavesAuctionerDB.avgPrices[itemID]
            local dealTag = ""
            local isDeal = false
            if avgP and avgP > 0 and minP > 0 and minP < avgP then
                local pct = math.floor(((avgP - minP) / avgP) * 100)
                if pct >= 15 then
                    isDeal = true
                    dealTag = string.format(" |cff44ff44(-%d%%!)|r", pct)
                end
            end

            DA.SetTexColor(row.bg, isDeal and 0.10 or 0.12, isDeal and 0.28 or 0.12, isDeal and 0.14 or 0.14, 0.75)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", rightContent, "TOPLEFT", 0, -((i - 1) * 30))
            row.icon:SetTexture(icon)
            row.name:SetText(string.format("%s |cffaaaaaax%d|r", name, data.totalQuantity or 1))
            row.price:SetText(DA.FormatMoney(minP) .. dealTag)
            row.buyBtn:SetScript("OnClick", function()
                if DA.MasterFrame then DA.MasterFrame:Hide() end
                if DA.TabButton then DA.TabButton:UnlockHighlight() end
                if AuctionHouseFrame and AuctionHouseFrame.SelectBrowseResult then
                    AuctionHouseFrame:SelectBrowseResult(data)
                end
            end)
            row:Show()
        end
    end

    function DA.RefreshShoppingUI()
        local lists = DavesAuctionerDB.shoppingLists or {}
        if selectedListIdx > #lists then selectedListIdx = math.max(1, #lists) end

        for _, r in ipairs(listRows) do r:Hide() end
        leftContent:SetHeight(math.max(1, #lists * 28))

        for i, lst in ipairs(lists) do
            local row = listRows[i]
            if not row then
                row = CreateFrame("Button", nil, leftContent)
                row:SetSize(192, 26)
                row.bg = row:CreateTexture(nil, "BACKGROUND")
                row.bg:SetAllPoints(row)
                row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.text:SetPoint("LEFT", row, "LEFT", 8, 0)
                row.text:SetPoint("RIGHT", row, "RIGHT", -6, 0)
                row.text:SetJustifyH("LEFT")
                listRows[i] = row
            end
            local isSel = (i == selectedListIdx)
            DA.SetTexColor(row.bg, isSel and 0.25 or 0.11, isSel and 0.22 or 0.11, isSel and 0.12 or 0.13, isSel and 0.90 or 0.55)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", leftContent, "TOPLEFT", 2, -((i - 1) * 28))
            row.text:SetText(string.format("%s |cffaaaaaa(%d)|r", lst.name, #(lst.items or {})))
            row:SetScript("OnClick", function()
                selectedListIdx = i
                currentResults = {}
                DA.RefreshShoppingUI()
                RenderResults()
            end)
            row:Show()
        end

        local active = lists[selectedListIdx]
        if active then
            local joined = (#active.items > 0) and table.concat(active.items, ", ") or "(empty — add an item name above)"
            termsLabel:SetText("Items: " .. joined)
        else
            termsLabel:SetText("Create a shopping list on the left.")
        end
    end

    addTermBtn:SetScript("OnClick", function()
        local active = DavesAuctionerDB.shoppingLists[selectedListIdx]
        local term = (termBox:GetText() or ""):match("^%s*(.-)%s*$")
        if active and term ~= "" then
            table.insert(active.items, term)
            termBox:SetText("")
            termBox:ClearFocus()
            DA.RefreshShoppingUI()
        end
    end)

    delListBtn:SetScript("OnClick", function()
        if DavesAuctionerDB.shoppingLists[selectedListIdx] then
            table.remove(DavesAuctionerDB.shoppingLists, selectedListIdx)
            currentResults = {}
            DA.RefreshShoppingUI()
            RenderResults()
        end
    end)

    scanListBtn:SetScript("OnClick", function()
        local active = DavesAuctionerDB.shoppingLists[selectedListIdx]
        if not active or #active.items == 0 then return end
        termsLabel:SetText("Scanning Auction House for " .. active.name .. "...")
        DA.StartShoppingListScan(active.items, function(results)
            currentResults = results or {}
            DA.RefreshShoppingUI()
            RenderResults()
        end)
    end)
end
