"""Exercise native Sell layout changes without a game client."""
from pathlib import Path


def verify_native_dock(runtime):
    lua = runtime(unpack_returned_tuples=True)
    dock = Path(__file__).resolve().parent / "GrinPrices" / "Dock.lua"
    lua.execute("""
    unpack=table.unpack or unpack
    H={AuctionatorPane=function() end}
    function InCombatLockdown() return inCombat or false end
    function issecretvalue(value) return value=='hidden' end
    """)
    lua.execute(dock.read_bytes(), "GrinPrices", lua.globals().H)
    lua.execute("""
    local methods={}
    local function frame(parent)
        return setmetatable({parent=parent,points={},writes=0},{__index=methods})
    end
    function methods:IsForbidden() return self.forbidden or false end
    function methods:IsProtected() return self.protected or false end
    function methods:IsShown() return not self.hidden end
    function methods:GetParent() return self.parent end
    function methods:SetParent(parent) self.parent=parent end
    function methods:GetFrameStrata() return 'MEDIUM' end
    function methods:SetFrameStrata() end
    function methods:GetFrameLevel() return 10 end
    function methods:SetFrameLevel() end
    function methods:GetWidth()
        assert(not self.forbidden,'inspected a forbidden frame')
        return self.width
    end
    function methods:GetHeight() return self.height end
    function methods:SetHeight(height)
        self.writes=self.writes+1
        self.height=height
    end
    function methods:GetNumPoints()
        assert(not self.forbidden,'inspected a forbidden frame')
        return #self.points
    end
    function methods:GetPoint(index)
        assert(not self.forbidden,'inspected a forbidden frame')
        return unpack(self.points[index])
    end
    function methods:ClearAllPoints()
        self.writes=self.writes+1
        self.points={}
    end
    function methods:SetPoint(point,...)
        self.writes=self.writes+1
        for i,p in ipairs(self.points) do
            if p[1]==point then self.points[i]={point,...}; return end
        end
        self.points[#self.points+1]={point,...}
    end

    UIParent=frame()
    local ah,chart=frame(UIParent),frame(UIParent)
    AuctionHouseFrame=ah
    ah.width,ah.height=800,538
    local function sellPane(name)
        local pane,list=frame(ah),frame(ah)
        pane.hidden,list.hidden=true,true
        pane.width,list.width=363,427
        list.ScrollBox=frame(list)
        list.ScrollBox.rows=0
        function list.ScrollBox:GetDataProviderSize()
            assert(not self.forbidden,'inspected a forbidden scroll box')
            return self.rows
        end
        ah[name..'SellFrame'],ah[name..'SellList']=pane,list
        return pane,list
    end
    local commodities,prices=sellPane('Commodities')
    local items,offers=sellPane('Item')
    offers.points={{'TOPLEFT',items,'TOPRIGHT',1,0},{'RIGHT',ah,'RIGHT',-5,0},{'BOTTOMLEFT',items,'BOTTOMRIGHT',1,0}}
    prices.points={{'TOPLEFT',offers,'TOPLEFT',0,0},{'BOTTOMRIGHT',offers,'BOTTOMRIGHT',0,0}}
    local function selectPane(pane)
        commodities.hidden,prices.hidden=pane~=commodities,pane~=commodities
        items.hidden,offers.hidden=pane~=items,pane~=items
    end
    local function checkPoint(target,point,relative,anchor,x,y)
        for _,p in ipairs(target.points) do
            if p[1]==point then
                assert(p[2]==relative and p[3]==anchor and p[4]==x and p[5]==y,'unexpected '..point)
                return
            end
        end
        error('missing '..point)
    end
    local function checkDock(pane,base)
        assert(H.Dock(chart) and chart.parent==pane and chart.height==(H.Expanded and 280 or 130))
        assert(chart:GetNumPoints()==2,'Sell chart needs both horizontal anchors')
        local y=base==ah and -34 or -8
        checkPoint(chart,'TOPLEFT',base,'BOTTOMLEFT',4,y)
        checkPoint(chart,'TOPRIGHT',base,'BOTTOMRIGHT',-18,y)
    end

    -- Both lists share the same geometry. Even the hidden one can retain
    -- rows from a previous selection after ClearPostItem clears its item ID.
    selectPane(commodities)
    inCombat=true
    assert(not H.PrepareSellDock(ah) and not H.Dock(chart))
    assert(offers.writes==0 and prices.writes==0)
    inCombat=false
    local function fallback(target,key,value)
        local original=target[key]
        target[key]=value
        checkDock(commodities,ah)
        assert(offers.writes==0 and prices.writes==0,'unsafe Sell resize')
        target[key]=original
    end
    for _,list in ipairs({offers,prices}) do
        fallback(list.ScrollBox,'rows',3)
        fallback(list.ScrollBox,'rows',nil)
        fallback(list.ScrollBox,'rows','hidden')
        fallback(list.ScrollBox,'GetDataProviderSize',nil)
        fallback(list.ScrollBox,'forbidden',true)
        fallback(list,'ScrollBox',nil)
        fallback(list,'forbidden',true)
        fallback(list,'protected',true)
    end
    fallback(offers.points[3],5,12)
    fallback(offers.points[1],4,'hidden')
    fallback(prices.points[2],4,-11)

    -- Count writes, not just final offsets. Restoring and reapplying the
    -- same inset can still queue a stale redraw with a nil commodity ID.
    local function checkInset()
        assert(offers.writes==1 and prices.writes==0,'Sell lists must only resize once')
        checkPoint(offers,'BOTTOMLEFT',items,'BOTTOMRIGHT',1,138)
        checkPoint(offers,'TOPLEFT',items,'TOPRIGHT',1,0)
        checkPoint(offers,'RIGHT',ah,'RIGHT',-5,0)
    end
    prices.itemID=7069
    checkDock(commodities,offers)
    checkInset()
    prices.ScrollBox.rows=7
    for _,pane in ipairs({commodities,items,commodities,items}) do
        selectPane(pane)
        prices.itemID=pane==commodities and 123 or nil
        checkDock(pane,offers)
        if pane==items then offers.ScrollBox.rows=5 end
        H.Expanded=true
        checkDock(pane,ah)
        H.Expanded=false
        checkDock(pane,offers)

        H.Detached=true
        H.RestoreDock()
        chart:SetParent(UIParent)
        chart:SetHeight(400)
        assert(H.Dock(chart) and chart.parent==UIParent and chart.height==400)
        H.Detached=false
        checkDock(pane,offers)

        ah.hidden=true
        prices.itemID=nil
        H.RestoreDock()
        assert(not H.Dock(chart))
        checkInset()
        ah.hidden=false
        checkDock(pane,offers)
        checkInset()
    end

    -- A temporary Buy list reservation must still restore independently.
    selectPane(nil)
    local buy=frame(ah)
    ah.CommoditiesBuyFrame=buy
    buy.ItemList=frame(buy)
    buy.ItemList.points={{'BOTTOMLEFT',buy,'BOTTOMLEFT',0,0}}
    assert(H.Dock(chart) and chart.parent==buy)
    checkPoint(buy.ItemList,'BOTTOMLEFT',buy,'BOTTOMLEFT',0,138)
    buy.hidden=true
    selectPane(commodities)
    checkDock(commodities,offers)
    checkPoint(buy.ItemList,'BOTTOMLEFT',buy,'BOTTOMLEFT',0,0)
    checkInset()

    -- Respect a later layout change made by a different addon.
    offers:SetPoint('BOTTOMLEFT',items,'BOTTOMRIGHT',1,0)
    prices.ScrollBox.rows,offers.ScrollBox.rows=0,0
    checkDock(commodities,ah)
    assert(offers.writes==2 and prices.writes==0)
    checkPoint(offers,'BOTTOMLEFT',items,'BOTTOMRIGHT',1,0)
    """)
    print("PASS: native Sell inset, stale and custom layout fallback, reopen, expansion, detach and pane switches")
