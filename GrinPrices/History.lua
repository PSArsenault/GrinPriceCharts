local _, H = ...
H.DAY = 86400
function H.AxisMaximum(high)
    return math.max(1,math.ceil((high or 0)*1.05))
end
-- Recent interval samples, then hourly for 7 days and daily through 90 days.
function H.Interval()
    local minutes=GrinPricesDB and GrinPricesDB.intervalMinutes or 30
    if minutes~=5 and minutes~=15 and minutes~=30 and minutes~=60 then minutes=30 end
    return minutes*60
end
function H.Points(item)
    local out = {}
    if not item then return out end
    if item.points then return item.points end -- migrate first alpha on next write
    for entry in (item.data or ''):gmatch('([^;]+);') do
        local t,low,value,source=entry:match('^(%d+):(%d*):(%d*):?(%a*)$')
        if t then out[#out+1] = {t=tonumber(t),low=tonumber(low),value=tonumber(value),source=source~='' and source or 'TSM'} end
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
    source=source or (type(id)=='string' and 'Observed' or 'TSM')
    item.source=source
    local data,keys = {},{}
    local function append(p)
        local age=now-p.t
        local interval=age<H.DAY and H.Interval() or (age<7*H.DAY and 3600 or H.DAY)
        local key=interval..':'..math.floor(p.t/interval)
        local encoded=string.format('%d:%s:%s:%s;',p.t,p.low or '',p.value or '',p.source or 'TSM')
        if keys[key] then data[keys[key]]=encoded
        else data[#data+1]=encoded; keys[key]=#data end
    end
    for _, p in ipairs(H.Points(item)) do
        if p.t > cutoff and p.t<=now then
            append(p)
        end
    end
    append({t=now,low=low,value=value,source=source})
    while #data > 600 do table.remove(data,1) end
    item.data, item.points = table.concat(data), nil
    return item
end
function H.Range(item, now, days)
    local result, lo, hi = {}, math.huge, 0
    for _, p in ipairs(H.Points(item)) do
        if p.t >= now - days * H.DAY then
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
