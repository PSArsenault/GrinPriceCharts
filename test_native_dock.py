"""Exercise native Sell layout changes without a game client."""
from pathlib import Path


def verify_native_dock(runtime):
    lua = runtime(unpack_returned_tuples=True)
    dock = Path(__file__).resolve().parent / "GrinPrices" / "Dock.lua"
    lua.execute("""
    unpack=table.unpack or unpack
    H={AuctionatorPane=function() end}
    function InCombatLockdown() return false end
    """)
    lua.execute(dock.read_bytes(), "GrinPrices", lua.globals().H)
    lua.execute("""
    local methods={}
    local function frame(parent)
        return setmetatable({parent=parent,points={},writes=0},{__index=methods})
    end
    function methods:IsForbidden() return false end
    function methods:IsShown() return not self.hidden end
    function methods:GetParent() return self.parent end
    function methods:SetParent(parent) self.parent=parent end
    function methods:GetFrameStrata() return 'MEDIUM' end
    function methods:SetFrameStrata() end
    function methods:GetFrameLevel() return 10 end
    function methods:SetFrameLevel() end
    function methods:SetHeight(height)
        self.writes=self.writes+1
        self.height=height
    end
    function methods:GetNumPoints() return #self.points end
    function methods:GetPoint(index) return unpack(self.points[index]) end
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
    local function sellPane(name)
        local pane,list=frame(ah),frame(ah)
        pane.hidden=true
        ah[name..'SellFrame'],ah[name..'SellList']=pane,list
        return pane,list
    end
    local commodities,prices=sellPane('Commodities')
    local items,offers=sellPane('Item')
    offers.points={{'TOPLEFT',items,'TOPRIGHT',1,0},{'RIGHT',ah,'RIGHT',-5,0},{'BOTTOMLEFT',items,'BOTTOMRIGHT',1,0}}
    prices.points={{'TOPLEFT',offers,'TOPLEFT',0,0},{'BOTTOMRIGHT',offers,'BOTTOMRIGHT',0,0}}
    local function show(pane,list,id)
        pane.hidden=false
        list.itemID=id
        assert(H.Dock(chart) and chart.parent==pane and chart.height==130)
        assert(chart:GetNumPoints()==2,'Sell chart needs both horizontal anchors')
    end
    local function closeAndReopen(pane,list)
        -- A resize while the item is cleared can queue a redraw with a nil ID
        -- when the native list becomes visible again, even if the final
        -- anchor values look identical to the original layout.
        ah.hidden=true
        list.itemID=nil
        local writes=list.writes
        H.RestoreDock()
        assert(not H.Dock(chart))
        ah.hidden=false
        assert(list.writes==writes,'Sell list resized after itemID cleared')
        assert(prices.writes==0 and offers.writes==0,'Sell list anchors changed during docking')
        pane.hidden=true
    end
    show(commodities,prices,7069)
    closeAndReopen(commodities,prices)
    show(commodities,prices,123)
    H.Expanded=true
    assert(H.Dock(chart) and chart.height==280)
    H.Expanded=false
    assert(H.Dock(chart) and chart.height==130)
    commodities.hidden=true
    prices.itemID=nil
    show(items,offers,345)
    assert(prices.writes==0,'Switching Sell modes resized the commodity list')
    local point,relative,anchor,_,y=chart:GetPoint(1)
    assert(point=='TOPLEFT' and relative==ah and anchor=='BOTTOMLEFT' and y < -28)
    closeAndReopen(items,offers)
    """)
    print("PASS: native Sell close/reopen, expansion and item switches preserve list anchors")
