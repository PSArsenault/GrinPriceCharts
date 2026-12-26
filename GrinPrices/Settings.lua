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
local function checkbox(parent,title,y,action)
    local box=CreateFrame('CheckButton',nil,parent,'UICheckButtonTemplate')
    box:SetPoint('TOPLEFT',10,y); box:SetSize(28,28)
    label(box,title,34,-8,'GameFontHighlight')
    box:SetHitRectInsets(0,-260,0,0)
    box:SetScript('OnClick',function(self) action(not not self:GetChecked()) end)
    return box
end
-- The shield sits outside the scrolling canvas so the whole dialog stays visible.
local function createTransferDialog(refresh,feedback)
    local shield=CreateFrame('Frame','GrinPriceChartsTransferDialog',UIParent)
    shield:SetAllPoints(UIParent)
    shield:SetFrameStrata('FULLSCREEN_DIALOG')
    shield:EnableMouse(true)
    shield:EnableMouseWheel(true)
    shield:SetScript('OnMouseWheel',function() end)
    local dimmer=shield:CreateTexture(nil,'BACKGROUND')
    dimmer:SetAllPoints()
    dimmer:SetColorTexture(0,0,0,.55)
    local dialog=CreateFrame('Frame',nil,shield,'BackdropTemplate')
    dialog:SetSize(500,320)
    dialog:SetPoint('CENTER',UIParent,'CENTER',0,0)
    dialog:SetBackdrop({bgFile='Interface\\DialogFrame\\UI-DialogBox-Background',
        edgeFile='Interface\\DialogFrame\\UI-DialogBox-Border',edgeSize=22,
        insets={left=5,right=5,top=5,bottom=5}})
    dialog:EnableMouse(true)
    local title=label(dialog,'',22,-18,'GameFontNormalLarge')
    local instructions=label(dialog,'',22,-50)
    instructions:SetWidth(456)
    local guide=label(dialog,table.concat({
        '1. Exit WoW normally on both PCs so your latest prices are saved.',
        '2. In the old PC\'s World of Warcraft folder, open:\n|cffffd100_forever_/WTF/Account/<your account>/SavedVariables/|r\nCopy |cffffffffGrinPrices.lua|r to a USB drive or cloud folder.',
        '3. On the new PC, open the same folder for your account. Back up any existing GrinPrices.lua, then paste the file from the old PC.',
        '4. Start WoW with GrinPriceCharts enabled and open an item graph to check your history.',
    },'\n\n'),22,-80)
    guide:SetWidth(456)
    guide:Hide()
    local scroll=CreateFrame('ScrollFrame',nil,dialog,'InputScrollFrameTemplate')
    scroll:SetPoint('TOPLEFT',26,-80)
    scroll:SetSize(448,154)
    scroll.CharCount:Hide()
    local field=scroll.EditBox
    field:SetWidth(scroll:GetWidth()-18)
    field:SetMaxLetters(1049000)
    local status=label(dialog,'',22,-249)
    status:SetPoint('TOPRIGHT',dialog,'TOPRIGHT',-22,-249)
    local exported, importing, reader
    local function close() shield:Hide() end
    local function selectAll()
        field:SetFocus()
        field:SetCursorPosition(0)
        field:HighlightText()
        scroll:SetVerticalScroll(0)
    end
    local dismiss=button(dialog,'Close',372,-276,105,close)
    local action=button(dialog,'Apply import',211,-276,150,function()
        if exported then
            selectAll()
        elseif importing and reader then
            local ok,result=pcall(reader,field:GetText())
            if not ok then status:SetText(result); return end
            refresh()
            feedback:SetText(result)
            close()
        end
    end)
    field:SetScript('OnEscapePressed',close)
    field:HookScript('OnTextChanged',function(self,userInput)
        if exported then
            if userInput then
                self:SetText(exported)
                selectAll()
            end
            return
        end
        if not importing then return end
        local text=self:GetText()
        local prefix=text:match('^%s*(GPG[HS]1:)')
        if text:match('^%s*GPCS1:') then
            local header=text:match('^%s*(GPCS1:[^~]+)~')
            local preview=H.ParseShareHeader(header)
            reader=nil
            action:SetText('Merge history')
            if preview and preview.market==H.CurrentMarket() then
                reader=H.ImportShareString
                status:SetText(H.DescribeShare(preview))
            else
                status:SetText('Incomplete share code or different market.')
            end
        elseif prefix=='GPGH1:' then
            reader=H.ImportHistory
            action:SetText('Merge history')
            status:SetText('Price history will merge with your existing records.')
        elseif prefix=='GPGS1:' then
            reader=H.ImportPreferences
            action:SetText('Apply settings')
            status:SetText('This replaces your preferences. Price Sharing settings stay unchanged.')
        else
            reader=nil
            action:SetText('Apply import')
            status:SetText(text=='' and '' or 'Unrecognized string. Copy the entire GrinPriceCharts export.')
        end
        action:SetEnabled(reader~=nil)
    end)
    shield:SetScript('OnHide',function()
        importing,exported,reader=false,nil,nil
        field:ClearFocus()
        field:SetText('')
    end)
    shield:Hide()
    table.insert(UISpecialFrames,'GrinPriceChartsTransferDialog')
    panel:SetScript('OnHide',close)
    local function showFileGuide(reason)
        importing,exported,reader=false,nil,nil
        field:ClearFocus()
        field:SetText('')
        scroll:Hide()
        action:Hide()
        title:SetText('Transfer by file')
        instructions:SetText(reason)
        guide:Show()
        status:SetText('The file replaces history and settings, including Price Sharing, on the new PC.')
        dismiss:SetText('Close')
        shield:Show()
    end
    return function(heading,exporter)
        importing,exported,reader=not exporter,nil,nil
        title:SetText(heading)
        instructions:SetText(exporter and 'Copy the selected string with Ctrl+C.' or
            'Press Ctrl+V to paste your history or settings string.')
        dismiss:SetText(exporter and 'Close' or 'Cancel')
        status:SetText('')
        field:SetText('')
        guide:Hide()
        action:Show()
        scroll:Show()
        action:SetText(exporter and 'Select all' or 'Apply import')
        action:SetEnabled(false)
        shield:Show()
        if exporter then
            local ok,result=pcall(exporter)
            if ok then field:SetText(result) end
            if not ok or field:GetText()~=result then
                if exporter==H.ExportHistory then
                    showFileGuide(ok and 'This history is too long for the copy box.' or result)
                    return
                end
                field:SetText('')
                scroll:Hide()
                instructions:SetText('Export unavailable')
                status:SetText(ok and 'Open the file transfer guide on the Backup tab.' or result)
                return
            end
            exported=result
            action:SetEnabled(true)
        end
        if exporter then
            selectAll()
        else
            scroll:SetVerticalScroll(0)
            field:SetFocus()
        end
    end,showFileGuide
