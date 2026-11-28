-- =========================================================
-- Dave's Notes - 2-Pane Dark Notebook (Matched to Dave's Tackle Box)
-- =========================================================

local WINDOW_BORDER_COLOR = { 0.48, 0.36, 0.22 }
local GOLD_TEXT_COLOR = { 1, 0.82, 0.30 }
local MUTED_GOLD_COLOR = { 0.95, 0.82, 0.48 }

local db
local manager
local selectedNoteID = nil
local leftRows = {}
local popoutWindows = {}
local popoutEditors = {}
local isSyncingEditor = false

local refreshUI, selectNote, openPopoutNote

-- =========================================================
-- Theme Helpers
-- =========================================================
local function setTextureColor(tex, r, g, b, a)
    tex:SetTexture("Interface\\Buttons\\WHITE8X8")
    tex:SetVertexColor(r, g, b, a or 1)
end

local function createBorder(frame, color, thickness)
    thickness = thickness or 2
    local sides = {
        { "TOPLEFT", "TOPRIGHT", true },
        { "BOTTOMLEFT", "BOTTOMRIGHT", true },
        { "TOPLEFT", "BOTTOMLEFT", false },
        { "TOPRIGHT", "BOTTOMRIGHT", false },
    }
    for _, s in ipairs(sides) do
        local t = frame:CreateTexture(nil, "BORDER")
        setTextureColor(t, color[1], color[2], color[3], 1)
        t:SetPoint(s[1], frame, s[1])
        t:SetPoint(s[2], frame, s[2])
        if s[3] then t:SetHeight(thickness) else t:SetWidth(thickness) end
    end
end

local function applyWindowBackground(frame)
    frame.background = frame:CreateTexture(nil, "BACKGROUND")
    frame.background:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Background")
    frame.background:SetAllPoints(frame)
    if frame.background.SetHorizTile then frame.background:SetHorizTile(true) end
    if frame.background.SetVertTile then frame.background:SetVertTile(true) end
end

local function registerEscapeFrame(frameName)
    UISpecialFrames = UISpecialFrames or {}
    for i = 1, #UISpecialFrames do
        if UISpecialFrames[i] == frameName then return end
    end
    table.insert(UISpecialFrames, frameName)
end

local function savePosition(frame, target)
    if not frame or not target then return end
    local _, _, _, x, y = frame:GetPoint()
    if x and y then
        target.x = x
        target.y = y
    end
end

local function getNoteByID(id)
    if not db or not db.notes then return nil end
    for i = 1, #db.notes do
        if db.notes[i].id == id then
            return db.notes[i], i
        end
    end
    return nil
end

local function notePreview(text)
    local clean = (text or ""):gsub("\r", " "):gsub("\n", " "):gsub("^%s+", ""):gsub("%s+$", "")
    if clean == "" then return "Empty note" end
    if #clean > 26 then return clean:sub(1, 26) .. "..." end
    return clean
end

-- =========================================================
-- Optional Floating Pop-Out Window (Dark Tackle Box Style)
-- =========================================================
openPopoutNote = function(note)
    if not note then return end
    local win = popoutWindows[note.id]
    if not win then
        local name = "DavesNotesPopout" .. note.id
        win = CreateFrame("Frame", name, UIParent)
        win:SetSize(note.width or 340, note.height or 270)
        win:SetPoint("CENTER", UIParent, "CENTER", note.x or 120, note.y or 40)
        win:SetFrameStrata("DIALOG")
        win:SetToplevel(true)
        win:SetMovable(true)
        win:SetResizable(true)
        win:EnableMouse(true)
        win:SetClampedToScreen(true)
        applyWindowBackground(win)
        createBorder(win, WINDOW_BORDER_COLOR, 2)
        registerEscapeFrame(name)

        local header = CreateFrame("Frame", nil, win)
        header:SetPoint("TOPLEFT", win, "TOPLEFT", 3, -3)
        header:SetPoint("TOPRIGHT", win, "TOPRIGHT", -3, -3)
        header:SetHeight(32)
        applyWindowBackground(header)
        createBorder(header, WINDOW_BORDER_COLOR, 2)
        header:EnableMouse(true)
        header:RegisterForDrag("LeftButton")
        header:SetScript("OnDragStart", function() win:Raise(); win:StartMoving() end)
        header:SetScript("OnDragStop", function() win:StopMovingOrSizing(); savePosition(win, note) end)

        local titleText = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        titleText:SetPoint("LEFT", header, "LEFT", 10, 0)
        titleText:SetPoint("RIGHT", header, "RIGHT", -32, 0)
        titleText:SetJustifyH("LEFT")
        titleText:SetTextColor(GOLD_TEXT_COLOR[1], GOLD_TEXT_COLOR[2], GOLD_TEXT_COLOR[3])
        win.titleText = titleText

        local closeBtn = CreateFrame("Button", nil, header, "UIPanelCloseButton")
        closeBtn:SetPoint("RIGHT", header, "RIGHT", -2, 0)
        closeBtn:SetScript("OnClick", function()
            savePosition(win, note)
            win:Hide()
        end)

        local pane = CreateFrame("Frame", nil, win, "InsetFrameTemplate")
        pane:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 4, -6)
        pane:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -6, 12)

        local scroll = CreateFrame("ScrollFrame", nil, pane)
        scroll:SetPoint("TOPLEFT", pane, "TOPLEFT", 8, -8)
        scroll:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", -8, 8)
        scroll:EnableMouseWheel(true)

        local edit = CreateFrame("EditBox", nil, scroll)
        edit:SetWidth((note.width or 340) - 36)
        edit:SetHeight(1200)
        edit:SetMultiLine(true)
        edit:SetAutoFocus(false)
        edit:SetMaxLetters(20000)
        edit:SetFontObject(ChatFontNormal)
        edit:SetTextColor(0.94, 0.92, 0.85)
        edit:SetTextInsets(4, 4, 4, 4)
        scroll:SetScrollChild(edit)

        scroll:SetScript("OnMouseWheel", function(self, delta)
            local maxY = math.max(0, edit:GetHeight() - self:GetHeight())
            self:SetVerticalScroll(math.max(0, math.min(maxY, self:GetVerticalScroll() - delta * 26)))
        end)

        pane:EnableMouse(true)
        pane:SetScript("OnMouseDown", function() edit:SetFocus() end)

        edit:SetScript("OnTextChanged", function(self)
            if isSyncingEditor then return end
            note.text = self:GetText()
            if manager and manager:IsShown() and selectedNoteID == note.id and manager.bodyEdit then
                isSyncingEditor = true
                manager.bodyEdit:SetText(note.text)
                isSyncingEditor = false
            end
            refreshUI(true)
        end)
        edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

        local grip = CreateFrame("Button", nil, win)
        grip:SetSize(14, 14)
        grip:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -2, 2)
        grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
        grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
        grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
        grip:RegisterForDrag("LeftButton")
        grip:SetScript("OnDragStart", function() win:StartSizing("BOTTOMRIGHT") end)
        grip:SetScript("OnDragStop", function() win:StopMovingOrSizing(); savePosition(win, note) end)

        win:SetScript("OnSizeChanged", function(self, w, h)
            local bw = math.max(240, math.min(640, w))
            local bh = math.max(180, math.min(640, h))
            if bw ~= w or bh ~= h then
                self:SetSize(bw, bh)
                return
            end
            note.width = w
            note.height = h
            edit:SetWidth(w - 36)
        end)

        popoutWindows[note.id] = win
        popoutEditors[note.id] = edit
    end

    win.titleText:SetText(note.title or "Untitled")
    isSyncingEditor = true
    popoutEditors[note.id]:SetText(note.text or "")
    isSyncingEditor = false
    win:Show()
    win:Raise()
