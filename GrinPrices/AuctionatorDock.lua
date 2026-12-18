local _, H = ...

-- Auctionator builds its ModernAH panels lazily. Only follow the item already
-- displayed in its UI. There is no additional search or purchase action here.
local function accessible(f)
    return type(f)=='table' and f.IsForbidden and not f:IsForbidden()
end
local function visible(f)
    return accessible(f) and f:IsVisible()
end
local function secret(value)
    return issecretvalue and issecretvalue(value)
end
local watched={}
local function watch(pane,notify)
    if not accessible(pane) or watched[pane] then return end
    watched[pane]=true
    pane:HookScript('OnShow',notify)
    pane:HookScript('OnHide',notify)
    local function after(child,method)
        if accessible(child) and type(child[method])=='function' then
            hooksecurefunc(child,method,notify)
        end
    end
    after(pane.IconAndName,'SetItem')
    after(pane.SaleItemFrame,'Update')
    after(pane.PricesTabsContainer,'SetView')
end
function H.WatchAuctionator(notify)
    watch(AuctionatorBuyCommodityFrame,notify)
    watch(AuctionatorBuyItemFrame,notify)
    watch(AuctionatorSellingFrame,notify)
end

function H.AuctionatorPane()
    -- TSM can keep the underlying Auction House panels alive behind its own UI.
    if not visible(AuctionHouseFrame) or (TSM_API and TSM_API.IsUIVisible and TSM_API.IsUIVisible('AUCTION')) then return end
    if visible(AuctionatorBuyCommodityFrame) then return AuctionatorBuyCommodityFrame end
    if visible(AuctionatorBuyItemFrame) then return AuctionatorBuyItemFrame end
    if visible(AuctionatorSellingFrame) then return AuctionatorSellingFrame end
end

function H.AuctionatorSelection(pane)
    if not pane then return end
    local info,link,key
    if pane==AuctionatorSellingFrame then
        if not accessible(pane.SaleItemFrame) then return end
        info=pane.SaleItemFrame.itemInfo
        if secret(info) or type(info)~='table' then return end
        link=info.itemLink
    else
        if not accessible(pane.IconAndName) then return end
        key=pane.IconAndName.itemKey
        if secret(key) or type(key)~='table' then return end
        info,link=key,pane.IconAndName.itemLink
    end
    if secret(info.itemID) or secret(info.battlePetSpeciesID) or secret(info.itemSuffix) or secret(link) then return end
    if type(info.itemID)~='number' or info.itemID<=0 or (info.battlePetSpeciesID or 0)>0 then return end
    if link and (type(link)~='string' or link:find('battlepet:',1,true)) then return end
    return info.itemID,link,key
end

-- Return the inner scroll area and the full width available for the graph.
-- Multiple simultaneous lists (split view) need an external chart instead.
function H.AuctionatorLayout(pane)
    local listing,base
    if pane==AuctionatorSellingFrame then
        if visible(pane.CurrentPricesInset) then return end
        for _,name in ipairs({'CurrentPricesListing','HistoricalPriceListing','PostingHistoryListing'}) do
            if visible(pane[name]) then
                if listing then return end
                listing=pane[name]
            end
        end
        base=listing
    else
        listing,base=pane.ResultsListing,pane
        if pane==AuctionatorBuyCommodityFrame then
            local button=accessible(pane.DetailsContainer) and pane.DetailsContainer.BuyButton
            if not visible(button) then return end
            local bottom,buy=base:GetBottom(),button:GetBottom()
            if not bottom or not buy or buy-bottom<138 then return end
        end
    end
    if not visible(listing) or listing:GetHeight()<285 or base:GetWidth()<320 then return end
    local area=listing.ScrollArea
    if not visible(area) then return end
    for i=1,area:GetNumPoints() do
        if area:GetPoint(i):find('BOTTOM') then return area,base end
    end
end
