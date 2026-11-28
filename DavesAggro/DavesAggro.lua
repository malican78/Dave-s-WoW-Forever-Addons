-- =========================================================
-- Dave's Aggro - Blizzard-Safe Player & Pet Threat Alerts
-- =========================================================

local addonName, addon = ...

-- Theme Colors (Matched to Dave's AddOns Suite)
local WINDOW_BORDER_COLOR = { 0.48, 0.36, 0.22 }
local GOLD_TEXT_COLOR = { 1, 0.82, 0.30 }

-- Threat State Colors { r, g, b, pulseSpeed, minAlpha, maxAlpha, label }
local STATE_STYLES = {
    PLAYER_AGGRO = {
        r = 0.20, g = 0.65, b = 1.0,
        pulseSpeed = 5.5,
        minAlpha = 0.55, maxAlpha = 1.00,
        label = "|cff3399ffYOU HAVE AGGRO!|r",
    },
    HIGH_THREAT = {
        r = 1.0, g = 0.75, b = 0.10,
        pulseSpeed = 3.2,
        minAlpha = 0.40, maxAlpha = 0.80,
        label = "|cffffaa22HIGH THREAT (About to pull!)|r",
    },
    PET_AGGRO = {
        r = 0.15, g = 1.0, b = 0.45,
        pulseSpeed = 1.6,
        minAlpha = 0.40, maxAlpha = 0.78,
        label = "|cff22dd77Pet Holds Aggro|r",
    },
    PET_PULLED_AGGRO = {
        r = 1.0, g = 0.38, b = 0.05,
        pulseSpeed = 5.0,
        minAlpha = 0.55, maxAlpha = 1.00,
        label = "|cffff5511PET PULLED AGGRO! (Check Growl!)|r",
    },
}

local COLOR_PRESETS = {
    { name = "Blue",   r = 0.20, g = 0.65, b = 1.00 },
    { name = "Red",    r = 1.00, g = 0.15, b = 0.15 },
    { name = "Green",  r = 0.15, g = 1.00, b = 0.45 },
    { name = "Purple", r = 0.82, g = 0.30, b = 1.00 },
    { name = "Gold",   r = 1.00, g = 0.85, b = 0.15 },
    { name = "Cyan",   r = 0.10, g = 0.95, b = 1.00 },
}

-- Defaults
local DEFAULTS = {
    enabled = true,
    showEdgeGlow = true,
    showCenterArcs = true,
    showFrameGlow = true,
    showPetSafeGlow = true,
    dungeonPetWarning = true,
    showAlertBanner = true,
    playSound = true,
    intensity = 0.85, -- 0.2 to 1.0
    playerColor = { r = 0.15, g = 0.55, b = 1.00 }, -- Blue default
    petColor = { r = 0.15, g = 0.85, b = 0.45 },    -- Green default
}

local function InitDB()
    DavesAggroDB = DavesAggroDB or {}
    for k, v in pairs(DEFAULTS) do
        if DavesAggroDB[k] == nil then
            DavesAggroDB[k] = v
        end
    end
end

-- Helper styling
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

-- =========================================================
-- Visual Layer 1: Full-Screen Edge Vignette Glow
-- =========================================================
local edgeFrame = CreateFrame("Frame", "DavesAggroEdgeFrame", UIParent)
edgeFrame:SetAllPoints(UIParent)
edgeFrame:SetFrameStrata("BACKGROUND")
edgeFrame:EnableMouse(false)
edgeFrame:SetAlpha(0)
edgeFrame:Hide()

local edgeTex = edgeFrame:CreateTexture(nil, "BACKGROUND")
edgeTex:SetAllPoints(edgeFrame)
edgeTex:SetTexture("Interface\\FullScreenTextures\\LowHealth")
edgeTex:SetDesaturated(true)
edgeTex:SetBlendMode("ADD")

-- Second stacked additive pass boosts desaturated luminance so Blue/Green/Purple/Cyan glow brightly!
local edgeTex2 = edgeFrame:CreateTexture(nil, "BORDER")
edgeTex2:SetAllPoints(edgeFrame)
edgeTex2:SetTexture("Interface\\FullScreenTextures\\LowHealth")
edgeTex2:SetDesaturated(true)
edgeTex2:SetBlendMode("ADD")

local edgeTex3 = edgeFrame:CreateTexture(nil, "ARTWORK")
edgeTex3:SetAllPoints(edgeFrame)
edgeTex3:SetTexture("Interface\\FullScreenTextures\\LowHealth")
edgeTex3:SetDesaturated(true)
edgeTex3:SetBlendMode("ADD")

-- =========================================================
-- Visual Layer 2: Center-Screen Character Aura Arcs
-- =========================================================
local arcFrame = CreateFrame("Frame", "DavesAggroArcFrame", UIParent)
arcFrame:SetSize(360, 260)
arcFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 10)
arcFrame:SetFrameStrata("LOW")
arcFrame:EnableMouse(false)
arcFrame:SetAlpha(0)
arcFrame:Hide()

