-- =========================================================
-- Dave's Auctioner - Item Tooltips
-- =========================================================

local addonName, DA = ...

local function AddAuctionTooltipInfo(tooltip, itemID)
    if not itemID or not DA.GetPrice then return end

    local ahPrice, isScanned = DA.GetPrice(itemID)
    local sellPrice = nil
    if C_Item and C_Item.GetItemInfo then
        sellPrice = select(11, C_Item.GetItemInfo(itemID))
    elseif GetItemInfo then
        sellPrice = select(11, GetItemInfo(itemID))
    end

    if ahPrice and ahPrice > 0 then
        tooltip:AddLine(" ")
        local tag = isScanned and "" or " |cffaaaaaa(Est)|r"
        tooltip:AddDoubleLine("|cff00ff00Dave's AH Price:|r" .. tag, DA.FormatMoney(ahPrice))

        -- Show comparison with Vendor sell price if vendor price exists
        if sellPrice and sellPrice > 0 then
            local ahCut = math.floor(ahPrice * 0.05)
            local netAH = ahPrice - ahCut
            if netAH > sellPrice then
                local profit = netAH - sellPrice
                tooltip:AddDoubleLine("|cff888888AH vs Vendor:|r", "|cff44ff44+" .. DA.FormatMoney(profit) .. " on AH|r")
            else
                tooltip:AddDoubleLine("|cff888888AH vs Vendor:|r", "|cffff4444Better to Vendor|r")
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
        if link then
            itemID = tonumber(link:match("item:(%d+)"))
        end
    end

    if itemID then
        AddAuctionTooltipInfo(tooltip, itemID)
    end
end

-- Hook into WoW's Tooltip system
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
        OnTooltipSetItem(tooltip, data)
    end)
else
    if GameTooltip then
        GameTooltip:HookScript("OnTooltipSetItem", function(tooltip) OnTooltipSetItem(tooltip) end)
    end
    if ItemRefTooltip then
        ItemRefTooltip:HookScript("OnTooltipSetItem", function(tooltip) OnTooltipSetItem(tooltip) end)
    end
end
