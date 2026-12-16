local _, H = ...
local frame, plot, heading, status, detail, marketLabel, itemIcon
local expandButton, detachButton, resizeGrip
local selected, market, marketKey, ticker, ahOpen, suppressed
local selectedLink, selectedKey, selectedName
local selectedViaAuctionator
local standalone, previousDetached
local days, strokes, dots = 1, {}, {}
local points, chartStart, chartEnd = {}, 0, 1
local collecting, collector, nextScan = false, nil, 0
local catalogSet = {}
for _, id in ipairs(H.Catalog) do catalogSet[id] = true end
local function learn(id)
    if type(id)=='number' and id>0 and not catalogSet[id] then
        catalogSet[id]=true; H.Catalog[#H.Catalog+1]=id
        GrinPricesDB.extraItems[id]=true
    end
end
local W, HEIGHT = 300, 180
local function plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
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
        v = ok and plain(v)
        if type(v) ~= 'boolean' then return end
        flags[key] = v
    end
    local rule = flags.HardcoreRuleset and 'Hardcore' or
        (flags.RPRuleset and (flags.PvPRuleset and 'RP PvP' or 'RP') or (flags.PvPRuleset and 'PvP' or 'Normal'))
    local faction, realm = plain(UnitFactionGroup('player')), plain(GetRealmName())
    local region = GetCurrentRegion and plain(GetCurrentRegion())
    if not faction or not realm or not region then return end
    return table.concat({region, realm, rule, faction}, ' / ')
end
H.CurrentMarket=scope
local function resolveMarket()
    marketKey = scope()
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
local function graphPoints(now,variant)
    local rows,_,high=H.Range(market and market[selected],now,days,variant and 'Observed' or 'TSM')
    if not variant and market and H.PeerOption('enabled') then
        local gaps=H.PeerGaps(marketKey,selected,now,days)
        if #gaps>0 then
            for _,p in ipairs(gaps) do
                rows[#rows+1]=p
                high=math.max(high,p.low or 0,p.value or 0)
            end
            table.sort(rows,function(a,b) return a.t<b.t end)
        end
    end
    return rows,high
end
local function draw()
    if not frame or not selected then return end
    local now = time()
    local variant=type(selected)=='string'
    local itemRef=selectedLink or (selectedKey and selectedKey.itemID) or selected
    local name = C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(itemRef)
    heading:SetText(name or selectedName or tostring(selected))
    local icon
    if GrinPricesDB.showItemIcon and C_Item and C_Item.GetItemIconByID then
        icon=C_Item.GetItemIconByID(itemRef)
    end
    itemIcon:SetTexture(icon); itemIcon:SetShown(icon~=nil)
    heading:ClearAllPoints(); heading:SetPoint('TOPLEFT',icon and 150 or 130,-8)
    heading:SetWidth(math.max(30,frame:GetWidth()-(icon and 310 or 290)))
    marketLabel:SetText(variant and 'Variant · observed AH listings' or 'Base-item prices')
    for _, line in ipairs(strokes) do line:Hide() end
    for _, dot in ipairs(dots) do dot:Hide() end
    local hi
    points,hi=graphPoints(now,variant)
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
    if #points == 0 then
        status:SetText(variant and 'No observed listings for this variant yet. TSM base prices are kept separate.' or 'No cached prices from your selected provider yet.')
        return
    end
    local latest = points[#points]
    marketLabel:SetText((latest.source or (variant and 'Observed' or 'TSM'))..' · '..H.OriginLabel(latest))
    status:SetText('|cff66ccff'..(variant and 'Observed buyout: ' or 'Min buyout: ')..'|r' .. money(latest.low) .. (variant and '' or '   |cffffcc55Market:|r ' .. money(latest.value)))
    local lineN, dotN = 0, 0
    local function marker(series,x,y,size,alpha)
        dotN=dotN+1
        local dot=dots[dotN] or plot:CreateTexture(nil,'OVERLAY')
        dots[dotN]=dot
        dot:SetColorTexture(series[2],series[3],series[4],alpha)
        dot:SetSize(size,size)
        dot:ClearAllPoints(); dot:SetPoint('CENTER',plot,'BOTTOMLEFT',x,y); dot:Show()
    end
    local visible=H.Thin(points,180)
    for _, series in ipairs({{'low', .4,.8,1}, {'value',1,.8,.33}}) do
        local previous
        for _, p in ipairs(visible) do
            if p[series[1]] then
                local x = (p.t-chartStart)/(chartEnd-chartStart)*W
                local y = (p[series[1]]-floorValue)/(ceilValue-floorValue)*HEIGHT
                local peer=p.origin=='P'
                marker(series,x,y,peer and 4 or 3,peer and .6 or 1)
                -- Do not draw a continuous line across more than 24 hours of missing observations.
                if previous and previous.source==p.source and p.t-previous.t <= H.DAY then
                    if peer or previous.peer then
                        -- One dot per six horizontal pixels bounds the texture pool.
                        local steps=math.floor((x-previous.x)/6)
                        for i=1,steps-1 do
                            local f=i/steps
                            marker(series,previous.x+(x-previous.x)*f,previous.y+(y-previous.y)*f,2,.55)
                        end
                    else
                        lineN = lineN+1
                        local line = strokes[lineN] or plot:CreateLine(nil,'ARTWORK'); strokes[lineN] = line
                        line:SetThickness(2); line:SetColorTexture(series[2],series[3],series[4],1)
                        line:SetStartPoint('BOTTOMLEFT',plot,previous.x,previous.y)
                        line:SetEndPoint('BOTTOMLEFT',plot,x,y); line:Show()
                    end
                end
                previous = {x=x,y=y,t=p.t,source=p.source,peer=peer}
            else previous = nil end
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
local function sample()
    if not selected then return end
    resolveMarket()
    if market and type(selected)=='number' then
        local low,value,source=H.ReadPrices(selected,market[selected] and market[selected].source)
        H.Record(market,selected,time(),low,value,source)
    end
    draw()
end
-- Read cached TSM prices only. Never sends an auction-house query.
local function collect()
    if collecting or time()<nextScan then return end
    resolveMarket()
    if not market or not (H.ProviderAvailable('TSM') or H.ProviderAvailable('Auctionator')) then return end
    collecting=true
    local destination, index, count = market, 1, 0
    collector=C_Timer.NewTicker(.1,function()
        if InCombatLockdown() then return end
        local started=debugprofilestop()
        for _=1,10 do
            local id=H.Catalog[index]
            if not id then
                collector:Cancel(); collector=nil; collecting=false; nextScan=time()+H.Interval()
                GrinPricesDB.lastScan={market=marketKey,at=time(),priced=count,total=#H.Catalog}
                if frame and frame:IsShown() then draw() end
                return
            end
            local low,value,source=H.ReadPrices(id,destination[id] and destination[id].source)
            if low or value then H.Record(destination,id,time(),low,value,source); count=count+1
            elseif destination[id] and destination[id].last<time()-90*H.DAY then destination[id]=nil end
            index=index+1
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
local function toggleDetach()
    H.Detached=not H.Detached
    if H.Detached then
        H.RestoreDock()
        frame:SetParent(UIParent); frame:ClearAllPoints(); frame:SetFrameStrata('DIALOG')
        local w=GrinPricesDB.window
        frame:SetPoint(w and w.point or 'CENTER',UIParent,w and w.relative or 'CENTER',w and w.x or 0,w and w.y or 0)
        frame:SetSize(w and w.width or 760,w and w.height or 300)
    else
        saveWindow(); H.Dock(frame)
    end
    detachButton:SetText(H.Detached and 'Dock' or 'Detach')
    resizeGrip:SetShown(H.Detached); draw()
end
local nameLookup
local function cancelNameLookup()
    if nameLookup then nameLookup:Cancel(); nameLookup=nil end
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
    itemIcon=frame:CreateTexture(nil,'ARTWORK'); itemIcon:SetSize(16,16)
    itemIcon:SetPoint('TOPLEFT',130,-6); itemIcon:Hide()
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
    detail=label(frame,nil,260,-27); detail:SetWidth(130)
    expandButton=button(frame,'Expand',65,0,0,function()
        H.Expanded=not H.Expanded
        expandButton:SetText(H.Expanded and 'Collapse' or 'Expand')
        if H.Detached then
            local left,top=frame:GetLeft(),frame:GetTop()
            frame:ClearAllPoints(); frame:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',left,top)
            frame:SetHeight(H.Expanded and 360 or 130); saveWindow()
        else H.Dock(frame) end
        draw()
    end)
    expandButton:ClearAllPoints(); expandButton:SetPoint('TOPRIGHT',-98,-25)
    detachButton=button(frame,'Detach',65,0,0,toggleDetach)
    detachButton:ClearAllPoints(); detachButton:SetPoint('TOPRIGHT',-28,-25)
    resizeGrip=CreateFrame('Button',nil,frame)
    resizeGrip:SetSize(18,18); resizeGrip:SetPoint('BOTTOMRIGHT',-2,2)
    resizeGrip:SetNormalTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up')
    resizeGrip:SetHighlightTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight')
    resizeGrip:SetScript('OnMouseDown',function() if H.Detached then frame:StartSizing('BOTTOMRIGHT') end end)
    resizeGrip:SetScript('OnMouseUp',function() frame:StopMovingOrSizing(); saveWindow(); draw() end)
    resizeGrip:Hide()
    plot:SetScript('OnUpdate',function(self)
        if not self:IsMouseOver() or #points==0 then return end
        local x=GetCursorPosition(); local position=(x/self:GetEffectiveScale()-self:GetLeft())/W
        local stamp=chartStart+position*(chartEnd-chartStart)
        local nearest, distance=nil,math.huge
        for _, p in ipairs(points) do if math.abs(p.t-stamp)<distance then nearest,distance=p,math.abs(p.t-stamp) end end
        GameTooltip:SetOwner(self,'ANCHOR_TOPLEFT'); GameTooltip:AddLine(date('%b %d %H:%M',nearest.t))
        GameTooltip:AddLine('Min buyout: '..money(nearest.low),.4,.8,1)
        if type(selected)=='number' then GameTooltip:AddLine('Market value: '..money(nearest.value),1,.8,.33) end
        GameTooltip:AddLine((nearest.source or (type(selected)=='string' and 'Observed' or 'TSM'))..' · '..H.OriginLabel(nearest),.8,.8,.8)
        if nearest.origin=='P' then GameTooltip:AddLine('Source reported by a peer.',.75,.75,.75) end
        GameTooltip:Show()
    end)
    plot:SetScript('OnLeave',function() GameTooltip:Hide() end)
    frame:SetScript('OnHide',function() cancelNameLookup(); GameTooltip:Hide() end)
    table.insert(UISpecialFrames,'GrinPricesFrame')
end
local function selectItem(id,link,key,manual,displayName,viaAuctionator)
    id=plain(id)
    if type(id)~='number' or id<=0 then return end
    cancelNameLookup()
    selected=math.floor(id)
    learn(selected)
    selectedLink,selectedKey,selectedName=link,key,displayName
    selectedViaAuctionator=viaAuctionator
    if link then selected=H.Variant(link) or selected end
    if viaAuctionator and type(selected)=='number' and key and key.itemSuffix and key.itemSuffix~=0 then
        selected='v:'..selected..':'..key.itemSuffix
    end
    create()
    if manual and not ahOpen then
        if not standalone then
            previousDetached=H.Detached; standalone=true; H.Detached=true
            H.RestoreDock()
            frame:SetParent(UIParent); frame:ClearAllPoints(); frame:SetFrameStrata('DIALOG')
            local w=GrinPricesDB.window
            frame:SetPoint(w and w.point or 'CENTER',UIParent,w and w.relative or 'CENTER',w and w.x or 0,w and w.y or 0)
            frame:SetSize(w and w.width or 760,w and w.height or 300)
        end
        expandButton:Hide(); detachButton:Hide(); resizeGrip:Show()
    end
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
    if not key then return end
    local link
    if key.itemSuffix and key.itemSuffix~=0 and C_AuctionHouse.GetItemKeySampleLink then link=C_AuctionHouse.GetItemKeySampleLink(key) end
    selectItem(key.itemID,link,key)
end
local function capture(key)
    if not (key and C_AuctionHouse and C_AuctionHouse.GetNumItemSearchResults) then return end
    resolveMarket(); if not market then return end
    local rows={}
    for i=1,math.min(C_AuctionHouse.GetNumItemSearchResults(key) or 0,2000) do
        local row=C_AuctionHouse.GetItemSearchResultInfo(key,i)
        if row then rows[#rows+1]=row end
    end
    for variant,n in pairs(H.AuctionMinimum(rows)) do H.Record(market,variant,time(),n,nil) end
    if frame and frame:IsShown() then draw() end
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
        for _, sell in ipairs({ah.CommoditiesSellFrame,ah.ItemSellFrame}) do
            if sell and sell.SetItem then
                hooksecurefunc(sell,'SetItem',function(_,location)
                    if not ahOpen or not location or not location:IsValid() then return end
                    local id=C_Item.GetItemID(location)
                    local link=C_Item.GetItemLink(location)
                    local key=C_AuctionHouse.GetItemKeyFromItem(location)
                    selectItem(id,link,key); capture(key)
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
        hooksecurefunc(ah.ItemBuyFrame,'SetItemKey',function(_,key) if ahOpen and key then selectKey(key); capture(key) end end)
    end
    if ah and ah.CommoditiesBuyFrame and ah.CommoditiesBuyFrame.SetItemIDAndPrice and not hooked.commodity then
        hooked.commodity=true
        hooksecurefunc(ah.CommoditiesBuyFrame,'SetItemIDAndPrice',function(_,id) if ahOpen then selectItem(id) end end)
    end
    if ah and ah.ItemBuyFrame and ah.ItemBuyFrame.OnAuctionSelected and not hooked.row then
        hooked.row=true
        hooksecurefunc(ah.ItemBuyFrame,'OnAuctionSelected',function(self,row)
            if ahOpen and row and row.itemLink then
                local _,id=H.Variant(row.itemLink); if id then selectItem(id,row.itemLink,self.itemKey); capture(self.itemKey) end
            end
        end)
    end
    if C_AuctionHouse and C_AuctionHouse.SendSearchQuery and not hooked.search then
        hooked.search=true
        hooksecurefunc(C_AuctionHouse,'SendSearchQuery',function(key)
            if ahOpen and TSM_API and TSM_API.IsUIVisible and TSM_API.IsUIVisible('AUCTION') then selectKey(key) end
        end)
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
            selected,selectedLink,selectedKey,selectedName,selectedViaAuctionator=nil,nil,nil,nil,nil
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
for _, event in ipairs({'ADDON_LOADED','PLAYER_LOGIN','AUCTION_HOUSE_SHOW','AUCTION_HOUSE_CLOSED','AUCTION_HOUSE_BROWSE_RESULTS_UPDATED','ITEM_SEARCH_RESULTS_UPDATED'}) do events:RegisterEvent(event) end
events:SetScript('OnEvent',function(_,event,name)
    if event=='ADDON_LOADED' and name=='GrinPrices' then
        GrinPricesDB=GrinPricesDB or {version=1,markets={}}
        GrinPricesDB.extraItems=GrinPricesDB.extraItems or {}
        for id in pairs(GrinPricesDB.extraItems) do
            if not catalogSet[id] then catalogSet[id]=true; H.Catalog[#H.Catalog+1]=id end
        end
        GrinPricesDB.version=2
        days=GrinPricesDB.defaultDays or 1
    elseif event=='PLAYER_LOGIN' then
        resolveMarket(); hooks()
        if H.CreateSettings then H.CreateSettings() end
        C_Timer.After(20,collect)
        C_Timer.NewTicker(60,collect)
        if TooltipDataProcessor and Enum.TooltipDataType then
            TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item,function(tooltip)
                if not ahOpen or not (TSM_API and TSM_API.IsUIVisible and TSM_API.IsUIVisible('AUCTION')) then return end
                local _,link=tooltip:GetItem()
                local k,id=H.Variant(link)
                if id and k~=selected then selectItem(id,link) end
            end)
        end
    elseif event=='ITEM_SEARCH_RESULTS_UPDATED' then capture(name)
    elseif event=='AUCTION_HOUSE_BROWSE_RESULTS_UPDATED' then
        if C_AuctionHouse and C_AuctionHouse.GetBrowseResults then
            for _, result in ipairs(C_AuctionHouse.GetBrowseResults() or {}) do
                if result.itemKey then learn(plain(result.itemKey.itemID)) end
            end
        end
    elseif event=='ADDON_LOADED' then hooks()
    elseif event=='AUCTION_HOUSE_SHOW' then
        if standalone then
            saveWindow(); standalone=false; H.Detached=previousDetached; previousDetached=nil
            expandButton:Show(); detachButton:Show()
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
        cancelNameLookup()
        ahOpen=false; queued=false
        selected,selectedLink,selectedKey,selectedName,selectedViaAuctionator=nil,nil,nil,nil,nil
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
    GrinPricesDB.priceProvider=name; nextScan=0
    if frame and frame:IsShown() then sample() end
end
function H.SetInterval(minutes)
    if minutes~=5 and minutes~=15 and minutes~=30 and minutes~=60 then return end
    GrinPricesDB.intervalMinutes=minutes; nextScan=0
end
function H.SetDefaultRange(value)
    if value~=1 and value~=7 and value~=30 and value~=90 then return end
    GrinPricesDB.defaultDays=value; days=value
    if frame and frame:IsShown() then draw() end
end
function H.SetAppearance(key,value)
    if key=='priceFormat' and (value=='letters' or value=='icons') then GrinPricesDB.priceFormat=value
    elseif key=='showItemIcon' then GrinPricesDB.showItemIcon=value and true or false
    else return end
    if frame and frame:IsShown() then draw() end
end
function H.FinishHistoryImport(extras)
    for id in pairs(extras) do learn(id) end
    resolveMarket()
    if frame and frame:IsShown() then draw() end
end
function H.ApplyImportedSettings()
    days=GrinPricesDB.defaultDays
    nextScan=0
    if frame and frame:IsShown() then
        if H.Detached then
            local w=GrinPricesDB.window
            frame:ClearAllPoints()
            frame:SetPoint(w and w.point or 'CENTER',UIParent,w and w.relative or 'CENTER',w and w.x or 0,w and w.y or 0)
            frame:SetSize(w and w.width or 760,w and w.height or 300)
        end
        draw()
    end
end
function H.SettingsStatus()
    local scan=GrinPricesDB.lastScan
    if collecting then return 'Collecting cached prices (pauses during combat).' end
    if scan then return ('Last collection: %s\n%d items with prices out of %d.'):format(date('%b %d %H:%M',scan.at),scan.priced,scan.total) end
    return 'Waiting for the first collection of cached TSM prices.'
end
local function openManualItem(id,link,displayName)
    suppressed=false
    selectItem(id,link,nil,true,displayName)
end

local function openByName(query)
    local lower=strlower or string.lower
    local wanted=lower(query)
    local name,link=C_Item.GetItemInfo(query)
    name,link=plain(name),plain(link)
    if name and lower(name)==wanted and type(link)=='string' then
        local id=tonumber(link:match('item:(%d+)'))
        if id then openManualItem(id,link); return end
    end
    local id=C_Item.GetItemInfoInstant and plain(C_Item.GetItemInfoInstant(query))
    if type(id)=='number' and id>0 then openManualItem(id); return end

    local ids=H.EnglishItemIDs(wanted)
    if ids then
        local uniqueID=tonumber(ids)
        if uniqueID then
            openManualItem(uniqueID,nil,query)
        else
            local examples=ids:match('^(%d+, %d+, %d+),') or ids
            print('|cffffcc55GrinPriceCharts:|r Multiple items are named "'..query..'". Use a link or item ID ('..examples..(examples~=ids and ', ...' or '')..').')
        end
        return
    end

    local function missing()
        print('|cffffcc55GrinPriceCharts:|r Could not find "'..query..'". Try its full name, Shift-click its link, or enter its item ID.')
    end
    if not C_Item.IsItemDataCachedByID then missing(); return end
    -- Search only names already in the client cache, in short batches on demand.
    local index,match=1,nil
    nameLookup=C_Timer.NewTicker(.02,function()
        local started=debugprofilestop()
        for _=1,150 do
            local candidate=H.Catalog[index]
            if not candidate then
                cancelNameLookup()
                if match then openManualItem(match) else missing() end
                return
            end
            index=index+1
            if C_Item.IsItemDataCachedByID(candidate) then
                local candidateName=plain(C_Item.GetItemInfo(candidate))
                if candidateName and lower(candidateName)==wanted then
                    if match and match~=candidate then
                        cancelNameLookup()
                        print('|cffffcc55GrinPriceCharts:|r Multiple items are named "'..query..'". Use an item link or ID.')
                        return
                    end
                    match=candidate
                end
            end
            if debugprofilestop()-started>=1 then break end
        end
    end)
end
SlashCmdList.GRINPRICES=function(text)
    cancelNameLookup()
    text=text:match('^%s*(.-)%s*$')
    local command,args=text:match('^(%S+)%s*(.-)$')
    if command=='share' or command=='sync' then
        H.SharingCommand(command,args)
        return
    end
    if text:match('^%s*settings%s*$') or text:match('^%s*options%s*$') or text:match('^%s*$') then
        if H.OpenSettings then H.OpenSettings() end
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
        local scan=GrinPricesDB.lastScan
        print('|cffffcc55GrinPriceCharts:|r '..#H.Catalog..' catalog items; '..(collecting and 'collecting (pauses in combat)' or 'idle'))
        if scan then print('Last sweep: '..scan.priced..' items with prices / '..scan.total..' at '..date('%b %d %H:%M',scan.at)..' — '..scan.market) end
        return
    end
    local id=tonumber(text:match('^%s*(%d+)%s*$') or text:match('item:(%d+)'))
    if id then openManualItem(id,text:find('item:',1,true) and text or nil); return end
    local query=(text:match('^%[(.+)%]$') or text):gsub('%s+',' ')
    openByName(query)
end