local leftArc = arcFrame:CreateTexture(nil, "ARTWORK")
leftArc:SetSize(110, 220)
leftArc:SetPoint("LEFT", arcFrame, "LEFT", 0, 0)
leftArc:SetTexture("Interface\\SpellActivationOverlay\\Arcane_Missiles")
leftArc:SetDesaturated(true)
leftArc:SetBlendMode("ADD")

local rightArc = arcFrame:CreateTexture(nil, "ARTWORK")
rightArc:SetSize(110, 220)
rightArc:SetPoint("RIGHT", arcFrame, "RIGHT", 0, 0)
rightArc:SetTexture("Interface\\SpellActivationOverlay\\Arcane_Missiles")
rightArc:SetTexCoord(1, 0, 0, 1) -- Mirrored horizontally
rightArc:SetDesaturated(true)
rightArc:SetBlendMode("ADD")

-- =========================================================
-- Visual Layer 3: Player & Pet Unit Frame Glows
-- =========================================================
local function CreateUnitGlow(targetFrame, name)
    if not targetFrame then return nil end
    -- Parent to UIParent (never to protected PlayerFrame/PetFrame) to prevent combat taint!
    local f = CreateFrame("Frame", name, UIParent)
    f:SetPoint("TOPLEFT", targetFrame, "TOPLEFT", -6, 6)
    f:SetPoint("BOTTOMRIGHT", targetFrame, "BOTTOMRIGHT", 6, -6)
    f:SetFrameStrata("MEDIUM")
    f:EnableMouse(false)
    f:SetAlpha(0)
    f:Hide()

    local glow = f:CreateTexture(nil, "OVERLAY")
    glow:SetAllPoints(f)
    glow:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Flash")
    glow:SetDesaturated(true)
    glow:SetBlendMode("ADD")
    f.glow = glow
    return f
end

local playerGlowFrame = nil
local petGlowFrame = nil

local function EnsureUnitGlows()
    if not playerGlowFrame and PlayerFrame then
        playerGlowFrame = CreateUnitGlow(PlayerFrame, "DavesAggroPlayerGlow")
    end
    if not petGlowFrame and PetFrame then
        petGlowFrame = CreateUnitGlow(PetFrame, "DavesAggroPetGlow")
    end
end

-- =========================================================
-- Visual Layer 4: On-Screen Alert Banner (Dungeon / Pull Warning)
-- =========================================================
local bannerFrame = CreateFrame("Frame", "DavesAggroBannerFrame", UIParent)
bannerFrame:SetSize(460, 44)
bannerFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 155)
bannerFrame:SetFrameStrata("HIGH")
bannerFrame:EnableMouse(false)
bannerFrame:Hide()

local bannerText = bannerFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
bannerText:SetPoint("CENTER", bannerFrame, "CENTER", 0, 0)
bannerText:SetShadowOffset(2, -2)
bannerText:SetShadowColor(0, 0, 0, 1)

local function IsInDungeonOrGroup()
    if IsInInstance then
        local inInst, instType = IsInInstance()
        if inInst and (instType == "party" or instType == "raid") then
            return true
        end
    end
    return (IsInGroup and IsInGroup()) or false
end

-- =========================================================
-- Threat Evaluation & Smooth Animation Loop
-- =========================================================
local currentState = nil
local previousState = nil
local testState = nil
local lastSoundTime = 0
local pulseTime = 0

