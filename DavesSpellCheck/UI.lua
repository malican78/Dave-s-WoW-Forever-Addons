-- =========================================================
-- Dave's SpellCheck - Chat Suggestion Bar & Tackle-Box Settings UI
-- =========================================================

local addonName, DS = ...

local suggestBar
local suggestBtns = {}
local ignoreBtn
local barLabel
local activeEditBox = nil
local pendingWord = nil -- { word, startPos, endPos, suggestions = {} }
local isReplacingText = false

local settingsFrame
local rightTabMode = "fixes" -- "fixes" or "ignored"
local listRows = {}

-- =========================================================
-- Theme Helpers (Dave's Tackle Box Style)
-- =========================================================
local function SetTexColor(tex, r, g, b, a)
    tex:SetTexture("Interface\\Buttons\\WHITE8X8")
    tex:SetVertexColor(r, g, b, a or 1)
end

local function CreateBorder(frame, color, thickness)
    thickness = thickness or 2
    local sides = {
        { "TOPLEFT", "TOPRIGHT", true },
        { "BOTTOMLEFT", "BOTTOMRIGHT", true },
        { "TOPLEFT", "BOTTOMLEFT", false },
        { "TOPRIGHT", "BOTTOMRIGHT", false },
    }
    for _, s in ipairs(sides) do
        local t = frame:CreateTexture(nil, "BORDER")
        SetTexColor(t, color[1], color[2], color[3], 1)
        t:SetPoint(s[1], frame, s[1])
        t:SetPoint(s[2], frame, s[2])
        if s[3] then t:SetHeight(thickness) else t:SetWidth(thickness) end
    end
end

local function ApplyBg(frame)
    local bg = frame:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Background")
    bg:SetAllPoints(frame)
    if bg.SetHorizTile then bg:SetHorizTile(true) end
    if bg.SetVertTile then bg:SetVertTile(true) end
    return bg
end

-- =========================================================
-- Floating Suggestion Bar Above Chat EditBox
-- =========================================================
local function HideSuggestBar()
    pendingWord = nil
    if suggestBar then suggestBar:Hide() end
end

local function ApplyReplacement(editBox, startPos, endPos, replacement)
    if not editBox or not replacement then return end
    local text = editBox:GetText() or ""
    if startPos < 1 or endPos > #text then return end

    local cursor = editBox:GetCursorPosition()
    local newText = text:sub(1, startPos - 1) .. replacement .. text:sub(endPos + 1)
    local delta = #replacement - (endPos - startPos + 1)

    isReplacingText = true
    editBox:SetText(newText)
    editBox:SetCursorPosition(math.max(0, cursor + delta))
    isReplacingText = false

    DavesSpellCheckDB.fixCount = (DavesSpellCheckDB.fixCount or 0) + 1
    if settingsFrame and settingsFrame:IsShown() and DS.RefreshSettingsUI then
        DS.RefreshSettingsUI()
    end
end

local function BuildSuggestBar()
    if suggestBar then return suggestBar end

    local f = CreateFrame("Frame", "DavesSpellCheckBar", UIParent)
    f:SetSize(420, 30)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    ApplyBg(f)
    CreateBorder(f, DS.BORDER_COLOR, 2)
    f:Hide()

    barLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    barLabel:SetPoint("LEFT", f, "LEFT", 8, 0)
    barLabel:SetTextColor(DS.GOLD_COLOR[1], DS.GOLD_COLOR[2], DS.GOLD_COLOR[3])
    barLabel:SetText("Spell:")

    local prev = barLabel
    for i = 1, 3 do
        local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        b:SetSize(88, 22)
        b:SetPoint("LEFT", prev, "RIGHT", 6, 0)
        b:SetScript("OnClick", function()
            if pendingWord and activeEditBox and pendingWord.suggestions[i] then
                ApplyReplacement(activeEditBox, pendingWord.startPos, pendingWord.endPos, pendingWord.suggestions[i])
                HideSuggestBar()
                activeEditBox:SetFocus()
            end
        end)
        suggestBtns[i] = b
        prev = b
    end

    ignoreBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    ignoreBtn:SetSize(64, 22)
    ignoreBtn:SetPoint("RIGHT", f, "RIGHT", -6, 0)
    ignoreBtn:SetText("+ Ignore")
    ignoreBtn:SetScript("OnClick", function()
        if pendingWord and pendingWord.word then
            local lw = pendingWord.word:lower()
            DavesSpellCheckDB.ignored[lw] = true
            print("|cffffd100[Dave's SpellCheck]|r Added '" .. pendingWord.word .. "' to your personal dictionary.")
            HideSuggestBar()
            if activeEditBox then activeEditBox:SetFocus() end
            if settingsFrame and settingsFrame:IsShown() and DS.RefreshSettingsUI then
                DS.RefreshSettingsUI()
            end
        end
    end)

    suggestBar = f
    return f
end

local function ShowSuggestBar(editBox, word, startPos, endPos, suggestions)
    if not DavesSpellCheckDB or not DavesSpellCheckDB.showBar then return end
    if not suggestions or #suggestions == 0 then
        HideSuggestBar()
        return
    end

    BuildSuggestBar()
    activeEditBox = editBox
    pendingWord = {
        word = word,
        startPos = startPos,
        endPos = endPos,
        suggestions = suggestions,
    }

    suggestBar:ClearAllPoints()
    suggestBar:SetPoint("BOTTOMLEFT", editBox, "TOPLEFT", 0, 4)

    local tabHint = DavesSpellCheckDB.tabAccept and " |cffaaaaaa(Tab)|r" or ""
    barLabel:SetText("|cffff6666" .. word .. "|r ->")

    local totalW = barLabel:GetStringWidth() + 92
    for i = 1, 3 do
        local btn = suggestBtns[i]
        local s = suggestions[i]
        if s then
            local label = (i == 1 and DavesSpellCheckDB.tabAccept) and (s .. "*") or s
            btn:SetText(label)
            local bw = math.max(66, math.min(130, btn:GetFontString():GetStringWidth() + 18))
            btn:SetWidth(bw)
            btn:Show()
            totalW = totalW + bw + 6
        else
            btn:Hide()
        end
    end

    suggestBar:SetWidth(math.max(260, totalW))
    suggestBar:Show()
end

-- =========================================================
-- Chat EditBox Inspection & Auto-Correct Hook
-- =========================================================
local function ExtractLastCompletedWord(text, cursor)
    if not text or text == "" then return nil end
    -- Skip slash commands (/reload, /w, /p, etc.)
    if text:sub(1, 1) == "/" then return nil end

    -- Look at text up to cursor; check if character right before cursor is space or punctuation
    local before = text:sub(1, cursor)
    local sep = before:sub(-1)
    if not sep:match("[%s%.%,%!%?%;%:]") then return nil end

    local prefix = before:sub(1, -2)
    local startPos, endPos, word = prefix:find("([A-Za-z']+)$")
    if not word or #word < 2 then return nil end
    if DS.IsInsideChatLink(text, startPos) then return nil end

    return word, startPos, endPos
end

local function OnChatTextChanged(self, userInput)
    if isReplacingText or not userInput then return end
    local db = DavesSpellCheckDB
    if not db or not db.enabled then
        HideSuggestBar()
        return
    end

    local text = self:GetText() or ""
    if text == "" or text:sub(1, 1) == "/" then
        HideSuggestBar()
        return
    end

    local cursor = self:GetCursorPosition() or #text
    local word, startPos, endPos = ExtractLastCompletedWord(text, cursor)
    if not word then
        -- Hide bar once user starts typing a new word past the flagged one
        if pendingWord and (cursor < pendingWord.startPos or cursor > pendingWord.endPos + 2) then
            HideSuggestBar()
        end
        return
    end

    -- 1. Instant Auto-Correct on Space/Punctuation
    if db.autoCorrect then
        local fix = DS.GetInstantCorrection(word)
        if fix then
            local matched = DS.MatchCase(word, fix)
            if matched ~= word then
                ApplyReplacement(self, startPos, endPos, matched)
                HideSuggestBar()
                return
            end
        end
    end

    -- 2. Fuzzy Suggestion Bar for unknown words
    if not DS.IsValidWord(word) then
        local suggestions = DS.GetSuggestions(word, 3)
        if #suggestions > 0 then
            ShowSuggestBar(self, word, startPos, endPos, suggestions)
        else
            HideSuggestBar()
        end
    else
        HideSuggestBar()
    end
end

local function HookChatEditBoxes()
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        local eb = _G["ChatFrame" .. i .. "EditBox"]
        if eb and not eb._davesSpellCheckHooked then
            eb._davesSpellCheckHooked = true
            eb:HookScript("OnTextChanged", OnChatTextChanged)
            eb:HookScript("OnHide", HideSuggestBar)
            eb:HookScript("OnEnterPressed", HideSuggestBar)
            eb:HookScript("OnEscapePressed", HideSuggestBar)
            eb:HookScript("OnTabPressed", function(self)
                if DavesSpellCheckDB and DavesSpellCheckDB.enabled and DavesSpellCheckDB.tabAccept
                   and suggestBar and suggestBar:IsShown() and pendingWord and pendingWord.suggestions[1] then
                    ApplyReplacement(self, pendingWord.startPos, pendingWord.endPos, pendingWord.suggestions[1])
                    HideSuggestBar()
                end
            end)
        end
    end
end

-- =========================================================
-- Settings Window (560x420 Dave's Tackle Box Style)
-- =========================================================
local function BuildSettingsWindow()
    if settingsFrame then return settingsFrame end

    local f = CreateFrame("Frame", "DavesSpellCheckFrame", UIParent)
    f:SetSize(560, 420)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(true)
    ApplyBg(f)
    CreateBorder(f, DS.BORDER_COLOR, 3)

    UISpecialFrames = UISpecialFrames or {}
    table.insert(UISpecialFrames, "DavesSpellCheckFrame")

    f:SetScript("OnDragStart", function(self) self:Raise(); self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)

    -- Header Bar
    local header = CreateFrame("Frame", nil, f)
    header:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -4)
    header:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -4)
    header:SetHeight(40)
    ApplyBg(header)
    CreateBorder(header, DS.BORDER_COLOR, 2)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() f:Raise(); f:StartMoving() end)
    header:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)

    local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("LEFT", header, "LEFT", 12, 0)
    title:SetText("|cffffd100Dave's|r SpellCheck")

    local closeBtn = CreateFrame("Button", nil, header, "UIPanelCloseButton")
    closeBtn:SetPoint("RIGHT", header, "RIGHT", -4, 0)
    closeBtn:SetScript("OnClick", function() f:Hide() end)

    -- Left Pane: Options & Stats
    local leftPane = CreateFrame("Frame", nil, f, "InsetFrameTemplate")
    leftPane:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 6, -8)
    leftPane:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 10, 10)
    leftPane:SetWidth(220)

    local optTitle = leftPane:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    optTitle:SetPoint("TOPLEFT", leftPane, "TOPLEFT", 12, -12)
    optTitle:SetText("Chat SpellCheck Options")
    optTitle:SetTextColor(DS.GOLD_COLOR[1], DS.GOLD_COLOR[2], DS.GOLD_COLOR[3])

    local checkboxes = {}
    local function AddCheck(key, label, yOff)
        local cb = CreateFrame("CheckButton", nil, leftPane, "UICheckButtonTemplate")
        cb:SetSize(24, 24)
        cb:SetPoint("TOPLEFT", leftPane, "TOPLEFT", 10, yOff)
        local txt = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        txt:SetPoint("LEFT", cb, "RIGHT", 4, 0)
        txt:SetText(label)
        cb:SetScript("OnClick", function(self)
            DavesSpellCheckDB[key] = self:GetChecked() and true or false
            if not DavesSpellCheckDB.enabled or not DavesSpellCheckDB.showBar then
                HideSuggestBar()
            end
        end)
        checkboxes[key] = cb
    end

    AddCheck("enabled", "Enable SpellCheck", -40)
    AddCheck("autoCorrect", "Instant Auto-Correct (Space)", -70)
    AddCheck("autoContractions", "Auto-Fix Contractions (im -> I'm)", -100)
    AddCheck("showBar", "Show Suggestion Bar", -130)
    AddCheck("tabAccept", "Tab Key Accepts #1 Match", -160)

    local statsText = leftPane:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    statsText:SetPoint("TOPLEFT", leftPane, "TOPLEFT", 14, -205)
    statsText:SetPoint("RIGHT", leftPane, "RIGHT", -12, 0)
    statsText:SetJustifyH("LEFT")
    statsText:SetTextColor(DS.MUTED_GOLD[1], DS.MUTED_GOLD[2], DS.MUTED_GOLD[3])
    f.statsText = statsText

    local tipText = leftPane:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tipText:SetPoint("BOTTOMLEFT", leftPane, "BOTTOMLEFT", 12, 12)
    tipText:SetPoint("RIGHT", leftPane, "RIGHT", -12, 0)
    tipText:SetJustifyH("LEFT")
    tipText:SetText("|cffaaaaaaSkips /commands, chat links, numbers, and 250+ WoW slang terms automatically.|r")

    -- Right Pane: Custom Fixes & Ignored Words
    local rightPane = CreateFrame("Frame", nil, f, "InsetFrameTemplate")
    rightPane:SetPoint("TOPLEFT", leftPane, "TOPRIGHT", 8, 0)
    rightPane:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 10)

    local tabFixes = CreateFrame("Button", nil, rightPane, "UIPanelButtonTemplate")
    tabFixes:SetSize(130, 22)
    tabFixes:SetPoint("TOPLEFT", rightPane, "TOPLEFT", 10, -10)
    tabFixes:SetText("Custom Fixes")

    local tabIgnored = CreateFrame("Button", nil, rightPane, "UIPanelButtonTemplate")
    tabIgnored:SetSize(130, 22)
    tabIgnored:SetPoint("LEFT", tabFixes, "RIGHT", 6, 0)
    tabIgnored:SetText("Ignored Words")

    -- Add Bar (changes depending on sub-tab)
    local box1 = CreateFrame("EditBox", nil, rightPane, "InputBoxTemplate")
    box1:SetSize(105, 22)
    box1:SetPoint("TOPLEFT", tabFixes, "BOTTOMLEFT", 4, -10)
    box1:SetAutoFocus(false)
    box1:SetFontObject("ChatFontNormal")

    local arrowLbl = rightPane:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    arrowLbl:SetPoint("LEFT", box1, "RIGHT", 6, 0)
    arrowLbl:SetText("->")

    local box2 = CreateFrame("EditBox", nil, rightPane, "InputBoxTemplate")
    box2:SetSize(105, 22)
    box2:SetPoint("LEFT", arrowLbl, "RIGHT", 6, 0)
    box2:SetAutoFocus(false)
    box2:SetFontObject("ChatFontNormal")

    local addBtn = CreateFrame("Button", nil, rightPane, "UIPanelButtonTemplate")
    addBtn:SetSize(56, 22)
    addBtn:SetPoint("RIGHT", rightPane, "RIGHT", -10, 0)
    addBtn:SetPoint("TOP", box1, "TOP", 0, 0)
    addBtn:SetText("+ Add")

    local listScroll = CreateFrame("ScrollFrame", nil, rightPane)
    listScroll:SetPoint("TOPLEFT", box1, "BOTTOMLEFT", -6, -10)
    listScroll:SetPoint("BOTTOMRIGHT", rightPane, "BOTTOMRIGHT", -8, 8)
    local listContent = CreateFrame("Frame", nil, listScroll)
    listContent:SetSize(295, 1)
    listScroll:SetScrollChild(listContent)
    listScroll:EnableMouseWheel(true)
    listScroll:SetScript("OnMouseWheel", function(self, delta)
        local maxY = math.max(0, listContent:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(maxY, self:GetVerticalScroll() - delta * 26)))
    end)

    function DS.RefreshSettingsUI()
        if not settingsFrame then return end
        local db = DavesSpellCheckDB
        for k, cb in pairs(checkboxes) do
            cb:SetChecked(db[k] and true or false)
        end

        local customCnt, ignCnt = 0, 0
        for _ in pairs(db.customFixes) do customCnt = customCnt + 1 end
        for _ in pairs(db.ignored) do ignCnt = ignCnt + 1 end
        f.statsText:SetText(string.format(
            "Typos Fixed: |cffffffff%d|r\nCustom Fixes: |cffffffff%d|r\nPersonal Words: |cffffffff%d|r",
            db.fixCount or 0, customCnt, ignCnt
        ))

        if rightTabMode == "fixes" then
            tabFixes:LockHighlight()
            tabIgnored:UnlockHighlight()
            arrowLbl:Show()
            box2:Show()
            box1:SetWidth(105)
        else
            tabFixes:UnlockHighlight()
            tabIgnored:LockHighlight()
            arrowLbl:Hide()
            box2:Hide()
            box1:SetWidth(225)
        end

        local entries = {}
        if rightTabMode == "fixes" then
            for k, v in pairs(db.customFixes) do
                table.insert(entries, { key = k, text = k .. "  |cffffd100->|r  " .. v })
            end
        else
            for k in pairs(db.ignored) do
                table.insert(entries, { key = k, text = k })
            end
        end
        table.sort(entries, function(a, b) return a.key < b.key end)

        for _, r in ipairs(listRows) do r:Hide() end
        listContent:SetHeight(math.max(1, #entries * 24))

        for i, entry in ipairs(entries) do
            local row = listRows[i]
            if not row then
                row = CreateFrame("Frame", nil, listContent)
                row:SetSize(290, 22)
                row.bg = row:CreateTexture(nil, "BACKGROUND")
                row.bg:SetAllPoints(row)
                row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.text:SetPoint("LEFT", row, "LEFT", 6, 0)
                row.text:SetWidth(235)
                row.text:SetJustifyH("LEFT")
                row.del = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
                row.del:SetSize(40, 18)
                row.del:SetPoint("RIGHT", row, "RIGHT", -4, 0)
                row.del:SetText("Del")
                listRows[i] = row
            end
            SetTexColor(row.bg, 0.12, 0.12, 0.14, 0.65)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", listContent, "TOPLEFT", 2, -((i - 1) * 24))
            row.text:SetText(entry.text)
            row.del:SetScript("OnClick", function()
                if rightTabMode == "fixes" then
                    DavesSpellCheckDB.customFixes[entry.key] = nil
                else
                    DavesSpellCheckDB.ignored[entry.key] = nil
                end
                DS.RefreshSettingsUI()
            end)
            row:Show()
        end
    end

    tabFixes:SetScript("OnClick", function()
        rightTabMode = "fixes"
        DS.RefreshSettingsUI()
    end)
    tabIgnored:SetScript("OnClick", function()
        rightTabMode = "ignored"
        DS.RefreshSettingsUI()
    end)

    addBtn:SetScript("OnClick", function()
        local w1 = (box1:GetText() or ""):match("^%s*(.-)%s*$"):lower()
        if w1 == "" then return end
        if rightTabMode == "fixes" then
            local w2 = (box2:GetText() or ""):match("^%s*(.-)%s*$")
            if w2 ~= "" then
                DavesSpellCheckDB.customFixes[w1] = w2
                box1:SetText("")
                box2:SetText("")
                box1:ClearFocus()
                box2:ClearFocus()
                DS.RefreshSettingsUI()
            end
        else
            DavesSpellCheckDB.ignored[w1] = true
            box1:SetText("")
            box1:ClearFocus()
            DS.RefreshSettingsUI()
        end
    end)

    f:Hide()
    settingsFrame = f
    return f
end

function DS.ToggleSettings()
    BuildSettingsWindow()
    if settingsFrame:IsShown() then
        settingsFrame:Hide()
    else
        DS.RefreshSettingsUI()
        settingsFrame:Show()
        settingsFrame:Raise()
    end
end

function DS.InitUI()
    BuildSuggestBar()
    HookChatEditBoxes()
end