end

local function createSettingsTabs(parent)
    local sections={{'Collection',519,84},{'Graph',398,65},{'Shortcuts',192,86},
        {'Sync',428,112,'Price Sharing'},{'Backup',476,73}}
    local bar=CreateFrame('Frame',nil,parent)
    bar:SetPoint('TOPLEFT',16,-50)
    local width=0
    for _,entry in ipairs(sections) do width=width+entry[3] end
    bar:SetSize(width,26)
    local rule=bar:CreateTexture(nil,'BACKGROUND')
    rule:SetPoint('BOTTOMLEFT')
    rule:SetPoint('BOTTOMRIGHT')
    rule:SetHeight(1)
    rule:SetColorTexture(.46,.36,.2,.7)

    local scroll=CreateFrame('ScrollFrame',nil,parent,'ScrollFrameTemplate')
    scroll:SetPoint('TOPLEFT',0,-84)
    scroll:SetPoint('BOTTOMRIGHT',-28,8)
    scroll.ScrollBar:SetHideIfUnscrollable(true)
    local body=CreateFrame('Frame',nil,scroll)
    body:SetSize(math.max(1,scroll:GetWidth()),1)
    scroll:SetScrollChild(body)
    scroll:HookScript('OnSizeChanged',function(self) body:SetWidth(math.max(1,self:GetWidth())) end)

    local pages,tabs={},{}
    local function selectPage(name)
        for id,page in pairs(pages) do
            page:SetShown(id==name)
            tabs[id]:SetEnabled(id~=name)
            tabs[id].indicator:SetShown(id==name)
        end
        body:SetHeight(pages[name]:GetHeight())
        scroll:SetVerticalScroll(0)
    end
    local left=0
    for _,entry in ipairs(sections) do
        local name=entry[1]
        local page=CreateFrame('Frame',nil,body)
        page:SetPoint('TOPLEFT')
        page:SetPoint('TOPRIGHT')
        page:SetHeight(entry[2])
        pages[name]=page
        local tab=CreateFrame('Button',nil,bar)
        tab:SetPoint('TOPLEFT',left,0)
        tab:SetSize(entry[3]-1,26)
        left=left+entry[3]
        tab:SetNormalFontObject('GameFontHighlightSmall')
        tab:SetHighlightFontObject('GameFontNormalSmall')
        tab:SetDisabledFontObject('GameFontNormalSmall')
        tab:SetText(entry[4] or name)
        tab.indicator=tab:CreateTexture(nil,'ARTWORK')
        tab.indicator:SetPoint('BOTTOMLEFT',3,0)
        tab.indicator:SetPoint('BOTTOMRIGHT',-3,0)
        tab.indicator:SetHeight(2)
        tab.indicator:SetColorTexture(1,.8,.25,1)
        tab:SetScript('OnClick',function() selectPage(name) end)
        tabs[name]=tab
    end
    selectPage('Collection')
    return pages,tabs
