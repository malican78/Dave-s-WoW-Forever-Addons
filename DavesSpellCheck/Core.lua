-- =========================================================
-- Dave's SpellCheck - Core Engine & Fuzzy Matcher
-- =========================================================

local addonName, DS = ...

DS.BORDER_COLOR = { 0.48, 0.36, 0.22 }
DS.GOLD_COLOR   = { 1, 0.82, 0.30 }
DS.MUTED_GOLD   = { 0.95, 0.82, 0.48 }

local dictSet = {}       -- [lowerWord] = true
local wowSet = {}        -- [lowerWord] = true
local lenBuckets = {}    -- [len] = { "word1", "word2", ... }
local isIndexed = false

-- =========================================================
-- Indexing (Runs Once on Login, <3ms)
-- =========================================================
function DS.BuildIndex()
    if isIndexed then return end
    isIndexed = true

    if DS.WordListStr then
        for w in DS.WordListStr:gmatch("%S+") do
            local lw = w:lower()
            if not dictSet[lw] then
                dictSet[lw] = true
                local len = #lw
                if not lenBuckets[len] then lenBuckets[len] = {} end
                table.insert(lenBuckets[len], lw)
            end
        end
    end

    if DS.WoWWhitelistStr then
        for w in DS.WoWWhitelistStr:gmatch("%S+") do
            local lw = w:lower()
            wowSet[lw] = true
            if not dictSet[lw] then
                local len = #lw
                if not lenBuckets[len] then lenBuckets[len] = {} end
                table.insert(lenBuckets[len], lw)
            end
        end
    end

    -- Free raw strings to save memory
    DS.WordListStr = nil
    DS.WoWWhitelistStr = nil
end

-- =========================================================
-- Word Validation (with Lightweight English Suffix Stemming)
-- =========================================================
local function hasStemInDict(lw)
    local len = #lw
    if len <= 3 then return false end

    -- Plurals / 3rd person: -s, -es, -ies
    if lw:sub(-1) == "s" then
        if dictSet[lw:sub(1, -2)] or wowSet[lw:sub(1, -2)] then return true end
        if lw:sub(-2) == "es" and (dictSet[lw:sub(1, -3)] or wowSet[lw:sub(1, -3)]) then return true end
        if lw:sub(-3) == "ies" and dictSet[lw:sub(1, -4) .. "y"] then return true end
    end

    -- Past tense: -ed, -d, -ied, doubled consonant (stopped -> stop)
    if lw:sub(-2) == "ed" and len >= 4 then
        local base = lw:sub(1, -3)
        if dictSet[base] or dictSet[base .. "e"] or wowSet[base] then return true end
        if lw:sub(-3) == "ied" and dictSet[lw:sub(1, -4) .. "y"] then return true end
        if #base >= 3 and base:sub(-1) == base:sub(-2, -2) and dictSet[base:sub(1, -2)] then return true end
    end

    -- Gerunds / participles: -ing, -ying, doubled consonant (running -> run)
    if lw:sub(-3) == "ing" and len >= 5 then
        local base = lw:sub(1, -4)
        if dictSet[base] or dictSet[base .. "e"] or wowSet[base] then return true end
        if #base >= 3 and base:sub(-1) == base:sub(-2, -2) and dictSet[base:sub(1, -2)] then return true end
    end

    -- Comparatives / agents / adverbs: -er, -est, -ly, -ness, -ment, -ful, -less
    if lw:sub(-2) == "er" and len >= 4 then
        local base = lw:sub(1, -3)
        if dictSet[base] or dictSet[base .. "e"] or wowSet[base] then return true end
        if lw:sub(-3) == "ier" and dictSet[lw:sub(1, -4) .. "y"] then return true end
    elseif lw:sub(-3) == "est" and len >= 5 then
        local base = lw:sub(1, -4)
        if dictSet[base] or dictSet[base .. "e"] then return true end
        if lw:sub(-4) == "iest" and dictSet[lw:sub(1, -5) .. "y"] then return true end
    elseif lw:sub(-2) == "ly" and len >= 4 then
        local base = lw:sub(1, -3)
        if dictSet[base] or dictSet[base .. "e"] then return true end
        if lw:sub(-3) == "ily" and dictSet[lw:sub(1, -4) .. "y"] then return true end
    elseif lw:sub(-4) == "ness" and len >= 6 then
        local base = lw:sub(1, -5)
        if dictSet[base] or (base:sub(-1) == "i" and dictSet[base:sub(1, -2) .. "y"]) then return true end
    elseif lw:sub(-3) == "ful" and len >= 5 then
        if dictSet[lw:sub(1, -4)] then return true end
    elseif lw:sub(-4) == "less" and len >= 6 then
        if dictSet[lw:sub(1, -5)] then return true end
    end

    -- Possessives & contractions: word's, word'll, word've, word're, word'd, wordn't
    local stem = lw:match("^([a-z]+)'[a-z]+$")
    if stem and (dictSet[stem] or wowSet[stem]) then return true end

    return false
end

function DS.IsValidWord(word)
    if not word or #word <= 2 then return true end
    -- Skip numbers or words containing digits
    if word:find("%d") then return true end
    local lw = word:lower()

    if dictSet[lw] or wowSet[lw] then return true end
    if DavesSpellCheckDB and DavesSpellCheckDB.ignored and DavesSpellCheckDB.ignored[lw] then
        return true
    end
    return hasStemInDict(lw)
end

