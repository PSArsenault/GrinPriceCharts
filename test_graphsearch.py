"""Standalone graphs and real index lookups in the offline WoW UI harness."""


def verify_graph_search(lua):
    lua.execute("""
    local db,chart,tip,command=GrinPricesDB,GrinPricesFrame,GameTooltip,SlashCmdList.GRINPRICES
    local air,ore=7069,248815
    local info,prices,after,combat=C_Item.GetItemInfo,H.ReadPrices,C_Timer.After,InCombatLockdown
    local previousWindow=db.window
    db.window={point='CENTER',relative='CENTER',x=0,y=0,width=320,height=130}
    local pending,reads,requests={},{},{}
    C_Timer.After=function(delay,f) assert(delay==0); pending[#pending+1]=f end
    local function flush()
        local todo=pending; pending={}
        for _,f in ipairs(todo) do f() end
    end
    H.ReadPrices=function(id) reads[#reads+1]=id; return 10203,14000,'TSM' end
    H.RequestPeerSync=function(id) requests[#requests+1]=id end
    H.SetPeerOption('enabled',true)
    C_Item.GetItemInfo=function(ref)
        if ref==air or ref=='item:7069' then return 'Elemental Air' end
        if ref=='item:248815' then return 'Heavy Thorium Ore' end
    end
    local function visible(label)
        for _,f in ipairs(chart.children) do
            if rawget(f,'text')==label and f:IsVisible() then return true end
        end
        return false
    end
    local function tooltip(id)
        tip.scripts.OnTooltipCleared(tip)
        tip.GetProcessingTooltipInfo=function() return {getterName='GetBagItem',getterArgs={0,2}} end
        tip.GetItem=function() return 'Item','item:'..id end
        itemPostCall(tip); tip:Show()
    end
    local function leave() tip:Hide(); flush() end
    local function event(name) auctionEvent(nil,name) end
    local function check(box,value) box:SetChecked(value); box.scripts.OnClick(box) end
    local result=H.SearchItemNames('  [HEav   tho ORe]  ')
    assert(#result==1 and result[1].id==ore and result[1].name=='Heavy Thorium Ore')
    assert(H.SearchItemNames('Thorium Ore')[1].id==10620)
    assert(#H.SearchItemNames('heav tho')==3 and #H.SearchItemNames('recr shi')==2)
    assert(#H.SearchItemNames('he')==5 and H.SearchItemNames('he').more)
    assert(#H.SearchItemNames('  ')==0 and #H.SearchItemNames('heav .*')==0)
    assert(#H.SearchItemNames('heav [')==0 and #H.SearchItemNames('ore heav')==0)
    -- Opening a graph is not a price lookup. Previewing does not learn or share items.
    local market=db.markets[H.CurrentMarket()]
    local saved=market[air].data
    local opens=Settings.opens
    command('')
    assert(Settings.opens==opens and visible('Settings'))
    assert(H.Detached and chart:IsVisible() and chart:GetParent()==UIParent)
    assert(chart:GetWidth()>=440 and chart:GetHeight()>=225 and not visible('Dock') and not visible('Expand'))
    local input,plot,bar,smart,setting,menu,settingsButton
    for _,f in ipairs(frames) do
        if f.kind=='EditBox' and f.parent.parent==chart then input=f; bar=f.parent end
        if f.parent==chart and rawget(f,'yTicks') then plot=f end
        if f.parent==chart and rawget(f,'text')=='Settings' then settingsButton=f end
        if rawget(f,'text')=='Smart search' and f.parent.parent.parent~=chart then setting=f.parent end
    end
    for _,f in ipairs(bar.children) do
        if f.kind=='CheckButton' then smart=f elseif f.kind=='Frame' then menu=f end
    end
    assert(input:HasFocus() and not plot:IsShown() and setting:GetChecked() and smart:GetChecked())
    assert(not menu:IsShown() and #requests==0 and #reads==0)
    tooltip(air); assert(visible('Elemental Air') and plot:IsVisible())
    tooltip(ore); flush(); assert(visible('Heavy Thorium Ore'))
    leave(); assert(not plot:IsShown() and not visible('Heavy Thorium Ore'))
    assert(market[air].data==saved and #requests==0 and #reads==0)
    local function typeIn(value)
        input:SetFocus(); input.text=value; input.scripts.OnTextChanged(input,true)
    end
    local function enter() input.scripts.OnEnterPressed(input) end
    typeIn('Heav tho ore')
    assert(menu:IsVisible() and #reads==0 and #requests==0)
    enter()
    assert(reads[1]==ore and requests[1]==ore and visible('Heavy Thorium Ore'))
    assert(not input:HasFocus() and not menu:IsShown())
    -- Both entry points leave the selection in place behind the settings page.
    typeIn('heav tho')
    assert(menu:IsVisible() and chart:GetFrameStrata()=='DIALOG')
    settingsButton.scripts.OnClick(settingsButton)
    assert(Settings.opens==opens+1 and not input:HasFocus() and not menu:IsShown())
    assert(chart:GetFrameStrata()=='MEDIUM' and visible('Heavy Thorium Ore'))
    closeSettings()
    assert(chart:GetFrameStrata()=='DIALOG' and input:GetText()=='heav tho')
    typeIn('missing item'); enter()
    local pendingLookup=timers[#timers]
    command('  settings  '); pendingLookup.run()
    assert(pendingLookup.cancelled and not menu:IsShown() and not input:HasFocus())
    assert(Settings.opens==opens+2 and chart:GetFrameStrata()=='MEDIUM')
    closeSettings()
    assert(chart:GetFrameStrata()=='DIALOG' and visible('Heavy Thorium Ore'))
    assert(#requests==1 and #reads==1)
    tooltip(air); assert(visible('Elemental Air'))
    leave(); assert(visible('Heavy Thorium Ore') and #requests==1)
    -- The last tooltip may linger when an inventory addon changes slots.
    local owner=tip:GetOwner()
    local over=owner.IsMouseOver
    tooltip(air); owner.IsMouseOver=function() return false end
    plot.scripts.OnUpdate(plot,.15)
    assert(visible('Heavy Thorium Ore') and #requests==1 and #reads==1)
    owner.IsMouseOver=over; leave()
    typeIn('heav tho'); enter()
    assert(menu:IsVisible() and #reads==1 and #requests==1)
    input.scripts.OnArrowPressed(input,'DOWN'); enter()
    assert(reads[2]==251291 and visible('Heavy Thorium Bar'))
    typeIn('recr shi'); enter()
    assert(#reads==2 and menu:IsVisible())
    local choices={}
    for _,f in ipairs(menu.children) do
        if f.kind=='Button' and f:IsShown() then choices[#choices+1]=f end
    end
    assert(#choices==2 and choices[2].id.text=='#6120')
    choices[2].scripts.OnClick(); assert(reads[3]==6120)
    -- New choices persist through a pending hover cleanup.
    tooltip(air); tip:Hide()
    command('graph heav tho ore'); flush()
    assert(visible('Heavy Thorium Ore') and reads[4]==ore)
    tooltip(air); event('PLAYER_REGEN_DISABLED'); assert(visible('Heavy Thorium Ore'))
    InCombatLockdown=function() return true end
    tooltip(air); assert(visible('Heavy Thorium Ore')); leave(); InCombatLockdown=combat
    check(smart,false)
    assert(not setting:GetChecked() and #H.SearchItemNames('heav tho ore')==0)
    typeIn('Heav tho ore'); assert(not menu:IsShown()); enter()
    local delayed=timers[#timers]
    typeIn('Heavy Thorium Ore'); assert(delayed.cancelled); enter(); delayed.run()
    assert(#reads==5 and reads[5]==ore)
    H.SetAppearance('previewBags',false)
    tooltip(air); leave(); assert(visible('Heavy Thorium Ore'))
    local savedOptions=H.ExportPreferences()
    check(setting,true); assert(smart:GetChecked())
    H.SetAppearance('previewBags',true)
    H.ImportPreferences(savedOptions)
    assert(not smart:GetChecked() and not setting:GetChecked() and db.previewBags==false and db.smartSearch==false)
    check(setting,true); H.SetAppearance('previewBags',true)
    typeIn('7069'); enter(); assert(reads[6]==air)
    typeIn('share'); input.scripts.OnEscapePressed(input)
    assert(not input:HasFocus() and visible('Elemental Air'))
    typeIn('zzzz missing'); enter(); delayed=timers[#timers]
    chart:Hide(); delayed.run(); tooltip(ore); leave()
    assert(delayed.cancelled and not chart:IsVisible() and #reads==6)
    command('heav tho ore'); assert(visible('Heavy Thorium Ore'))
    tooltip(air); event('AUCTION_HOUSE_SHOW'); leave()
    assert(not chart:IsShown() and not bar:IsShown() and not H.Detached)
    event('AUCTION_HOUSE_CLOSED')
    command('graph'); assert(not plot:IsShown() and input:HasFocus())
    typeIn('zzzz missing'); enter(); delayed=timers[#timers]
    event('AUCTION_HOUSE_SHOW'); delayed.run(); flush()
    assert(delayed.cancelled and not chart:IsShown() and not input:HasFocus())
    assert(not settingsButton:IsShown())
    command('   ')
    assert(H.Detached and visible('Dock') and visible('Expand') and not settingsButton:IsShown())
    event('AUCTION_HOUSE_CLOSED')
    command('options'); assert(not chart:IsShown() and Settings.opens==opens+3); closeSettings()
    command(''); assert(visible('Settings') and not visible('Dock') and input:HasFocus())
    chart:Hide()
    H.SetPeerOption('enabled',false); H.RequestPeerSync=nil
    db.window=previousWindow
    C_Item.GetItemInfo,H.ReadPrices,C_Timer.After,InCombatLockdown=info,prices,after,combat
    """)
    print("PASS: /gpc, standalone Settings, focus and layer restoration, bag previews, smart search and AH transitions")