local function EvaluateThreatState()
    if testState then
        return testState
    end

    if not DavesAggroDB or not DavesAggroDB.enabled then
        return nil
    end

    if not InCombatLockdown() and not UnitAffectingCombat("player") and not UnitAffectingCombat("pet") then
        return nil
    end

    local inGroup = IsInDungeonOrGroup()
    local playerStatus = UnitThreatSituation("player") or 0
    local petStatus = (UnitExists("pet") and UnitThreatSituation("pet")) or 0

    -- Also check detailed target threat for early warning (> 85% before pulling)
    local nearPull = false
    if UnitExists("target") and UnitCanAttack("player", "target") and UnitDetailedThreatSituation then
        local isTanking, status, threatPct = UnitDetailedThreatSituation("player", "target")
        if isTanking or (status and status >= 2) then
            playerStatus = math.max(playerStatus, 3)
        elseif (status and status == 1) or (threatPct and threatPct >= 85 and (petStatus >= 2 or inGroup)) then
            nearPull = true
        end
    end

    if playerStatus >= 2 then
        return "PLAYER_AGGRO"
    elseif petStatus >= 2 and inGroup and DavesAggroDB.dungeonPetWarning then
        return "PET_PULLED_AGGRO"
    elseif playerStatus == 1 or nearPull then
        return "HIGH_THREAT"
    elseif petStatus >= 2 and not inGroup and DavesAggroDB.showPetSafeGlow then
        return "PET_AGGRO"
    end

    return nil
end

local function ApplyVisualState(state)
    EnsureUnitGlows()
    previousState = currentState
    currentState = state

    -- Play sound once when flipping into PLAYER_AGGRO or PET_PULLED_AGGRO
    local isDanger = (state == "PLAYER_AGGRO" or state == "PET_PULLED_AGGRO")
    if isDanger and previousState ~= state and DavesAggroDB.playSound and not testState then
        local now = GetTime()
        if now - lastSoundTime >= 4.0 then
            lastSoundTime = now
            PlaySound(SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959, "Master")
        end
    end

    if not state then
        edgeFrame:Hide()
        arcFrame:Hide()
        bannerFrame:Hide()
        if playerGlowFrame then playerGlowFrame:Hide() end
        if petGlowFrame then petGlowFrame:Hide() end
        return
    end

    local style = STATE_STYLES[state]
    if not style then return end

    local r, g, b = style.r, style.g, style.b
    if state == "PLAYER_AGGRO" and DavesAggroDB.playerColor then
        r, g, b = DavesAggroDB.playerColor.r, DavesAggroDB.playerColor.g, DavesAggroDB.playerColor.b
    elseif state == "PET_AGGRO" and DavesAggroDB.petColor then
        r, g, b = DavesAggroDB.petColor.r, DavesAggroDB.petColor.g, DavesAggroDB.petColor.b
    end

    -- Alert Banner (for Dungeon / Aggro Pulls)
    if DavesAggroDB.showAlertBanner and (state == "PLAYER_AGGRO" or state == "PET_PULLED_AGGRO") then
        if state == "PET_PULLED_AGGRO" then
            bannerText:SetText("PET PULLED AGGRO!  (Check Growl)")
        elseif IsInDungeonOrGroup() then
            bannerText:SetText("YOU PULLED AGGRO!")
        else
            bannerText:SetText("YOU HAVE AGGRO!")
        end
        bannerText:SetTextColor(r, g, b)
        bannerFrame:Show()
    else
        bannerFrame:Hide()
    end

    -- Screen-Edge Vignette (3 stacked additive passes for vivid desaturated color)
    if DavesAggroDB.showEdgeGlow then
        edgeTex:SetVertexColor(r, g, b)
        edgeTex2:SetVertexColor(r, g, b)
        edgeTex3:SetVertexColor(r, g, b)
        edgeFrame:Show()
    else
        edgeFrame:Hide()
    end

    -- Center Character Aura Arcs
    if DavesAggroDB.showCenterArcs then
        leftArc:SetVertexColor(r, g, b)
        rightArc:SetVertexColor(r, g, b)
        arcFrame:Show()
    else
        arcFrame:Hide()
    end

    -- Unit Frame Glows
    if DavesAggroDB.showFrameGlow then
        if state == "PLAYER_AGGRO" or state == "HIGH_THREAT" then
            if playerGlowFrame then
                playerGlowFrame.glow:SetVertexColor(r, g, b)
                playerGlowFrame:Show()
            end
            if petGlowFrame then petGlowFrame:Hide() end
        elseif state == "PET_AGGRO" or state == "PET_PULLED_AGGRO" then
            if petGlowFrame and UnitExists("pet") then
                petGlowFrame.glow:SetVertexColor(r, g, b)
                petGlowFrame:Show()
            elseif petGlowFrame then
                petGlowFrame:Hide()
            end
            if playerGlowFrame then playerGlowFrame:Hide() end
        end
    else
        if playerGlowFrame then playerGlowFrame:Hide() end
        if petGlowFrame then petGlowFrame:Hide() end
    end
