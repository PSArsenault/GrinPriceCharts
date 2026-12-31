local _, H = ...
local frame, plot, heading, status, detail, marketLabel, itemIcon
local expandButton, detachButton, settingsButton, resizeGrip
local settingsVisible=false
local search, prompt, lookupItem, openManualItem
local selected, market, marketKey, ticker, ahOpen, suppressed
local selectedID, selectedLink, selectedKey, selectedName
local selectedViaAuctionator
-- A bag preview changes only the view. Sampling, sharing and auction results
-- always use the chosen item, even during a tooltip refresh.
local preview, listedLow
local sessionLows={}
local pending,queue,head,worker={},{},1
local standalone, previousDetached
local days, strokes, dots = 1, {}, {}
local points, chartStart, chartEnd = {}, 0, 1
local gapsBySeries = {}
local collecting, collector, nextScan = false, nil, 0
local learn=H.LearnItem
local W, HEIGHT = 300, 180
local function plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end
local function readable(value)
    return type(plain(value))=='table' and (not canaccesstable or canaccesstable(value))
end
local function itemKeyOK(key)
    return readable(key) and type(plain(key.itemID))=='number' and key.itemID>0 and
        (not issecretvalue or not (issecretvalue(key.itemSuffix) or issecretvalue(key.itemLevel)
            or issecretvalue(key.battlePetSpeciesID))) and (key.battlePetSpeciesID or 0)==0
        and type(key.itemSuffix or 0)=='number' and type(key.itemLevel or 0)=='number'
end
local function resultID(key)
    if (key.itemSuffix or 0)~=0 then return 'v:'..key.itemID..':'..key.itemSuffix end
    return key.itemID
end
local function tsmVisible()
    return TSM_API and TSM_API.IsUIVisible and TSM_API.IsUIVisible('AUCTION')
end
local function formatUnits(value)
    if not GrinPricesDB or GrinPricesDB.priceFormat~='icons' then return value end
    return (value:gsub('[gsc]',function(suffix)
        local coin=({g='Gold',s='Silver',c='Copper'})[suffix]
        return '|TInterface\\MoneyFrame\\UI-'..coin..'Icon:12:12:0:0|t'
    end))
end
local function money(n)
    if not n then return 'No data' end
    return formatUnits(string.format('%dg %ds %dc', math.floor(n/10000), math.floor(n/100)%100, n%100))
end
H.FormatMoney=money
local function scope()
    local e = Enum and Enum.GameRule
    if not (e and C_GameRules and C_GameRules.IsGameRuleActive) then return end
    local flags = {}
    for _, key in ipairs({'HardcoreRuleset','PvPRuleset','RPRuleset'}) do
        if e[key] == nil then return end
        local ok, v = pcall(C_GameRules.IsGameRuleActive, e[key])
        if not ok then return end
        v = plain(v)
        if type(v) ~= 'boolean' then return end
        flags[key] = v
    end
    local rule = flags.HardcoreRuleset and 'Hardcore' or
        (flags.RPRuleset and (flags.PvPRuleset and 'RP PvP' or 'RP') or (flags.PvPRuleset and 'PvP' or 'Normal'))
    local faction, realm = plain(UnitFactionGroup('player')), plain(GetRealmName())
    local region = GetCurrentRegion and plain(GetCurrentRegion())
    if (faction~='Horde' and faction~='Alliance') or type(realm)~='string'
        or type(region)~='number' or region<=0 then return end
    return table.concat({region, realm, rule, faction}, ' / ')
end
H.CurrentMarket=scope
local function marketName(key)
    if not key then return 'unavailable' end
    local region,rule,faction=key:match('^(%d+) / .- / (.-) / (.+)$')
    if not region then return key end
    return (GetCurrentRegionName and plain(GetCurrentRegionName()) or region)..' · '..rule..' · '..faction
end
local function resolveMarket()
    local active=scope()
    if active~=marketKey then
        sessionLows,listedLow,pending,queue,head={},nil,{},{},1
        marketKey=active
    end
    if not marketKey then market = nil; return end
    local db = GrinPricesDB.markets
    db[marketKey] = db[marketKey] or {}
    market = db[marketKey]
end
local function label(parent, size, x, y, text)
    local fs = parent:CreateFontString(nil, 'OVERLAY', size or 'GameFontHighlightSmall')
    fs:SetPoint('TOPLEFT', x, y); fs:SetText(text or '')
    return fs
