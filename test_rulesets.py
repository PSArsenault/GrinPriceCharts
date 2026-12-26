"""Run in the existing offline collector and WoW UI harnesses."""


def verify_ruleset_collection(lua):
    lua.execute("""
    local db=GrinPricesDB
    db.markets={}; db.lastScan=nil
    local normal,pvp='1 /  / Normal / Horde','1 /  / PvP / Horde'
    GetRealmName=function() return '' end
    local pref='r@Normal@coreOptions@auctionDBAltRealm'
    TradeSkillMasterDB={[pref]='PvP-Horde'}
    local alternateCalls,activeCalls,low=0,0,700
    TSM_API.GetCustomPriceValue=function(name,id)
        if name=='DBAltMinBuyout' or name=='DBAltMarket' then
            alternateCalls=alternateCalls+1
            if id=='i:2' then return end
            if id=='i:3' then error('No price') end
            if id=='i:4' then return name=='DBAltMarket' and 990 or 0 end
            return name=='DBAltMarket' and 900 or low
        end
        activeCalls=activeCalls+1
        return name=='DBMarket' and 120 or 100
    end
    local function start()
        local n=#timers
        clock=clock+1801
        timers[1].run()
        if #timers>n then return timers[#timers] end
    end
    local function sweep()
        local scan=assert(start())
        for _=1,10 do
            if not scan.cancelled then scan.run() end
        end
        assert(scan.cancelled)
    end
    H.Catalog={1,2,3,4}
    H.BindAlternate(H.CurrentMarket())
    assert(not db.collectOtherRulesets)
    sweep()
    assert(activeCalls==8 and alternateCalls==0 and not db.markets[pvp])
    H.SetOtherRulesets(true)
    assert(H.AlternateMarket(normal)==pvp)
    H.SetProvider('Auctionator')
    Auctionator={API={v1={GetAuctionPriceByItemID=function() return 555 end}}}
    sweep()
    assert(alternateCalls==0 and not db.markets[pvp])
    H.SetProvider('TSM')
    local scan=start()
    combat=true; scan.run(); combat=false
    assert(alternateCalls==0 and not scan.cancelled)
    scan.run()
    local extra=db.markets[pvp]
    assert(scan.cancelled and alternateCalls==8 and db.lastScan.priced==4)
    assert(db.lastScan.market==normal and db.lastScan.alternate==pvp and db.lastScan.alternatePriced==2)
    assert(H.OtherRulesetsStatus():find('PvP%-Horde') and not extra[2] and not extra[3])
    local function last(item) local rows=H.Points(item); return rows[#rows] end
    local point=last(extra[1])
    assert(point.low==700 and point.value==900 and point.source=='TSMAlt' and point.origin=='L')
    assert(not H.ShareablePoint(point) and not last(extra[4]).low and last(extra[4]).value==990)
    assert(last(db.markets[normal][1]).low==100 and last(db.markets[normal][1]).value==120)
    -- A live auction price on the other ruleset survives stale cache reads.
    clock=clock+1
    H.SamplePrices(extra,1,clock,2400)
    H.SetProvider('Auto')
    sweep(); sweep()
    assert(extra[1].liveLow==2400 and extra[1].altLow==700 and extra[1].tsmLow==100)
    low=765; sweep()
    assert(not extra[1].liveAt and last(extra[1]).low==765)
    -- If a slot consumes the time budget, the next tick resumes the pair.
    local stop=debugprofilestop
    local elapsed=0
    debugprofilestop=function() elapsed=elapsed+2; return elapsed end
    local oldAlt,oldActive=alternateCalls,activeCalls
    scan=start(); scan.run()
    assert(activeCalls==oldActive+2 and alternateCalls==oldAlt)
    scan.run()
    assert(activeCalls==oldActive+2 and alternateCalls==oldAlt+2)
    debugprofilestop=stop
    scan.run(); assert(scan.cancelled)
    -- Both markets share a single ten-slot work budget.
    H.Catalog={1,2,3,4,5,6,7,8,9,10,11}
    oldAlt,oldActive=alternateCalls,activeCalls
    scan=start(); scan.run()
    assert(not scan.cancelled and alternateCalls-oldAlt==10 and activeCalls-oldActive==10)
    TradeSkillMasterDB[pref]='Hardcore-Horde'
    scan.run()
    assert(scan.cancelled and alternateCalls-oldAlt==10 and not db.lastScan.alternate)
    assert(not db.markets['1 /  / Hardcore / Horde'] and H.OtherRulesetsStatus():find('/reload'))
    TradeSkillMasterDB[pref]='PvP-Horde'
    scan=start(); scan.run()
    H.SetOtherRulesets(false); assert(scan.cancelled)
    oldAlt=alternateCalls; sweep()
    assert(alternateCalls==oldAlt and db.markets[pvp]==extra)
    H.SetOtherRulesets(true)
    scan=start(); scan.run()
    C_GameRules.IsGameRuleActive=function(flag) return flag==2 end
    local total=activeCalls+alternateCalls
    scan.run()
    assert(scan.cancelled and H.CurrentMarket()==pvp and not start() and activeCalls+alternateCalls==total)
    assert(not H.SettingsStatus():find('Last collection'))
    C_GameRules.IsGameRuleActive=function() error('unavailable') end
    assert(not H.CurrentMarket() and not start())
    C_GameRules.IsGameRuleActive=function() return false end
    for _,bad in ipairs({'','Normal-Horde','PvP-Alliance','PvP','US-PvP-Horde','unknown-Horde'}) do
        TradeSkillMasterDB[pref]=bad
        H.BindAlternate(normal)
        assert(not H.AlternateMarket(normal))
    end
    TradeSkillMasterDB[pref]='PvP-Horde'
    canaccesstable=function(t) return t~=TradeSkillMasterDB end
    H.BindAlternate(normal); assert(not H.AlternateMarket(normal)); canaccesstable=nil
    issecretvalue=function(v) return v=='PvP-Horde' end
    H.BindAlternate(normal); assert(not H.AlternateMarket(normal)); issecretvalue=nil
    TradeSkillMasterDB=nil
    H.BindAlternate(normal); sweep(); assert(alternateCalls==oldAlt+10)
    H.Catalog={2,3}
    TradeSkillMasterDB={[pref]='Roleplay-Horde'}
    H.BindAlternate(normal); sweep()
    assert(db.lastScan.alternatePriced==0 and not db.markets['1 /  / RP / Horde'])
    assert(H.OtherRulesetsStatus():find('no cached'))
    local names={Normal='Normal',PvP='PvP',RP='Roleplay',['RP PvP']='Roleplay PvP',Hardcore='Hardcore'}
    for _,faction in ipairs({'Horde','Alliance'}) do
        for from,name in pairs(names) do
            for to,other in pairs(names) do
                local current='3 /  / '..from..' / '..faction
                TradeSkillMasterDB={['r@'..name..'@coreOptions@auctionDBAltRealm']=other..'-'..faction}
                H.BindAlternate(current)
                local key=H.AlternateMarket(current)
                if to==from then assert(not key) else assert(key=='3 /  / '..to..' / '..faction) end
            end
        end
    end
    """)
    print("PASS: optional alternate TSM coverage, isolation, frame budget, combat, live priority, missing prices, market changes")