-- =========================================================
-- Instant Auto-Correct Lookup
-- =========================================================
function DS.GetInstantCorrection(word)
    if not word or #word < 2 then return nil end
    local lw = word:lower()
    local db = DavesSpellCheckDB or {}

    if db.ignored and db.ignored[lw] then return nil end
    if db.customFixes and db.customFixes[lw] then
        return db.customFixes[lw]
    end
    if DS.AutoCorrect and DS.AutoCorrect[lw] then
        return DS.AutoCorrect[lw]
    end
    if db.autoContractions and DS.Contractions and DS.Contractions[lw] then
        return DS.Contractions[lw]
    end
    return nil
end

-- =========================================================
-- Capitalization Preserver
-- =========================================================
function DS.MatchCase(original, replacement)
    if not original or not replacement or replacement == "" then return replacement end
    -- Preserve explicit capitalizations like "I'm", "I've"
    if replacement:sub(1, 2) == "I'" then return replacement end

    if original == original:upper() and #original > 1 then
        return replacement:upper()
    elseif original:sub(1, 1) == original:sub(1, 1):upper() then
        return replacement:sub(1, 1):upper() .. replacement:sub(2)
    end
    return replacement
end

-- =========================================================
-- Fast Damerau-Levenshtein Distance (with early exit)
-- =========================================================
local prev2, prev1, curr = {}, {}, {}

local function damerauDistance(a, b, maxDist)
    local la, lb = #a, #b
    if math.abs(la - lb) > maxDist then return maxDist + 1 end

    for j = 0, lb do prev1[j] = j end

    for i = 1, la do
        curr[0] = i
        local ai = a:byte(i)
        local rowMin = i
        for j = 1, lb do
            local bj = b:byte(j)
            local cost = (ai == bj) and 0 or 1
            local d = prev1[j] + 1         -- deletion
            local ins = curr[j - 1] + 1    -- insertion
            local sub = prev1[j - 1] + cost -- substitution
            if ins < d then d = ins end
            if sub < d then d = sub end

            if i > 1 and j > 1 and ai == b:byte(j - 1) and a:byte(i - 1) == bj then
                local trans = prev2[j - 2] + 1
                if trans < d then d = trans end
            end
            curr[j] = d
            if d < rowMin then rowMin = d end
        end
        if rowMin > maxDist then return maxDist + 1 end
        -- Rotate rows without allocating new tables
        local tmp = prev2
        prev2 = prev1
        prev1 = curr
        curr = tmp
    end
    return prev1[lb]
end

-- =========================================================
-- Fuzzy Top-3 Suggestion Finder
-- =========================================================
function DS.GetSuggestions(word, maxResults)
    maxResults = maxResults or 3
    if not word or #word < 3 then return {} end
    local lw = word:lower()
    local results = {}
    local seen = {}

    -- 1. Check instant correction first
    local instant = DS.GetInstantCorrection(word)
    if instant then
        table.insert(results, DS.MatchCase(word, instant))
        seen[instant:lower()] = true
        if #results >= maxResults then return results end
    end

    local len = #lw
    local maxDist = (len >= 5) and 2 or 1
    local firstByte = lw:byte(1)
    local candidates = {}

    for targetLen = math.max(3, len - 1), len + 1 do
        local bucket = lenBuckets[targetLen]
        if bucket then
            for i = 1, #bucket do
                local cand = bucket[i]
                if not seen[cand] then
                    local dist = damerauDistance(lw, cand, maxDist)
                    if dist <= maxDist then
                        -- Slight priority bonus if first letter matches
                        local score = dist * 10 + (cand:byte(1) == firstByte and 0 or 3)
                        table.insert(candidates, { word = cand, score = score })
                    end
                end
            end
        end
    end

    table.sort(candidates, function(a, b)
        if a.score ~= b.score then return a.score < b.score end
        return a.word < b.word
    end)

    for i = 1, #candidates do
        if #results >= maxResults then break end
        table.insert(results, DS.MatchCase(word, candidates[i].word))
    end

    return results
end

-- =========================================================
-- Chat Link Safety Helper
-- Returns true if byte position `pos` lies inside a WoW hyperlink
-- =========================================================
function DS.IsInsideChatLink(text, pos)
    local idx = 1
    while true do
        local s, e = text:find("|c%x%x%x%x%x%x%x%x|H.-|h.-|h|r", idx)
        if not s then
            s, e = text:find("|H.-|h.-|h", idx)
        end
        if not s then break end
        if pos >= s and pos <= e then return true end
        idx = e + 1
    end
    return false
end

-- =========================================================
-- Initialization & SavedVariables Defaults
-- =========================================================
local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    if type(DavesSpellCheckDB) ~= "table" then DavesSpellCheckDB = {} end
    local db = DavesSpellCheckDB
    if db.enabled == nil then db.enabled = true end
    if db.autoCorrect == nil then db.autoCorrect = true end
    if db.autoContractions == nil then db.autoContractions = true end
    if db.showBar == nil then db.showBar = true end
    if db.tabAccept == nil then db.tabAccept = true end
    if type(db.ignored) ~= "table" then db.ignored = {} end
    if type(db.customFixes) ~= "table" then db.customFixes = {} end
    db.fixCount = tonumber(db.fixCount) or 0

    DS.BuildIndex()
    if DS.InitUI then DS.InitUI() end

    SLASH_DAVESSPELLCHECK1 = "/dspell"
    SLASH_DAVESSPELLCHECK2 = "/davesspellcheck"
    SlashCmdList.DAVESSPELLCHECK = function()
        if DS.ToggleSettings then DS.ToggleSettings() end
    end
end)
