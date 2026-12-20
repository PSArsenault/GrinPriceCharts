local _, H = ...
-- A single cache for all markets, ordered by last successful addition.
local HOUR, HOURS, MAX_ITEMS = 3600, 7*24, 128
local function integer(n,limit)
    return type(n)=='number' and n>=1 and n<=limit and n==math.floor(n)
end
local function window(market,id,now)
    if not GrinPricesDB or not integer(id,2147483647) or not integer(now,2^53-1)
        or type(market)~='string' or market=='' or market~=H.CurrentMarket() then return end
    local last=math.floor(now/HOUR)
    return last-HOURS+1,last
end
local function valid(p,first,now)
    return type(p)=='table' and integer(p.t,now) and p.t>=first*HOUR
        and (p.source=='TSM' or (p.source=='Auctionator' and p.value==nil))
        and (p.low~=nil or p.value~=nil)
        and (p.low==nil or integer(p.low,2^53-1))
        and (p.value==nil or integer(p.value,2^53-1))
end
local function history(market,id)
    local items=GrinPricesDB.markets[market]
    -- Do not infer a provider for a legacy row with no explicit source.
    return H.Points(items and items[id],'Unknown')
end

function H.PeerOffer(market,id,now)
    local first,last=window(market,id,now)
    if not first then return {} end
    local hours,offer={},{}
    for _,row in ipairs(history(market,id)) do
        local p=H.ShareablePoint(row)
        if p and valid(p,first,now) then
            local hour=math.floor(p.t/HOUR)
            if not hours[hour] or p.t>hours[hour].t then hours[hour]=p end
        end
    end
    for hour=first,last do
        local p=hours[hour]
        if p then offer[#offer+1]={t=p.t,low=p.low,value=p.value,source=p.source} end
    end
    return offer
end

local function cached(market,id)
    for _,item in ipairs(GrinPricesDB.peerHistory or {}) do
        if item.market==market and item.id==id then return item end
    end
end
-- An hour belongs to the user's history if it contains any existing observation,
-- including an import or a pre-provenance row. Recheck on every read so subsequent
-- local observations immediately take priority over cached peer data.
local function occupied(market,id,item,first,now)
    local hours={}
    for _,p in ipairs(H.Points(item,'Unknown')) do
        if valid(p,first,now) then
            p.origin='P'
            hours[math.floor(p.t/HOUR)]=p
        end
    end
    for _,p in ipairs(history(market,id)) do
        if type(p.t)=='number' and p.t>=first*HOUR then hours[math.floor(p.t/HOUR)]=true end
    end
    return hours
end
function H.PeerNeedsData(market,id,now)
    local first,last=window(market,id,now)
    if not first then return false end
    local hours=occupied(market,id,cached(market,id),first,now)
    for hour=first,last do
        if not hours[hour] then return true end
    end
    return false
end
function H.PeerGaps(market,id,now,days)
    local first,last=window(market,id,now)
    local item=first and cached(market,id)
    if not item then return {} end
    local hours=occupied(market,id,item,first,now)
    local points={}
    for hour=first,last do
        local p=hours[hour]
        if type(p)=='table' and p.t>=now-days*H.DAY then points[#points+1]=p end
    end
    return points
end

-- Avoid scientific notation when large copper values round-trip through Lua 5.1.
local function copper(n)
    return n and string.format('%.0f',n) or ''
end
function H.PeerStore(market,id,points,now)
    local first,last=window(market,id,now)
    if not first or type(points)~='table' then return 0 end
    -- Only accept a complete, dense batch of distinct hourly observations.
    local incoming,count,highest={},0,0
    for i,p in pairs(points) do
        if not integer(i,HOURS) or not valid(p,first,now) or p.origin~=nil then return 0 end
        local hour=math.floor(p.t/HOUR)
        if incoming[hour] then return 0 end
        incoming[hour]=p
        count,highest=count+1,math.max(highest,i)
    end
    if count==0 or count~=highest then return 0 end
    local hours=occupied(market,id,cached(market,id),first,now)
    local added=0
    for hour,p in pairs(incoming) do
        if not hours[hour] then
            hours[hour]=p
            added=added+1
        end
    end
    if added==0 then return 0 end
    local entries,newest={}
    for hour=first,last do
        local p=hours[hour]
        if type(p)=='table' then
            entries[#entries+1]=string.format('%d:%s:%s:%s;',p.t,copper(p.low),copper(p.value),p.source)
            newest=p.t
        end
    end
    local cache=GrinPricesDB.peerHistory or {}
    for i=#cache,1,-1 do
        local old=cache[i]
        if old.last<first*HOUR or (old.market==market and old.id==id) then table.remove(cache,i) end
    end
    if #cache>=MAX_ITEMS then table.remove(cache,1) end
    cache[#cache+1]={market=market,id=id,last=newest,data=table.concat(entries)}
    GrinPricesDB.peerHistory=cache
    return added
end
function H.ClearPeerHistory()
    GrinPricesDB.peerHistory=nil
end