end

function H.CreateSettings()
    if panel then return end
    panel=CreateFrame('Frame',nil,UIParent); panel:Hide()
    label(panel,'GrinPriceCharts',16,-16,'GameFontNormalLarge')
    local pages,tabs=createSettingsTabs(panel)
    local function section(page,title,y,height)
        local card=CreateFrame('Frame',nil,page,'BackdropTemplate')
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
            local column = (i-1) % 4
            local row = math.floor((i-1) / 4)
            buttons[value]=button(parent,entry[2],14+column*91,-37-row*29,85,function() set(value); refresh() end)
        end
        refreshers[#refreshers+1]=refresh
    end
    local provider=section(pages.Collection,'PRICE SOURCE',0,112)
    choices(provider,{{'Auto','Auto (both)'},{'TSM','TSM'},{'Auctionator','Auctionator'}},function() return GrinPricesDB.priceProvider or 'Auto' end,H.SetProvider)
    local available=label(provider,'',14,-71)
    label(provider,'Live AH results take priority. Auto compares changes in cached prices.',14,-90)
    refreshers[#refreshers+1]=function() available:SetText(H.ProviderStatus()) end
    local sampling=section(pages.Collection,'SNAPSHOT INTERVAL',-122,126)
    choices(sampling,{{5,'5 min'},{15,'15 min'},{30,'30 min'},{60,'60 min'}},function() return H.Interval()/60 end,H.SetInterval)
    label(sampling,'Auction results are saved immediately. This interval controls cache checks.\nAfter 24 hours, points become hourly. After 7 days, they become daily.\nHistory is kept for up to 90 days.',14,-74)
    local display=section(pages.Graph,'DEFAULT TIME RANGE',0,110)
    choices(display,{{1,'24 hours'},{7,'7 days'},{30,'30 days'},{90,'90 days'}},function() return GrinPricesDB.defaultDays or 1 end,H.SetDefaultRange)
    label(display,'Default time range. Change it temporarily with the buttons on the graph.\nAt least two saved observations are needed to draw a line.',14,-74)
    local appearance=section(pages.Graph,'APPEARANCE',-120,108)
    choices(appearance,{{'letters','g / s / c'},{'icons','Coin icons'}},function() return GrinPricesDB.priceFormat or 'letters' end,function(value) H.SetAppearance('priceFormat',value) end)
    local iconCheck=checkbox(appearance,'Show item icon beside its name',-70,function(value)
        H.SetAppearance('showItemIcon',value)
    end)
    local hover=section(pages.Graph,'ITEM SEARCH AND PREVIEWS',-238,148)
    local previewCheck=checkbox(hover,'Preview bag items on hover',-30,function(value)
        H.SetAppearance('previewBags',value)
    end)
    label(hover,'Hover in your bags with a chart open. Move away to restore the chart.',14,-61)
    local smartCheck=checkbox(hover,'Smart search',-78,function(value)
        H.SetAppearance('smartSearch',value)
    end)
    H.RefreshSearchOption=function() smartCheck:SetChecked(GrinPricesDB.smartSearch~=false) end
    label(hover,'Start with any word. “Mage staff” and “magestaff” find the same items.\nTurn this off to use full names, item IDs or links.',14,-110)
    local access=section(pages.Shortcuts,'OPEN FROM AN ITEM',0,172)
    local modifiers = {}
    for _, keys in ipairs({'Off','Ctrl','Shift','Alt','Ctrl+Shift','Ctrl+Alt','Shift+Alt','Ctrl+Shift+Alt'}) do
        modifiers[#modifiers+1] = {keys, keys}
    end
    choices(access, modifiers, H.ClickShortcut, function(keys) GrinPricesDB.clickShortcut = keys end)
    label(access,'Type /gpc for the graph or /gpc settings for this page.\nOr hold the selected keys and click an item in chat or your bags.',14,-102)
    label(access,'With chat open, Shift-click the chart icon to insert the item link.',14,-141)
    local function peerChoice(card,key,title,y)
        local box=checkbox(card,title,y,function(value) H.SetPeerOption(key,value) end)
        refreshers[#refreshers+1]=function() box:SetChecked(H.PeerOption(key)) end
    end
    local sync=section(pages.Sync,'PRICE SHARING  |cffffa65a(Experimental)|r',0,142)
    peerChoice(sync,'enabled','Share price data',-30)
    label(sync,'Charts can automatically request up to 7 days of hourly prices.\n'..
        'Other players can see your character and the item you request.\n'..
        'You share only prices collected locally from TSM or Auctionator.\n'..
        'Imports, peer prices and records of unknown origin stay private.',14,-68)
    local peers=section(pages.Sync,'EXCHANGE PRICES WITH',-152,130)
    peerChoice(peers,'guild','Guild members',-30)
    peerChoice(peers,'friends','WoW and Battle.net friends',-60)
    peerChoice(peers,'party','Premade party members',-90)
    local cache=section(pages.Sync,'PEER HISTORY',-292,124)
    label(cache,'Charts label peer prices and use them only to fill gaps.\n'..
        'Peers supply prices and source labels. Neither can be verified.\n'..
        'Clear the peer cache for all markets. Local and imported prices stay.',14,-34)
    local cleared=label(cache,'',186,-90)
    button(cache,'Clear peer history',14,-83,160,function()
        H.ClearPeerHistory()
        H.PeerOptionsChanged()
        cleared:SetText('Peer history cleared.')
    end)
    pages.Sync:SetScript('OnHide',function() cleared:SetText('') end)
    local rulesets=section(pages.Collection,'OTHER RULESETS',-258,114)
    local otherCheck=checkbox(rulesets,'Save prices for other rulesets',-30,H.SetOtherRulesets)
    label(rulesets,'Each ruleset has its own history. Charts always show your current ruleset.',14,-60)
    local otherState=label(rulesets,'',14,-78)
    local statusCard=section(pages.Collection,'COLLECTION STATUS',-382,123)
    local state=label(statusCard,'',14,-34)
    local coverage=label(statusCard,'',14,-68)
    local function refreshCoverage()
        local named,tracked
        if H.SearchCoverage then named,tracked=H.SearchCoverage() end
        coverage:SetText(named and tracked and
            ('Searchable items: %d / %d tracked IDs'):format(named,tracked) or
            'Searchable items: not ready yet.')
    end
    function H.RefreshSearchCoverage()
        if statusCard:IsVisible() then refreshCoverage() end
    end
    local function refreshStatus()
        state:SetText(H.SettingsStatus())
        otherCheck:SetChecked(GrinPricesDB.collectOtherRulesets==true)
        otherState:SetText(H.OtherRulesetsStatus())
        refreshCoverage()
    end
    function H.RefreshCollection()
        if statusCard:IsVisible() then refreshStatus() end
    end
    tabs.Collection:HookScript('OnClick',refreshStatus)
    local function refresh()
        for _,fn in ipairs(refreshers) do fn() end
        iconCheck:SetChecked(GrinPricesDB.showItemIcon or false)
        previewCheck:SetChecked(GrinPricesDB.previewBags~=false)
        H.RefreshSearchOption()
        if pages.Collection:IsShown() then refreshStatus() end
    end
    button(statusCard,'Refresh status',14,-88,120,refresh)
    local defaults=section(pages.Backup,'DEFAULT SETTINGS',-238,86)
    button(defaults,'Restore defaults',14,-32,130,function()
        GrinPricesDB.peerOptions=nil
        H.PeerOptionsChanged()
        H.SetOtherRulesets(false)
        H.SetProvider('Auto'); H.SetInterval(30); H.SetDefaultRange(1); GrinPricesDB.clickShortcut=nil
        H.SetAppearance('priceFormat','letters'); H.SetAppearance('showItemIcon',false)
        H.SetAppearance('previewBags',true)
        H.SetAppearance('smartSearch',true)
        refresh()
    end)
    label(defaults,'Turns off Price Sharing. Keeps your price history and window position.',14,-61)
    local exportCard=section(pages.Backup,'EXPORT',0,86)
    local importCard=section(pages.Backup,'IMPORT',-96,132)
    local feedback=label(importCard,'Open a history or settings string from another installation.',14,-72)
    feedback:SetPoint('TOPRIGHT',importCard,'TOPRIGHT',-14,-72)
    label(importCard,'Use a file to move your full history and settings together.',14,-102)
    local openTransfer,showFileGuide=createTransferDialog(refresh,feedback)
    H.OpenShareCode=function(code)
        openTransfer('Copy market history',function() return code end)
    end
    button(exportCard,'Export history',14,-36,145,function() openTransfer('Export history',H.ExportHistory) end)
    button(exportCard,'Export settings',166,-36,145,function() openTransfer('Export settings',H.ExportPreferences) end)
    button(importCard,'Import from string',14,-36,190,function() openTransfer('Import from string') end)
    button(importCard,'File transfer guide',212,-36,160,function()
        showFileGuide('Move your history and settings together in one file.')
    end)
    local sharing=section(pages.Backup,'SHARE MARKET HISTORY',-334,130)
    button(sharing,'Offer to party',14,-36,145,function() H.SharingCommand('share','') end)
    button(sharing,'Copy share code',166,-36,145,function() H.SharingCommand('share','code') end)
    label(sharing,'Offers and codes share only local TSM and Auctionator prices.\n'..
        'Each covers 7 days in this market, one closing price per item per UTC day.\n'..
        'Preview party offers in chat. Paste share codes under Import.',14,-73)
    panel:SetScript('OnShow',function()
        if EventRegistry then H.SetSettingsVisible(true) end
        refresh()
    end)
    if EventRegistry then
        EventRegistry:RegisterCallback('SettingsPanel.OnHide',function() H.SetSettingsVisible(false) end,panel)
    end
    if Settings and Settings.RegisterCanvasLayoutCategory then
        category=Settings.RegisterCanvasLayoutCategory(panel,'GrinPriceCharts')
        Settings.RegisterAddOnCategory(category)
    end
end
function H.OpenSettings()
    H.CreateSettings()
    if category then Settings.OpenToCategory(category:GetID()) end
end
