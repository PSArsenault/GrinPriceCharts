local _,H=...
local panel,category
local function label(parent,value,x,y,font)
    local t=parent:CreateFontString(nil,'OVERLAY',font or 'GameFontHighlightSmall')
    t:SetPoint('TOPLEFT',x,y); t:SetText(value); t:SetJustifyH('LEFT')
    return t
end
local function button(parent,title,x,y,width,action)
    local b=CreateFrame('Button',nil,parent,'UIPanelButtonTemplate')
    b:SetPoint('TOPLEFT',x,y); b:SetSize(width,26); b:SetText(title)
    b:SetScript('OnClick',action); return b
end
function H.CreateSettings()
    if panel then return end
    panel=CreateFrame('Frame',nil,UIParent); panel:Hide()
    local scroll=CreateFrame('ScrollFrame',nil,panel,'UIPanelScrollFrameTemplate')
    scroll:SetPoint('TOPLEFT',0,0); scroll:SetPoint('BOTTOMRIGHT',-28,8)
    local body=CreateFrame('Frame',nil,scroll); body:SetSize(620,700)
    scroll:SetScrollChild(body)
    scroll:SetScript('OnSizeChanged',function(self) body:SetWidth(math.max(420,self:GetWidth())) end)
    label(body,'GrinPriceCharts',18,-16,'GameFontNormalLarge')
    label(body,'Your local price history, at the auction house or anywhere else.',18,-44)
    local function section(title,y,height)
        local card=CreateFrame('Frame',nil,body,'BackdropTemplate')
        card:SetPoint('TOPLEFT',16,y); card:SetPoint('TOPRIGHT',-16,y); card:SetHeight(height)
        card:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=12})
        card:SetBackdropColor(.05,.045,.025,.65); card:SetBackdropBorderColor(.45,.36,.16,.7)
        label(card,title,14,-12,'GameFontNormal')
        return card
    end
    local refreshers={}
    local function choices(parent,entries,get,set)
        local buttons={}
        local function refresh()
            for value,b in pairs(buttons) do
                local selected=get()==value
                b:SetEnabled(not selected)
                b:GetFontString():SetTextColor(1,selected and .82 or 1,selected and .3 or 1)
            end
        end
        for i,entry in ipairs(entries) do
            local value=entry[1]
            buttons[value]=button(parent,entry[2],14+(i-1)*91,-37,85,function() set(value); refresh() end)
        end
        refreshers[#refreshers+1]=refresh
    end
    local provider=section('PRICE SOURCE',-72,112)
    choices(provider,{{'Auto','Auto (both)'},{'TSM','TSM'},{'Auctionator','Auctionator'}},function() return GrinPricesDB.priceProvider or 'Auto' end,H.SetProvider)
    local available=label(provider,'',14,-71)
    label(provider,'Auto uses available prices; when freshness is unknown, keeps the prior source.',14,-90)
    refreshers[#refreshers+1]=function() available:SetText(H.ProviderStatus()) end
    local sampling=section('PRICE COLLECTION',-196,126)
    choices(sampling,{{5,'5 min'},{15,'15 min'},{30,'30 min'},{60,'60 min'}},function() return H.Interval()/60 end,H.SetInterval)
    label(sampling,'Snapshots while logged in. More frequent samples do not refresh the source addon.\nRecent points become hourly after 24 hours, then daily after 7 days.\nHistory is retained for up to 90 days; missing prices are never recorded as zero.',14,-74)
    local display=section('GRAPH VIEW',-334,110)
    choices(display,{{1,'24 hours'},{7,'7 days'},{30,'30 days'},{90,'90 days'}},function() return GrinPricesDB.defaultDays or 1 end,H.SetDefaultRange)
    label(display,'Default time range. Change it temporarily with the buttons on the graph.\nAt least two saved observations are needed to draw a line.',14,-74)
    local appearance=section('APPEARANCE',-456,108)
    choices(appearance,{{'letters','g / s / c'},{'icons','Coin icons'}},function() return GrinPricesDB.priceFormat or 'letters' end,function(value) H.SetAppearance('priceFormat',value) end)
    local iconCheck=CreateFrame('CheckButton',nil,appearance,'UICheckButtonTemplate')
    iconCheck:SetPoint('TOPLEFT',10,-70); iconCheck:SetSize(28,28)
    label(appearance,'Show item icon beside its name',44,-78,'GameFontHighlight')
    iconCheck:SetHitRectInsets(0,-260,0,0)
    iconCheck:SetScript('OnClick',function(self) H.SetAppearance('showItemIcon',self:GetChecked()) end)
    local access=section('OPEN FROM AN ITEM',-576,105)
    local shortcut=CreateFrame('CheckButton',nil,access,'UICheckButtonTemplate')
    shortcut:SetPoint('TOPLEFT',10,-32); shortcut:SetSize(28,28)
    label(access,'Ctrl + Shift-click an item in chat or your bags',44,-40,'GameFontHighlight')
    shortcut:SetHitRectInsets(0,-340,0,0)
    shortcut:SetScript('OnClick',function(self) GrinPricesDB.clickShortcut=self:GetChecked() and true or false end)
    label(access,'Or use /gringraph followed by an item link. Outside the AH, the window\ncan be moved and resized. Other addons may also react to this shortcut.',14,-70)
    body:SetHeight(820)
    local state=label(body,'',20,-696)
    local function refresh()
        for _,fn in ipairs(refreshers) do fn() end
        shortcut:SetChecked(GrinPricesDB.clickShortcut~=false)
        iconCheck:SetChecked(GrinPricesDB.showItemIcon or false)
        state:SetText(H.SettingsStatus())
    end
    button(body,'Refresh status',20,-737,120,refresh)
    button(body,'Restore defaults',150,-737,130,function()
        H.SetProvider('Auto'); H.SetInterval(30); H.SetDefaultRange(1); GrinPricesDB.clickShortcut=true
        H.SetAppearance('priceFormat','letters'); H.SetAppearance('showItemIcon',false)
        refresh()
    end)
    label(body,'Restoring defaults keeps your price history and saved window position.',20,-774)
    panel:SetScript('OnShow',refresh)
    if Settings and Settings.RegisterCanvasLayoutCategory then
        category=Settings.RegisterCanvasLayoutCategory(panel,'GrinPriceCharts')
        Settings.RegisterAddOnCategory(category)
    end
end
function H.OpenSettings()
    H.CreateSettings()
    if category then Settings.OpenToCategory(category:GetID()) end
end
