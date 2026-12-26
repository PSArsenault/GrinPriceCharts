local _, H = ...
local allowed = {
    priceProvider = {Auto=true, TSM=true, Auctionator=true},
    intervalMinutes = {['5']=true, ['15']=true, ['30']=true, ['60']=true},
    defaultDays = {['1']=true, ['7']=true, ['30']=true, ['90']=true},
    priceFormat = {letters=true, icons=true},
    showItemIcon = {['0']=true, ['1']=true},
    clickShortcut = {Off=true, Ctrl=true, Shift=true, Alt=true, ['Ctrl+Shift']=true,
        ['Ctrl+Alt']=true, ['Shift+Alt']=true, ['Ctrl+Shift+Alt']=true},
}
local anchors = {CENTER=true, LEFT=true, RIGHT=true, TOP=true, BOTTOM=true,
    TOPLEFT=true, TOPRIGHT=true, BOTTOMLEFT=true, BOTTOMRIGHT=true}
local function check(ok, message)
    if not ok then error(message, 0) end
    return ok
end
local function trim(text)
    return text:match('^%s*(.-)%s*$')
end
function H.ExportPreferences()
    local db = GrinPricesDB
    local fields = {'GPGS1', db.priceProvider or 'Auto', H.Interval()/60, db.defaultDays or 1,
        db.priceFormat or 'letters', db.showItemIcon and '1' or '0', H.ClickShortcut()}
    fields[3] = string.format('%d', fields[3])
    local w = db.window
    if w then
        fields[8] = table.concat({w.point,w.relative,w.x,w.y,w.width,w.height}, ',')
    end
    -- Keep default exports compatible with older GPGS1 readers.
    if db.previewBags==false then fields[#fields+1]='bags=0' end
    if db.smartSearch==false then fields[#fields+1]='smart=0' end
    if db.collectOtherRulesets==true then fields[#fields+1]='rulesets=1' end
    return table.concat(fields, ':')
end
function H.ImportPreferences(text)
    check(#text <= 512, 'Expected a short GrinPriceCharts settings string.')
    local fields = {}
    for value in (trim(text)..':'):gmatch('(.-):') do fields[#fields+1] = value end
    local otherRulesets=fields[#fields]=='rulesets=1'
    if otherRulesets then table.remove(fields) end
    local smartSearch=fields[#fields]~='smart=0'
    if not smartSearch then table.remove(fields) end
    local previewBags=fields[#fields]~='bags=0'
    if not previewBags then table.remove(fields) end
    check(fields[1]=='GPGS1' and (#fields==7 or #fields==8), 'Invalid or unsupported settings string.')
    local prefs = {}
    for i,key in ipairs({'priceProvider','intervalMinutes','defaultDays','priceFormat','showItemIcon','clickShortcut'}) do
        local value = fields[i+1]
        check(allowed[key][value], 'Invalid setting: '..key)
        prefs[key] = value
    end
    local window
    if fields[8] then
        local point,relative,x,y,w,h = fields[8]:match('^(%u+),(%u+),([^,]+),([^,]+),([^,]+),([^,]+)$')
        x,y,w,h = tonumber(x),tonumber(y),tonumber(w),tonumber(h)
        check(anchors[point] and anchors[relative] and x and y and w and h and
            math.abs(x)<=65536 and math.abs(y)<=65536 and w>=319 and w<=1601 and h>=129 and h<=851,
            'Invalid window position or size.')
        window = {point=point,relative=relative,x=x,y=y,width=w,height=h}
    end
    local db = GrinPricesDB
    db.priceProvider, db.intervalMinutes = prefs.priceProvider, tonumber(prefs.intervalMinutes)
    db.defaultDays, db.priceFormat = tonumber(prefs.defaultDays), prefs.priceFormat
    db.showItemIcon, db.clickShortcut, db.window = prefs.showItemIcon=='1', prefs.clickShortcut, window
    db.previewBags=previewBags
    db.smartSearch=smartSearch
    db.collectOtherRulesets=otherRulesets
    H.ApplyImportedSettings()
    return 'Settings imported.'
end

-- Fixed-size compression blocks bound decoding work per call. The byte count detects
-- incomplete copies before decoding. All records are data and never interpreted as Lua.
local RAW_BLOCK, MAX_RAW, MAX_CODE = 32768, 16*1024*1024, 1024*1024
local tooLarge = 'This history is too large to transfer as a text string.'
local invalid = 'Invalid or incomplete price history string.'
local function codec()
    local api = C_EncodingUtil
    check(api and api.CompressString and api.DecompressString and api.EncodeBase64 and api.DecodeBase64,
        'This WoW client requires a file to transfer price history.')
    return api
end

-- Standard backup bodies stay readable by older releases. Acquisition belongs to
-- the destination installation and is deliberately omitted from the wire format.
local function exportHistory(share, yieldWork)
    local api = codec()
    local blockLimit=share and 8192 or RAW_BLOCK
    local blocks, lines, bytes, total, encoded = {}, {}, 0, 0, 0
    local function flush()
        if bytes==0 then return end
        local block = api.EncodeBase64(api.CompressString(table.concat(lines)))
        encoded = encoded + #block + 1
        check(encoded <= MAX_CODE, tooLarge)
        blocks[#blocks+1] = block
        lines, bytes = {}, 0
    end
    local function line(s)
        local n = #s+1
        check(n<=blockLimit and total+n<=MAX_RAW, tooLarge)
        if bytes+n>blockLimit then flush() end
        bytes, total = bytes+n, total+n
        lines[#lines+1] = s..'\n'
    end
    local function writeMarket(key,market)
        line('M '..key)
        local function writeItem(id,item)
            if not item then return end
            if share and type(id)~='number' then return end
            local data=item.data
            if share or item.points then
                local entries={}
                local fallback=type(id)=='string' and 'Observed' or 'TSM'
                local previousDay
                for _,row in ipairs(H.Points(item,share and 'Unknown' or fallback)) do
                    local p=row
                    if share then p=H.ShareablePoint(row) end
                    if p and (not share or (p.t>=share.cutoff and p.t<=share.at)) then
                        local day=math.floor(p.t/H.DAY)
                        local pos=#entries+1
                        if share and previousDay==day then pos=pos-1 end
                        entries[pos]=H.EncodePoint(p,fallback)
                        previousDay=day
                    end
                end
                data=table.concat(entries)
                if share and #entries>0 then
                    share.first=math.min(share.first,tonumber(entries[1]:match('^%d+')))
                    share.last=math.max(share.last,tonumber(entries[#entries]:match('^%d+')))
                    share.items=share.items+1
                end
            end
            if data and data~='' then line('I '..id..' '..data) end
        end
        if yieldWork then
            -- Live scans may add or remove entries between frames.
            local ids={}
            for id in pairs(market) do ids[#ids+1]=id end
            for _,id in ipairs(ids) do writeItem(id,market[id]); yieldWork() end
        else
            for id,item in pairs(market) do writeItem(id,item) end
        end
    end
    if share then
        writeMarket(share.market,GrinPricesDB.markets[share.market] or {})
    else
        for key,market in pairs(GrinPricesDB.markets) do writeMarket(key,market) end
    end
    if not share then
        for id in pairs(GrinPricesDB.extraItems) do line('X '..id) end
    end
    line('END')
    flush()
    local body=table.concat(blocks,'.')
    return 'GPGH1:'..#body..':'..body
end
function H.ExportHistory()
    return exportHistory()
end

-- This small header can be previewed without inflating an unaccepted offer.
local function validMarket(key)
    -- Forever can expose an empty realm name on a ruleset-wide market.
    return #key<=256 and not key:find('[%c|~]') and key:match('^%d+ / [^/]* / [^/]+ / [^/]+$')
end
local function parseHeader(header)
    if type(header)~='string' or #header>180 then return end
    local first,last,items,size,market=header:match('^GPCS1:(%d+):(%d+):(%d+):(%d+):(.+)$')
    first,last,items,size=tonumber(first),tonumber(last),tonumber(items),tonumber(size)
    if not first or first<1 or first>last or last>time()+300 or last<=time()-90*H.DAY or items<1 or items>100000
        or size<1 or size>MAX_CODE+64 or not validMarket(market) then return end
    return {first=first,last=last,items=items,size=size,market=market}
end
H.ParseShareHeader=parseHeader
function H.MakeShare(days,yieldWork)
    local now=time()
    local s={market=H.CurrentMarket(),cutoff=now-days*H.DAY,at=now,first=now,last=0,items=0}
    check(s.market,'Your current market is unavailable.')
    local body=exportHistory(s,yieldWork)
    check(s.items>0,'No locally collected TSM or Auctionator prices to share in this market for that date range.')
    local header=('GPCS1:%d:%d:%d:%d:%s'):format(s.first,s.last,s.items,#body,s.market)
    check(parseHeader(header),'This market cannot be shared.')
    return header,body
end
function H.DescribeShare(s)
    return ('%s\n%s to %s · %d items · %.1f KiB'):format(s.market,date('%b %d %Y',s.first),
        date('%b %d %Y',s.last),s.items,s.size/1024)
end

local function itemKey(s)
    local base,suffix=s:match('^v:(%d+):(%-?%d+)$')
    if not base then base=s:match('^(%d+)$') end
    base=tonumber(base)
    check(base and base>=1 and base<=2147483647, invalid)
    if not suffix then return base end
    suffix=tonumber(suffix)
    check(suffix~=0 and math.abs(suffix)<=2147483647, invalid)
    return ('v:%d:%d'):format(base,suffix)
end

local sources={TSM=true,TSMAlt=true,Auctionator=true,Observed=true}
local function mergeItem(existing, data, now, variant, received)
    local points, seen = {}, {}
    local function keep(p)
        if p.t > now-90*H.DAY and not seen[p.t] then
            points[#points+1]=p
            seen[p.t]=true
        end
    end
    for _,p in ipairs(H.Points(existing,variant and 'Observed' or 'TSM')) do keep(p) end
    local pos,count=1,0
    while pos<=#data do
        local stop=data:find(';',pos,true)
        check(stop and stop-pos<=64, invalid)
        local t,low,value,source=data:sub(pos,stop-1):match('^(%d+):(%d*):(%d*):?(%a*)$')
        t,low,value=tonumber(t),tonumber(low),tonumber(value)
        if source=='' then source=variant and 'Observed' or 'TSM' end
        count=count+1
        check(t and t>0 and t<=now+300 and (low or value) and (low or 0)<=2^53-1 and
            (value or 0)<=2^53-1 and sources[source] and count<=600, invalid)
        if received then
            received.first=math.min(received.first,t)
            received.last=math.max(received.last,t)
        end
        keep({t=t,low=low,value=value,source=source,origin='I'})
        pos=stop+1
    end
    if #points==0 then return existing end
    table.sort(points,function(a,b) return a.t<b.t end)
    local encoded={}
    local start=math.max(1,#points-599)
    for i=start,#points do
        encoded[#encoded+1]=H.EncodePoint(points[i],variant and 'Observed' or 'TSM')
    end
    local last=points[#points]
    local merged={data=table.concat(encoded),origins=H.EncodeOrigins(points,start),last=last.t,
        source=last.source or (variant and 'Observed' or 'TSM')}
    -- An import cannot grant a live-price lock or reset the local baseline.
    if existing then
        merged.tsmLow,merged.atrLow,merged.preferred=existing.tsmLow,existing.atrLow,existing.preferred
        merged.liveAt,merged.liveLow,merged.liveMarket=existing.liveAt,existing.liveLow,existing.liveMarket
        merged.rechecked,merged.altLow=existing.rechecked,existing.altLow
    end
    return merged
end

function H.ImportHistory(text,expected,yieldWork)
    local api=codec()
    local received
    if expected then
        check(expected.market==H.CurrentMarket() and expected.size==#text,'This offer belongs to a different market or is incomplete.')
        received={first=math.huge,last=0,items=0}
    end
    check(#text<=MAX_CODE+64, tooLarge)
    local size,body=trim(text):match('^GPGH1:(%d+):(.+)$')
    check(body and #body==tonumber(size) and #body<=MAX_CODE, invalid)
    local now=time()
    local staged, extras = {}, {}
    local baselines=yieldWork and {}
    local key, finished, total, itemCount = nil, false, 0, 0
    for block in (body..'.'):gmatch('(.-)%.') do
        check(#block>0 and #block<=(expected and 11000 or 45000) and block:match('^[A-Za-z0-9+/=_%-]+$'), invalid)
        local raw=api.DecompressString(api.DecodeBase64(block))
        check(type(raw)=='string' and #raw>0 and #raw<=(expected and 8192 or RAW_BLOCK) and raw:sub(-1)=='\n', invalid)
        total=total+#raw
        check(total<=MAX_RAW, tooLarge)
        for line in raw:gmatch('([^\n]*)\n') do
            check(not finished, invalid)
            local kind,rest=line:match('^(%u) (.+)$')
            if line=='END' then
                finished=true
            elseif kind=='M' then
                check(not expected or rest==expected.market,invalid)
                check(validMarket(rest) and not staged[rest],invalid)
                key=rest
                staged[key]={}
            elseif kind=='X' then
                check(not expected,invalid)
                local id=itemKey(rest)
                check(type(id)=='number', invalid)
                extras[id]=true
            elseif kind=='I' then
                local id,data=rest:match('^(%S+) (.+)$')
                check(key and id, invalid)
                id=itemKey(id)
                check(staged[key][id]==nil, invalid)
                local market=GrinPricesDB.markets[key]
                local existing=market and market[id]
                staged[key][id]=mergeItem(existing,data,now,type(id)=='string',received) or false
                if baselines then
                    baselines[id]={item=existing,data=existing and existing.data,wire=data}
                end
                if received then
                    received.items=received.items+1
                    check(received.items<=expected.items,invalid)
                    local base=type(id)=='number' and id or tonumber(id:match('^v:(%d+)'))
                    extras[base]=true
                end
                if staged[key][id] then itemCount=itemCount+1 end
            else
                error(invalid,0)
            end
        end
        if yieldWork then yieldWork() end
    end
    check(finished,invalid)
    if received then
        check(expected.market==H.CurrentMarket(),'Your current market changed during the transfer.')
        check(received.first==expected.first and received.last==expected.last and received.items==expected.items,
            'The received history does not match the preview.')
    end
    -- Reconcile any prices recorded while the network import yielded.
    if baselines then
        local market=GrinPricesDB.markets[expected.market] or {}
        for id,old in pairs(baselines) do
            local current=market[id]
            if current~=old.item or (current and current.data~=old.data) then
                staged[expected.market][id]=mergeItem(current,old.wire,now,type(id)=='string')
            end
        end
    end
    -- Preserve table identity because an active collection can already reference a market.
    for market,items in pairs(staged) do
        local target=GrinPricesDB.markets[market] or {}
        GrinPricesDB.markets[market]=target
        for id,item in pairs(items) do
            if item then
                target[id]=item
                H.TrackHistoryItem(id)
            end
        end
    end
    H.FinishHistoryImport(extras)
    return ('History merged. %d item records processed.'):format(itemCount)
end
function H.ImportShareString(text)
    local header,body=trim(text):match('^(GPCS1:[^~]+)~(.+)$')
    local expected=parseHeader(header)
    check(expected and body,'Invalid shared history string.')
    return H.ImportHistory(body,expected)
end