end

local animFrame = CreateFrame("Frame")
animFrame:SetScript("OnUpdate", function(self, elapsed)
    if not currentState then return end
    local style = STATE_STYLES[currentState]
    if not style then return end

    pulseTime = pulseTime + (elapsed * style.pulseSpeed)
    local wave = (math.sin(pulseTime) + 1) * 0.5 -- 0.0 to 1.0
    local intensity = (DavesAggroDB and DavesAggroDB.intensity) or 0.85
    local alpha = (style.minAlpha + (style.maxAlpha - style.minAlpha) * wave) * intensity

    if edgeFrame:IsShown() then
        edgeFrame:SetAlpha(alpha)
    end
    if arcFrame:IsShown() then
        arcFrame:SetAlpha(alpha)
    end
    if playerGlowFrame and playerGlowFrame:IsShown() then
        playerGlowFrame:SetAlpha(alpha)
    end
    if petGlowFrame and petGlowFrame:IsShown() then
        petGlowFrame:SetAlpha(alpha)
    end
end)

local function RefreshThreat()
    ApplyVisualState(EvaluateThreatState())
end

-- =========================================================
-- Settings Window (Matched to Dave's AddOns Theme)
-- =========================================================
local configFrame = nil
local testCycleOrder = { "PET_AGGRO", "HIGH_THREAT", "PLAYER_AGGRO", "PET_PULLED_AGGRO", "OFF" }
local testCycleIndex = 0

local function StopTestPreview(silent)
    testState = nil
    testCycleIndex = 0
    RefreshThreat()
    if not silent then
        print("|cff00ff00Dave's Aggro:|r Test stopped (live combat mode active).")
    end
end

local function CycleTestPreview()
    testCycleIndex = (testCycleIndex % #testCycleOrder) + 1
    local nextState = testCycleOrder[testCycleIndex]
    if nextState == "OFF" then
        StopTestPreview()
    else
        testState = nextState
        RefreshThreat()
        print("|cff00ff00Dave's Aggro:|r Previewing -> " .. STATE_STYLES[testState].label)
    end
end

local function CreateCheckbox(parent, label, yOffset, key)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, yOffset)
    cb:SetChecked(DavesAggroDB[key])

    local text = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    text:SetText(label)

    cb:SetScript("OnClick", function(self)
        DavesAggroDB[key] = self:GetChecked() and true or false
        RefreshThreat()
    end)
    return cb
end

local function ToggleConfigFrame()
    if not configFrame then
        configFrame = CreateFrame("Frame", "DavesAggroConfigFrame", UIParent)
        configFrame:SetSize(295, 420)
        configFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
        configFrame:SetFrameStrata("DIALOG")
        configFrame:SetMovable(true)
        configFrame:EnableMouse(true)
        configFrame:RegisterForDrag("LeftButton")
        configFrame:SetClampedToScreen(true)

        local bg = configFrame:CreateTexture(nil, "BACKGROUND")
        bg:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Background")
        bg:SetAllPoints(configFrame)
        createBorder(configFrame, WINDOW_BORDER_COLOR, 2)

        configFrame:SetScript("OnDragStart", function(self) self:StartMoving() end)
        configFrame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)

        UISpecialFrames = UISpecialFrames or {}
        table.insert(UISpecialFrames, "DavesAggroConfigFrame")

        local title = configFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", configFrame, "TOPLEFT", 16, -14)
        title:SetText("|cff00ff00Dave's|r Aggro")
        title:SetTextColor(GOLD_TEXT_COLOR[1], GOLD_TEXT_COLOR[2], GOLD_TEXT_COLOR[3])

        local closeBtn = CreateFrame("Button", nil, configFrame, "UIPanelCloseButton")
        closeBtn:SetPoint("TOPRIGHT", configFrame, "TOPRIGHT", -4, -4)
        closeBtn:SetScript("OnClick", function() configFrame:Hide() end)

        CreateCheckbox(configFrame, "Enable Aggro Alerts", -46, "enabled")
        CreateCheckbox(configFrame, "Screen-Edge Glow", -74, "showEdgeGlow")
        CreateCheckbox(configFrame, "Center Character Aura Arcs", -102, "showCenterArcs")
        CreateCheckbox(configFrame, "Player & Pet Frame Glows", -130, "showFrameGlow")
        CreateCheckbox(configFrame, "Show Glow When Pet Tanks (Solo)", -158, "showPetSafeGlow")
        CreateCheckbox(configFrame, "Dungeon Pet-Aggro Warning", -186, "dungeonPetWarning")
        CreateCheckbox(configFrame, "Show On-Screen Alert Banner", -214, "showAlertBanner")
        CreateCheckbox(configFrame, "Alert Sound on Aggro Pull", -242, "playSound")

        -- Color Swatch Row Helper (with bright active ring + checkmark)
        local function ColorsMatch(c1, c2)
            if not c1 or not c2 then return false end
            return math.abs((c1.r or 0) - (c2.r or 0)) < 0.05
               and math.abs((c1.g or 0) - (c2.g or 0)) < 0.05
               and math.abs((c1.b or 0) - (c2.b or 0)) < 0.05
        end

        local function CreateColorRow(labelText, yOffset, dbKey)
            local lbl = configFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            lbl:SetPoint("TOPLEFT", configFrame, "TOPLEFT", 18, yOffset)
            lbl:SetText(labelText)

            local swatches = {}

            local function UpdateSwatchSelection()
                local cur = DavesAggroDB[dbKey]
                for _, sw in ipairs(swatches) do
                    local isSelected = ColorsMatch(cur, sw.preset)
                    if isSelected then
                        sw.selBorder:Show()
                        sw.check:Show()
                        sw:SetAlpha(1.0)
                    else
                        sw.selBorder:Hide()
                        sw.check:Hide()
                        sw:SetAlpha(0.65)
                    end
                end
            end

            for i, preset in ipairs(COLOR_PRESETS) do
                local sw = CreateFrame("Button", nil, configFrame)
                sw:SetSize(22, 22)
                sw:SetPoint("LEFT", lbl, "LEFT", 104 + ((i - 1) * 27), 0)
                sw.preset = preset

                local fill = sw:CreateTexture(nil, "ARTWORK")
                setTextureColor(fill, preset.r, preset.g, preset.b, 1)
                fill:SetPoint("TOPLEFT", sw, "TOPLEFT", 3, -3)
                fill:SetPoint("BOTTOMRIGHT", sw, "BOTTOMRIGHT", -3, 3)
                createBorder(sw, { 0.45, 0.45, 0.45 }, 1)

                -- Bright gold/white active selection border
                local selBorder = CreateFrame("Frame", nil, sw)
                selBorder:SetPoint("TOPLEFT", sw, "TOPLEFT", -1, 1)
                selBorder:SetPoint("BOTTOMRIGHT", sw, "BOTTOMRIGHT", 1, -1)
                createBorder(selBorder, { 1.0, 0.90, 0.25 }, 2)
                selBorder:Hide()
                sw.selBorder = selBorder

                -- Crisp white checkmark on the active swatch
                local check = sw:CreateTexture(nil, "OVERLAY")
                check:SetSize(16, 16)
                check:SetPoint("CENTER", sw, "CENTER", 0, 0)
                check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
                check:Hide()
                sw.check = check

                sw:SetScript("OnClick", function()
                    DavesAggroDB[dbKey] = { r = preset.r, g = preset.g, b = preset.b }
                    UpdateSwatchSelection()
                    RefreshThreat()
                    print("|cff00ff00Dave's Aggro:|r " .. labelText .. " set to " .. preset.name .. ".")
                end)
                sw:SetScript("OnEnter", function(self)
                    GameTooltip:SetOwner(self, "ANCHOR_TOP")
                    GameTooltip:SetText(preset.name, preset.r, preset.g, preset.b)
                    GameTooltip:Show()
                end)
                sw:SetScript("OnLeave", function() GameTooltip:Hide() end)

                table.insert(swatches, sw)
            end

            UpdateSwatchSelection()
        end

        CreateColorRow("Your Aggro:", -278, "playerColor")
        CreateColorRow("Pet Aggro:", -306, "petColor")

        -- Intensity Slider
        local sliderLabel = configFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        sliderLabel:SetPoint("TOPLEFT", configFrame, "TOPLEFT", 18, -336)
        sliderLabel:SetText(string.format("Glow Intensity: %d%%", math.floor((DavesAggroDB.intensity or 0.85) * 100)))

        local ok, slider = pcall(CreateFrame, "Slider", "DavesAggroIntensitySlider", configFrame, "OptionsSliderTemplate")
        if not ok or not slider then
            slider = CreateFrame("Slider", "DavesAggroIntensitySlider", configFrame, "BackdropTemplate")
            slider:SetOrientation("HORIZONTAL")
            slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
            if slider.SetBackdrop then
                slider:SetBackdrop({
                    bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
                    edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
                    tile = true, tileSize = 8, edgeSize = 8,
                    insets = { left = 3, right = 3, top = 6, bottom = 6 },
                })
            end
        end
        slider:SetSize(245, 16)
        slider:SetPoint("TOPLEFT", sliderLabel, "BOTTOMLEFT", 0, -6)
        slider:SetMinMaxValues(0.2, 1.0)
        slider:SetValueStep(0.05)
        slider:SetObeyStepOnDrag(true)
        slider:SetValue(DavesAggroDB.intensity or 0.85)
        if _G[slider:GetName() .. "Low"] then _G[slider:GetName() .. "Low"]:SetText("20%") end
        if _G[slider:GetName() .. "High"] then _G[slider:GetName() .. "High"]:SetText("100%") end
        if _G[slider:GetName() .. "Text"] then _G[slider:GetName() .. "Text"]:SetText("") end

        slider:SetScript("OnValueChanged", function(self, val)
            DavesAggroDB.intensity = math.floor(val * 100 + 0.5) / 100
            sliderLabel:SetText(string.format("Glow Intensity: %d%%", math.floor(DavesAggroDB.intensity * 100)))
        end)

        -- Test Preview & Stop Test Buttons
        local testBtn = CreateFrame("Button", nil, configFrame, "UIPanelButtonTemplate")
        testBtn:SetSize(128, 24)
        testBtn:SetPoint("BOTTOMLEFT", configFrame, "BOTTOMLEFT", 18, 12)
        testBtn:SetText("Cycle Test Glows")
        testBtn:SetScript("OnClick", CycleTestPreview)

        local stopBtn = CreateFrame("Button", nil, configFrame, "UIPanelButtonTemplate")
        stopBtn:SetSize(115, 24)
        stopBtn:SetPoint("BOTTOMRIGHT", configFrame, "BOTTOMRIGHT", -18, 12)
        stopBtn:SetText("Stop Test")
        stopBtn:SetScript("OnClick", function() StopTestPreview() end)

        configFrame:SetScript("OnHide", function()
            if testState then
                StopTestPreview(true)
            end
        end)
    end

    if configFrame:IsShown() then
        configFrame:Hide()
    else
        configFrame:Show()
    end
end

-- =========================================================
-- Events & Slash Commands
-- =========================================================
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
eventFrame:RegisterEvent("UNIT_THREAT_SITUATION_UPDATE")
eventFrame:RegisterEvent("UNIT_THREAT_LIST_UPDATE")
eventFrame:RegisterEvent("UNIT_PET")

eventFrame:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == addonName then
            InitDB()
            EnsureUnitGlows()

            if type(DavesMobileMenu_RegisterAddon) == "function" then
                DavesMobileMenu_RegisterAddon("DavesAggro", "Dave's Aggro", 132090, ToggleConfigFrame)
            end
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if not testState then
            ApplyVisualState(nil)
        end
    else
        RefreshThreat()
    end
end)

SLASH_DAVESAGGRO1 = "/daggro"
SLASH_DAVESAGGRO2 = "/davesaggro"
SlashCmdList["DAVESAGGRO"] = function(msg)
    local cmd = msg and msg:lower():match("^%s*(.-)%s*$")
    if cmd == "test" then
        CycleTestPreview()
    elseif cmd == "off" then
        StopTestPreview()
    else
        ToggleConfigFrame()
    end
end