end

-- =========================================================
-- Note CRUD Helpers
-- =========================================================
local function createNote(title, text, isAHList)
    local id = db.nextID
    db.nextID = id + 1
    local note = {
        id = id,
        title = title or (isAHList and ("AH List " .. id) or ("Note " .. id)),
        text = text or "",
        isAHList = isAHList and true or nil,
    }
    table.insert(db.notes, 1, note)
    selectedNoteID = note.id
    if manager then
        refreshUI()
        if manager.bodyEdit then
            manager.bodyEdit:SetFocus()
            manager.bodyEdit:SetCursorPosition(#(note.text or ""))
        end
    end
    return note
end

local function deleteSelectedNote()
    if not selectedNoteID then return end
    local _, idx = getNoteByID(selectedNoteID)
    if idx then
        table.remove(db.notes, idx)
    end
    if popoutWindows[selectedNoteID] then
        popoutWindows[selectedNoteID]:Hide()
        popoutWindows[selectedNoteID] = nil
        popoutEditors[selectedNoteID] = nil
    end
    selectedNoteID = (db.notes[1] and db.notes[1].id) or nil
    refreshUI()
end

-- =========================================================
-- Main 2-Pane Window (560 x 420, Matched to Dave's Tackle Box)
-- =========================================================
local function buildManager()
    if manager then return manager end

    local f = CreateFrame("Frame", "DavesNotesFrame", UIParent)
    f:SetSize(560, 420)
    f:SetPoint("CENTER", UIParent, "CENTER", db.x or 0, db.y or 20)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(true)
    applyWindowBackground(f)
    createBorder(f, WINDOW_BORDER_COLOR, 3)
    registerEscapeFrame("DavesNotesFrame")

    f:SetScript("OnDragStart", function(self) self:Raise(); self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); savePosition(self, db) end)

    -- Header Bar (40px, Tackle Box style)
    local header = CreateFrame("Frame", nil, f)
    header:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -4)
    header:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -4)
    header:SetHeight(40)
    applyWindowBackground(header)
    createBorder(header, WINDOW_BORDER_COLOR, 2)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() f:Raise(); f:StartMoving() end)
    header:SetScript("OnDragStop", function() f:StopMovingOrSizing(); savePosition(f, db) end)

    local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("LEFT", header, "LEFT", 12, 0)
    title:SetText("|cffffd100Dave's|r Notes")
    title:SetTextColor(GOLD_TEXT_COLOR[1], GOLD_TEXT_COLOR[2], GOLD_TEXT_COLOR[3])

    local closeBtn = CreateFrame("Button", nil, header, "UIPanelCloseButton")
    closeBtn:SetPoint("RIGHT", header, "RIGHT", -4, 0)
    closeBtn:SetScript("OnClick", function() savePosition(f, db); f:Hide() end)

    local delBtn = CreateFrame("Button", nil, header, "UIPanelButtonTemplate")
    delBtn:SetSize(56, 22)
    delBtn:SetPoint("RIGHT", closeBtn, "LEFT", -5, 0)
    delBtn:SetText("Delete")
    delBtn:SetScript("OnClick", deleteSelectedNote)
    f.delBtn = delBtn

    local popBtn = CreateFrame("Button", nil, header, "UIPanelButtonTemplate")
    popBtn:SetSize(64, 22)
    popBtn:SetPoint("RIGHT", delBtn, "LEFT", -5, 0)
    popBtn:SetText("Pop Out")
    popBtn:SetScript("OnClick", function()
        local note = getNoteByID(selectedNoteID)
        if note then openPopoutNote(note) end
    end)
    f.popBtn = popBtn

    local newBtn = CreateFrame("Button", nil, header, "UIPanelButtonTemplate")
    newBtn:SetSize(74, 22)
    newBtn:SetPoint("RIGHT", popBtn, "LEFT", -5, 0)
    newBtn:SetText("+ New Note")
    newBtn:SetScript("OnClick", function() createNote() end)

    local newAHListBtn = CreateFrame("Button", nil, header, "UIPanelButtonTemplate")
    newAHListBtn:SetSize(76, 22)
    newAHListBtn:SetPoint("RIGHT", newBtn, "LEFT", -5, 0)
    newAHListBtn:SetText("|cffffd100+ AH List|r")
    newAHListBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Create Auction House Shopping List", 1, 0.82, 0)
        GameTooltip:AddLine("Creates an AH List note. While open & selected, Alt+Click items in your bags or crafting window to add only the item name!", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    newAHListBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    newAHListBtn:SetScript("OnClick", function()
        createNote(nil, "", true)
    end)

    local sendAHBtn = CreateFrame("Button", nil, header, "UIPanelButtonTemplate")
    sendAHBtn:SetSize(76, 22)
    sendAHBtn:SetPoint("RIGHT", newAHListBtn, "LEFT", -5, 0)
    sendAHBtn:SetText("Send to AH")
    sendAHBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Send to Dave's Auctioner", 1, 0.82, 0)
        GameTooltip:AddLine("Creates or updates a Shopping List in Dave's Auctioner using each line of this note.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    sendAHBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    sendAHBtn:SetScript("OnClick", function()
        local note = getNoteByID(selectedNoteID)
        if not note then return end
        if type(DavesAuctioner_ImportShoppingList) ~= "function" then
            print("|cffffd100[Dave's Notes]|r Dave's Auctioner is not loaded.")
            return
        end
        local items = DavesNotes_ParseShoppingItems(note.text)
        if #items == 0 then
            print("|cffffd100[Dave's Notes]|r No item lines found in this note.")
            return
        end
        local listName = (note.title and note.title ~= "") and note.title or "Notes List"
        local action, count = DavesAuctioner_ImportShoppingList(listName, items)
        print(string.format("|cffffd100[Dave's Notes]|r %s shopping list '%s' (%d items) in Dave's Auctioner.", action == "updated" and "Updated" or "Sent", listName, count or #items))
    end)
    f.sendAHBtn = sendAHBtn

    -- Sub-bar count label
    local countLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    countLabel:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 8, -8)
    countLabel:SetTextColor(MUTED_GOLD_COLOR[1], MUTED_GOLD_COLOR[2], MUTED_GOLD_COLOR[3])
    f.countLabel = countLabel

    local hintLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hintLabel:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", -8, -8)
    hintLabel:SetText("|cff888888Auto-saved as you type|r")
    f.hintLabel = hintLabel

    -- Left Pane: Notes List (InsetFrameTemplate)
    local leftPane = CreateFrame("Frame", nil, f, "InsetFrameTemplate")
    leftPane:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 6, -26)
    leftPane:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 10, 10)
    leftPane:SetWidth(205)

    local leftScroll = CreateFrame("ScrollFrame", nil, leftPane)
    leftScroll:SetPoint("TOPLEFT", leftPane, "TOPLEFT", 6, -6)
    leftScroll:SetPoint("BOTTOMRIGHT", leftPane, "BOTTOMRIGHT", -6, 6)
    local leftContent = CreateFrame("Frame", nil, leftScroll)
    leftContent:SetSize(190, 1)
    leftScroll:SetScrollChild(leftContent)
    leftScroll:EnableMouseWheel(true)
    leftScroll:SetScript("OnMouseWheel", function(self, delta)
        local maxY = math.max(0, leftContent:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(maxY, self:GetVerticalScroll() - delta * 34)))
    end)
    f.leftContent = leftContent

    -- Right Pane: Title + Multi-Line Editor (InsetFrameTemplate)
    local rightPane = CreateFrame("Frame", nil, f, "InsetFrameTemplate")
    rightPane:SetPoint("TOPLEFT", leftPane, "TOPRIGHT", 8, 0)
    rightPane:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 10)

    local titleEdit = CreateFrame("EditBox", "DavesNotesTitleEdit", rightPane, "InputBoxTemplate")
    titleEdit:SetHeight(24)
    titleEdit:SetPoint("TOPLEFT", rightPane, "TOPLEFT", 12, -10)
    titleEdit:SetPoint("TOPRIGHT", rightPane, "TOPRIGHT", -10, -10)
    titleEdit:SetAutoFocus(false)
    titleEdit:SetMaxLetters(64)
    titleEdit:SetFontObject(GameFontNormal)
    titleEdit:SetTextColor(GOLD_TEXT_COLOR[1], GOLD_TEXT_COLOR[2], GOLD_TEXT_COLOR[3])
    titleEdit:SetScript("OnTextChanged", function(self)
        if isSyncingEditor then return end
        local note = getNoteByID(selectedNoteID)
        if note then
            note.title = self:GetText()
            if popoutWindows[note.id] and popoutWindows[note.id].titleText then
                popoutWindows[note.id].titleText:SetText(note.title)
            end
            refreshUI(true)
        end
    end)
    titleEdit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    titleEdit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    f.titleEdit = titleEdit

    local bodyScroll = CreateFrame("ScrollFrame", nil, rightPane)
    bodyScroll:SetPoint("TOPLEFT", titleEdit, "BOTTOMLEFT", -4, -8)
    bodyScroll:SetPoint("BOTTOMRIGHT", rightPane, "BOTTOMRIGHT", -8, 8)
    bodyScroll:EnableMouseWheel(true)

    local bodyEdit = CreateFrame("EditBox", nil, bodyScroll)
    bodyEdit:SetWidth(300)
    bodyEdit:SetHeight(1600)
    bodyEdit:SetMultiLine(true)
    bodyEdit:SetAutoFocus(false)
    bodyEdit:SetMaxLetters(20000)
    bodyEdit:SetFontObject(ChatFontNormal)
    bodyEdit:SetTextColor(0.94, 0.92, 0.85)
    bodyEdit:SetTextInsets(4, 4, 4, 4)
    bodyScroll:SetScrollChild(bodyEdit)

    bodyScroll:SetScript("OnMouseWheel", function(self, delta)
        local maxY = math.max(0, bodyEdit:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(maxY, self:GetVerticalScroll() - delta * 26)))
    end)

    rightPane:EnableMouse(true)
    rightPane:SetScript("OnMouseDown", function()
        if selectedNoteID then bodyEdit:SetFocus() end
    end)

    bodyEdit:SetScript("OnTextChanged", function(self)
        if isSyncingEditor then return end
        local note = getNoteByID(selectedNoteID)
        if note then
            note.text = self:GetText()
            if popoutEditors[note.id] then
                isSyncingEditor = true
                popoutEditors[note.id]:SetText(note.text)
                isSyncingEditor = false
            end
            refreshUI(true)
        end
    end)
    bodyEdit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    f.bodyEdit = bodyEdit

    local emptyHint = rightPane:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    emptyHint:SetPoint("CENTER", rightPane, "CENTER", 0, 0)
    emptyHint:SetText("|cffaaaaaaClick '+ New Note' to create your first note.|r")
    f.emptyHint = emptyHint

    f:Hide()
    manager = f
    return f
