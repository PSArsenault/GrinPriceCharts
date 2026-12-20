def verify_auctionator(l):
    l.execute('''
local event,ah,chart=auctionEvent,AuctionHouseFrame,GrinPricesFrame
event(nil,'AUCTION_HOUSE_CLOSED')
local originalAfter,originalPrices,originalInfo=C_Timer.After,H.ReadPrices,C_Item.GetItemInfo
local pending,sampled,displayed
C_Timer.After=function(delay,f)
    if delay==0 then assert(not pending); pending=f end
end
local function flush()
    local f=pending; pending=nil; assert(f); f()
end
H.ReadPrices=function(id) sampled=id; return 100,200,'TSM' end
C_Item.GetItemInfo=function(item) displayed=item; return 'Test' end
ah:Show(); ah.CommoditiesSellFrame:Hide()
H.Expanded=false
local function frame(parent) return CreateFrame('Frame',nil,parent) end
local function previewBagItem(expected)
    local tip=GameTooltip
    local owner=frame(UIParent)
    owner.IsMouseOver=function() return true end
    tip.GetOwner=function() return owner end
    tip.GetProcessingTooltipInfo=function() return {getterName='GetBagItem',getterArgs={1,7}} end
    tip.GetItem=function() return 'Ore','item:248815' end
    tip:Show(); itemPostCall(tip)
    assert(displayed=='item:248815')
    tip:Hide(); flush()
    assert(displayed==expected and chart:IsVisible())
end
local function listing(parent)
    local list=frame(parent)
    list.ScrollArea=frame(list)
    list.ScrollArea:SetPoint('TOPLEFT',list,'TOPLEFT',15,-24)
    list.ScrollArea:SetPoint('RIGHT',list,'RIGHT',-3,0)
    list.ScrollArea:SetPoint('BOTTOM',list,'BOTTOMRIGHT',0,4)
    return list
end
local function offset(list)
    local point,relative,rp,x,y=list.ScrollArea:GetPoint(3)
    assert(point=='BOTTOM' and relative==list and rp=='BOTTOMRIGHT' and x==0)
    return y
end
local function button(text)
    for _,f in ipairs(chart.children) do
        if f.kind=='Button' and rawget(f,'text')==text then return f.scripts.OnClick end
    end
    error('Missing button '..text)
end
event(nil,'AUCTION_HOUSE_SHOW'); flush()
local tick=timers[#timers].run
-- Simulate panels created after the AH opens, with no Blizzard selection.
local shopping=frame(ah)
local buy=frame(shopping); AuctionatorBuyCommodityFrame=buy
buy.IconAndName=frame(buy); buy.IconAndName.itemLink=false
buy.IconAndName.itemKey={itemID=10620}
buy.DetailsContainer=frame(buy)
buy.DetailsContainer.BuyButton=frame(buy.DetailsContainer)
buy.GetBottom=function() return 50 end
buy.DetailsContainer.BuyButton.GetBottom=function() return 195 end
buy.ResultsListing=listing(buy)
tick()
assert(sampled==10620 and chart:IsVisible() and chart:GetParent()==buy and chart:GetHeight()==130)
previewBagItem(10620)
assert(select(2,chart:GetPoint(1))==buy and offset(buy.ResultsListing)==142)
TSM_API.IsUIVisible=function() return true end
assert(not H.AuctionatorPane())
TSM_API.IsUIVisible=function() return false end
sampled=nil; tick(); assert(offset(buy.ResultsListing)==142 and not sampled)
buy.IconAndName.itemKey={itemID=123}; hooks.SetItem(); hooks.SetItem(); flush()
assert(sampled==123)
buy.DetailsContainer.BuyButton.GetBottom=function() return 155 end
tick(); assert(offset(buy.ResultsListing)==4 and select(2,chart:GetPoint(1))==ah)
shopping:Hide(); tick()
assert(not chart:IsShown())
-- A specific suffix must never receive base prices, even without a sample link.
local single=frame(ah); AuctionatorBuyItemFrame=single
single.IconAndName=frame(single); single.IconAndName.itemLink=false
single.IconAndName.itemKey={itemID=234,itemSuffix=-12}
single.ResultsListing=listing(single)
sampled=nil; tick()
assert(not sampled and displayed==234 and offset(single.ResultsListing)==142)
single.IconAndName.itemKey={itemID=82800,battlePetSpeciesID=10}
tick(); assert(not chart:IsShown() and offset(single.ResultsListing)==4)
single:Hide()
local sell=frame(ah); AuctionatorSellingFrame=sell
sell.SaleItemFrame=frame(sell); sell.PricesTabsContainer=frame(sell)
local prices,history,posting=listing(sell),listing(sell),listing(sell)
sell.CurrentPricesListing,sell.HistoricalPriceListing,sell.PostingHistoryListing=prices,history,posting
history:Hide(); posting:Hide()
sell.SaleItemFrame.itemInfo={itemID=13444,itemLink='|Hitem:13444|h[Potion]|h'}
local api=C_AuctionHouse
local oldCount,oldInfo=api.GetNumCommoditySearchResults,api.GetCommoditySearchResultInfo
local current=24400
api.GetNumCommoditySearchResults=function(id) assert(id==13444); return 1 end
api.GetCommoditySearchResultInfo=function(id) return {itemID=id,quantity=47,unitPrice=current} end
event(nil,'COMMODITY_SEARCH_RESULTS_UPDATED',13444)
flush()
assert(sampled==13444 and chart:GetParent()==sell and select(2,chart:GetPoint(1))==prices)
local function checkSell(expected)
    local item=GrinPricesDB.markets[H.CurrentMarket()][13444]
    assert(item.liveLow==current and item.source=='Observed')
    for _,child in ipairs(chart.children) do
        local label=rawget(child,'text') or ''
        if label:find('AH low: |r'..expected,1,true) and label:find('Saved low: |r'..expected,1,true) then return end
    end
    error('unmatched Auctionator selling low '..expected)
end
checkSell('2g 44s 0c')
current=25500; event(nil,'COMMODITY_SEARCH_RESULTS_ADDED',13444); checkSell('2g 55s 0c')
current=20000; event(nil,'COMMODITY_SEARCH_RESULTS_UPDATED',13444); checkSell('2g 0s 0c')
api.GetNumCommoditySearchResults,api.GetCommoditySearchResultInfo=oldCount,oldInfo
previewBagItem(sell.SaleItemFrame.itemInfo.itemLink)
assert(offset(prices)==142 and offset(history)==4 and offset(posting)==4)
prices:Hide(); history:Show(); hooks.SetView(); flush()
assert(offset(prices)==4 and offset(history)==142 and select(2,chart:GetPoint(1))==history)
history:Hide(); posting:Show(); tick()
assert(offset(history)==4 and offset(posting)==142)
button('Expand')(); assert(offset(posting)==4 and chart:GetHeight()==280)
button('Collapse')(); assert(offset(posting)==142 and chart:GetHeight()==130)
button('Detach')(); assert(offset(posting)==4 and chart:GetParent()==UIParent)
sampled=nil
sell.SaleItemFrame.itemInfo={itemID=345,itemLink='|Hitem:345::::::-35|h[Armor]|h'}
hooks.Update(); flush()
assert(not sampled and displayed==sell.SaleItemFrame.itemInfo.itemLink and chart:GetParent()==UIParent)
previewBagItem(sell.SaleItemFrame.itemInfo.itemLink)
button('Dock')(); assert(offset(posting)==142)
prices:Show(); tick(); assert(offset(posting)==4 and offset(prices)==4 and select(2,chart:GetPoint(1))==ah)
posting:Hide(); tick(); assert(offset(prices)==142)
sell.SaleItemFrame.itemInfo=nil; hooks.Update(); flush()
assert(not chart:IsShown() and offset(prices)==4)
sell.SaleItemFrame.itemInfo={itemID=123}; tick(); assert(offset(prices)==142)
sell.forbidden=true; sell.IsVisible=function() error('inspected a forbidden pane') end
tick(); assert(offset(prices)==4 and not chart:IsShown())
sell.forbidden=false; sell.IsVisible=nil; tick(); assert(offset(prices)==142)
for _,child in ipairs(chart.children) do
    if child.kind=='Button' and not rawget(child,'text') and child.scripts.OnClick then
        child.scripts.OnClick()
    end
end
tick(); assert(offset(prices)==4 and not chart:IsShown())
event(nil,'AUCTION_HOUSE_CLOSED'); event(nil,'AUCTION_HOUSE_SHOW'); flush()
assert(chart:IsShown() and offset(prices)==142)
event(nil,'AUCTION_HOUSE_CLOSED'); assert(offset(prices)==4 and not chart:IsShown())
AuctionatorSellingFrame,AuctionatorBuyCommodityFrame,AuctionatorBuyItemFrame=nil,nil,nil
C_Timer.After,H.ReadPrices,C_Item.GetItemInfo=originalAfter,originalPrices,originalInfo
ah:Hide()
''')
    print('PASS: Auctionator Shopping, Selling, variants, tab switches, detach and scroll restoration')
