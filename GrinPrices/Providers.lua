local _,H=...
local function read(fn,...)
    if type(fn)~='function' then return end
    local ok,value=pcall(fn,...)
    if not ok or (issecretvalue and issecretvalue(value)) then return end
    if type(value)=='number' and value>=1 and value<math.huge then return math.floor(value) end
end
function H.ProviderAvailable(name)
    if name=='TSM' then return TSM_API and type(TSM_API.GetCustomPriceValue)=='function' or false end
    local api=Auctionator and Auctionator.API and Auctionator.API.v1
    return api and type(api.GetAuctionPriceByItemID)=='function' or false
end
function H.ProviderStatus()
    return 'TSM: '..(H.ProviderAvailable('TSM') and 'available' or 'not loaded')..'  |  Auctionator: '..(H.ProviderAvailable('Auctionator') and 'available' or 'not loaded')
end

-- TSM loads one DBAlt cache at login. Its public price API does not identify
-- that market. Read only the corresponding realm preference, never the cache
-- internals, and refuse to relabel loaded data after a settings change.
local tsmRealms={Normal='Normal',PvP='PvP',RP='Roleplay',['RP PvP']='Roleplay PvP',Hardcore='Hardcore'}
local boundMarket,settingKey,loadedRealm,otherMarket
local function alternateSetting()
    local db=TradeSkillMasterDB
    if not settingKey or (issecretvalue and issecretvalue(db)) or type(db)~='table'
        or (canaccesstable and not canaccesstable(db)) then return end
    local name=rawget(db,settingKey)
    if not (issecretvalue and issecretvalue(name)) and type(name)=='string' then return name end
end
function H.BindAlternate(active)
    boundMarket,settingKey,loadedRealm,otherMarket=active,nil,nil,nil
    if not active or not H.ProviderAvailable('TSM') then return end
    local region,realm,rule,faction=active:match('^(%d+) / ([^/]*) / ([^/]+) / ([^/]+)$')
    if not tsmRealms[rule] or (faction~='Horde' and faction~='Alliance') then return end
    settingKey='r@'..tsmRealms[rule]..'@coreOptions@auctionDBAltRealm'
    loadedRealm=alternateSetting()
    for other,name in pairs(tsmRealms) do
        if other~=rule and loadedRealm==name..'-'..faction then
            -- Forever normally returns an empty realm. Preserve the existing
            -- market key format on clients that echo the ruleset instead.
            if realm==tsmRealms[rule] then realm=name elseif realm==rule then realm=other end
            otherMarket=table.concat({region,realm,other,faction},' / ')
            return
        end
    end
end
function H.CacheMatches(active)
    return active and (not boundMarket or active==boundMarket)
end
function H.AlternateMarket(active)
    if GrinPricesDB.collectOtherRulesets~=true then return end
    if GrinPricesDB.priceProvider=='Auctionator' then return nil,'Select Auto or TSM to collect another ruleset.' end
    if not H.ProviderAvailable('TSM') then return nil,'Enable TradeSkillMaster and reload to collect another ruleset.' end
    if not active or active~=boundMarket or not settingKey or alternateSetting()~=loadedRealm then
        return nil,'Market or TSM settings changed. Type /reload to check again.'
    end
    if not otherMarket then
        return nil,'/tsm > Settings > General Settings > General Options\nSet AuctionDB data alternate realm for your faction, then /reload.'
    end
    return otherMarket,loadedRealm
end

-- Only the background collector uses this path. Never fall back to the
-- active market, and keep these rows out of both sharing protocols.
function H.SampleAlternate(key,id,now)
    if not key or key~=otherMarket or GrinPricesDB.collectOtherRulesets~=true
        or GrinPricesDB.priceProvider=='Auctionator' then return end
    local markets=GrinPricesDB.markets
    local market=markets[key]
    local item=market and market[id]
    if item and item.last and item.last>=now then return end
    local ref='i:'..id
    local low=read(TSM_API.GetCustomPriceValue,'DBAltMinBuyout',ref)
    local value=read(TSM_API.GetCustomPriceValue,'DBAltMarket',ref)
    -- Prefer a local, active-market quote if we logged out and back in
    -- during the same snapshot interval.
    if item and item.last and not item.liveAt and (item.source=='TSM' or item.source=='Auctionator') then
        local interval=H.Interval()
        if math.floor(item.last/interval)==math.floor(now/interval) then return low or value end
    end
    if item and item.liveAt and now-item.liveAt<90*H.DAY then
        -- A first undated alternate quote cannot supersede an auction
        -- observed on that ruleset. Wait for that same cache to change.
        local changed=low and item.altLow and low~=item.altLow and low~=item.liveLow
        item.altLow=low
        if not changed then
            if value and value~=item.liveMarket and now>item.liveAt then
                H.Record(market,id,now,nil,value,'TSMAlt')
                item.liveMarket=value
            end
            return low or value
        end
        item.liveAt,item.liveLow,item.liveMarket,item.rechecked,item.altLow=nil,nil,nil,nil,nil
    end
    if not low and not value then
        if item and item.last and item.last<now-90*H.DAY then market[id]=nil end
        return
    end
    if not market then market={}; markets[key]=market end
    H.Record(market,id,now,low,value,'TSMAlt')
    return low or value