end

refreshUI = function(listOnly)
    if not manager or not db then return end

    local count = #db.notes
    manager.countLabel:SetText(count .. (count == 1 and " saved note" or " saved notes"))

    if not selectedNoteID and count > 0 then
        selectedNoteID = db.notes[1].id
    end

    for _, r in ipairs(leftRows) do r:Hide() end
    manager.leftContent:SetHeight(math.max(1, count * 38))

    for i, note in ipairs(db.notes) do
        local row = leftRows[i]
        if not row then
            row = CreateFrame("Button", nil, manager.leftContent)
            row:SetSize(188, 34)

            row.bg = row:CreateTexture(nil, "BACKGROUND")
            row.bg:SetAllPoints(row)

            row.title = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            row.title:SetPoint("TOPLEFT", row, "TOPLEFT", 7, -4)
            row.title:SetPoint("RIGHT", row, "RIGHT", -6, 0)
            row.title:SetJustifyH("LEFT")
            row.title:SetWordWrap(false)

            row.preview = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.preview:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 7, 4)
            row.preview:SetPoint("RIGHT", row, "RIGHT", -6, 0)
            row.preview:SetJustifyH("LEFT")
            row.preview:SetWordWrap(false)
            row.preview:SetTextColor(0.68, 0.68, 0.72)

            leftRows[i] = row
        end

        local isSel = (note.id == selectedNoteID)
        setTextureColor(row.bg, isSel and 0.28 or 0.10, isSel and 0.24 or 0.10, isSel and 0.14 or 0.12, isSel and 0.90 or 0.55)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", manager.leftContent, "TOPLEFT", 2, -((i - 1) * 38))
        local displayTitle = (note.title and note.title ~= "") and note.title or "Untitled"
        if note.isAHList then
            displayTitle = "|cffffd100[AH]|r " .. displayTitle
        end
        row.title:SetText(displayTitle)
        row.preview:SetText(notePreview(note.text))
        row:SetScript("OnClick", function()
            selectedNoteID = note.id
            refreshUI()
        end)
        row:Show()
    end

    if listOnly then return end

    local active = getNoteByID(selectedNoteID)
    if active then
        manager.emptyHint:Hide()
        manager.titleEdit:Show()
        manager.bodyEdit:Show()
        manager.delBtn:Enable()
        manager.popBtn:Enable()
        if manager.sendAHBtn then manager.sendAHBtn:Enable() end
        if manager.hintLabel then
            if active.isAHList then
                manager.hintLabel:SetText("|cffffd100AH List:|r |cffaaaaaaAlt+Right-Click items to add name only|r")
            else
                manager.hintLabel:SetText("|cff888888Auto-saved as you type|r")
            end
        end
        isSyncingEditor = true
        manager.titleEdit:SetText(active.title or "")
        manager.bodyEdit:SetText(active.text or "")
        isSyncingEditor = false
    else
        manager.emptyHint:Show()
        manager.titleEdit:Hide()
        manager.bodyEdit:Hide()
        manager.delBtn:Disable()
        manager.popBtn:Disable()
        if manager.sendAHBtn then manager.sendAHBtn:Disable() end
        if manager.hintLabel then
            manager.hintLabel:SetText("|cff888888Auto-saved as you type|r")
        end
    end
