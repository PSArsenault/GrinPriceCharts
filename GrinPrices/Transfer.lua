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
    return table.concat(fields, ':')
end
function H.ImportPreferences(text)
    check(#text <= 512, 'Expected a short GrinPriceCharts settings string.')
    local fields = {}
    for value in (trim(text)..':'):gmatch('(.-):') do fields[#fields+1] = value end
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
    H.ApplyImportedSettings()
    return 'Settings imported.'
end

-- Fixed-size compression blocks bound decoding work per call. The byte count detects
-- incomplete copies before decoding. All records are data and never interpreted as Lua.
local RAW_BLOCK, MAX_RAW, MAX_CODE = 32768, 16*1024*1024, 1024*1024
local tooLarge = 'Large database: use the SavedVariables file transfer in the README.'
local invalid = 'Invalid or incomplete price history string.'
local function codec()
    local api = C_EncodingUtil
    check(api and api.CompressString and api.DecompressString and api.EncodeBase64 and api.DecodeBase64,
        'This client requires the SavedVariables file transfer in the README.')
    return api
end

local function encodePoint(p, fallback)
    return string.format('%d:%s:%s:%s;',p.t,p.low or '',p.value or '',p.source or fallback)
end
function H.ExportHistory()
    local api = codec()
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
        check(n<=RAW_BLOCK and total+n<=MAX_RAW, tooLarge)
        if bytes+n>RAW_BLOCK then flush() end
        bytes, total = bytes+n, total+n
        lines[#lines+1] = s..'\n'
    end
    for key,market in pairs(GrinPricesDB.markets) do
        line('M '..key)
        for id,item in pairs(market) do
            local data=item.data
            if item.points then
                local entries={}
                for _,p in ipairs(item.points) do
                    entries[#entries+1]=encodePoint(p,type(id)=='string' and 'Observed' or 'TSM')
                end
                data=table.concat(entries)
            end
            if data and data~='' then line('I '..id..' '..data) end
        end
    end
    for id in pairs(GrinPricesDB.extraItems) do line('X '..id) end
    line('END')
    flush()
    local body=table.concat(blocks,'.')
    return 'GPGH1:'..#body..':'..body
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

local sources={TSM=true,Auctionator=true,Observed=true}
local function mergeItem(existing, data, now, variant)
    local points, seen = {}, {}
    local function keep(p)
        if p.t > now-90*H.DAY and not seen[p.t] then
            points[#points+1]=p
            seen[p.t]=true
        end
    end
    for _,p in ipairs(H.Points(existing)) do keep(p) end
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
        keep({t=t,low=low,value=value,source=source})
        pos=stop+1
    end
    if #points==0 then return existing end
    table.sort(points,function(a,b) return a.t<b.t end)
    local encoded={}
    for i=math.max(1,#points-599),#points do
        encoded[#encoded+1]=encodePoint(points[i],variant and 'Observed' or 'TSM')
    end
    local last=points[#points]
    return {data=table.concat(encoded),last=last.t,source=last.source or (variant and 'Observed' or 'TSM')}
end

function H.ImportHistory(text)
    local api=codec()
    check(#text<=MAX_CODE+64, tooLarge)
    local size,body=trim(text):match('^GPGH1:(%d+):(.+)$')
    check(body and #body==tonumber(size) and #body<=MAX_CODE, invalid)
    local now=time()
    local staged, extras = {}, {}
    local key, finished, total, itemCount = nil, false, 0, 0
    for block in (body..'.'):gmatch('(.-)%.') do
        check(#block>0 and #block<=45000 and block:match('^[A-Za-z0-9+/=_%-]+$'), invalid)
        local raw=api.DecompressString(api.DecodeBase64(block))
        check(type(raw)=='string' and #raw>0 and #raw<=RAW_BLOCK and raw:sub(-1)=='\n', invalid)
        total=total+#raw
        check(total<=MAX_RAW, tooLarge)
        for line in raw:gmatch('([^\n]*)\n') do
            check(not finished, invalid)
            local kind,rest=line:match('^(%u) (.+)$')
            if line=='END' then
                finished=true
            elseif kind=='M' then
                check(#rest<=256 and not rest:find('[%c|]') and rest:match('^%d+ / .+ / .+ / .+$') and not staged[rest],invalid)
                key=rest
                staged[key]={}
            elseif kind=='X' then
                local id=itemKey(rest)
                check(type(id)=='number', invalid)
                extras[id]=true
            elseif kind=='I' then
                local id,data=rest:match('^(%S+) (.+)$')
                check(key and id, invalid)
                id=itemKey(id)
                check(staged[key][id]==nil, invalid)
                local existing=GrinPricesDB.markets[key]
                staged[key][id]=mergeItem(existing and existing[id],data,now,type(id)=='string') or false
                if staged[key][id] then itemCount=itemCount+1 end
            else
                error(invalid,0)
            end
        end
    end
    check(finished,invalid)
    -- Preserve table identity because an active collection can already reference a market.
    for market,items in pairs(staged) do
        local target=GrinPricesDB.markets[market] or {}
        GrinPricesDB.markets[market]=target
        for id,item in pairs(items) do if item then target[id]=item end end
    end
    H.FinishHistoryImport(extras)
    return ('History merged. %d item records processed.'):format(itemCount)
end
