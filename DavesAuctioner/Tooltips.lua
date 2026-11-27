-- =========================================================
-- Dave's Auctioner 3.0 - Price History & Vendor vs AH Tooltips
-- =========================================================

local addonName, DA = ...

local function AddAuctionTooltipInfo(tooltip, itemID)
    if not itemID or not DA.GetPrice then return end

    local ahPrice, isScanned, avgPrice = DA.GetPrice(itemID)
    local _, _, _, _, _, _, _, _, _, _, sellPrice = DA.GetItemInfo(itemID)

    if ahPrice and ahPrice > 0 then
        tooltip:AddLine(" ")
        local tag = isScanned and "" or " |cffaaaaaa(Est)|r"
        tooltip:AddDoubleLine("|cffffd100Dave's AH:|r" .. tag, DA.FormatMoney(ahPrice))

        if isScanned and avgPrice and avgPrice > 0 and avgPrice ~= ahPrice then
            local pctDiff = math.floor(((ahPrice - avgPrice) / avgPrice) * 100 + 0.5)
            local diffStr = ""
            if pctDiff <= -10 then
                diffStr = string.format(" |cff44ff44(%d%% Deal!)|r", pctDiff)
            elseif pctDiff >= 15 then
                diffStr = string.format(" |cffff6644(+%d%%)|r", pctDiff)
            end
            tooltip:AddDoubleLine("|cff888888Market Avg:|r", DA.FormatMoney(avgPrice) .. diffStr)
        end

        if sellPrice and sellPrice > 0 then
            local netAH = ahPrice - math.floor(ahPrice * 0.05)
            if netAH > sellPrice then
                tooltip:AddDoubleLine("|cff888888AH vs Vendor:|r", "|cff44ff44+" .. DA.FormatMoney(netAH - sellPrice) .. " on AH|r")
            else
                tooltip:AddDoubleLine("|cff888888AH vs Vendor:|r", "|cffff5555Better to Vendor|r")
            end
        end
    end
end

local function OnTooltipSetItem(tooltip, data)
    local itemID = nil
    if data and data.id and data.id > 0 then
        itemID = data.id
    elseif data and data.hyperlink then
        itemID = tonumber(data.hyperlink:match("item:(%d+)"))
    elseif tooltip and tooltip.GetItem then
        local _, link = tooltip:GetItem()
        if link then itemID = tonumber(link:match("item:(%d+)")) end
    end
    if itemID then AddAuctionTooltipInfo(tooltip, itemID) end
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnTooltipSetItem)
else
    if GameTooltip then GameTooltip:HookScript("OnTooltipSetItem", function(t) OnTooltipSetItem(t) end) end
    if ItemRefTooltip then ItemRefTooltip:HookScript("OnTooltipSetItem", function(t) OnTooltipSetItem(t) end) end
end