end

-- =========================================================
-- Public Cross-Addon API (Used by Dave's Bags & Dave's Quests)
-- =========================================================
function DavesNotes_AddNote(title, text)
    if not db then return false end
    if not manager then buildManager() end
    createNote(title, text)
    manager:Show()
    manager:Raise()
    return true
end

local function appendUniqueLinesToNote(note, newLines)
    local existing = {}
    for raw in (note.text or ""):gmatch("[^\r\n]+") do
        local k = (raw:match("^%s*(.-)%s*$") or ""):lower()
        if k ~= "" then existing[k] = true end
    end
    local toAdd = {}
    for _, line in ipairs(newLines) do
        local clean = (line:match("^%s*(.-)%s*$") or "")
        local k = clean:lower()
        if clean ~= "" and not existing[k] then
            existing[k] = true
            table.insert(toAdd, clean)
        end
    end
    if #toAdd > 0 then
        local sep = (note.text and note.text ~= "" and note.text:sub(-1) ~= "\n") and "\n" or ""
        note.text = (note.text or "") .. sep .. table.concat(toAdd, "\n")
    end
    return #toAdd
end

function DavesNotes_AddItemInfo(title, text)
    if not db then return false end
    if not manager then buildManager() end

    local active = getNoteByID(selectedNoteID)
    if active and manager:IsShown() then
        if active.isAHList then
            local cleanName = (title or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
            cleanName = cleanName:match("|h%[([^%]]+)%]|h") or cleanName:gsub("^%[([^%]]+)%]$", "%1")
            appendUniqueLinesToNote(active, { cleanName })
        else
            local sep = (active.text and active.text ~= "" and active.text:sub(-1) ~= "\n") and "\n\n" or ""
            active.text = (active.text or "") .. sep .. (title or "Info") .. "\n" .. (text or "")
        end
        refreshUI()
        if popoutEditors[active.id] then
            isSyncingEditor = true
            popoutEditors[active.id]:SetText(active.text)
            isSyncingEditor = false
        end
        return "inserted"
    end

    createNote(title, text)
    manager:Show()
    manager:Raise()
    return "created"
end

function DavesNotes_GetNotes()
    return (db and db.notes) or {}
end

function DavesNotes_ParseShoppingItems(text)
    local items = {}
    local seen = {}
    if type(text) ~= "string" or text == "" then return items end

    for rawLine in text:gmatch("[^\r\n]+") do
        local line = rawLine:match("^%s*(.-)%s*$") or ""
        if line ~= "" then
            -- Skip metadata/divider lines from item exports
            local lower = line:lower()
            local isMeta = line:match("^%-+$")
                or lower:match("^vendor:")
                or lower:match("^ah:")
                or lower:match("^type:")
                or lower:match("^quality:")
                or lower:match("^item level:")
                or lower:match("^ilvl:")
                or lower:match("^count:")
                or lower:match("^sell price:")
                or lower:match("^reagents?:")
            if not isMeta then
                line = line:gsub("^[Ii]tem:%s*", "")
                -- Extract item name from WoW hyperlink if present
                local linkName = line:match("|h%[([^%]]+)%]|h")
                if linkName then
                    line = linkName
                else
                    line = line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
                    line = line:gsub("^%[([^%]]+)%]$", "%1")
                end
                -- Strip leading bullets/numbers (e.g. "- ", "* ", "1. ")
                line = line:gsub("^\226\128\162%s*", "")
                line = line:gsub("^[%-%*]+%s*", "")
                line = line:gsub("^%d+%.%s*", "")
                -- Strip leading quantities (e.g. "20x ", "20 x ", "x20 ")
                line = line:gsub("^%d+%s*[xX]%s+", "")
                line = line:gsub("^[xX]%d+%s+", "")
                -- Strip trailing quantities (e.g. " x20", " (20)", " (need 4)")
                line = line:gsub("%s+[xX]%d+$", "")
                line = line:gsub("%s*%([^%)]*%)$", "")
                line = line:match("^%s*(.-)%s*$") or ""

                if line ~= "" then
                    local key = line:lower()
                    if not seen[key] then
                        seen[key] = true
                        table.insert(items, line)
                    end
                end
            end
        end
    end
    return items
end

function DavesNotes_AddShoppingLine(title, lineText)
    if not db then return false end
    if not manager then buildManager() end

    local active = getNoteByID(selectedNoteID)
    if active and manager:IsShown() then
        local sep = (active.text and active.text ~= "" and active.text:sub(-1) ~= "\n") and "\n" or ""
        active.text = (active.text or "") .. sep .. (lineText or "")
        refreshUI()
        if popoutEditors[active.id] then
            isSyncingEditor = true
            popoutEditors[active.id]:SetText(active.text)
            isSyncingEditor = false
        end
        return "inserted"
    end

    createNote(title or "Crafting Mats", lineText or "")
    manager:Show()
    manager:Raise()
    return "created"
end

-- =========================================================
-- Crafting Window Integration (TradeSkillFrame & CraftFrame)
-- =========================================================
local tradeSkillHooked = false
local craftHooked = false

local function addCraftingReagentsToNotes(isCraft, missingOnly)
    local sel = isCraft and (GetCraftSelectionIndex and GetCraftSelectionIndex()) or (GetTradeSkillSelectionIndex and GetTradeSkillSelectionIndex())
    if not sel or sel <= 0 then
        print("|cffffd100[Dave's Notes]|r Select a recipe first.")
        return
    end
    local recipeName = isCraft and (GetCraftInfo and GetCraftInfo(sel)) or (GetTradeSkillInfo and GetTradeSkillInfo(sel))
    local numReagents = isCraft and (GetCraftNumReagents and GetCraftNumReagents(sel)) or (GetTradeSkillNumReagents and GetTradeSkillNumReagents(sel))
    numReagents = numReagents or 0
    if numReagents == 0 then
        print("|cffffd100[Dave's Notes]|r This recipe has no reagents.")
        return
    end

    local active = manager and manager:IsShown() and getNoteByID(selectedNoteID)
    local isAH = active and active.isAHList

    local lines = {}
    for i = 1, numReagents do
        local rName, _, rCount, playerCount
        if isCraft and GetCraftReagentInfo then
            rName, _, rCount, playerCount = GetCraftReagentInfo(sel, i)
        elseif GetTradeSkillReagentInfo then
            rName, _, rCount, playerCount = GetTradeSkillReagentInfo(sel, i)
        end
        if rName and rName ~= "" then
            rCount = tonumber(rCount) or 1
            playerCount = tonumber(playerCount) or 0
            local needed = missingOnly and math.max(0, rCount - playerCount) or rCount
            if needed > 0 then
                table.insert(lines, isAH and rName or string.format("%dx %s", needed, rName))
            end
        end
    end

    if #lines == 0 then
        print("|cffffd100[Dave's Notes]|r You already have all reagents for " .. (recipeName or "this recipe") .. "!")
        return
    end

    local action
    if isAH then
        appendUniqueLinesToNote(active, lines)
        refreshUI()
        if popoutEditors[active.id] then
            isSyncingEditor = true
            popoutEditors[active.id]:SetText(active.text)
            isSyncingEditor = false
        end
        action = "inserted"
    else
        action = DavesNotes_AddShoppingLine(recipeName or "Crafting Mats", table.concat(lines, "\n"))
    end
    print(string.format("|cffffd100[Dave's Notes]|r %s %d reagent(s) for %s.", action == "inserted" and "Added" or "Created note with", #lines, recipeName or "recipe"))
end

local function addSingleReagentToNotes(isCraft, reagentIdx)
    local sel = isCraft and (GetCraftSelectionIndex and GetCraftSelectionIndex()) or (GetTradeSkillSelectionIndex and GetTradeSkillSelectionIndex())
    if not sel or sel <= 0 then return end
    local recipeName = isCraft and (GetCraftInfo and GetCraftInfo(sel)) or (GetTradeSkillInfo and GetTradeSkillInfo(sel))
    local rName, _, rCount, playerCount
    if isCraft and GetCraftReagentInfo then
        rName, _, rCount, playerCount = GetCraftReagentInfo(sel, reagentIdx)
    elseif GetTradeSkillReagentInfo then
        rName, _, rCount, playerCount = GetTradeSkillReagentInfo(sel, reagentIdx)
    end
    if not rName or rName == "" then return end
    rCount = tonumber(rCount) or 1
    playerCount = tonumber(playerCount) or 0
    local needed = IsShiftKeyDown() and math.max(1, rCount - playerCount) or rCount
    local active = manager and manager:IsShown() and getNoteByID(selectedNoteID)
    if active and active.isAHList then
        appendUniqueLinesToNote(active, { rName })
        refreshUI()
        if popoutEditors[active.id] then
            isSyncingEditor = true
            popoutEditors[active.id]:SetText(active.text)
            isSyncingEditor = false
        end
        print("|cffffd100[Dave's Notes]|r Added " .. rName .. " to AH List.")
        return
    end
    local line = string.format("%dx %s", needed, rName)
    local action = DavesNotes_AddShoppingLine(recipeName or "Crafting Mats", line)
    print(string.format("|cffffd100[Dave's Notes]|r %s %s.", action == "inserted" and "Added" or "Created note with", line))
end

local function addCraftedItemToNotes(isCraft)
    local sel = isCraft and (GetCraftSelectionIndex and GetCraftSelectionIndex()) or (GetTradeSkillSelectionIndex and GetTradeSkillSelectionIndex())
    if not sel or sel <= 0 then return end
    local recipeName = isCraft and (GetCraftInfo and GetCraftInfo(sel)) or (GetTradeSkillInfo and GetTradeSkillInfo(sel))
    if not recipeName or recipeName == "" then return end
    local active = manager and manager:IsShown() and getNoteByID(selectedNoteID)
    if active and active.isAHList then
        appendUniqueLinesToNote(active, { recipeName })
        refreshUI()
        if popoutEditors[active.id] then
            isSyncingEditor = true
            popoutEditors[active.id]:SetText(active.text)
            isSyncingEditor = false
        end
        print("|cffffd100[Dave's Notes]|r Added " .. recipeName .. " to AH List.")
        return
    end
    local action = DavesNotes_AddShoppingLine(recipeName, recipeName)
    print(string.format("|cffffd100[Dave's Notes]|r %s %s.", action == "inserted" and "Added" or "Created note with", recipeName))
end

local function hookAltClickButton(btn, handler)
    if not btn or btn._davesNotesHooked then return end
    btn._davesNotesHooked = true
    if btn.HasScript and btn:HasScript("OnClick") then
        if btn.RegisterForClicks then
            btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        end
        btn:HookScript("OnClick", function(_, mouseButton)
            if IsAltKeyDown() and (mouseButton == "LeftButton" or mouseButton == "RightButton") then
                handler()
            end
        end)
    else
        if btn.EnableMouse then btn:EnableMouse(true) end
        btn:HookScript("OnMouseUp", function(_, mouseButton)
            if IsAltKeyDown() and (mouseButton == "LeftButton" or mouseButton == "RightButton") then
                handler()
            end
        end)
    end
end

local function setupCraftNotesButton(parentFrame, anchorLabel, btnName, isCraft, reagentPrefix, skillIcon)
    if not parentFrame then return end
    if not _G[btnName] then
        local btn = CreateFrame("Button", btnName, parentFrame, "UIPanelButtonTemplate")
        btn:SetSize(82, 20)
        if anchorLabel then
            btn:SetPoint("LEFT", anchorLabel, "RIGHT", 10, 0)
        else
            btn:SetPoint("TOPRIGHT", parentFrame, "TOPRIGHT", -44, -40)
        end
        btn:SetText("+ To Notes")
        btn:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText("Add Reagents to Dave's Notes", 1, 0.82, 0)
            GameTooltip:AddLine("Click: Add all reagents for this recipe.", 1, 1, 1)
            GameTooltip:AddLine("Shift+Click: Add only missing reagents.", 0.8, 0.9, 1)
            GameTooltip:AddLine("Alt+Click any reagent icon below to add just that item.", 0.7, 0.7, 0.7, true)
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
        btn:SetScript("OnClick", function()
            addCraftingReagentsToNotes(isCraft, IsShiftKeyDown())
        end)
    end

    for i = 1, 8 do
        local idx = i
        hookAltClickButton(_G[reagentPrefix .. idx], function()
            addSingleReagentToNotes(isCraft, idx)
        end)
    end

    if skillIcon then
        hookAltClickButton(skillIcon, function()
            addCraftedItemToNotes(isCraft)
        end)
    end
end

local professionsHooked = false
local tooltipCraftHooked = false

local function getItemNameSafe(itemID)
    if not itemID then return nil end
    if C_Item and C_Item.GetItemNameByID then
        local n = C_Item.GetItemNameByID(itemID)
        if n and n ~= "" then return n end
    end
    if C_Item and C_Item.GetItemInfo then
        local n = C_Item.GetItemInfo(itemID)
        if n and n ~= "" then return n end
    end
    if GetItemInfo then
        local n = GetItemInfo(itemID)
        if n and n ~= "" then return n end
    end
    return nil
end

local function addNamedItemFromCrafting(itemName, recipeTitle)
    if not itemName or itemName == "" then return end
    local active = manager and manager:IsShown() and getNoteByID(selectedNoteID)
    if active and active.isAHList then
        appendUniqueLinesToNote(active, { itemName })
        refreshUI()
        if popoutEditors[active.id] then
            isSyncingEditor = true
            popoutEditors[active.id]:SetText(active.text)
            isSyncingEditor = false
        end
        print("|cffffd100[Dave's Notes]|r Added " .. itemName .. " to AH List.")
        return
    end
    local action = DavesNotes_AddShoppingLine(recipeTitle or itemName, itemName)
    print(string.format("|cffffd100[Dave's Notes]|r %s %s.", action == "inserted" and "Added" or "Created note with", itemName))
end

local function addProfessionsReagentsToNotes(missingOnly)
    local schematicForm = ProfessionsFrame and ProfessionsFrame.CraftingPage and ProfessionsFrame.CraftingPage.SchematicForm
    if not schematicForm then
        print("|cffffd100[Dave's Notes]|r Open a recipe in the Professions window first.")
        return
    end
    local recipeInfo = schematicForm.GetRecipeInfo and schematicForm:GetRecipeInfo()
    local recipeID = recipeInfo and recipeInfo.recipeID
    if not recipeID or not C_TradeSkillUI or not C_TradeSkillUI.GetRecipeSchematic then
        print("|cffffd100[Dave's Notes]|r Select a recipe first.")
        return
    end

    local schematic = C_TradeSkillUI.GetRecipeSchematic(recipeID, false)
    local recipeName = (recipeInfo and recipeInfo.name) or (schematic and schematic.name) or "Crafting Mats"
    local slots = schematic and schematic.reagentSlotSchematics
    if not slots or #slots == 0 then
        print("|cffffd100[Dave's Notes]|r This recipe has no reagents.")
        return
    end

    local active = manager and manager:IsShown() and getNoteByID(selectedNoteID)
    local isAH = active and active.isAHList
    local lines = {}

    for _, slot in ipairs(slots) do
        local reagent = slot.reagents and slot.reagents[1]
        local itemID = reagent and reagent.itemID
        if itemID then
            local rName = getItemNameSafe(itemID) or ("Item #" .. itemID)
            local rCount = tonumber(slot.quantityRequired) or 1
            local have = (C_Item and C_Item.GetItemCount and C_Item.GetItemCount(itemID, true)) or 0
            local needed = missingOnly and math.max(0, rCount - have) or rCount
            if needed > 0 then
                table.insert(lines, isAH and rName or string.format("%dx %s", needed, rName))
            end
        end
    end

    if #lines == 0 then
        print("|cffffd100[Dave's Notes]|r You already have all reagents for " .. recipeName .. "!")
        return
    end

    if isAH then
        appendUniqueLinesToNote(active, lines)
        refreshUI()
        if popoutEditors[active.id] then
            isSyncingEditor = true
            popoutEditors[active.id]:SetText(active.text)
            isSyncingEditor = false
        end
        print(string.format("|cffffd100[Dave's Notes]|r Added %d reagent(s) for %s to AH List.", #lines, recipeName))
    else
        local action = DavesNotes_AddShoppingLine(recipeName, table.concat(lines, "\n"))
        print(string.format("|cffffd100[Dave's Notes]|r %s %d reagent(s) for %s.", action == "inserted" and "Added" or "Created note with", #lines, recipeName))
    end
end

local function isInsideCraftingFrame(frame)
    local cur = frame
    for _ = 1, 12 do
        if not cur then return false end
        if cur == ProfessionsFrame or cur == TradeSkillFrame or cur == CraftFrame then
            return true
        end
        cur = cur.GetParent and cur:GetParent()
    end
    return false
end

local function ensureTooltipCraftingHook()
    if tooltipCraftHooked then return end
    tooltipCraftHooked = true

    local function onItemTooltip(tooltip, itemID)
        if tooltip ~= GameTooltip then return end
        local owner = tooltip.GetOwner and tooltip:GetOwner()
        if not owner or not isInsideCraftingFrame(owner) then return end

        local itemName = itemID and getItemNameSafe(itemID)
        if (not itemName or itemName == "") and tooltip.GetItem then
            itemName = tooltip:GetItem()
        end
        if not itemName or itemName == "" then return end

        owner._davesNotesItemName = itemName
        hookAltClickButton(owner, function()
            addNamedItemFromCrafting(owner._davesNotesItemName)
        end)
    end

    if TooltipDataProcessor and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
            onItemTooltip(tooltip, data and data.id)
        end)
    elseif GameTooltip and GameTooltip:HasScript("OnTooltipSetItem") then
        GameTooltip:HookScript("OnTooltipSetItem", function(tooltip)
            onItemTooltip(tooltip, nil)
        end)
    end
end

local function tryHookCraftingFrames()
    ensureTooltipCraftingHook()

    if not professionsHooked and ProfessionsFrame and ProfessionsFrame.CraftingPage and ProfessionsFrame.CraftingPage.SchematicForm then
        professionsHooked = true
        local schematicForm = ProfessionsFrame.CraftingPage.SchematicForm
        if not _G["DavesNotesProfessionsBtn"] then
            local btn = CreateFrame("Button", "DavesNotesProfessionsBtn", schematicForm, "UIPanelButtonTemplate")
            btn:SetSize(84, 22)
            if schematicForm.Reagents and schematicForm.Reagents.Label then
                btn:SetPoint("LEFT", schematicForm.Reagents.Label, "RIGHT", 12, 0)
            elseif schematicForm.Reagents then
                btn:SetPoint("BOTTOMLEFT", schematicForm.Reagents, "TOPLEFT", 90, 4)
            else
                btn:SetPoint("TOPRIGHT", schematicForm, "TOPRIGHT", -14, -14)
            end
            btn:SetText("+ To Notes")
            btn:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText("Add Reagents to Dave's Notes", 1, 0.82, 0)
                GameTooltip:AddLine("Click: Add all reagents for this recipe.", 1, 1, 1)
                GameTooltip:AddLine("Shift+Click: Add only missing reagents.", 0.8, 0.9, 1)
                GameTooltip:AddLine("Alt+Click any reagent or item icon to add just that item.", 0.7, 0.7, 0.7, true)
                GameTooltip:Show()
            end)
            btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
            btn:SetScript("OnClick", function()
                addProfessionsReagentsToNotes(IsShiftKeyDown())
            end)
        end
    end

    if TradeSkillFrame then
        tradeSkillHooked = true
        setupCraftNotesButton(TradeSkillDetailScrollChildFrame or TradeSkillFrame, TradeSkillReagentLabel, "DavesNotesTradeSkillBtn", false, "TradeSkillReagent", TradeSkillSkillIcon)
    end
    if CraftFrame then
        craftHooked = true
        setupCraftNotesButton(CraftDetailScrollChildFrame or CraftFrame, CraftReagentLabel, "DavesNotesCraftBtn", true, "CraftReagent", CraftIcon)
    end
end

-- =========================================================
-- Toggle & Initialization
-- =========================================================
local function toggleWindow()
    if not manager then buildManager() end
    if manager:IsShown() then
        savePosition(manager, db)
        manager:Hide()
    else
        refreshUI()
        manager:Show()
        manager:Raise()
    end
end

local UpdateMinimapButtonPosition

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:RegisterEvent("ADDON_LOADED")
pcall(initFrame.RegisterEvent, initFrame, "TRADE_SKILL_SHOW")
pcall(initFrame.RegisterEvent, initFrame, "CRAFT_SHOW")
initFrame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == "Blizzard_Professions" or arg1 == "Blizzard_TradeSkillUI" or arg1 == "Blizzard_CraftUI" then
            tryHookCraftingFrames()
        end
        return
    elseif event == "TRADE_SKILL_SHOW" or event == "CRAFT_SHOW" then
        tryHookCraftingFrames()
        return
    end

    if type(DavesNotesDB) ~= "table" then DavesNotesDB = {} end
    db = DavesNotesDB
    db.notes = type(db.notes) == "table" and db.notes or {}
    db.nextID = tonumber(db.nextID) or 1

    if #db.notes == 0 and type(db.text) == "string" and db.text ~= "" then
        db.notes[1] = { id = db.nextID, title = "Note 1", text = db.text }
        db.nextID = db.nextID + 1
    end
    db.text = nil

    for i = 1, #db.notes do
        local n = db.notes[i]
        n.id = tonumber(n.id) or i
        n.title = type(n.title) == "string" and n.title or ("Note " .. n.id)
        n.text = type(n.text) == "string" and n.text or ""
        if n.id >= db.nextID then db.nextID = n.id + 1 end
    end

    SLASH_DAVESNOTES1 = "/dnotes"
    SLASH_DAVESNOTES2 = "/davesnotes"
    SlashCmdList.DAVESNOTES = function(msg)
        local cmd = (msg or ""):lower():match("^%s*(.-)%s*$")
        if cmd == "minimap" then
            db.hideMinimap = not db.hideMinimap
            if DavesNotesMinimapBtn then
                if db.hideMinimap then DavesNotesMinimapBtn:Hide() else DavesNotesMinimapBtn:Show() end
            end
            print("|cffffd100[Dave's Notes]|r Minimap button " .. (db.hideMinimap and "hidden." or "shown."))
            return
        end
        toggleWindow()
    end

    if UpdateMinimapButtonPosition then
        UpdateMinimapButtonPosition()
    end
    if DavesNotesMinimapBtn then
        if db.hideMinimap then DavesNotesMinimapBtn:Hide() else DavesNotesMinimapBtn:Show() end
    end

    tryHookCraftingFrames()
end)

-- =========================================================
-- Minimap Button (Toggle Dave's Notes + Drag Around Rim)
-- =========================================================
local minimapBtn = CreateFrame("Button", "DavesNotesMinimapBtn", Minimap)
minimapBtn:SetSize(32, 32)
minimapBtn:SetFrameLevel(8)
minimapBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
minimapBtn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

local mmIcon = minimapBtn:CreateTexture(nil, "BACKGROUND")
mmIcon:SetSize(20, 20)
mmIcon:SetPoint("TOPLEFT", 6, -6)
mmIcon:SetTexture(134331)

local mmBorder = minimapBtn:CreateTexture(nil, "OVERLAY")
mmBorder:SetSize(54, 54)
mmBorder:SetPoint("TOPLEFT", 0, 0)
mmBorder:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

UpdateMinimapButtonPosition = function()
    local angle = math.rad((db and db.minimapAngle) or 200)
    local radius = (Minimap:GetWidth() / 2) + (minimapBtn:GetWidth() / 2)
    local x = math.cos(angle) * radius
    local y = math.sin(angle) * radius
    minimapBtn:ClearAllPoints()
    minimapBtn:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

minimapBtn:SetScript("OnClick", function(_, button)
    if button == "RightButton" then return end
    toggleWindow()
end)

minimapBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Dave's Notes", 1, 0.82, 0.30)
    GameTooltip:AddLine("Left-Click: Toggle Notes", 1, 1, 1)
    GameTooltip:AddLine("Right-Click & Drag: Move around minimap", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end)

minimapBtn:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)

minimapBtn:RegisterForDrag("RightButton")
local isDraggingMM = false
minimapBtn:SetScript("OnDragStart", function() isDraggingMM = true end)
minimapBtn:SetScript("OnDragStop", function() isDraggingMM = false end)

minimapBtn:SetScript("OnUpdate", function()
    if isDraggingMM then
        local mx, my = Minimap:GetCenter()
        local px, py = GetCursorPosition()
        local scale = Minimap:GetEffectiveScale()
        px, py = px / scale, py / scale
        local angle = math.deg(math.atan2(py - my, px - mx))
        if db then
            db.minimapAngle = angle
        end
        UpdateMinimapButtonPosition()
    end
end)
