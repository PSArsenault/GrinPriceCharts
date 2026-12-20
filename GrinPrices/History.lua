local _, H = ...
H.DAY = 86400
local peerDefaults={enabled=false,guild=true,friends=true,party=false}
function H.PeerOption(key)
    local options=GrinPricesDB and GrinPricesDB.peerOptions
    if type(options)=='table' and type(options[key])=='boolean' then return options[key] end
    return peerDefaults[key]==true
end
function H.SetPeerOption(key,value)
    if peerDefaults[key]==nil or type(value)~='boolean' or H.PeerOption(key)==value then return end
    if type(GrinPricesDB.peerOptions)~='table' then GrinPricesDB.peerOptions={} end
    GrinPricesDB.peerOptions[key]=value
    H.PeerOptionsChanged()
end
function H.AxisMaximum(high)
    return math.max(1,math.ceil((high or 0)*1.05))
end
-- Recent interval samples, then hourly for 7 days and daily through 90 days.
function H.Interval()
    local minutes=GrinPricesDB and GrinPricesDB.intervalMinutes or 30
    if minutes~=5 and minutes~=15 and minutes~=30 and minutes~=60 then minutes=30 end
    return minutes*60
end
local origins={L='Collected locally',I='Imported'}
function H.OriginLabel(point)
    if point.origin=='P' then return 'Price Sharing' end
    return origins[point.origin] or 'Origin unknown'
end
-- All outbound paths must check both tags before choosing a time bucket.
-- Imported data can legitimately carry the same provider name as a local read.
function H.IsLocalProviderPoint(p)
    return p.origin=='L' and (p.source=='TSM' or p.source=='Auctionator')
end
-- The gold overlay is always TSM. Do not attach it to an Auctionator
-- quote on either sharing protocol, and never relay direct AH readings.
function H.ShareablePoint(p)
    if not H.IsLocalProviderPoint(p) then return end
    if p.source=='Auctionator' and p.value then
        if p.low then return {t=p.t,low=p.low,source=p.source,origin=p.origin} end
        return
    end
    return p
end
function H.EncodePoint(p, fallback)
    return string.format('%d:%s:%s:%s;',p.t,p.low or '',p.value or '',p.source or fallback)
end
-- Keep the original price rows readable by older betas. Timestamp deltas tie
-- each acquisition stamp to its observation even after compaction.
function H.EncodeOrigins(points,start)
    local entries,previous={},0
    for i=start or 1,#points do
        local p=points[i]
        if origins[p.origin] and (p.origin~='L' or p.source) then
            entries[#entries+1]=(p.t-previous)..p.origin
            previous=p.t
        end
    end
    return #entries>0 and table.concat(entries) or nil
end
function H.Points(item, fallback)
    local out = {}
    if not item then return out end
    if item.points then return item.points end -- migrate first alpha on next write
    local stamps=(item.origins or ''):gmatch('(%d+)([LI])')
    local delta,origin=stamps()
    local stamp=tonumber(delta)
    for entry in (item.data or ''):gmatch('([^;]+);') do
        local t,low,value,source=entry:match('^(%d+):(%d*):(%d*):?(%a*)$')
        t=tonumber(t)
        if t then
            while stamp and stamp<t do
                delta,origin=stamps()
                stamp=delta and stamp+tonumber(delta)
            end
            out[#out+1]={t=t,low=tonumber(low),value=tonumber(value),
                source=source~='' and source or fallback or 'TSM',
                origin=stamp==t and (source~='' or origin=='I') and origin or nil}
        end
    end
    return out
end
function H.Record(market, id, now, low, value, source)
    if not low and not value then return end
    local cutoff = now - 90 * H.DAY
    local item = market[id]
    if not item then
        item = {data = '', last = now}; market[id] = item
    end
    item.last = now
    local origin=(source or type(id)=='string') and 'L' or nil
    source=source or (type(id)=='string' and 'Observed' or 'TSM')
    item.source=source
    local fallback=type(id)=='string' and 'Observed' or 'TSM'
    local kept,keys = {},{}
    local recent=H.Interval()
    local function append(p)
        local age=now-p.t
        local interval=age<H.DAY and recent or (age<7*H.DAY and 3600 or H.DAY)
        -- Keep a live reading even when another source changes during the
        -- same interval. Removing the previous slot preserves time order.
        local series=p.origin=='I' and 'I' or p.source=='Observed' and 'A' or (p.low and 'B' or 'M')
        local key=series..interval..':'..math.floor(p.t/interval)
        if keys[key] then kept[keys[key]]=false end
        kept[#kept+1]=p
        keys[key]=#kept
    end
    for _, p in ipairs(H.Points(item,fallback)) do
        if p.t > cutoff and p.t<now then
            append(p)
        end
    end
    append({t=now,low=low,value=value,source=source,origin=origin})
    local count=0
    for i=1,#kept do
        if kept[i] then count=count+1; kept[count]=kept[i] end
    end
    for i=count+1,#kept do kept[i]=nil end
    local start=math.max(1,count-599)
    local data={}
    for i=start,#kept do data[#data+1]=H.EncodePoint(kept[i],fallback) end
    item.origins=H.EncodeOrigins(kept,start)
    item.data, item.points = table.concat(data), nil
    return item
end
function H.Range(item, now, days, fallback)
    local result, lo, hi = {}, math.huge, 0
    for _, p in ipairs(H.Points(item,fallback)) do
        if p.t >= now - days * H.DAY and p.t<=now and
            not (p.origin=='I' and item.liveAt and item.liveAt>=now-days*H.DAY and p.t>=item.liveAt) then
            result[#result+1] = p
            for _, key in ipairs({'low', 'value'}) do
                if p[key] then lo = math.min(lo, p[key]); hi = math.max(hi, p[key]) end
            end
        end
    end
    return result, lo, hi
end
-- Bound rendered UI objects independently of saved history size.
function H.Thin(points, limit)
    if #points <= limit then return points end
    local out = {}
    for i=0,limit-1 do
        out[#out+1] = points[1+math.floor(i*(#points-1)/(limit-1))]
    end
    return out
end