end
-- Peer rows exist only in the view. Always rebuild it from the two stores so
-- a new local reading or a cleared cache immediately takes effect.
local function graphPoints(now,variant,item)
    local history=market and market[item]
    local rows,_,high=H.Range(history,now,days,variant and 'Observed' or 'TSM')
    if not variant and market and H.PeerOption('enabled') then
        local gaps=H.PeerGaps(marketKey,item,now,days)
        if #gaps>0 then
            for _,p in ipairs(gaps) do
                if not history or not history.liveAt or history.liveAt<now-days*H.DAY or p.t<history.liveAt then
                    rows[#rows+1]=p
                    high=math.max(high,p.low or 0,p.value or 0)
                end
            end
            table.sort(rows,function(a,b) return a.t<b.t end)
        end
    end
    return rows,high
end
local function sourceLabel(p)
    if p.source=='TSMAlt' then return 'TSM (background)' end
    if p.source=='Observed' then return p.low and 'Auction house' or 'TSM Market' end
    return p.source or 'Unknown'
end
local function ageLabel(stamp)
    local seconds=math.max(0,time()-stamp)
    if seconds<60 then return seconds..'s ago' end
    if seconds<3600 then return math.floor(seconds/60)..'m ago' end
    if seconds<H.DAY then return math.floor(seconds/3600)..'h '..(math.floor(seconds/60)%60)..'m ago' end
    return math.floor(seconds/H.DAY)..'d '..(math.floor(seconds/3600)%24)..'h ago'
end
local function seriesInfo(p,low)
    local direct=low and p.source=='Observed'
    local name=low and sourceLabel(p) or (p.source=='TSMAlt' and 'TSM Market (background)' or 'TSM Market')
    local kind=direct and 'observed' or 'cache read'
    if p.origin~='L' then kind='recorded' end
    return name..' · '..kind..' '..ageLabel(p.t)
end
local function ownsTooltip(owner)
    return plain(GameTooltip:IsForbidden())==false and plain(GameTooltip:IsOwned(owner))
end
local function hideTooltip(owner)
    if ownsTooltip(owner) then GameTooltip:Hide() end
end
local function showIconTooltip(icon)
    if not selectedID or preview or not icon:IsVisible() or plain(GameTooltip:IsForbidden())~=false then return end
    local key=selectedKey
    GameTooltip:SetOwner(icon,'ANCHOR_RIGHT')
    -- Some auction rows supply a base link alongside a more specific suffix.
    if selectedLink and H.Variant(selectedLink)==selected then
        GameTooltip:SetHyperlink(selectedLink)
    elseif key and ((key.itemSuffix or 0)~=0 or (key.itemLevel or 0)~=0) then
        local required=C_AuctionHouse.GetItemKeyRequiredLevel and plain(C_AuctionHouse.GetItemKeyRequiredLevel(key))
        GameTooltip:SetItemKey(selectedID,key.itemLevel or 0,key.itemSuffix or 0,required)
    else
        GameTooltip:SetItemByID(selectedID)
    end
end
-- Only insert a complete link for the item on the chart. A search string
-- can contain extra text and an AH sample can describe just the base item.
local function chartLink(ref)
    ref=plain(ref)
    if type(ref)=='string' then
        if H.Variant(ref)~=selected then return end
        local full=ref:match('|c%x%x%x%x%x%x%x%x|Hitem:[^|%c]+|h%[[^|%c]+%]|h|r')
            or ref:match('|cn[%w_]+:|Hitem:[^|%c]+|h%[[^|%c]+%]|h|r')
            or ref:match('|Hitem:[^|%c]+|h%[[^|%c]+%]|h')
        if full and H.Variant(full)==selected then return full end
        ref=ref:match('^(item:[%d:%-]+)$')
    end
    if not ref or not (C_Item and C_Item.GetItemInfo) then return end
    local _,link=C_Item.GetItemInfo(ref)
    link=plain(link)
    if type(link)=='string' and link:find('|Hitem:',1,true) and H.Variant(link)==selected then return link end
end
local function linkIconToChat(icon,button)
    if button~='LeftButton' or not IsShiftKeyDown() or IsControlKeyDown() or IsAltKeyDown()
        or not icon:IsVisible() or preview or not selectedID or icon.item~=selected then return end
    if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and plain(C_ChatInfo.InChatMessagingLockdown())~=false then return end
    local getChat=(ChatFrameUtil and ChatFrameUtil.GetActiveWindow) or ChatEdit_GetActiveWindow
    local box=getChat and plain(getChat())
    if not box or plain(box:IsForbidden())~=false or not plain(box:IsVisible()) or not plain(box:HasFocus()) then return end
    local key=selectedKey
    if key and (not itemKeyOK(key) or key.itemID~=selectedID
        or ((key.itemSuffix or 0)~=0 and resultID(key)~=selected)) then return end
    local link=chartLink(selectedLink)
    local specific=key and ((key.itemSuffix or 0)~=0 or (key.itemLevel or 0)~=0)
    if not link and specific and C_AuctionHouse and C_AuctionHouse.GetItemKeySampleLink then
        link=chartLink(C_AuctionHouse.GetItemKeySampleLink(key))
    end
    if not link and not specific and selected==selectedID then link=chartLink(selectedID) end
    -- General modified-click handlers can start an AH search or reopen the
    -- chart. Write to this focused draft only, never on a later callback.
    if link then
        box:Insert(link)
    elseif UIErrorsFrame then
        UIErrorsFrame:AddMessage('Item link unavailable. Try Shift-clicking again in a moment.',1,.82,0)
    end
end
local function draw()
    if not frame then return end
    resolveMarket()
    gapsBySeries.low,gapsBySeries.value=nil,nil
    local item=preview and preview.key or selected
    if not item then
        points={}
        hideTooltip(plot)
        plot:Hide(); itemIcon:Hide(); heading:SetText(''); detail:SetText('')
        marketLabel:SetText(marketName(marketKey))
        prompt:SetText(GrinPricesDB.previewBags==false and 'Search for an item' or 'Search for an item or hover over your bags')
        prompt:Show()
        status:SetText(GrinPricesDB.smartSearch==false and 'Enter a full name, link or item ID.' or 'Try “Heav tho ore” for Heavy Thorium Ore.')
        return
    end
    prompt:Hide(); plot:Show()
    local now = time()
    local variant=type(item)=='string'
    local itemRef=preview and preview.link or selectedLink or (selectedKey and selectedKey.itemID) or selected
    local name = C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(itemRef)
    heading:SetText(name or (not preview and selectedName) or tostring(item))
    local icon
    if GrinPricesDB.showItemIcon and C_Item and C_Item.GetItemIconByID then
        icon=C_Item.GetItemIconByID(itemRef)
    end
    local level=selectedKey and selectedKey.itemLevel or 0
    local changed=itemIcon.ref~=itemRef or itemIcon.item~=item or itemIcon.itemLevel~=level
    itemIcon.ref,itemIcon.item,itemIcon.itemLevel=itemRef,item,level
    itemIcon.texture:SetTexture(icon); itemIcon:SetShown(icon~=nil)
    if icon and changed and ownsTooltip(itemIcon) then showIconTooltip(itemIcon) end
    heading:ClearAllPoints(); heading:SetPoint('TOPLEFT',icon and 150 or 130,-8)
    heading:SetWidth(math.max(30,frame:GetWidth()-(icon and 310 or 290)))
    local prefix=preview and 'Bag preview · ' or ''
    marketLabel:SetText(prefix..(variant and 'Variant listings' or 'Base-item prices'))
    for _, line in ipairs(strokes) do line:Hide() end
    for _, dot in ipairs(dots) do dot:Hide() end
    local hi
    points,hi=graphPoints(now,variant,item)
    chartStart, chartEnd = now - days*H.DAY, now
    W=math.max(50,plot:GetWidth()); HEIGHT=math.max(20,plot:GetHeight())
    local floorValue,ceilValue=0,H.AxisMaximum(hi)
    local yCount=HEIGHT<100 and 3 or 5
    for i,tick in ipairs(plot.yTicks) do
        tick.text:Hide(); tick.line:Hide()
        if i<=yCount then
            local fraction=(i-1)/(yCount-1)
            local value=ceilValue*fraction
            local caption=value==0 and '0g' or (value>=10000 and string.format('%.2fg',value/10000) or (value>=100 and string.format('%.1fs',value/100) or string.format('%.0fc',value)))
            tick.text:SetText(formatUnits(caption)); tick.text:ClearAllPoints()
            tick.text:SetPoint('RIGHT',plot,'BOTTOMLEFT',-7,fraction*HEIGHT); tick.text:Show()
            tick.line:SetStartPoint('BOTTOMLEFT',plot,0,fraction*HEIGHT)
            tick.line:SetEndPoint('BOTTOMLEFT',plot,W,fraction*HEIGHT); tick.line:Show()
        end
    end
    local xCount=W<450 and 3 or 5
    for i,tick in ipairs(plot.xTicks) do
        tick:Hide()
        if i<=xCount then
            local fraction=(i-1)/(xCount-1)
            tick:SetText(date(days==1 and '%H:%M' or '%b %d',chartStart+(chartEnd-chartStart)*fraction))
            tick:ClearAllPoints()
            tick:SetPoint(i==1 and 'TOPLEFT' or (i==xCount and 'TOPRIGHT' or 'TOP'),plot,'BOTTOMLEFT',fraction*W,-5)
            tick:Show()
        end
    end
    detail:SetText('Hover for details')
    local listing=not preview and listedLow and ('|cff8beba6AH low: |r'..money(listedLow)..'   ') or ''
    if #points == 0 then
        hideTooltip(plot)
        local history=market and market[item]
        local note=history and 'No saved prices in this range.' or (variant and 'No saved prices for this variant yet.' or 'No saved prices yet.')
        if history and history.liveLow and history.liveAt and now-history.liveAt<90*H.DAY then
            note='Last AH low: '..money(history.liveLow)..' · '..ageLabel(history.liveAt)..' (outside range)'
        end
        status:SetText(listing..note)
        return
    end
    local lastLow,lastValue
    for i=#points,1,-1 do
        local p=points[i]
        if not lastLow and p.low then lastLow=p end
        if not lastValue and p.value then lastValue=p end
        if lastLow and lastValue then break end
    end
    local latest=lastLow or lastValue
    marketLabel:SetText((preview and 'Bag preview' or sourceLabel(latest))..' · '..H.OriginLabel(latest))
    local summary=listing..'|cff66ccffSaved low: |r'..money(lastLow and lastLow.low)
    local marketText=lastValue and '   |cffffcc55Market:|r '..money(lastValue.value) or ''
    status:SetText(summary..marketText)
    if status:IsTruncated() and listing~='' and lastLow and listedLow==lastLow.low then
        status:SetText(listing..marketText)
    end
    if status:IsTruncated() then status:SetText(summary) end
    local lineN, dotN = 0, 0
    local function marker(series,x,y,size,alpha)
        dotN=dotN+1
        local dot=dots[dotN] or plot:CreateTexture(nil,'OVERLAY')
        dots[dotN]=dot
        dot:SetColorTexture(series[2],series[3],series[4],alpha)
        dot:SetSize(size,size)
        dot:ClearAllPoints(); dot:SetPoint('CENTER',plot,'BOTTOMLEFT',x,y); dot:Show()
    end
    local function stroke(series,x1,y1,x2,y2,alpha)
        lineN=lineN+1
        local line=strokes[lineN] or plot:CreateLine(nil,'ARTWORK')
        strokes[lineN]=line
        line:SetThickness(2); line:SetColorTexture(series[2],series[3],series[4],alpha)
        line:SetStartPoint('BOTTOMLEFT',plot,x1,y1)
        line:SetEndPoint('BOTTOMLEFT',plot,x2,y2); line:Show()
    end
    for _, series in ipairs({{'low', .4,.8,1}, {'value',1,.8,.33}}) do
        local key=series[1]
        local samples={}
        for _,p in ipairs(points) do
            if p[key] then samples[#samples+1]=p end
        end
        local visible,gaps=H.Thin(samples,180)
        if #samples>0 then gapsBySeries[key]=gaps end
        local previous,px,py,prevProvider
        local gapIndex=1
        for _, p in ipairs(visible) do
            local x=(p.t-chartStart)/(chartEnd-chartStart)*W
            local y=(p[key]-floorValue)/(ceilValue-floorValue)*HEIGHT
            local peer=p.origin=='P'
            local provider=p.source=='TSMAlt' and 'TSM' or p.source
            marker(series,x,y,peer and 4 or 3,peer and .6 or 1)
            local gap=gaps[gapIndex]
            if previous and gap and gap.finish==p.t then
                -- Spend strokes by screen width, never by missing sample count.
                -- Peer endpoints keep their dim markers on either side of a gap.
                local dx,dy=x-px,y-py
                local count=math.max(2,math.floor(dx/11+.5))
                for i=0,count-1 do
                    local a,b=i/(count-.4),(i+.6)/(count-.4)
                    stroke(series,px+dx*a,py+dy*a,px+dx*b,py+dy*b,.45)
                end
                gapIndex=gapIndex+1
            elseif previous and (key=='value' or prevProvider==provider or prevProvider=='Observed' or provider=='Observed') then
                if peer or previous.origin=='P' then
                    local steps=math.floor((x-px)/6)
                    for i=1,steps-1 do
                        local f=i/steps
                        marker(series,px+(x-px)*f,py+(y-py)*f,2,.55)
                    end
                else
                    stroke(series,px,py,x,y,1)
                end
            end
            previous,px,py,prevProvider=p,x,y,provider
        end
    end
    if #points == 1 then detail:SetText('1 point; waiting for next sample') end
end
function H.PeerItemVisible(id)
    return selected==id and frame and frame:IsVisible() and not suppressed
end
function H.PeerUpdated(id)
    if H.PeerItemVisible(id) and marketKey==scope() then draw() end
end
function H.PeerOptionsChanged()
    if H.ResetPeerSync then H.ResetPeerSync() end
    if frame and frame:IsVisible() then draw() end
end
local function saveListing(destination,id,at,low)
    pending[id]=nil
    if type(id)=='number' and H.CacheMatches(marketKey) then
        H.SamplePrices(destination,id,at,low)
    else
        H.Record(destination,id,at,low,nil,'Observed')
    end
end
local function flushListing(id)
    local row=pending[id]
    if row then
        pending[id]=nil
        if row.market~=market then return end
        local item=row.market[id]
        if not item or not item.last or item.last<=row.at then saveListing(row.market,id,row.at,row.low) end
    end
end
local function sample()
    if not selected then return end
    resolveMarket()
    flushListing(selected)
    if market and H.CacheMatches(marketKey) and type(selected)=='number' then
        H.SamplePrices(market,selected,time(),nil,ahOpen and listedLow)
    end
    draw()
end
local function restartCollection()
    if collector then collector:Cancel() end
    collecting,collector,nextScan=false,nil,0
end
-- Both markets share the original time and work budgets. A background
-- sample uses one slot and never changes the selected market or graph.
local function collect()
    if collecting or time()<nextScan then return end
    resolveMarket()
    if not market or not H.CacheMatches(marketKey) or not (H.ProviderAvailable('TSM') or H.ProviderAvailable('Auctionator')) then return end
    collecting=true
    local destination, index, count = market, 1, 0
    local active,alternate=marketKey,H.AlternateMarket(marketKey)
    local extraCount,extraID=0,nil
    collector=C_Timer.NewTicker(.1,function()
        if InCombatLockdown() then return end
        if scope()~=active or GrinPricesDB.markets[active]~=destination then
            restartCollection()
            resolveMarket()
            if frame and frame:IsShown() then draw() end
            return
        end
        if alternate and alternate~=H.AlternateMarket(active) then alternate,extraID=nil,nil end
        local started=debugprofilestop()
        for _=1,10 do
            local id=extraID or H.Catalog[index]
            if extraID then
                if H.SampleAlternate(alternate,id,time()) then extraCount=extraCount+1 end
                extraID=nil
            elseif not id then
                restartCollection()
                nextScan=time()+H.Interval()
                GrinPricesDB.lastScan={market=active,at=time(),priced=count,total=#H.Catalog,
                    alternate=alternate,alternatePriced=alternate and extraCount or nil}
                if H.RefreshCollection then H.RefreshCollection() end
                if frame and frame:IsShown() then draw() end
                return
            else
                flushListing(id)
                if H.SamplePrices(destination,id,time(),nil,ahOpen and selected==id and listedLow) then count=count+1
                elseif destination[id] and destination[id].last<time()-90*H.DAY then destination[id]=nil end
                if alternate then extraID=id end
                index=index+1
            end
            if debugprofilestop()-started>=2 then break end
        end
    end)
end
local function button(parent, text, width, x, y, action)
    local b = CreateFrame('Button',nil,parent,'UIPanelButtonTemplate')
    b:SetSize(width,22); b:SetPoint('TOPLEFT',x,y); b:SetText(text); b:SetScript('OnClick',action)
    return b
end
local function saveWindow()
    local p,_,rp,x,y=frame:GetPoint(1)
    GrinPricesDB.window={point=p,relative=rp,x=x,y=y,width=frame:GetWidth(),height=frame:GetHeight()}
end
local nameLookup
local function cancelNameLookup()
    if nameLookup then nameLookup:Cancel(); nameLookup=nil end
end
local function openSettings()
    cancelNameLookup()
    if search then search:Blur() end
    if H.OpenSettings then H.OpenSettings() end
end
-- A floating graph normally sits above WoW's HIGH settings panel. Keep the
-- current chart open behind it, including while the player changes categories.
local function floatLayer()
    frame:SetFrameStrata(settingsVisible and 'MEDIUM' or 'DIALOG')
end
function H.SetSettingsVisible(visible)
    if settingsVisible==visible then return end
    settingsVisible=visible
    if frame and H.Detached then floatLayer() end
end
local minFloatWidth,minFloatHeight=440,225
local function searchLayout(show)
    if show and not search then
        search=H.CreateItemSearch(frame,lookupItem,openManualItem,cancelNameLookup)
    end
    if search then
        if not show then cancelNameLookup(); search:Reset() end
        search:SetShown(show)
    end
    frame:SetResizeBounds(show and minFloatWidth or 320,show and minFloatHeight or 130,1600,850)
    plot:SetPoint('TOPLEFT',70,show and -84 or -48)
end
local function floatWindow()
    H.RestoreDock()
    frame:SetParent(UIParent); frame:ClearAllPoints(); floatLayer()
    searchLayout(true)
    local w=GrinPricesDB.window
    frame:SetPoint(w and w.point or 'CENTER',UIParent,w and w.relative or 'CENTER',w and w.x or 0,w and w.y or 0)
    frame:SetSize(math.max(minFloatWidth,w and w.width or 760),math.max(minFloatHeight,w and w.height or 300))
end
local function toggleDetach()
    H.Detached=not H.Detached
    if H.Detached then
        floatWindow()
    else
        saveWindow(); searchLayout(false)
        if not selected or not H.Dock(frame) then frame:Hide() end
    end
    detachButton:SetText(H.Detached and 'Dock' or 'Detach')
    resizeGrip:SetShown(H.Detached); draw()
end
local function resetSelection()
    selected,selectedLink,selectedKey,selectedName,selectedViaAuctionator=nil,nil,nil,nil,nil
    preview,listedLow,selectedID=nil,nil,nil
end
local function clearPreview()
    if not preview then return end
    preview=nil
    if search then search:Preview(false) end
    if frame and frame:IsVisible() and not suppressed then draw() end
end
local function checkPreview()
    if preview and (plain(GameTooltip:IsForbidden())~=false or not plain(GameTooltip:IsVisible())
        or plain(GameTooltip:GetOwner())~=preview.owner or plain(preview.owner:IsForbidden())~=false
        or not plain(preview.owner:IsMouseOver())) then clearPreview() end
end
-- Leave a little space to target a real endpoint, even in a narrow 90-day view.
local function gapAt(gaps,stamp)
    if not gaps then return end
    for _,gap in ipairs(gaps) do
        if stamp<=gap.start then return end
        if stamp<gap.finish then
            local margin=math.min(2*(chartEnd-chartStart)/W,(gap.finish-gap.start)*.2)
            if stamp>gap.start+margin and stamp<gap.finish-margin then return gap end
            return
        end
    end
end
local function gapText(label,daysMissing)
    return 'No '..label..' recorded for '..daysMissing..(daysMissing==1 and ' day.' or ' days.')
end
local function create()
    if frame then return end
    frame = CreateFrame('Frame','GrinPricesFrame',UIParent,'BackdropTemplate')
    frame:SetSize(680,130); frame:SetFrameStrata('DIALOG'); frame:SetClampedToScreen(true)
    frame:SetBackdrop({bgFile='Interface\\DialogFrame\\UI-DialogBox-Background',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',tile=true,tileSize=16,edgeSize=16,insets={left=4,right=4,top=4,bottom=4}})
    frame:SetBackdropBorderColor(.65,.5,.2,1); frame:EnableMouse(true)
    frame:SetMovable(true); frame:SetResizable(true); frame:SetResizeBounds(320,130,1600,850)
    frame:RegisterForDrag('LeftButton')
    frame:SetScript('OnDragStart',function(self) if H.Detached then self:StartMoving() end end)
    frame:SetScript('OnDragStop',function(self) self:StopMovingOrSizing(); if H.Detached then saveWindow() end end)
    frame:SetScript('OnSizeChanged',function(self)
        if heading then heading:SetWidth(math.max(30,self:GetWidth()-290)) end
        if marketLabel then marketLabel:SetWidth(math.max(80,math.min(230,self:GetWidth()-180))) end
        if detail then detail:SetShown(self:GetWidth()>=650) end
        if status then status:SetWidth(math.max(100,self:GetWidth()-25)) end
        if plot then draw() end
    end)
    label(frame,'GameFontNormal',10,-8,'GrinPriceCharts')
    local close = CreateFrame('Button',nil,frame,'UIPanelCloseButton'); close:SetPoint('TOPRIGHT',-3,-3)
    close:SetScript('OnClick',function() if H.Detached then saveWindow() end; suppressed=true; frame:Hide(); H.RestoreDock() end)
    heading=label(frame,'GameFontHighlight',130,-8); heading:SetWidth(190); heading:SetJustifyH('LEFT')
    itemIcon=CreateFrame('Button',nil,frame); itemIcon:SetSize(16,16)
    itemIcon:SetPoint('TOPLEFT',130,-6); itemIcon:Hide()
    itemIcon.texture=itemIcon:CreateTexture(nil,'ARTWORK'); itemIcon.texture:SetAllPoints()
    itemIcon:SetMouseMotionEnabled(true); itemIcon:SetMouseClickEnabled(true)
    itemIcon:RegisterForClicks('LeftButtonUp')
    itemIcon:SetScript('OnClick',linkIconToChat)
    itemIcon:SetScript('OnEnter',function(self)
        -- The bag tooltip can linger one frame after the pointer leaves a slot.
        clearPreview()
        showIconTooltip(self)
    end)
    itemIcon:SetScript('OnLeave',hideTooltip)
    itemIcon:SetScript('OnHide',hideTooltip)
    marketLabel=label(frame,nil,10,-27); marketLabel:SetWidth(230); marketLabel:SetJustifyH('LEFT')
    for i, d in ipairs({1,7,30,90}) do
        local b=button(frame,d==1 and '24h' or d..'d',30,0,0,function() days=d; draw() end)
        b:ClearAllPoints(); b:SetPoint('TOPRIGHT',-28-(4-i)*32,-4)
    end
    plot=CreateFrame('Frame',nil,frame); plot:SetPoint('TOPLEFT',70,-48); plot:SetPoint('BOTTOMRIGHT',-14,43); plot:EnableMouse(true)
    local bg=plot:CreateTexture(nil,'BACKGROUND'); bg:SetAllPoints(); bg:SetColorTexture(.02,.02,.02,.8)
    plot.yTicks={}; plot.xTicks={}
    for i=1,5 do
        local text=label(plot,nil,0,0); text:SetWidth(58); text:SetJustifyH('RIGHT')
        local line=plot:CreateLine(nil,'BORDER'); line:SetThickness(1); line:SetColorTexture(.6,.6,.6,.2)
        plot.yTicks[i]={text=text,line=line}
        plot.xTicks[i]=label(plot,nil,0,0)
    end
    status=label(frame,nil,10,0); status:ClearAllPoints(); status:SetPoint('BOTTOMLEFT',10,8); status:SetJustifyH('LEFT')
    status:SetWordWrap(false)
    prompt=frame:CreateFontString(nil,'OVERLAY','GameFontNormal')
    prompt:SetPoint('CENTER',0,-20); prompt:Hide()
    detail=label(frame,nil,260,-27); detail:SetWidth(130)
    expandButton=button(frame,'Expand',65,0,0,function()
        H.Expanded=not H.Expanded
        expandButton:SetText(H.Expanded and 'Collapse' or 'Expand')
        if H.Detached then
            local left,top=frame:GetLeft(),frame:GetTop()
            frame:ClearAllPoints(); frame:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',left,top)
            frame:SetHeight(H.Expanded and 360 or minFloatHeight); saveWindow()
        else H.Dock(frame) end
        draw()
    end)
    expandButton:ClearAllPoints(); expandButton:SetPoint('TOPRIGHT',-98,-25)
    detachButton=button(frame,'Detach',65,0,0,toggleDetach)
    detachButton:ClearAllPoints(); detachButton:SetPoint('TOPRIGHT',-28,-25)
    settingsButton=button(frame,'Settings',78,0,0,openSettings)
    settingsButton:ClearAllPoints(); settingsButton:SetPoint('TOPRIGHT',-28,-25); settingsButton:Hide()
    resizeGrip=CreateFrame('Button',nil,frame)
    resizeGrip:SetSize(18,18); resizeGrip:SetPoint('BOTTOMRIGHT',-2,2)
    resizeGrip:SetNormalTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up')
    resizeGrip:SetHighlightTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight')
    resizeGrip:SetScript('OnMouseDown',function() if H.Detached then frame:StartSizing('BOTTOMRIGHT') end end)
    resizeGrip:SetScript('OnMouseUp',function() frame:StopMovingOrSizing(); saveWindow(); draw() end)
    resizeGrip:Hide()
    local elapsedPreview,elapsedTip=0,0
    plot:SetScript('OnUpdate',function(self,elapsed)
        -- A bag addon can leave its tooltip visible after the cursor moves.
        -- Standalone graphs have no auction refresh timer to catch that.
        if standalone and preview then
            elapsedPreview=elapsedPreview+elapsed
            if elapsedPreview>=.12 then elapsedPreview=0; checkPreview() end
        end
        if not self:IsMouseOver() or #points==0 or plain(GameTooltip:IsForbidden())~=false then return end
        elapsedTip=elapsedTip+elapsed
        if elapsedTip<.04 then return end
        elapsedTip=0
        local x=GetCursorPosition(); local position=(x/self:GetEffectiveScale()-self:GetLeft())/W
        local stamp=chartStart+position*(chartEnd-chartStart)
        local lowGap=gapAt(gapsBySeries.low,stamp)
        local valueGap=gapAt(gapsBySeries.value,stamp)
        local gap=lowGap or valueGap
        GameTooltip:SetOwner(self,'ANCHOR_TOPLEFT')
        if gap and (not gapsBySeries.low or not gapsBySeries.value or
            (lowGap and valueGap and lowGap.start==valueGap.start and lowGap.finish==valueGap.finish)) then
            GameTooltip:AddLine(gapText('price data',gap.days))
            GameTooltip:AddLine(marketName(marketKey),.8,.8,.8)
            GameTooltip:Show()
            return
        end
        local index,distance=1,math.huge
        for i,p in ipairs(points) do
            local delta=math.abs(p.t-stamp)
            if delta>distance then break end
            index,distance=i,delta
        end
        local nearest=points[index]
        -- A market-only update can sit on the same screen pixel as the
        -- last buyout. Keep that low's own age and origin in the tooltip.
        local quote=nearest
        if not lowGap and not nearest.low and nearest.origin=='L' and nearest.source~='Observed' then
            for i=index-1,1,-1 do
                if points[i].low then
                    if points[i].origin=='L' then quote=points[i] end
                    break
                end
            end
        end
        local hasLow=quote.low and not lowGap
        local hasMarket=nearest.value and not valueGap
        if hasLow or hasMarket then GameTooltip:AddLine(date('%b %d %H:%M',nearest.t)) end
        GameTooltip:AddLine(marketName(marketKey),.8,.8,.8)
        if lowGap then
            GameTooltip:AddLine(gapText('saved low',lowGap.days),.4,.8,1)
        elseif hasLow then
            GameTooltip:AddLine('Saved low: '..money(quote.low),.4,.8,1)
            GameTooltip:AddLine(seriesInfo(quote,true),.8,.8,.8)
        end
        if valueGap then
            GameTooltip:AddLine(gapText('market value',valueGap.days),1,.8,.33)
        elseif hasMarket then
            GameTooltip:AddLine('Market value: '..money(nearest.value),1,.8,.33)
            GameTooltip:AddLine(seriesInfo(nearest,false),.8,.8,.8)
        end
        if hasLow or hasMarket then
            GameTooltip:AddLine(H.OriginLabel(nearest),.8,.8,.8)
            if nearest.origin=='L' and (nearest.source~='Observed' or hasMarket) then
                GameTooltip:AddLine('Exact cache update time unavailable.',.75,.75,.75)
            end
            if nearest.origin=='P' then GameTooltip:AddLine('Source reported by a peer.',.75,.75,.75) end
        end
        GameTooltip:Show()
    end)
    plot:SetScript('OnLeave',hideTooltip)
    frame:SetScript('OnHide',function()
        preview=nil
        cancelNameLookup()
        if search then search:Reset() end
        if standalone then resetSelection() end
        hideTooltip(plot)
        hideTooltip(itemIcon)
    end)
    table.insert(UISpecialFrames,'GrinPricesFrame')
end
local function showStandalone()
    if not standalone then
        previousDetached=H.Detached; standalone=true; H.Detached=true
        floatWindow()
    end
    expandButton:Hide(); detachButton:Hide(); settingsButton:Show(); resizeGrip:Show()
end
local function openGraph(query,matches)
    cancelNameLookup()
    suppressed=false; preview=nil
    create()
    if not ahOpen then showStandalone()
    elseif not H.Detached then toggleDetach() end
    resolveMarket()
    frame:Show(); draw()
    search:Focus(query,matches)
end
local function selectItem(id,link,key,manual,displayName,viaAuctionator)
    id=plain(id)
    if (key and not itemKeyOK(key)) or not learn(id) then return end
    link=plain(link)
    cancelNameLookup()
    local previous,previousKey=selected,selectedKey
    selectedID=id
    selected=selectedID
    selectedLink,selectedKey,selectedName=link,key,displayName
    selectedViaAuctionator=viaAuctionator
    if link then selected=H.Variant(link) or selected end
    if type(selected)=='number' and key and key.itemSuffix and key.itemSuffix~=0 then
        selected='v:'..selected..':'..key.itemSuffix
    end
    if selected~=previous or (key and key.itemLevel or 0)~=(previousKey and previousKey.itemLevel or 0) then
        local row=ahOpen and sessionLows[selected]
        local level=key and key.itemLevel or 0
        listedLow=row and time()-row.at<=15 and (not row.level or level==0 or row.level==level) and row.low or nil
    end
    if manual then preview=nil end
    create()
    if manual and not ahOpen then showStandalone() end
    if manual and search then search:Reset() end
    if not suppressed then
        if not H.Dock(frame) then
            if viaAuctionator then frame:Hide(); return end
            frame:SetParent(UIParent); frame:ClearAllPoints(); frame:SetSize(680,130); frame:SetPoint('CENTER')
        end
        frame:Show()
    end
    sample()
    if type(selected)=='number' and H.PeerOption('enabled') and H.PeerItemVisible(selected) then
        H.RequestPeerSync(selected)
    end
end
local function selectKey(key)
    if not itemKeyOK(key) then return end
    local link
    if key.itemSuffix and key.itemSuffix~=0 and C_AuctionHouse.GetItemKeySampleLink then link=plain(C_AuctionHouse.GetItemKeySampleLink(key)) end
    selectItem(key.itemID,link,key)
end
local function tooltipEnded()
    -- ClearLines also fires before the same tooltip is rebuilt. Give the
    -- replacement item one frame to take over, without restoring a stale chart.
    local old=preview
    if not old or old.ending then return end
    old.ending=true
    C_Timer.After(0,function() if preview==old then clearPreview() end end)
end
local function itemTooltip(tip)
    if not (ahOpen or standalone) or suppressed or tip~=GameTooltip or InCombatLockdown()
        or plain(tip:IsForbidden())~=false then return end
    local info=tip.GetProcessingTooltipInfo and tip:GetProcessingTooltipInfo()
    if not readable(info) or plain(info.append) then return end
    local owner=plain(tip:GetOwner())
    if not owner or owner==itemIcon or plain(owner:IsForbidden())~=false then return end
    local getter=plain(info.getterName)
    if getter=='GetBagItem' or getter=='GetContainerItem' then
        if GrinPricesDB.previewBags==false or not frame or not frame:IsVisible() then return end
        local args=info.getterArgs
        if not readable(args) then return end
        local bag,slot=plain(args[1]),plain(args[2])
        if type(bag)~='number' or bag<BACKPACK_CONTAINER or bag>NUM_TOTAL_EQUIPPED_BAG_SLOTS
            or type(slot)~='number' or slot<1 then return end
        local _,link=tip:GetItem()
        local key=H.Variant(plain(link))
        if not key or key==selected then clearPreview(); return end
        local changed=not preview or preview.key~=key
        preview={key=key,link=link,owner=owner}
        if changed then
            if search then search:Preview(true) end
            draw()
        end
    elseif ahOpen and getter=='GetHyperlink' and owner.TSMSetScript and tsmVisible() then
        -- TSM rows use their own widget as the hyperlink owner. Comparison,
        -- chat and inventory tooltips must never become an auction selection.
        local _,link=tip:GetItem()
        link=plain(link)
        local key,id=H.Variant(link)
        if id and (key~=selected or preview) then
            preview=nil
            if key~=selected then selectItem(id,link) else draw() end
        end
    end
end
-- Only fresh result events establish a low. UI selection hooks may run
-- before or after a result and must never refresh an old listing's age.
local function showListing(id,low,level)
    sessionLows[id]=low and {low=low,level=level,at=time()} or nil
    if id==selected then
        listedLow=low
        if frame and frame:IsVisible() then draw() end
    end
end
-- Process broad browse pages in short slices. A detail result immediately
-- supersedes any older pending work for that item.
local function drainBrowse()
    if InCombatLockdown() then return end
    resolveMarket()
    local start=debugprofilestop()
    for _=1,10 do
        local id=queue[head]
        if not id then
            worker:Cancel(); worker=nil
            queue,head={},1
            return
        end
        head=head+1
        flushListing(id)
        if debugprofilestop()-start>=1 then break end
    end
end
local function browseResults(results)
    local lows,levels={},{}
    local level=selectedKey and selectedKey.itemLevel or 0
    for _,result in ipairs(results) do
        if readable(result) and itemKeyOK(result.itemKey) and learn(result.itemKey.itemID) and ahOpen then
            local n,qty=plain(result.minPrice),plain(result.totalQuantity)
            if type(n)=='number' and n>0 and n<math.huge and type(qty)=='number' and qty>0 then
                local id=resultID(result.itemKey)
                local rowLevel=result.itemKey.itemLevel or 0
                if (id~=selected or level==0 or level==rowLevel) and (not lows[id] or n<lows[id]) then
                    lows[id],levels[id]=n,rowLevel
                end
            end
        end
    end
    if not next(lows) then return end
    resolveMarket(); if not market then return end
    local now=time()
    for id,low in pairs(lows) do
        if id==selected or #results==1 then
            saveListing(market,id,now,low)
        else
            if not pending[id] then queue[#queue+1]=id end
            pending[id]={at=now,market=market,low=low}
        end
        showListing(id,low,levels[id])
    end
    if next(pending) and not worker then worker=C_Timer.NewTicker(.05,drainBrowse) end
end
local function commodityResults(id)
    local api=C_AuctionHouse
    if not ahOpen or not learn(id) or not api or not api.GetNumCommoditySearchResults
        or not api.GetCommoditySearchResultInfo then return end
    resolveMarket(); if not market then return end
    local low
    local count=plain(api.GetNumCommoditySearchResults(id)) or 0
    for i=1,math.min(count,2000) do
        local row=api.GetCommoditySearchResultInfo(id,i)
        if readable(row) and plain(row.itemID)==id then
            local n,qty=plain(row.unitPrice),plain(row.quantity)
            if type(n)=='number' and n>0 and n<math.huge and type(qty)=='number' and qty>0 then
                low=math.min(low or n,n)
            end
        end
    end
    if low then saveListing(market,id,time(),low) end
    showListing(id,low)
end
local function capture(key)
    local api=C_AuctionHouse
    if not (ahOpen and itemKeyOK(key) and api and api.GetNumItemSearchResults
        and api.GetItemSearchResultInfo and learn(key.itemID)) then return end
    resolveMarket(); if not market then return end
    local rows={}
    local count=plain(api.GetNumItemSearchResults(key)) or 0
    for i=1,math.min(count,2000) do
        local row=api.GetItemSearchResultInfo(key,i)
        if readable(row) then rows[#rows+1]=row end
    end
    local level=selectedKey and selectedKey.itemLevel
    local prices,low,levels=H.AuctionMinimum(rows,selected,level,key)
    local now=time()
    for id,n in pairs(prices) do
        H.ConfirmGroupedItem(marketKey,id)
        saveListing(market,id,now,n)
        sessionLows[id]={low=n,level=levels[id],at=now}
    end
    local query=resultID(key)
    if not prices[query] then sessionLows[query]=nil end
    if key.itemID==selectedID and (query==selected or query==key.itemID)
        and (not level or level==0 or (key.itemLevel or 0)==0 or key.itemLevel==level) then
        showListing(selected,low,levels[selected])
    end
end
local hooked = {}
function H.ClickShortcut()
    local setting = GrinPricesDB.clickShortcut
    if setting == false then return 'Off' end
    if type(setting) == 'string' then return setting end
    return 'Ctrl+Shift'
end

local function modifiedItem(link)
    local shortcut = H.ClickShortcut()
    if shortcut == 'Off' then return end
    link=plain(link)
    if type(link) ~= 'string' then return end
    local keys = {}
    if IsControlKeyDown() then keys[#keys+1] = 'Ctrl' end
    if IsShiftKeyDown() then keys[#keys+1] = 'Shift' end
    if IsAltKeyDown() then keys[#keys+1] = 'Alt' end
    if #keys == 0 or table.concat(keys, '+') ~= shortcut then return end
    local id=tonumber(link:match('item:(%d+)'))
    if id then suppressed=false; selectItem(id,link,nil,true) end
end
local function hooks()
    if not hooked.modified and type(HandleModifiedItemClick)=='function' then
        hooked.modified=true; hooksecurefunc('HandleModifiedItemClick',modifiedItem)
    end
    if not hooked.chat and type(SetItemRef)=='function' then
        hooked.chat=true
        hooksecurefunc('SetItemRef',function(link,text) modifiedItem(text or link) end)
    end
    local ah=AuctionHouseFrame
    if ah and not hooked.sell then
        hooked.sell=true
        H.PrepareSellDock(ah)
        for _, sell in ipairs({ah.CommoditiesSellFrame,ah.ItemSellFrame}) do
            if sell and sell.SetItem then
                hooksecurefunc(sell,'SetItem',function(_,location)
                    if not ahOpen or not location or not location:IsValid() then return end
                    local id=C_Item.GetItemID(location)
                    local link=C_Item.GetItemLink(location)
                    local key=C_AuctionHouse.GetItemKeyFromItem(location)
                    selectItem(id,link,key)
                end)
            end
        end
    end
    if ah and ah.SelectBrowseResult and not hooked.browse then
        hooked.browse=true
        hooksecurefunc(ah,'SelectBrowseResult',function(_,result)
            if ahOpen and result and result.itemKey then selectKey(result.itemKey) end
        end)
    end
    if ah and ah.ItemBuyFrame and ah.ItemBuyFrame.SetItemKey and not hooked.item then
        hooked.item=true
        hooksecurefunc(ah.ItemBuyFrame,'SetItemKey',function(_,key) if ahOpen and key then selectKey(key) end end)
    end
    if ah and ah.CommoditiesBuyFrame and ah.CommoditiesBuyFrame.SetItemIDAndPrice and not hooked.commodity then
        hooked.commodity=true
        hooksecurefunc(ah.CommoditiesBuyFrame,'SetItemIDAndPrice',function(_,id) if ahOpen then selectItem(id) end end)
    end
    if ah and ah.ItemBuyFrame and ah.ItemBuyFrame.OnAuctionSelected and not hooked.row then
        hooked.row=true
        hooksecurefunc(ah.ItemBuyFrame,'OnAuctionSelected',function(self,row)
            if ahOpen and row and row.itemLink then
                local _,id=H.Variant(row.itemLink); if id then selectItem(id,row.itemLink,self.itemKey) end
            end
        end)
    end
    for _,method in ipairs({'SendSearchQuery','SendSellSearchQuery'}) do
        if C_AuctionHouse and C_AuctionHouse[method] and not hooked[method] then
            hooked[method]=true
            hooksecurefunc(C_AuctionHouse,method,function(key)
                if not ahOpen or not itemKeyOK(key) then return end
                local query=resultID(key)
                sessionLows[query]=nil
                if listedLow and key.itemID==selectedID and (query==selected or query==selectedID) then
                    sessionLows[selected]=nil
                    listedLow=nil
                    draw()
                end
                if tsmVisible() then selectKey(key) end
            end)
        end
    end
end
-- Wait for Auctionator to finish switching panes and populating the new item.
-- The existing AH ticker also discovers any panels loaded after the AH opens.
local lastPane,lastID,lastLink,lastSuffix,queued
local refreshAH
local function queueRefresh()
    if queued or not ahOpen or suppressed then return end
    queued=true
    C_Timer.After(0,function() queued=false; refreshAH() end)
end
refreshAH=function()
    if not ahOpen or suppressed or InCombatLockdown() then return end
    checkPreview()
    H.WatchAuctionator(queueRefresh)
    local pane=H.AuctionatorPane()
    local id,link,key=H.AuctionatorSelection(pane)
    local suffix=key and key.itemSuffix
    if pane~=lastPane or id~=lastID or link~=lastLink or suffix~=lastSuffix then
        lastPane,lastID,lastLink,lastSuffix=pane,id,link,suffix
        if id then
            if not link and suffix and suffix~=0 and C_AuctionHouse and C_AuctionHouse.GetItemKeySampleLink then
                link=plain(C_AuctionHouse.GetItemKeySampleLink(key))
            end
            selectItem(id,link,key,nil,nil,true)
            return
        elseif selectedViaAuctionator or (pane and not H.Detached) then
            resetSelection()
            if frame then frame:Hide() end
            H.RestoreDock()
            return
        end
    end
    if frame and selected then
        if H.Dock(frame) then frame:Show(); draw() else frame:Hide() end
    end
end
local events=CreateFrame('Frame')
for _, event in ipairs({'ADDON_LOADED','PLAYER_LOGIN','PLAYER_REGEN_DISABLED','AUCTION_HOUSE_SHOW','AUCTION_HOUSE_CLOSED',
    'AUCTION_HOUSE_BROWSE_RESULTS_UPDATED','AUCTION_HOUSE_BROWSE_RESULTS_ADDED','ITEM_SEARCH_RESULTS_UPDATED','ITEM_SEARCH_RESULTS_ADDED',
    'COMMODITY_SEARCH_RESULTS_UPDATED','COMMODITY_SEARCH_RESULTS_ADDED'}) do events:RegisterEvent(event) end
if C_AuctionHouse and C_AuctionHouse.GetReplicateItemInfo then
    pcall(events.RegisterEvent,events,'REPLICATE_ITEM_LIST_UPDATE')
end
function H.WatchLateNames(active)
    -- Full scans may fire thousands of load events. Listen only when needed.
    if active then pcall(events.RegisterEvent,events,'ITEM_DATA_LOAD_RESULT')
    else pcall(events.UnregisterEvent,events,'ITEM_DATA_LOAD_RESULT') end
end
events:SetScript('OnEvent',function(_,event,name,success)
    if event=='ADDON_LOADED' and name=='GrinPrices' then
        GrinPricesDB=GrinPricesDB or {version=1,markets={}}
        H.InitializeDiscovery()
        GrinPricesDB.version=2
        days=GrinPricesDB.defaultDays or 1
    elseif event=='PLAYER_LOGIN' then
        resolveMarket(); H.BindAlternate(marketKey); hooks()
        if H.CreateSettings then H.CreateSettings() end
        C_Timer.After(20,collect)
        C_Timer.NewTicker(60,collect)
        H.StartDiscovery()
        H.StartGroupedRepair(function()
            if frame and frame:IsVisible() then draw() end
        end)
        if TooltipDataProcessor and Enum.TooltipDataType and GameTooltip then
            TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item,itemTooltip)
            GameTooltip:HookScript('OnHide',tooltipEnded)
            GameTooltip:HookScript('OnTooltipCleared',tooltipEnded)
        end
    elseif event=='ITEM_DATA_LOAD_RESULT' then H.ItemNameReady(name,success)
    elseif event=='REPLICATE_ITEM_LIST_UPDATE' then
        if ahOpen then H.ObserveScan() end
    elseif event=='ITEM_SEARCH_RESULTS_UPDATED' or event=='ITEM_SEARCH_RESULTS_ADDED' then capture(name)
    elseif event=='COMMODITY_SEARCH_RESULTS_UPDATED' or event=='COMMODITY_SEARCH_RESULTS_ADDED' then commodityResults(plain(name))
    elseif event=='AUCTION_HOUSE_BROWSE_RESULTS_ADDED' then
        if readable(name) then browseResults(name) end
    elseif event=='AUCTION_HOUSE_BROWSE_RESULTS_UPDATED' then
        if C_AuctionHouse and C_AuctionHouse.GetBrowseResults then
            local results=C_AuctionHouse.GetBrowseResults()
            if not readable(results) then return end
            browseResults(results)
            if ahOpen and not suppressed and #results==1 and readable(results[1]) and tsmVisible() then
                local key=results[1].itemKey
                if readable(key) and plain(key.itemID)~=selectedID then selectKey(key) end
            end
        end
    elseif event=='PLAYER_REGEN_DISABLED' then clearPreview()
    elseif event=='ADDON_LOADED' then hooks()
    elseif event=='AUCTION_HOUSE_SHOW' then
        cancelNameLookup()
        if standalone then
            frame:Hide()
            saveWindow(); standalone=false; H.Detached=previousDetached; previousDetached=nil
            searchLayout(not not H.Detached)
            settingsButton:Hide(); expandButton:Show(); detachButton:Show()
            detachButton:SetText(H.Detached and 'Dock' or 'Detach'); resizeGrip:SetShown(H.Detached)
        end
        ahOpen=true; suppressed=false; hooks()
        queueRefresh()
        if ticker then ticker:Cancel() end
        local ticks=0
        ticker=C_Timer.NewTicker(1,function()
            refreshAH()
            if ahOpen and frame and selected and not suppressed then
                ticks=ticks+1; if ticks%300==0 then sample() end
            end
        end)
    elseif event=='AUCTION_HOUSE_CLOSED' then
        H.EndScan()
        cancelNameLookup()
        ahOpen=false; queued=false; sessionLows={}
        resetSelection()
        lastPane,lastID,lastLink,lastSuffix=nil,nil,nil,nil
        if ticker then ticker:Cancel(); ticker=nil end
        if frame then frame:Hide() end
        H.RestoreDock()
    end
end)
SLASH_GRINPRICES1='/grinpricecharts'
SLASH_GRINPRICES2='/grinprices'
SLASH_GRINPRICES3='/grinprice'
SLASH_GRINPRICES4='/gringraph'
SLASH_GRINPRICES5='/grinpricegraph'
SLASH_GRINPRICES6='/gpc'
function H.SetProvider(name)
    if name~='Auto' and name~='TSM' and name~='Auctionator' then return end
    GrinPricesDB.priceProvider=name; restartCollection()
    if H.RefreshCollection then H.RefreshCollection() end
    if frame and frame:IsShown() then sample() end
end
function H.SetOtherRulesets(enabled)
    GrinPricesDB.collectOtherRulesets=enabled==true
    restartCollection()
    if H.RefreshCollection then H.RefreshCollection() end
end
function H.OtherRulesetsStatus()
    if GrinPricesDB.collectOtherRulesets~=true then
        return 'TSM can supply one additional ruleset for your faction.'
    end
    local active=scope()
    local key,info=H.AlternateMarket(active)
    if not key then return info end
    local scan=GrinPricesDB.lastScan
    if scan and scan.market==active and scan.alternate==key and scan.alternatePriced then
        if scan.alternatePriced==0 then return info..' - no cached TSM prices found.' end
        return info..' - '..scan.alternatePriced..' items priced in the last collection.'
    end
    return info..' - waiting for the first collection.'
end
function H.SetInterval(minutes)
    if minutes~=5 and minutes~=15 and minutes~=30 and minutes~=60 then return end
    GrinPricesDB.intervalMinutes=minutes; restartCollection()
end
function H.SetDefaultRange(value)
    if value~=1 and value~=7 and value~=30 and value~=90 then return end
    GrinPricesDB.defaultDays=value; days=value
    if frame and frame:IsShown() then draw() end
end
function H.SetAppearance(key,value)
    if key=='priceFormat' and (value=='letters' or value=='icons') then GrinPricesDB.priceFormat=value
    elseif key=='showItemIcon' then GrinPricesDB.showItemIcon=value and true or false
    elseif key=='previewBags' then
        GrinPricesDB.previewBags=not not value
        if not value then clearPreview() end
    elseif key=='smartSearch' then
        GrinPricesDB.smartSearch=not not value
        if search then search:Refresh() end
        if H.RefreshSearchOption then H.RefreshSearchOption() end
    else return end
    if frame and frame:IsShown() then draw() end
end
function H.FinishHistoryImport(extras)
    for id in pairs(extras) do learn(id) end
    resolveMarket()
    if frame and frame:IsShown() then draw() end
end
function H.ApplyImportedSettings()
    if GrinPricesDB.previewBags==false then clearPreview() end
    if search then search:Refresh() end
    if H.RefreshSearchOption then H.RefreshSearchOption() end
    days=GrinPricesDB.defaultDays
    restartCollection()
    if frame and frame:IsShown() then
        if H.Detached then floatWindow() end
        draw()
    end
end
function H.SettingsStatus()
    local scan=GrinPricesDB.lastScan
    if collecting then return 'Collecting cached prices (pauses during combat).' end
    if scan and scan.market==scope() then return ('Last collection: %s\n%d items with prices out of %d.'):format(date('%b %d %H:%M',scan.at),scan.priced,scan.total) end
    return 'Waiting for the first collection of cached prices.'
end
openManualItem=function(id,link,displayName)
    suppressed=false
    selectItem(id,link,nil,true,displayName)
end

lookupItem=function(text,bar)
    cancelNameLookup()
    text=H.ItemQuery(text)
    if text=='' then return end
    local direct=text:match('^(%d+)$') or text:match('item:(%d+)')
    if direct then
        local id=tonumber(direct)
        if id and id>0 and id<=2147483647 then
            openManualItem(id,text:find('item:',1,true) and text or nil)
        elseif bar then bar:Results({},'Enter a valid item ID.') end
        return
    end
    local query=text
    local lower=strlower or string.lower
    local wanted=lower(query)
    local function showMatches(matches)
        if bar then bar:Results(matches) else openGraph(query,matches) end
    end
    local matches=H.SearchItemNames(query)
    if #matches>1 then showMatches(matches); return end
    if #matches==1 then
        local item=matches[1]
        openManualItem(item.id,nil,item.name)
        return
    end
    local name,link=C_Item.GetItemInfo(query)
    name,link=plain(name),plain(link)
    if name and lower(name)==wanted and type(link)=='string' then
        local id=tonumber(link:match('item:(%d+)'))
        if id then openManualItem(id,link); return end
    end
    local id=C_Item.GetItemInfoInstant and plain(C_Item.GetItemInfoInstant(query))
    if type(id)=='number' and id>0 then openManualItem(id); return end

    local function missing()
        if bar then
            bar:Results({},GrinPricesDB.smartSearch==false and 'Try the full item name or ID.' or 'No match. Try another name or item ID.')
            return
        end
        print('|cffffcc55GrinPriceCharts:|r Could not find "'..query..'". Try its full name, Shift-click its link, or enter its item ID.')
    end
    if not C_Item.IsItemDataCachedByID then missing(); return end
    if bar then bar:Results({},'Checking cached item names…') end
    -- Search only names already in the client cache, in short batches on demand.
    local index,cached=1,{}
    local pending
    pending=C_Timer.NewTicker(.02,function()
        if nameLookup~=pending then return end
        local started=debugprofilestop()
        for _=1,150 do
            local candidate=H.Catalog[index]
            if not candidate then
                cancelNameLookup()
                if #cached>1 then showMatches(cached)
                elseif #cached==1 then openManualItem(cached[1].id)
                else missing() end
                return
            end
            index=index+1
            if C_Item.IsItemDataCachedByID(candidate) then
                local candidateName=plain(C_Item.GetItemInfo(candidate))
                if candidateName and lower(candidateName)==wanted then
                    cached[#cached+1]={id=candidate,name=candidateName}
                end
            end
            if debugprofilestop()-started>=1 then break end
        end
    end)
    nameLookup=pending
end
SlashCmdList.GRINPRICES=function(text)
    cancelNameLookup()
    text=text:match('^%s*(.-)%s*$')
    if text=='' then openGraph(); return end
    local lower=text:lower()
    if lower=='cleanup' or lower=='cleanup undo' then
        local state=GrinPricesDB.groupedRepair
        local message='Checking old auction prices. This pauses during combat.'
        if state and state.done then
            if lower=='cleanup undo' and not state.restored and #state.entries>0 then
                H.UndoGroupedRepair()
                if frame and frame:IsVisible() then draw() end
            end
            if state.restored then
                message='Restored '..state.restored..' of '..state.count..' old buyouts. Newer prices were kept.'
            elseif state.count==0 then
                message='Checked old auction prices. No matching outliers found.'
            else
                message='Set aside '..state.count..' suspect buyouts. Market values were kept.'
                if #state.entries>0 then message=message..' Use /gpc cleanup undo to restore surviving points.' end
            end
            if next(state.pending) then message=message..' Some items still need auction result details.' end
        end
        print('|cffffcc55GrinPriceCharts:|r '..message)
        return
    end
    if lower=='settings' or lower=='options' then openSettings(); return end
    local command,args=text:match('^(%S+)%s*(.-)$')
    if command and command:lower()=='graph' then
        openGraph(args)
        if args~='' then lookupItem(args,search) end
        return
    end
    if command=='share' or command=='sync' then
        H.SharingCommand(command,args)
        return
    end
    local interval=text:match('^%s*interval%s*(%d*)%s*$')
    if interval then
        local minutes=tonumber(interval)
        if minutes==5 or minutes==15 or minutes==30 or minutes==60 then
            H.SetInterval(minutes)
            print('|cffffcc55GrinPriceCharts:|r Sampling every '..minutes..' minutes while logged in.')
        else print('|cffffcc55GrinPriceCharts:|r Use /gpc interval 5, 15, 30 or 60. Current: '..(H.Interval()/60)..' minutes.') end
        return
    end
    if text=='status' then
        print('|cffffcc55GrinPriceCharts:|r Market: '..marketName(scope()))
        local scan=GrinPricesDB.lastScan
        print('|cffffcc55GrinPriceCharts:|r '..#H.Catalog..' catalog items; '..(collecting and 'collecting (pauses in combat)' or 'idle'))
        if scan and scan.market==scope() then print('Last sweep: '..scan.priced..' items with prices / '..scan.total..' at '..date('%b %d %H:%M',scan.at)..' — '..marketName(scan.market)) end
        if GrinPricesDB.collectOtherRulesets==true then print('Other rulesets: '..H.OtherRulesetsStatus()) end
        return
    end
    lookupItem(text)
end