end
-- Auctionator reports whole scan days (zero is valid). TSM supplies no
-- per-item timestamp. Only inspect age on a new/different quote, never every
-- frame or for every unchanged item on each pass.
local function auctionAge(api,id)
    if type(api.GetAuctionAgeByItemID)~='function' then return end
    local ok,days=pcall(api.GetAuctionAgeByItemID,'GrinPriceCharts',id)
    if ok and not (issecretvalue and issecretvalue(days)) and type(days)=='number'
        and days>=0 and days<math.huge then return math.floor(days) end
end
function H.ReadPrices(id,previous,item)
    local mode=GrinPricesDB and GrinPricesDB.priceProvider or 'Auto'
    local t,a,value,age
    if mode~='Auctionator' and H.ProviderAvailable('TSM') then
        local key='i:'..id
        t=read(TSM_API.GetCustomPriceValue,'DBMinBuyout',key)
        value=read(TSM_API.GetCustomPriceValue,'DBMarket',key)
    end
    if mode~='TSM' and H.ProviderAvailable('Auctionator') then
        local api=Auctionator.API.v1
        a=read(api.GetAuctionPriceByItemID,'GrinPriceCharts',id)
        if a and (not item or item.atrLow~=a) then age=auctionAge(api,id) end
    end
    -- A change in the market estimate alone is not a new buyout. Compare
    -- each provider with its own baseline, never with the other one's price.
    local changedT=t and item and item.tsmLow and item.tsmLow~=t or false
    local changedA=a and item and item.atrLow and item.atrLow~=a and (not age or age==0) or false
    local pickA=a and not t
    if t and a then
        if changedA~=changedT then pickA=changedA
        elseif age~=nil then pickA=age==0
        else pickA=previous=='Auctionator' end
    end
    local source=pickA and 'Auctionator' or (t or value) and 'TSM' or nil
    return pickA and a or t,value,source,t,a,(pickA and changedA) or (not pickA and changedT)
end

-- All base prices enter through here, including the background collector.
-- Never release an AH price just because an interval expired, a provider
-- appeared or the game reloaded with a different, undated cache.
local seenLive=setmetatable({},{__mode='k'})
function H.SamplePrices(market,id,now,observed,displayed)
    local item=market[id]
    local previous=item and (item.preferred or item.source)
    local low,value,source,t,a,changed=H.ReadPrices(id,previous,item)
    local priced=low or value
    local guarded=item and item.liveAt and now-item.liveAt<90*H.DAY
    if not observed and not priced then
        if guarded then item.tsmLow,item.atrLow=nil,nil end
        return
    end
    -- TSM normally loads once per login. Treat the first reload after a
    -- listing as a baseline, not proof that its data postdates the listing.
    local comparable=guarded and (seenLive[item] or (source=='TSM' and item.rechecked))
    local newer=not displayed and comparable and changed and low~=item.liveLow and now>item.liveAt
    if observed then
        item=H.Record(market,id,now,observed,value,'Observed')
        item.altLow=nil
        item.liveAt,item.liveLow,item.liveMarket,item.rechecked=now,observed,value,nil
        seenLive[item]=true
    elseif guarded and not newer then
        -- A separate market-only row can move the gold line without
        -- inventing another observation for the blue line.
        if value and value~=item.liveMarket and now>item.liveAt then
            H.Record(market,id,now,nil,value,'TSM')
            item.liveMarket=value
        end
        if not seenLive[item] and t then item.rechecked=true end
        seenLive[item]=true
    else
        item=H.Record(market,id,now,low,value,source)
        item.altLow=nil
        item.liveAt,item.liveLow,item.liveMarket,item.rechecked=nil,nil,nil,nil
        seenLive[item]=nil
    end
    if low then item.preferred=source end
    -- A disabled or missing provider must establish a new baseline on return.
    item.tsmLow,item.atrLow=t,a
    return priced or observed
end
