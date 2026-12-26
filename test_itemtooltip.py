"""Exercise the chart header's native tooltip in the offline UI harness."""


def verify_item_tooltip(lua):
    lua.execute("""
    local chart,tip,command,ah=GrinPricesFrame,GameTooltip,SlashCmdList.GRINPRICES,AuctionHouseFrame
    local icon,plot,owner,last
    for _,child in ipairs(chart.children) do
        if rawget(child,'texture') and child.scripts.OnEnter then icon=child end
        if rawget(child,'yTicks') then plot=child end
    end
    assert(icon and icon.kind=='Button' and icon.motion==true and icon.clicks and icon.scripts.OnClick)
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
    local originalInfo,originalShortcut=C_Item.GetItemInfo,GrinPricesDB.clickShortcut
    local oldShift,oldCtrl,oldAlt=shift,ctrl,alt
    local box=CreateFrame('EditBox',nil,UIParent)
    local draft='WTS  today'
    local inserts={}
    function box:Insert(link)
        inserts[#inserts+1]=link
        draft=draft:sub(1,4)..link..draft:sub(5)
    end
    local function click(expected,button)
        local count,priceReads=#inserts,reads
        icon.scripts.OnClick(icon,button or 'LeftButton')
        assert(#inserts==count+(expected and 1 or 0),'wrong number of draft insertions')
        assert(not expected or inserts[#inserts]==expected,'wrong item link')
        assert(reads==priceReads,'linking changed the selected item')
    end
    local active,locked=nil,false
    local function getActive() return active end
    ChatFrameUtil={GetActiveWindow=getActive,InsertLink=function() error('generic handler') end}
    C_ChatInfo={InChatMessagingLockdown=function() return locked end}
    GrinPricesDB.clickShortcut='Shift'
    shift,ctrl,alt=true,false,false
    local air='|cffffffff|Hitem:7069::::::::|h[Elemental Air]|h|r'
    local justice='|cff0070dd|Hitem:11815::::::::|h[Hand of Justice]|h|r'
    local sword='|cff0070dd|Hitem:345::::::-35|h[Sword]|h|r'
    local cached=air
    C_Item.GetItemInfo=function(ref)
        if ref==7069 then return 'Elemental Air',cached end
        if ref==11815 then return 'Hand of Justice',justice end
        if ref=='item:345::::::-35' then return 'Sword',sword end
        return originalInfo(ref)
    end
    chart:Hide(); tip:Hide()
    H.SetAppearance('showItemIcon',true)
    command(''); assert(not icon:IsShown())
    command('7069')
    local before=reads
    enter(); expect('GetItemByID',7069)
    click(nil) -- no open chat
    active=box; click(nil) -- chat has no focus
    box:SetFocus(); box:Hide(); click(nil); box:Show()
    box.forbidden=true; click(nil); box.forbidden=false
    locked=true; click(nil); locked=false
    shift=false; click(nil); shift=true
    ctrl=true; click(nil); ctrl=false
    alt=true; click(nil); alt=false
    click(nil,'RightButton')
    cached=nil; click(nil); cached=sword; click(nil); cached=air
    issecretvalue=function(v) return v==air end; click(nil); issecretvalue=nil
    click(air); assert(draft=='WTS '..air..' today' and box:HasFocus())
    expect('GetItemByID',7069)
    H.SetDefaultRange(7)
    assert(calls==1,'unchanged redraw rebuilt the item tooltip')
    assert(reads==before,'hover caused an extra price lookup')
    local link='|Hitem:345::::::-35|h[Sword]|h'
    command(link); expect('GetHyperlink',link)
    click(link)
    plot.scripts.OnLeave(plot); expect('GetHyperlink',link)
    leave(); assert(not tip:IsShown())
    tip.forbidden=true; enter(); assert(calls==2); tip.forbidden=false
    enter(); H.SetAppearance('showItemIcon',false)
    assert(not icon:IsShown() and not tip:IsShown())
    click(nil)
    H.SetAppearance('showItemIcon',true)
    enter(); command('999999')
    assert(not tip:IsShown() and not icon:IsShown())
    command('item:345::::::-35'); click(sword)
    command('prefix '..sword..' extra text'); click(sword)
    command('11815'); enter(); expect('GetItemByID',11815); click(justice); leave()
    command('7069')
    -- Move directly from a bag slot to the header before preview cleanup runs.
    H.SetAppearance('previewBags',true)
    owner=CreateFrame('Button',nil,UIParent)
    tip.GetProcessingTooltipInfo=function() return {getterName='GetBagItem',getterArgs={0,1}} end
    tip.GetItem=function() return 'Ore','item:248815' end
    itemPostCall(tip); tip:Show()
    assert(icon.ref=='item:248815')
    click(nil)
    enter(); expect('GetItemByID',7069)
    click(air)
    owner=UIParent; leave(); chart:Hide()
    assert(tip:IsShown() and owner==UIParent,'hid an unrelated tooltip')
    tip:Hide()
    ah:Show(); ah.ItemBuyFrame:Show(); auctionEvent(nil,'AUCTION_HOUSE_SHOW')
    C_AuctionHouse.GetItemKeyRequiredLevel=function() return 17 end
    C_AuctionHouse.GetItemKeySampleLink=function() return 'item:345' end
    hooks.SetItemKey(ah.ItemBuyFrame,{itemID=345,itemLevel=20,itemSuffix=-35})
    enter(); expect('GetItemKey',345)
    assert(last[3]==20 and last[4]==-35 and last[5]==17)
    click(nil) -- never insert a base item for a specific suffix
    C_AuctionHouse.GetItemKeySampleLink=function() return '|Hitem:345::::::-9|h[Other Sword]|h' end
    click(nil)
    C_AuctionHouse.GetItemKeySampleLink=function() return link end
    click(link) -- a sample became available since the auction selection
    hooks.SetItemKey(ah.ItemBuyFrame,{itemID=345,itemLevel=20,itemSuffix=-35})
    expect('GetHyperlink',link)
    ChatFrameUtil=nil; ChatEdit_GetActiveWindow=getActive
    click(link)
    auctionEvent(nil,'AUCTION_HOUSE_CLOSED')
    assert(not tip:IsShown() and not chart:IsVisible())
    click(nil)
    ChatEdit_GetActiveWindow,C_ChatInfo=nil,nil
    C_Item.GetItemInfo,GrinPricesDB.clickShortcut=originalInfo,originalShortcut
    shift,ctrl,alt=oldShift,oldCtrl,oldAlt
    """)
    print("PASS: chart icon tooltips, item IDs, variants, hover ownership, previews and cleanup")
    print("PASS: Shift-click inserts a single exact link in focused chat, no graph shortcut, wrong variant or late insert")
