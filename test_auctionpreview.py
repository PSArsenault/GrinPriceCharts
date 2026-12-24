"""Auction targets, transient inventory previews and loaded prices in the UI harness."""


def verify_auction_preview(lua):
    lua.execute("""
    local chart,tip,db,ah=GrinPricesFrame,GameTooltip,GrinPricesDB,AuctionHouseFrame
    local api=C_AuctionHouse
    local originalAfter,originalPrices,originalInfo=C_Timer.After,H.ReadPrices,C_Item.GetItemInfo
    local pending,calls={},{}
    C_Timer.After=function(delay,f) assert(delay==0); pending[#pending+1]=f end
    local function flush()
        local todo=pending; pending={}
        for _,f in ipairs(todo) do f() end
    end
    local function event(name,arg) auctionEvent(nil,name,arg) end
    local function text(fragment)
        for _,f in ipairs(chart.children) do
            if f.kind=='FontString' and rawget(f,'text') and f.text:find(fragment,1,true) then return true end
        end
    end
    local box,defaults
    for _,f in ipairs(frames) do
        if rawget(f,'text')=='Preview bag items on hover' then box=f.parent end
        if rawget(f,'text')=='Restore defaults' then defaults=f end
    end
    assert(box and box:GetChecked())
    local function toggle(value) box:SetChecked(value); box.scripts.OnClick(box) end
    local air,ore=7069,248815
    local function link(n) return '|Hitem:'..n..'|h[Test]|h' end
    local owner=CreateFrame('Button',nil,UIParent)
    owner.TSMSetScript=false
    owner.IsMouseOver=function() return true end
    tip.GetOwner=function() return owner end
    local function tooltip(n,getter,bag)
        tip.scripts.OnTooltipCleared(tip)
        tip.GetProcessingTooltipInfo=function() return {getterName=getter or 'GetBagItem',getterArgs={bag or 0,1}} end
        tip.GetItem=function() return 'Item',link(n) end
        itemPostCall(tip)
        tip:Show()
    end
    local function leave() tip:Hide(); flush() end
    local function showing(id) assert(text('Item #'..id), 'chart should show '..id) end
    local function checkPrice()
        assert(text('AH low: |r2g 39s 0c') and text('Saved low: |r2g 39s 0c') and text('Market:|r 0g 89s 2c'))
        assert(text('Auction house · Collected locally'))
    end
    local oldPrint,oldRegion,oldRealm,oldRule=print,GetCurrentRegionName,GetRealmName,C_GameRules.IsGameRuleActive
    GetCurrentRegionName=function() return 'US' end
    GetRealmName=function() return '' end
    C_GameRules.IsGameRuleActive=function(v) return v==Enum.GameRule.PvPRuleset end
    local message=''
    print=function(line) message=message..line end
    SlashCmdList.GRINPRICES('status')
    assert(message:find('US · PvP · Horde',1,true))
    print,GetCurrentRegionName,GetRealmName,C_GameRules.IsGameRuleActive=oldPrint,oldRegion,oldRealm,oldRule
    event('AUCTION_HOUSE_CLOSED')
    H.ReadPrices=function(id) return 18049,8902,'TSM' end
    C_Item.GetItemInfo=function(item) return 'Item #'..(H.Variant(item) or item) end
    H.RequestPeerSync=function(id) calls[#calls+1]=id end
    H.SetPeerOption('enabled',true)
    db.priceFormat='letters'
    ah:Show()
    ah.CommoditiesBuyFrame:Show()
    TSM_API.IsUIVisible=function() return true end
    event('AUCTION_HOUSE_SHOW'); flush()
    local tick=timers[#timers].run
    tooltip(ore); leave(); assert(not chart:IsShown())
    api.GetBrowseResults=function() return {{itemKey={itemID=air}}} end
    event('AUCTION_HOUSE_BROWSE_RESULTS_UPDATED')
    showing(air)
    local rows={{itemID=air,quantity=26,unitPrice=23900},{itemID=air,quantity=1,unitPrice=24000},
        {itemID=air,quantity=0,unitPrice=1},{itemID=ore,quantity=99,unitPrice=5}}
    api.GetNumCommoditySearchResults=function(id) assert(id==air); return #rows end
    api.GetCommoditySearchResultInfo=function(id,i) return rows[i] end
    event('COMMODITY_SEARCH_RESULTS_UPDATED',air)
    checkPrice()
    local market=db.markets[H.CurrentMarket()]
    local saved=market[air].data
    assert(saved:find(':23900:8902:Observed;',1,true))
    assert(#H.PeerOffer(H.CurrentMarket(),air,time())==0)
    local plot
    for _,child in ipairs(chart.children) do if rawget(child,'yTicks') then plot=child end end
    local tooltipLines={}
    local oldCursor,oldTime=GetCursorPosition,time
    plot.IsMouseOver=function() return true end
    plot.GetLeft=function() return 0 end
    plot.GetEffectiveScale=function() return 1 end
    GetCursorPosition=function() return plot:GetWidth(),0 end
    tip.AddLine=function(_,line) tooltipLines[#tooltipLines+1]=line end
    time=function() return oldTime()+1800 end
    plot.scripts.OnUpdate(plot,.2)
    local lines=table.concat(tooltipLines,'|')
    assert(lines:find('Auction house · observed 30m ago',1,true))
    assert(lines:find('TSM Market · cache read 30m ago',1,true))
    assert(lines:find('Exact cache update time unavailable.',1,true))
    GetCursorPosition,time=oldCursor,oldTime
    tip.AddLine=nil; plot.IsMouseOver=nil; plot.GetLeft=nil; plot.GetEffectiveScale=nil
    tooltip(ore); showing(ore)
    assert(text('Bag preview') and not text('AH low: '))
    tooltip(123); tooltip(ore); flush(); tick(); showing(ore)
    assert(#calls==1 and calls[1]==air and market[air].data==saved and not market[ore])
    assert(H.PeerItemVisible(air) and not H.PeerItemVisible(ore))
    api.GetNumCommoditySearchResults=function(id) return #rows end
    event('COMMODITY_SEARCH_RESULTS_ADDED',ore)
    assert(market[ore].data:find(':5:8902:Observed;',1,true))
    leave(); showing(air); checkPrice()
    tooltip(ore); tip.scripts.OnTooltipCleared(tip); flush(); showing(air)
    tooltip(ore); toggle(false); showing(air)
    tooltip(ore); leave(); showing(air)
    local prefs=H.ExportPreferences()
    toggle(true); H.ImportPreferences(prefs); assert(db.previewBags==false)
    assert(not pcall(H.ImportPreferences,prefs..':bad'))
    defaults.scripts.OnClick(); assert(box:GetChecked() and db.previewBags)
    tooltip(ore,'GetHyperlink'); leave(); showing(air)
    tooltip(ore,'GetBagItem',-1); showing(air)
    owner.forbidden=true; tooltip(ore); showing(air); owner.forbidden=false
    issecretvalue=function(v) return v==link(ore) end
    tooltip(ore); showing(air); issecretvalue=nil
    owner.TSMSetScript=function() end
    tooltip(123,'GetHyperlink'); leave(); showing(123)
    owner.TSMSetScript=false
    -- Broad browse work yields. The visible result is immediate. Newer
    -- details supersede delayed browse rows even before selection changes.
    event('AUCTION_HOUSE_BROWSE_RESULTS_ADDED',{
        {itemKey={itemID=air},minPrice=11111,totalQuantity=2},
        {itemKey={itemID=8123},minPrice=110,totalQuantity=2},
        {itemKey={itemID=8124},minPrice=222,totalQuantity=1},
        {itemKey={itemID=8125},minPrice=100,totalQuantity=0},
        {itemKey={itemID=8126,battlePetSpeciesID=4},minPrice=123,totalQuantity=2},
        {itemKey={itemID=123},minPrice=12345,totalQuantity=1},
    })
    local browse=timers[#timers]
    assert(market[123].liveLow==12345 and not market[8123])
    api.GetNumCommoditySearchResults=function(id) return #rows end
    event('COMMODITY_SEARCH_RESULTS_UPDATED',air)
    browse.run()
    assert(browse.cancelled and market[air].liveLow==23900 and market[8123].liveLow==110)
    assert(market[8124].liveLow==222 and not market[8125] and not market[8126])
    hooks.SendSearchQuery({itemID=air})
    event('COMMODITY_SEARCH_RESULTS_UPDATED',air); checkPrice()
    tooltip(ore); hooks.SendSellSearchQuery({itemID=234}); showing(ore)
    leave(); showing(234); assert(not text('AH low: '))
    hooks.SendSellSearchQuery({itemID=air})
    event('COMMODITY_SEARCH_RESULTS_UPDATED',air); checkPrice()
    rows={}; event('COMMODITY_SEARCH_RESULTS_UPDATED',air)
    assert(not text('AH low: ') and text('Saved low: |r2g 39s 0c'))
    -- Wizard Oil is grouped by unit buyout. The simulated last group gives a
    -- false low of 163 copper if divided by the number available.
    local oilKey={itemID=20750}
    local oil={{itemKey=oilKey,buyoutAmount=19000,quantity=48},
        {itemKey=oilKey,buyoutAmount=19500,quantity=116},
        {itemKey=oilKey,buyoutAmount=19700,quantity=45},
        {itemKey=oilKey,buyoutAmount=20000,quantity=122}}
    api.GetNumItemSearchResults=function() return #oil end
    api.GetItemSearchResultInfo=function(_,i) return oil[i] end
    hooks.SetItemKey(ah.ItemBuyFrame,oilKey)
    event('ITEM_SEARCH_RESULTS_UPDATED',oilKey)
    showing(20750)
    assert(chart:IsVisible() and text('AH low: |r1g 90s 0c') and text('Saved low: |r1g 90s 0c'))
    assert(market[20750].liveLow==19000 and market[20750].data:find(':19000:8902:Observed;',1,true))
    -- Non-commodity results arrive before the native selection. Ignore
    -- bid-only rows, wrong links and ambiguous/unreadable data.
    local gearKey={itemID=55123,itemLevel=20}
    local baseGear={{itemKey=gearKey,quantity=2,buyoutAmount=50000},
        {itemKey=gearKey,bidAmount=1},{buyoutAmount=2},
        {itemLink=link(123),itemKey=gearKey,buyoutAmount=3},
        {itemKey=gearKey,buyoutAmount=77}}
    api.GetNumItemSearchResults=function() return #baseGear end
    api.GetItemSearchResultInfo=function(_,i) return baseGear[i] end
    issecretvalue=function(v) return v==77 end
    event('ITEM_SEARCH_RESULTS_ADDED',gearKey)
    issecretvalue=nil
    assert(market[55123].liveLow==50000)
    hooks.SetItemKey(ah.ItemBuyFrame,gearKey)
    assert(text('AH low: |r5g 0s 0c') and text('Saved low: |r5g 0s 0c'))
    hooks.SetItemKey(ah.ItemBuyFrame,{itemID=55123,itemLevel=30})
    assert(not text('AH low: '))
    -- Native purchase, modified click while hovering, and sell-side variant.
    TSM_API.IsUIVisible=function() return false end
    hooks.SetItemIDAndPrice(ah.CommoditiesBuyFrame,air)
    tooltip(ore); showing(ore); leave(); showing(air)
    tooltip(ore); ctrl,shift,alt=true,true,false
    hooks.HandleModifiedItemClick(link(ore)); leave(); showing(ore)
    ctrl,shift=false,false
    ah.CommoditiesBuyFrame:Hide(); ah.ItemSellFrame:Show()
    local key={itemID=345,itemLevel=20,itemSuffix=-35}
    local variant='|Hitem:345::::::-35|h[Sword]|h'
    C_Item.GetItemID=function() return 345 end
    C_Item.GetItemLink=function() return variant end
    api.GetItemKeyFromItem=function() return key end
    hooks[ah.ItemSellFrame].SetItem(ah.ItemSellFrame,{IsValid=function() return true end})
    local gear={{itemLink=variant,itemKey=key,buyoutAmount=56000,quantity=2},
        {itemLink=variant,itemKey=key,bidAmount=999},
        {itemKey={itemID=345,itemLevel=20,itemSuffix=-2},buyoutAmount=2000},
        {itemKey={itemID=345,itemLevel=30,itemSuffix=-35},buyoutAmount=1000}}
    api.GetNumItemSearchResults=function() return #gear end
    api.GetItemSearchResultInfo=function(_,i) return gear[i] end
    event('ITEM_SEARCH_RESULTS_UPDATED',{itemID=345,itemLevel=0,itemSuffix=0})
    assert(text('AH low: |r5g 60s 0c'))
    assert(market['v:345:-35'].data:find(':56000::Observed;',1,true))
    assert(market['v:345:-2'].data:find(':2000::Observed;',1,true) and not market[345])
    tooltip(ore); leave(); showing('v:345:-35')
    assert(text('AH low: |r5g 60s 0c'))
    tooltip(ore); event('AUCTION_HOUSE_CLOSED'); leave()
    assert(not chart:IsShown())
    ah:Hide(); ah.ItemSellFrame:Hide()
    C_Timer.After,H.ReadPrices,C_Item.GetItemInfo=originalAfter,originalPrices,originalInfo
    H.RequestPeerSync=nil
    """)
    print("PASS: TSM and native bag previews, option, leave, re-selection, saved versus AH lows and no preview sharing")
