"""Exercise the chart header's native tooltip in the offline UI harness."""


def verify_item_tooltip(lua):
    lua.execute("""
    local chart,tip,command,ah=GrinPricesFrame,GameTooltip,SlashCmdList.GRINPRICES,AuctionHouseFrame
    local icon,plot,owner,last
    for _,child in ipairs(chart.children) do
        if rawget(child,'texture') and child.scripts.OnEnter then icon=child end
        if rawget(child,'yTicks') then plot=child end
    end
    assert(icon and icon.motion==true and icon.clicks==false)
    local calls,reads=0,0
    H.ReadPrices=function() reads=reads+1 end
    C_Item.GetItemIconByID=function(ref) if ref~=999999 then return 12345 end end
    function tip:GetOwner() return owner end
    function tip:IsOwned(f) return owner==f end
    function tip:SetOwner(f,anchor) assert(anchor=='ANCHOR_RIGHT'); owner=f end
    local function show(method,...)
        last={method,...}; calls=calls+1
        tip.GetProcessingTooltipInfo=function() return {getterName=method} end
        itemPostCall(tip)
        tip:Show()
    end
    function tip:SetItemByID(id) show('GetItemByID',id) end
    function tip:SetHyperlink(link) show('GetHyperlink',link) end
    function tip:SetItemKey(...) show('GetItemKey',...) end
    tip:HookScript('OnHide',function() owner=nil end)
    local function enter() assert(icon:IsVisible()); icon.scripts.OnEnter(icon) end
    local function leave() icon.scripts.OnLeave(icon) end
    local function expect(method,value)
        assert(tip:IsShown() and owner==icon and last[1]==method and last[2]==value)
    end
    chart:Hide(); tip:Hide()
    H.SetAppearance('showItemIcon',true)
    command(''); assert(not icon:IsShown())
    command('7069')
    local before=reads
    enter(); expect('GetItemByID',7069)
    H.SetDefaultRange(7)
    assert(calls==1,'unchanged redraw rebuilt the item tooltip')
    assert(reads==before,'hover caused an extra price lookup')
    local link='|Hitem:345::::::-35|h[Sword]|h'
    command(link); expect('GetHyperlink',link)
    plot.scripts.OnLeave(plot); expect('GetHyperlink',link)
    leave(); assert(not tip:IsShown())
    tip.forbidden=true; enter(); assert(calls==2); tip.forbidden=false
    enter(); H.SetAppearance('showItemIcon',false)
    assert(not icon:IsShown() and not tip:IsShown())
    H.SetAppearance('showItemIcon',true)
    enter(); command('999999')
    assert(not tip:IsShown() and not icon:IsShown())
    command('7069')
    -- Move directly from a bag slot to the header before preview cleanup runs.
    H.SetAppearance('previewBags',true)
    owner=CreateFrame('Button',nil,UIParent)
    tip.GetProcessingTooltipInfo=function() return {getterName='GetBagItem',getterArgs={0,1}} end
    tip.GetItem=function() return 'Ore','item:248815' end
    itemPostCall(tip); tip:Show()
    assert(icon.ref=='item:248815')
    enter(); expect('GetItemByID',7069)
    owner=UIParent; leave(); chart:Hide()
    assert(tip:IsShown() and owner==UIParent,'hid an unrelated tooltip')
    tip:Hide()
    ah:Show(); ah.ItemBuyFrame:Show(); auctionEvent(nil,'AUCTION_HOUSE_SHOW')
    C_AuctionHouse.GetItemKeyRequiredLevel=function() return 17 end
    C_AuctionHouse.GetItemKeySampleLink=function() return 'item:345' end
    hooks.SetItemKey(ah.ItemBuyFrame,{itemID=345,itemLevel=20,itemSuffix=-35})
    enter(); expect('GetItemKey',345)
    assert(last[3]==20 and last[4]==-35 and last[5]==17)
    C_AuctionHouse.GetItemKeySampleLink=function() return link end
    hooks.SetItemKey(ah.ItemBuyFrame,{itemID=345,itemLevel=20,itemSuffix=-35})
    expect('GetHyperlink',link)
    auctionEvent(nil,'AUCTION_HOUSE_CLOSED')
    assert(not tip:IsShown() and not chart:IsVisible())
    """)
    print("PASS: chart icon tooltips, item IDs, variants, hover ownership, previews and cleanup")
