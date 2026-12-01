local addonName, ns = ...

-- List of standard frames and load-on-demand Blizzard modules
local targetFrames = {
    -- Core UI
    "CharacterFrame",
    "SpellBookFrame",
    "PlayerSpellsFrame",
    "FriendsFrame",
    "PVEFrame",
    "MerchantFrame",
    "MailFrame",
    "BankFrame",
    "GossipFrame",
    "QuestFrame",
    "QuestLogFrame",
    "QuestLogPopupDetailFrame",
    "TradeFrame",
    "TaxiFrame",
    "LootFrame",
    "ItemSocketingFrame",
    "DressUpFrame",

    -- On-Demand Blizzard Addons
    "Blizzard_Collections",
    "Blizzard_MacroUI",
    "Blizzard_Professions",
    "Blizzard_Communities",
    "Blizzard_ClassTalentUI",
    "Blizzard_PlayerSpells",
    "Blizzard_AuctionHouseUI",
    "Blizzard_AuctionUI",
    "Blizzard_TradeSkillUI",
    "Blizzard_CraftUI",
    "Blizzard_TrainerUI",
    "Blizzard_InspectUI",
    "Blizzard_ProfessionsBook",
    "Blizzard_AchievementUI",
    "Blizzard_EncounterJournal",
}

local addonToFrame = {
    ["Blizzard_Collections"] = "CollectionsJournal",
    ["Blizzard_MacroUI"] = "MacroFrame",
    ["Blizzard_Professions"] = "ProfessionsFrame",
    ["Blizzard_Communities"] = "CommunitiesFrame",
    ["Blizzard_ClassTalentUI"] = "ClassTalentFrame",
    ["Blizzard_PlayerSpells"] = "PlayerSpellsFrame",
    ["Blizzard_AuctionHouseUI"] = "AuctionHouseFrame",
    ["Blizzard_AuctionUI"] = "AuctionFrame",
    ["Blizzard_TradeSkillUI"] = "TradeSkillFrame",
    ["Blizzard_CraftUI"] = "CraftFrame",
    ["Blizzard_TrainerUI"] = "ClassTrainerFrame",
    ["Blizzard_InspectUI"] = "InspectFrame",
    ["Blizzard_ProfessionsBook"] = "ProfessionsBookFrame",
    ["Blizzard_AchievementUI"] = "AchievementFrame",
    ["Blizzard_EncounterJournal"] = "EncounterJournal",
}

local function IsValidFrame(frame)
    return type(frame) == "table" and type(frame.GetObjectType) == "function" and type(frame.SetMovable) == "function"
end

-- Local state tables (avoids writing custom fields onto protected Blizzard frames)
local hookedFrames = {}
local movingFrames = {}
local settingPoint = {}

-- Restore saved positions cleanly
local function RestoreFramePosition(frame)
    local name = frame:GetName()
    if not name or not DavesMobileFramesDB or not DavesMobileFramesDB[name] then return end
    if InCombatLockdown and InCombatLockdown() then return end

    local pos = DavesMobileFramesDB[name]
    settingPoint[frame] = true
    frame:ClearAllPoints()
    frame:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    settingPoint[frame] = nil
end

-- Save current position
local function SaveFramePosition(frame)
    local name = frame:GetName()
    if not name or not DavesMobileFramesDB then return end

    local point, _, relPoint, x, y = frame:GetPoint(1)
    if point then
        DavesMobileFramesDB[name] = {
            point = point,
            relPoint = relPoint,
            x = math.floor(x + 0.5),
            y = math.floor(y + 0.5),
        }
    end
end

-- Make the frame draggable and lock its position instantly
local function EnableDragging(frame)
    if not IsValidFrame(frame) or hookedFrames[frame] then return end

    local name = frame:GetName()
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)

    -- Favor TitleContainer for dragging; fall back to frame itself
    local dragHandle = frame.TitleContainer or frame
    dragHandle:EnableMouse(true)
    dragHandle:RegisterForDrag("LeftButton")

    dragHandle:HookScript("OnMouseDown", function(_, button)
        if InCombatLockdown and InCombatLockdown() then return end
        if button == "LeftButton" and not movingFrames[frame] then
            frame:StartMoving()
            movingFrames[frame] = true
        end
    end)

    dragHandle:HookScript("OnMouseUp", function(_, button)
        if button == "LeftButton" and movingFrames[frame] then
            movingFrames[frame] = nil
            if not (InCombatLockdown and InCombatLockdown()) then
                frame:StopMovingOrSizing()
                SaveFramePosition(frame)
            end
        end
    end)

    -- Only override SetPoint if a custom position was actually saved
    hooksecurefunc(frame, "SetPoint", function(self)
        if settingPoint[self] then return end
        if DavesMobileFramesDB and name and DavesMobileFramesDB[name] then
            RestoreFramePosition(self)
        end
    end)

    -- If the frame is currently visible and has a saved position, apply it
    if DavesMobileFramesDB and name and DavesMobileFramesDB[name] and frame:IsShown() then
        RestoreFramePosition(frame)
    end

    hookedFrames[frame] = true
end

-- Dedicated safe handler for WorldMapFrame (only moves in windowed mode, never fullscreen)
local worldMapHooked = false
local isWorldMapMoving = false