def verify_ruleset_ui(lua):
    lua.execute("""
    local controls={}
    for _,f in ipairs(frames) do if rawget(f,'text') then controls[f.text]=f end end
    local function click(label) controls[label].scripts.OnClick() end
    local panel=controls.Collection:GetParent():GetParent()
    local check=controls['Save prices for other rulesets']:GetParent()
    local db=GrinPricesDB
    local oldPrices,oldRules,oldRealm=TSM_API.GetCustomPriceValue,C_GameRules.IsGameRuleActive,GetRealmName
    local oldMarkets,oldScan,oldPrefs=db.markets,db.lastScan,H.ExportPreferences()
    db.markets={}; db.lastScan=nil
    GetRealmName=function() return '' end
    panel:Show(); click('Collection')
    assert(not check:GetChecked() and not oldPrefs:find('rulesets=1'))
    H.BindAlternate(H.CurrentMarket())
    check:SetChecked(true); check.scripts.OnClick(check)
    assert(db.collectOtherRulesets and H.OtherRulesetsStatus():find('/tsm > Settings > General Settings > General Options',1,true))
    assert(H.OtherRulesetsStatus():find('AuctionDB data alternate realm',1,true))
    click('Auctionator'); assert(H.OtherRulesetsStatus():find('Auto or TSM'))
    click('Auto (both)')
    local normal,pvp='1 /  / Normal / Horde','1 /  / PvP / Horde'
    TradeSkillMasterDB={['r@Normal@coreOptions@auctionDBAltRealm']='PvP-Horde'}
    assert(not H.AlternateMarket(normal))
    H.BindAlternate(normal); click('Refresh status')
    assert(H.AlternateMarket(normal)==pvp)
    local found=false
    for _,f in ipairs(check.parent.children) do
        if rawget(f,'text')==H.OtherRulesetsStatus() then found=true end
    end
    assert(found and H.OtherRulesetsStatus():find('PvP%-Horde'))
    local prefs=H.ExportPreferences()
    assert(prefs:find('rulesets=1'))
    click('Restore defaults'); assert(not db.collectOtherRulesets)
    H.ImportPreferences(prefs); assert(db.collectOtherRulesets)
    click('Price Sharing'); panel:Hide(); closeSettings()
    local id=123
    db.markets[normal]={}; db.markets[pvp]={}
    H.Record(db.markets[normal],id,time()-120,10000,12000,'TSM')
    H.Record(db.markets[pvp],id,time()-120,70000,72000,'TSMAlt')
    local function price(gold)
        SlashCmdList.GRINPRICES(tostring(id))
        for _,f in ipairs(GrinPricesFrame.children) do
            if rawget(f,'text') and f.text:find('Saved low: |r'..gold..'g 0s 0c',1,true) then return true end
        end
    end
    TSM_API.GetCustomPriceValue=function() return nil end
    assert(price(1))
    C_GameRules.IsGameRuleActive=function(flag) return flag==2 end
    assert(price(7) and #H.PeerOffer(pvp,id,time())==0 and not pcall(H.MakeShare,7))
    local item=db.markets[pvp][id]
    db.markets[pvp][id]=nil
    assert(not price(1))
    db.markets[pvp][id]=item
    local backup=H.ExportHistory()
    db.markets[pvp][id].altLow=70000
    H.ImportHistory(backup)
    assert(db.markets[pvp][id].altLow==70000)
    db.markets[pvp]={}; H.ImportHistory(backup)
    local p=H.Points(db.markets[pvp][id])[1]
    assert(p.low==70000 and p.source=='TSMAlt' and p.origin=='I' and not H.ShareablePoint(p))
    C_GameRules.IsGameRuleActive=oldRules
    assert(price(1))
    GrinPricesFrame:Hide()
    TradeSkillMasterDB=nil
    GetRealmName,TSM_API.GetCustomPriceValue=oldRealm,oldPrices
    db.markets,db.lastScan=oldMarkets,oldScan
    H.BindAlternate(H.CurrentMarket()); H.ImportPreferences(oldPrefs)
    assert(not db.collectOtherRulesets)
    """)
    print("PASS: other rulesets settings, defaults, saved preferences, current-only chart, private backup and sharing exclusions")
