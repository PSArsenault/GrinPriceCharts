"""Exercise the settings panel using portable stand-ins for WoW's native codec."""
import base64
import zlib


def verify_transfer(lua):
    # Use hex inside the bridge so Lupa never decodes compressed binary as UTF-8.
    lua.globals().C_EncodingUtil = lua.table(
        CompressString=lambda s: zlib.compress(s.encode()).hex(),
        DecompressString=lambda h: zlib.decompress(bytes.fromhex(h)).decode(),
        EncodeBase64=lambda h: base64.b64encode(bytes.fromhex(h)).decode(),
        DecodeBase64=lambda s: base64.b64decode(s, validate=True).hex(),
    )
    lua.execute("""
    local controls,field={}
    for _,f in ipairs(frames) do
        if f.kind=='Button' and rawget(f,'text') then controls[f.text]=f end
        if f.kind=='EditBox' then field=f end
    end
    local function click(label) controls[label].scripts.OnClick() end
    local dialog=GrinPriceChartsTransferDialog
    local action=controls['Apply import']
    local guide
    for _,f in ipairs(frames) do
        local text=rawget(f,'text')
        if type(text)=='string' and text:find('_forever_/WTF/Account/',1,true) then guide=f end
    end
    assert(guide and guide.text:find('GrinPrices.lua',1,true))
    click('File transfer guide')
    assert(dialog:IsShown() and guide:IsShown() and not action:IsShown() and not field:GetParent():IsShown())
    click('Close')
    local function startImport()
        click('Import from string')
        assert(dialog:IsShown() and field:GetText()=='' and not action.enabled)
    end
    local db=GrinPricesDB
    local previousMarkets=db.markets
    db.markets={test={[42]={data=string.rep('a',32768)}}}
    click('Export history')
    assert(dialog:IsShown() and guide:IsShown() and not action:IsShown() and field:GetText()=='')
    click('Close')
    db.markets=previousMarkets
    db.window={point='TOPLEFT',relative='BOTTOMLEFT',x=15.5,y=-40,width=750,height=250}
    db.intervalMinutes=15; db.defaultDays=7; db.clickShortcut='Ctrl+Alt'
    db.priceProvider='Auctionator'; db.showItemIcon=true; db.priceFormat='icons'
    click('Export settings')
    local prefs=field:GetText()
    assert(dialog:IsShown() and action:IsShown() and field:GetParent():IsShown() and not guide:IsShown() and action.text=='Select all')
    field.text='accidental change'; field.scripts.OnTextChanged(field,true)
    assert(field:GetText()==prefs)
    click('Close'); assert(not dialog:IsShown() and field:GetText()=='')
    click('Restore defaults')
    db.window=nil
    startImport()
    field:SetText('wrong string'); assert(not action.enabled)
    field:SetText(prefs); assert(action.enabled and action.text=='Apply settings')
    field.scripts.OnEscapePressed()
    assert(not dialog:IsShown() and db.window==nil)
    startImport()
    field:SetText(prefs); click('Apply import')
    assert(not dialog:IsShown())
    assert(H.ExportPreferences()==prefs and db.window.x==15.5)
    assert(not pcall(H.ImportPreferences,prefs..':extra') and H.ExportPreferences()==prefs)
    local a='1 / Example / Normal / Horde'; local b='1 / Example / PvP / Horde'
    local stamp=time()-3600
    db.markets={[a]={},[b]={}}
    for i=1,10000 do H.Record(db.markets[a],i,stamp,i,2*i,'TSM') end
    db.markets[b]['v:5:-2']={points={{t=stamp,low=33}}}
    db.extraItems={[12345678]=true}
    click('Export history')
    local history=field:GetText()
    local scroll=field:GetParent()
    assert(field==scroll.EditBox and scroll.h>=120 and field.w==scroll.w-18 and scroll.layoutUpdated)
    assert(history==H.ExportHistory() and #history>4096 and scroll.scrollOffset==0)
    scroll:SetVerticalScroll(80); action.scripts.OnClick()
    assert(scroll.scrollOffset==0 and field:GetText()==history)
    click('Close')
    assert(history:match('^GPGH1:') and history:find('.',1,true))
    db.markets={[a]={}}; db.extraItems={}
    local market=db.markets[a]
    H.Record(market,5,stamp,99,nil,'Auctionator')
    H.Record(market,5,stamp+1800,111,nil,'Auctionator')
    H.Record(market,19000,stamp,100,nil,'TSM')
    local track,tracked=H.TrackHistoryItem,{}
    H.TrackHistoryItem=function(id) tracked[id]=true; track(id) end
    local function assertUntouched()
        assert(not next(tracked))
        assert(not market[1] and not db.markets[b] and not next(db.extraItems) and market[19000])
    end
    assert(not pcall(H.ImportHistory,history:sub(1,-3))); assertUntouched()
    local body=history:match('^GPGH1:%d+:(.+)$')..'.AA=='
    assert(not pcall(H.ImportHistory,'GPGH1:'..#body..':'..body)); assertUntouched()
    assert(not pcall(H.ImportHistory,prefs) and not pcall(H.ImportPreferences,history))
    startImport()
    field:SetText(history:sub(1,-3)); click('Apply import')
    assert(dialog:IsShown()); assertUntouched()
    field:SetText(history); assert(action.enabled and action.text=='Merge history')
    click('Apply import')
    assert(not dialog:IsShown())
    assert(field:GetText()=='' and market==db.markets[a] and market[10000] and market[19000])
    assert(db.extraItems[12345678] and H.ExportPreferences()==prefs)
    assert(tracked[10000] and tracked['v:5:-2'] and not db.extraItems[10000])
    H.TrackHistoryItem=track
    local special=db.markets[b]['v:5:-2']
    assert(special.source=='Observed' and H.Points(special)[1].low==33)
    assert(H.Points(special)[1].origin=='I')
    assert(H.Points(market[5])[1].origin=='L' and H.Points(market[10000])[1].origin=='I')
    local result=market[5].data
    assert(#H.Points(market[5])==2 and H.Points(market[5])[1].low==99)
    H.ImportHistory(history)
    assert(market[5].data==result and #H.Points(db.markets[b]['v:5:-2'])==1)
    local currentMarket=H.CurrentMarket
    H.CurrentMarket=function() return b end
    assert(not pcall(H.MakeShare,1)) -- Only an imported random-stat variant.
    H.Record(db.markets[b],201,stamp,701,900,'Auctionator')
    H.SamplePrices(db.markets[b],203,stamp,24400)
    local private=H.ExportHistory()
    H.SamplePrices(db.markets[b],203,stamp-1,23000)
    H.ImportHistory(private)
    local locked=db.markets[b][203]
    assert(locked.liveAt==stamp-1 and locked.liveLow==23000)
    H.Record(db.markets[b],203,stamp+5,nil,10399,'TSM')
    local prices=H.Range(locked,time(),1)
    assert(#prices==2 and prices[1].low==23000 and prices[2].value==10399)
    assert(#H.Points(locked)==3) -- the import remains available in the backup
    db.markets[b][203]=nil
    H.SamplePrices(db.markets[b],203,stamp,24400)
    H.Record(db.markets[b],'v:7:-3',stamp,123,nil,'Observed')
    assert(H.PeerStore(b,202,{{t=stamp,low=998,source='TSM'}},time())==1)
    local header,payload=H.MakeShare(1)
    assert(H.ParseShareHeader(header).items==1)
    local offer=H.PeerOffer(b,201,time())
    assert(#offer==1 and offer[1].low==701 and not offer[1].value)
    assert(#H.PeerOffer(b,203,time())==0)
    db.markets[b]={}
    startImport(); field:SetText(header..'~'..payload)
    assert(action.enabled and action.text=='Merge history' and not next(db.markets[b]))
    click('Apply import')
    assert(not dialog:IsShown() and H.Points(db.markets[b][201])[1].origin=='I')
    assert(not H.Points(db.markets[b][201])[1].value and not db.markets[b][203])
    assert(not db.markets[b][202] and not db.markets[b]['v:5:-2'] and not db.markets[b]['v:7:-3'])
    assert(not pcall(H.MakeShare,1) and #H.PeerOffer(b,201,time())==0)
    H.ClearPeerHistory()
    H.CurrentMarket=currentMarket
    """)
    print("PASS: two-PC transfer via panel, 10,000 items, both markets, variants, legacy data, duplicate and damaged imports")