local function IsWorldMapMaximized()
    return WorldMapFrame and WorldMapFrame.IsMaximized and WorldMapFrame:IsMaximized()
end

local isSettingMapPoint = false

local function RestoreWorldMapPosition()
    if isSettingMapPoint or not WorldMapFrame or IsWorldMapMaximized() then return end
    if not DavesMobileFramesDB or not DavesMobileFramesDB["WorldMapFrame"] then return end
    if InCombatLockdown and InCombatLockdown() then return end

    local pos = DavesMobileFramesDB["WorldMapFrame"]
    isSettingMapPoint = true
    WorldMapFrame:ClearAllPoints()
    WorldMapFrame:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    isSettingMapPoint = false
end

local function EnableWorldMapDragging()
    if worldMapHooked or not IsValidFrame(WorldMapFrame) then return end
    -- Defer WorldMapFrame handling to Dave's Map if installed
    local isLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    if isLoaded and isLoaded("DavesMap") then return end
    worldMapHooked = true

    WorldMapFrame:SetMovable(true)
    WorldMapFrame:SetClampedToScreen(true)
    if WorldMapFrame.SetUserPlaced then
        WorldMapFrame:SetUserPlaced(true)
    end

    -- Only hook TitleContainer (never BorderFrame, which can block map corner buttons like the Quest Log toggle)
    local dragHandle = (WorldMapFrame.BorderFrame and WorldMapFrame.BorderFrame.TitleContainer) or WorldMapFrame
    if dragHandle and dragHandle.RegisterForDrag then
        dragHandle:EnableMouse(true)
        dragHandle:RegisterForDrag("LeftButton")
        dragHandle:HookScript("OnDragStart", function()
            if InCombatLockdown and InCombatLockdown() then return end
            if IsWorldMapMaximized() then return end
            WorldMapFrame:StartMoving()
            isWorldMapMoving = true
        end)
        dragHandle:HookScript("OnDragStop", function()
            if isWorldMapMoving then
                isWorldMapMoving = false
                if not (InCombatLockdown and InCombatLockdown()) then
                    WorldMapFrame:StopMovingOrSizing()
                    -- Anchor TOPLEFT so toggling the right-side Quest Log keeps the map locked in place
                    local left, top = WorldMapFrame:GetLeft(), WorldMapFrame:GetTop()
                    if left and top and DavesMobileFramesDB then
                        DavesMobileFramesDB["WorldMapFrame"] = {
                            point = "TOPLEFT",
                            relPoint = "BOTTOMLEFT",
                            x = math.floor(left + 0.5),
                            y = math.floor(top + 0.5),
                        }
                        RestoreWorldMapPosition()
                    else
                        SaveFramePosition(WorldMapFrame)
                    end
                end
            end
        end)
    end

    hooksecurefunc(WorldMapFrame, "SetPoint", function()
        if isSettingMapPoint or isWorldMapMoving then return end
        RestoreWorldMapPosition()
    end)

    WorldMapFrame:HookScript("OnShow", function()
        RestoreWorldMapPosition()
    end)

    if WorldMapFrame.SynchronizeDisplayState then
        hooksecurefunc(WorldMapFrame, "SynchronizeDisplayState", function()
            RestoreWorldMapPosition()
        end)
    end
    if UpdateUIPanelPositions then
        hooksecurefunc("UpdateUIPanelPositions", function()
            if WorldMapFrame and WorldMapFrame:IsShown() then
                RestoreWorldMapPosition()
            end
        end)
    end

    if WorldMapFrame:IsShown() then
        RestoreWorldMapPosition()
    end
end

-- Event Handling
local eventHandler = CreateFrame("Frame")
eventHandler:RegisterEvent("ADDON_LOADED")
eventHandler:RegisterEvent("PLAYER_LOGIN")
eventHandler:RegisterEvent("TRADE_SHOW")

eventHandler:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == addonName then
            DavesMobileFramesDB = DavesMobileFramesDB or {}
        end

        if arg1 == "Blizzard_WorldMap" or WorldMapFrame then
            EnableWorldMapDragging()
        end

        local targetName = addonToFrame[arg1]
        if targetName and _G[targetName] then
            EnableDragging(_G[targetName])
        end

    elseif event == "PLAYER_LOGIN" then
        for _, name in ipairs(targetFrames) do
            local frameName = addonToFrame[name] or name
            if _G[frameName] then
                EnableDragging(_G[frameName])
            end
        end
        EnableWorldMapDragging()

    elseif event == "TRADE_SHOW" then
        -- Catch TradeFrame dynamically when a trade initiates
        if TradeFrame then
            EnableDragging(TradeFrame)
            if DavesMobileFramesDB and DavesMobileFramesDB["TradeFrame"] then
                RestoreFramePosition(TradeFrame)
            end
        end
    end
end)

-- Slash command to reset all positions
SLASH_DAVESMOBILEFRAMES1 = "/dmfreset"
SlashCmdList["DAVESMOBILEFRAMES"] = function()
    DavesMobileFramesDB = {}
    print("|cff00ccff[Dave's Mobile Frames]|r All frame positions reset. Type /reload to apply defaults.")
end