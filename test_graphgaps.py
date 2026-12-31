"""Inspect actual chart strokes and plot hover text in the offline UI harness."""


def verify_graph_gaps(lua):
    lua.execute("""
    local chart,tip,db=GrinPricesFrame,GameTooltip,GrinPricesDB
    local plot
    for _,child in ipairs(chart.children) do if rawget(child,'yTicks') then plot=child end end
    local prices,clock,cursor=H.ReadPrices,time,GetCursorPosition
    local range,interval=db.defaultDays,db.intervalMinutes
    local key,id=H.CurrentMarket(),19973
    local market=db.markets[key]
    assert(not market[id] and not H.PeerOption('enabled'))
    local day,jan1=H.DAY,1767225600 -- 2026-01-01 00:00 UTC
    local now,days,mouse,lines,owner
    time=function() return now end
    H.ReadPrices=function() end
    plot.IsMouseOver=function() return true end
    plot.GetLeft=function() return 0 end
    plot.GetEffectiveScale=function() return 1 end
    GetCursorPosition=function() return mouse,0 end
    tip.SetOwner=function(_,frame) owner=frame end
    tip.IsOwned=function(_,frame) return frame==owner end
    tip.AddLine=function(_,text) lines[#lines+1]=text end
    local function show(last,span)
        now,days=last,span
        H.SetDefaultRange(days)
        SlashCmdList.GRINPRICES(tostring(id))
        assert(plot:IsVisible())
    end
    local function x(t) return (t-now+days*day)/(days*day)*plot:GetWidth() end
    local function hover(t)
        mouse,lines=x(t),{}
        plot.scripts.OnUpdate(plot,.1)
        assert(#lines>0 and tip:IsShown() and tip:IsOwned(plot))
        return table.concat(lines,'|')
    end
    local function gap(t,message)
        local text=hover(t)
        assert(text:find(message,1,true),text)
        assert(not text:find('Saved low:') and not text:find('Market value:'),text)
    end
    local function strokes(red)
        local solid,faded={},{}
        for _,v in ipairs(plot.children) do
            if v.kind=='Line' and v.layer=='ARTWORK' and v:IsVisible() and v.rgba[1]==red then
                local list=v.rgba[4]==1 and solid or faded
                assert(v.rgba[4]>0 and v.rgba[4]<=1 and v.x2>v.x1)
                list[#list+1]=v
            end
        end
        return solid,faded
    end
    local function dashed(list,a,b)
        local n,last=0,nil
        for _,v in ipairs(list) do
            if v.x1>=x(a)-.001 and v.x2<=x(b)+.001 then
                if not last then assert(math.abs(v.x1-x(a))<.001,'dash starts away from the observation') end
                assert(not last or v.x1>last,'adjacent dashes touch')
                n,last=n+1,v.x2
            end
        end
        assert(n>=2 and math.abs(last-x(b))<.001,'expected separated, faded dashes between observations')
    end

    -- A late Jan 1 to early Jan 6 spans four empty dates. Jan 6 to Jan 7
    -- is 25 hours but skips no date. Jan 7 to Jan 9 skips exactly one.
    local a,b,c,d=jan1+day-1800,jan1+5*day+1800,jan1+6*day+5400,jan1+8*day+900
    H.Record(market,id,jan1,99,199,'TSM')
    for i,t in ipairs({a,b,c,d}) do H.Record(market,id,t,10101*i,10101*i+1,'TSM') end
    local item=market[id]
    assert(#H.Points(item)==4 and H.Points(item)[1].t==a,'fixture must compact Jan 1')
    local data,origins=item.data,item.origins
    show(d,30)
    local observations=0
    for _,v in ipairs(plot.children) do
        if v.kind=='Texture' and v:IsVisible() and rawget(v,'rgba') and v.rgba[4]==1 then
            observations=observations+1
        end
    end
    assert(observations==8,'only the four actual prices in each series get solid markers')
    for _,red in ipairs({.4,1}) do
        local solid,faded=strokes(red)
        assert(#solid==1 and solid[1].x1==x(b) and solid[1].x2==x(c),'adjacent UTC dates must connect')
        dashed(faded,a,b)
        dashed(faded,c,d)
    end
    gap((a+b)/2,'No price data recorded for 4 days.')
    gap((c+d)/2,'No price data recorded for 1 day.')
    for i,t in ipairs({a,b,c,d}) do
        local text=hover(t)
        assert(text:find('Saved low: '..H.FormatMoney(10101*i),1,true),text)
        assert(text:find('Market value: '..H.FormatMoney(10101*i+1),1,true),text)
        assert(not text:find('No price data'),text)
    end
    assert(item.data==data and item.origins==origins and #H.Points(item)==4)

    -- A gap still spans the chart near the limit of the 90-day window.
    market[id]=nil
    H.Record(market,id,jan1,100,nil,'TSM')
    H.Record(market,id,jan1+89*day,200,nil,'TSM')
    show(jan1+89*day,90)
    local solid,faded=strokes(.4)
    assert(#solid==0)
    dashed(faded,jan1,now)
    gap(jan1+45*day,'No price data recorded for 88 days.')

    -- A market-only row must not fill in a missing low, or vice versa.
    for _,lowOnly in ipairs({true,false}) do
        market[id]=nil
        H.Record(market,id,jan1,100,200,'TSM')
        H.Record(market,id,jan1+day,lowOnly and 110,not lowOnly and 220,'TSM')
        H.Record(market,id,jan1+2*day,120,240,'TSM')
        show(jan1+2*day,7)
        local solid,faded=strokes(lowOnly and 1 or .4)
        assert(#solid==0)
        dashed(faded,jan1,jan1+2*day)
        local text=hover(jan1+day)
        assert(text:find(lowOnly and 'No market value recorded for 1 day.' or
            'No saved low recorded for 1 day.',1,true),text)
        assert(text:find(lowOnly and 'Saved low: ' or 'Market value: ',1,true),text)
        assert(not text:find(lowOnly and 'Market value: ' or 'Saved low: ',1,true),text)
    end

    -- A naive 180-point sample of 240 rows drops Jan 4 and Jan 8. Neither
    -- a spurious Jan 4 gap nor an extended Jan 8-13 gap should result.
    market[id]=nil
    db.intervalMinutes=5
    for i=0,7 do H.Record(market,id,jan1+i*day,100+i,nil,'TSM') end
    for i=0,231 do H.Record(market,id,jan1+12*day+i*300,200+i,nil,'TSM') end
    assert(#H.Points(market[id])==240)
    show(jan1+12*day+231*300,30)
    solid,faded=strokes(.4)
    assert(#solid>0 and #solid<=178,'one connector in the 180-point series is dashed')
    dashed(faded,jan1+7*day,jan1+12*day)
    for _,v in ipairs(faded) do assert(v.x1>=x(jan1+7*day)-.001,'thinning invented a missing day') end
    for _,v in ipairs(solid) do
        assert(v.x2<=x(jan1+7*day)+.001 or v.x1>=x(jan1+12*day)-.001,'solid stroke crosses the gap')
    end
    for i=0,7 do assert(hover(jan1+i*day):find('Saved low: '..H.FormatMoney(100+i),1,true)) end
    gap(jan1+9*day,'No price data recorded for 4 days.')

    -- Don't draw a solid line through the one shared day between local
    -- readings when several hundred newer observations crowd the chart.
    market[id]=nil
    for _,i in ipairs({0,1,3}) do H.Record(market,id,jan1+i*day,100+i,nil,'TSM') end
    for i=0,235 do H.Record(market,id,jan1+4*day+i*300,200+i,nil,'TSM') end
    now=jan1+4*day+235*300
    local peerAt=jan1+2*day
    assert(H.PeerStore(key,id,{{t=peerAt,low=155,source='TSM'}},now)==1)
    show(now,7)
    H.SetPeerOption('enabled',true)
    solid,faded=strokes(.4)
    assert(#faded==0 and #solid>0)
    for _,v in ipairs(solid) do assert(v.x1>=x(peerAt) or v.x2<=x(peerAt)) end
    assert(hover(peerAt):find('Price Sharing',1,true))
    H.SetPeerOption('enabled',false)
    gap(peerAt,'No price data recorded for 1 day.')
    H.ClearPeerHistory()

    -- Peer markers and their ordinary dotted connector survive. The long
    -- empty interval still gets dashes and cannot turn into a local quote.
    market[id]=nil
    now=jan1+6*day
    assert(H.PeerStore(key,id,{
        {t=jan1,low=100,source='TSM'}, {t=jan1+3600*12,low=120,source='TSM'},
        {t=now,low=180,source='TSM'}
    },now)==3)
    H.SetPeerOption('enabled',true)
    H.SetDefaultRange(7); days=7
    solid,faded=strokes(.4)
    assert(#solid==0)
    dashed(faded,jan1+3600*12,now)
    local dots,markers=0,0
    for _,v in ipairs(plot.children) do
        if v.kind=='Texture' and v:IsVisible() and rawget(v,'rgba') then
            if v.rgba[4]==.6 then markers=markers+1 end
            if v.rgba[4]==.55 then
                dots=dots+1
                assert(v.points[1][4]<x(jan1+3600*12))
            end
        end
    end
    assert(markers==3 and dots>0 and not market[id])
    gap(jan1+3*day,'No price data recorded for 5 days.')
    assert(hover(now):find('Price Sharing',1,true))
    H.SetPeerOption('enabled',false)
    assert(not tip:IsShown(),'empty plot kept a peer tooltip')
    H.ClearPeerHistory()
    solid,faded=strokes(.4)
    assert(#solid==0 and #faded==0)
    chart:Hide(); tip:Hide()
    tip.AddLine=nil; tip.SetOwner=nil; tip.IsOwned=nil
    plot.IsMouseOver=nil; plot.GetLeft=nil; plot.GetEffectiveScale=nil
    H.ReadPrices,time,GetCursorPosition=prices,clock,cursor
    db.intervalMinutes=interval
    H.SetDefaultRange(range)
    """)
    print("PASS: UTC date gaps, solid and dashed strokes, endpoint prices, independent series, dense data and peer dots")
