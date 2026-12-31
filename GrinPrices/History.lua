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
-- Work on one price series at a time. Use the same UTC days as compaction:
-- prices on adjacent dates may be almost 48 hours apart. Detect gaps before
-- sampling and keep their exact endpoints so a busy day can't move a gap.
function H.Thin(points, limit)
    local gaps,keep={},{}
    local previousDay
    for i,p in ipairs(points) do
        local day=math.floor(p.t/H.DAY)
        if previousDay and day>previousDay+1 then
            gaps[#gaps+1]={start=points[i-1].t,finish=p.t,days=day-previousDay-1}
            keep[i-1],keep[i]=true,true
        end
        previousDay=day
    end
    if #points<=limit then return points,gaps end
    keep[1],keep[#points]=true,true
    local fixed=0
    for _ in pairs(keep) do fixed=fixed+1 end
    -- Retain a representative of each shared run. Otherwise a lone peer
    -- reading could disappear between two solid local strokes.
    for i=2,#points-1 do
        if fixed>=limit then break end
        if not keep[i] and points[i].origin=='P' and points[i-1].origin~='P' then
            keep[i]=true
            fixed=fixed+1
        end
    end
    -- Even alternating missing days over 90 days fit in the 180-point cap.
    -- Spread the remaining slots evenly among unpinned observations.
    local available,budget=#points-fixed,limit-fixed
    local carry,out=math.floor(available/2),{}
    for i,p in ipairs(points) do
        if keep[i] then
            out[#out+1]=p
        else
            carry=carry+budget
            if carry>=available then
                out[#out+1]=p
                carry=carry-available
            end
        end
    end
    return out,gaps
end

-- Before 0.9.12, grouped item results were divided by the quantity again.
-- Old rows have neither quantity nor the kind of AH query. Quarantine only
-- corroborated outliers, leaving the independent TSM market series in place.
local function commodity(id)
    local api=C_AuctionHouse
    if not (api and api.MakeItemKey and api.GetItemKeyInfo) then return end
    local key=api.MakeItemKey(id)
    if (issecretvalue and issecretvalue(key)) or not key then return end
    if canaccesstable and not canaccesstable(key) then return end
    local info=api.GetItemKeyInfo(key)
    if (issecretvalue and issecretvalue(info)) or not info then return end
    if canaccesstable and not canaccesstable(info) then return end
    if issecretvalue and issecretvalue(info.isCommodity) then return end
    return info.isCommodity
end

local function suspicious(p,providers,item,before)
    if p.origin~='L' or p.source~='Observed' or p.t>=before or not p.low or p.low<=0
        or not p.value or p.value<p.low*5 then return end
    -- A provider quoting a similar cheap price is evidence against the bug.
    if (item.tsmLow and item.tsmLow<p.low*5) or (item.atrLow and item.atrLow<p.low*5) then return end
    local count,minimum,divided=0,math.huge,false
    for _,q in ipairs(providers) do
        local elapsed=p.t-q.t
        if elapsed < -H.DAY then break end
        if elapsed<=H.DAY then
            if q.low<p.low*5 then return end
            minimum=math.min(minimum,q.low)
            if elapsed>0 then count=count+1 end
            -- For moderate drops, also require a nearby quote that
            -- reproduces this low under the old integer division.
            if math.floor(q.low/math.floor(q.low/p.low))==p.low then divided=true end
        end
    end
    return count>=2 and (divided or math.min(minimum,p.value)>=p.low*10)
end

local function repairItem(state,key,id,item,confirmed)
    if type(id)~='number' or type(item)~='table' or item.points or type(item.data)~='string'
        or not item.data:find(':Observed;',1,true) then return end
    -- Avoid decoding full histories for ordinary prices.
    local candidate=false
    for low,value in item.data:gmatch(':(%d+):(%d+):Observed;') do
        if tonumber(value)>=tonumber(low)*5 then candidate=true; break end
    end
    if not candidate then return end
    local points,rows,providers=H.Points(item),{},{}
    local last=0
    for _,p in ipairs(points) do
        if p.t<=last then return end
        last=p.t
        if p.t<state.before and p.low and H.IsLocalProviderPoint(p) then
            providers[#providers+1]=p
        end
    end
    if #providers<2 then return end
    local count,drop,previous=0,false
    for _,p in ipairs(points) do
        if suspicious(p,providers,item,state.before) then
            count=count+1
            rows[p.t]={low=p.low,value=p.value}
            if previous and p.t-previous.t<=300 and previous.low>=p.low*5 then drop=true end
        end
        if p.origin=='L' and p.source=='Observed' and p.low then previous=p end
    end
    -- A single bargain is ambiguous without a preceding, much higher AH
    -- observation minutes earlier. Never guess a replacement unit price.
    if count==0 or (count==1 and not drop) then return end
    -- A cold item cache isn't evidence of a grouped listing. Defer until
    -- metadata arrives or an actual non-commodity result confirms the ID.
    if not confirmed then
        local ok,isCommodity=pcall(commodity,id)
        if not ok or type(isCommodity)~='boolean' then
            state.pending[key]=state.pending[key] or {}
            state.pending[key][id]=true
            return
        end
        if isCommodity then return end
    end
    local entry={market=key,id=id,rows=rows}
    local changed=0
    local data=item.data:gsub('(%d+):(%d+):(%d+):Observed;',function(t,low,value)
        local row=rows[tonumber(t)]
        if row and row.low==tonumber(low) and row.value==tonumber(value) then
            changed=changed+1
            return t..'::'..value..':Observed;'
        end
    end)
    if changed~=count then return end
    local live=rows[item.liveAt]
    if live and live.low==item.liveLow then
        entry.liveAt,entry.liveMarket,entry.rechecked=item.liveAt,item.liveMarket,item.rechecked
        entry.last=item.last
        item.liveAt,item.liveLow,item.liveMarket,item.rechecked=nil,nil,nil,nil
    end
    state.entries[#state.entries+1]=entry
    state.count=state.count+count
    item.data=data
end

function H.ConfirmGroupedItem(key,id)
    local state=GrinPricesDB.groupedRepair
    local pending=state and state.pending[key]
    if not (pending and pending[id]) then return end
    pending[id]=nil
    if not next(pending) then state.pending[key]=nil end
    repairItem(state,key,id,GrinPricesDB.markets[key][id],true)
end

-- The cutoff survives an interrupted login. New observations are always
-- excluded, including ones made while this one-time pass is still running.
function H.StartGroupedRepair(refresh)
    local db=GrinPricesDB
    local state=db.groupedRepair or {before=time(),count=0,entries={},pending={}}
    db.groupedRepair=state
    if state.done then
        if time()-state.before>90*H.DAY then state.entries,state.pending={},{} end
        return
    end
    state.pending={}
    local keys,cursor,timer,retries,retryAt={}
    for key,market in pairs(db.markets) do
        if type(market)=='table' and next(market) then keys[#keys+1]=key end
    end
    if #keys==0 then state.done=true; return end
    timer=C_Timer.NewTicker(.03,function()
        if InCombatLockdown() then return end
        if retryAt and time()<retryAt then return end
        local start=debugprofilestop()
        for _=1,128 do
            local key=keys[#keys]
            if not key then
                if not retries and next(state.pending) then
                    retries=state.pending
                    state.pending={}
                    retryAt=time()+2
                    for retryKey in pairs(retries) do keys[#keys+1]=retryKey end
                    return
                end
                timer:Cancel()
                state.done=true
                if state.count>0 then refresh() end
                return
            end
            local market=db.markets[key]
            local source=retries and retries[key] or market
            if cursor and not source[cursor] then cursor=nil end
            cursor=next(source,cursor)
            if cursor then repairItem(state,key,cursor,market[cursor])
            else keys[#keys]=nil end
            if debugprofilestop()-start>=.75 then break end
        end
    end)
end

function H.UndoGroupedRepair()
    local db=GrinPricesDB
    local state=db.groupedRepair
    if not state or not state.done or state.restored then return end
    local restored=0
    for _,entry in ipairs(state.entries) do
        local market=db.markets[entry.market]
        local item=market and market[entry.id]
        if item and item.data then
            local rows={}
            for _,p in ipairs(H.Points(item)) do
                local row=entry.rows[p.t]
                if row and p.origin=='L' and p.source=='Observed' and not p.low and p.value==row.value then
                    rows[p.t]=row
                end
            end
            item.data=item.data:gsub('(%d+)::(%d+):Observed;',function(t,value)
                local row=rows[tonumber(t)]
                if row and row.value==tonumber(value) then
                    restored=restored+1
                    return t..':'..row.low..':'..value..':Observed;'
                end
            end)
            if rows[entry.liveAt] and item.last==entry.last and not item.liveAt then
                item.liveAt,item.liveLow=entry.liveAt,rows[entry.liveAt].low
                item.liveMarket,item.rechecked=entry.liveMarket,entry.rechecked
            end
        end
    end
    state.restored,state.entries,state.pending=restored,{},{}
end
