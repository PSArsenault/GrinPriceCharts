local _,H=...

-- The packaged catalog is checked against the English index at build time.
-- History-only IDs count for search without subscribing them to price scans.
local catalog,historyOnly={},{}
for _,id in ipairs(H.Catalog) do catalog[id]=true end
local tracked,named=#H.Catalog,#H.Catalog
local saved,ready,dirty
local sources,cursor={},nil
local candidates={}
local queue,head,retry,failed={},1,{},{}
local replicateIndex,replicateCount=0,0
local ticker,tick

function H.SearchCoverage()
    return named,tracked
end

local function wake()
    if ready and not ticker then ticker=C_Timer.NewTicker(.1,tick) end
end

local function validID(id)
    return not (issecretvalue and issecretvalue(id)) and type(id)=='number'
        and id>=1 and id<=2147483647 and id%1==0
end

local function read(fn,...)
    if type(fn)~='function' then return nil end
    local ok,v=pcall(fn,...)
    if ok and not (issecretvalue and issecretvalue(v)) then return v end
    return nil
end

local function requeue(id,secondPass)
    failed[id]=nil
    if not next(failed) and H.WatchLateNames then H.WatchLateNames(false) end
    queue[#queue+1]=secondPass and -id or id
    wake()
end

local function track(id,collect)
    if not validID(id) then return end
    if collect and not catalog[id] and ready and C_Item
        and read(C_Item.DoesItemExistByID,id)==false then return end
    if not catalog[id] and not historyOnly[id] then
        tracked=tracked+1
        candidates[#candidates+1]=id
        if not collect then historyOnly[id]=true end
        dirty=true
        wake()
    elseif collect and failed[id] and time()>=failed[id] then
        requeue(id,false)
    end
    if collect and not catalog[id] then
        historyOnly[id]=nil
        catalog[id]=true
        H.Catalog[#H.Catalog+1]=id
        GrinPricesDB.extraItems[id]=true
    end
    return true
end

function H.LearnItem(id)
    return track(id,true)
end

function H.TrackHistoryItem(key)
    if catalog[key] then return end
    if type(key)=='string' then key=tonumber(key:match('^v:(%d+):%-?%d+$')) end
    track(key,false)
end

function H.InitializeDiscovery()
    local db=GrinPricesDB
    db.extraItems=db.extraItems or {}
    if type(db.learnedNames)~='table' then db.learnedNames={} end
    local locale=GetLocale and GetLocale() or 'enUS'
    saved=type(db.learnedNames[locale])=='table' and db.learnedNames[locale] or {}
    db.learnedNames[locale]=saved
    for id in pairs(db.extraItems) do track(id,true) end
end

function H.StartDiscovery()
    -- Only inspect keys, never unpack recorded price points. Saved names
    -- remain searchable after their last price ages out.
    for _,market in pairs(GrinPricesDB.markets) do
        if type(market)=='table' and next(market) then sources[#sources+1]=market end
    end
    if next(saved) then sources[#sources+1]=saved end
    ready=true
    if #sources>0 or dirty then wake() end
end

function H.ItemNameReady(id,success)
    -- Late item-data replies can arrive after the scheduled retry. Ignore
    -- unrelated load events, including all items already in the queue.
    if validID(id) and failed[id] and not (issecretvalue and issecretvalue(success)) and success then
        requeue(id,true)
    end
end

local function clean(name)
    if type(name)~='string' or #name>150 or name:find('[%c|]') or name==UNKNOWN
        or name==UNKNOWNOBJECT or name==RETRIEVING_ITEM_INFO or name=='[Unknown Item]' then return end
    name=H.ItemQuery(name)
    if name~='' then return name end
end

local function resolve(id,secondPass)
    -- Resolve a base ID locally. Never trust a suffix, pasted name, or peer label.
    local api=C_Item or {}
    if read(api.DoesItemExistByID,id)==false then return nil,false end
    local cached=read(api.IsItemDataCachedByID,id)
    if cached~=false then
        local name=clean(read(api.GetItemNameByID,id)) or clean(read(api.GetItemInfo,id))
        if name then return name,false end
    end
    local name=clean(read(TSM_API and TSM_API.GetItemName,'i:'..id))
    if not name and not secondPass and cached==false then
        read(api.RequestLoadItemDataByID,id)
    end
    return name,true
end

-- Observe only a full scan someone else already ran. Never start a scan,
-- request auction pages, or store anything about individual listings.
function H.ObserveScan()
    local api=C_AuctionHouse
    if not api or not api.GetReplicateItemInfo then return end
    local count=read(api.GetNumReplicateItems)
    if validID(count) then
        replicateIndex,replicateCount=0,count
        wake()
    end
end

function H.EndScan()
    replicateIndex,replicateCount=0,0
end

local function replicateID(i)
    return (select(17,C_AuctionHouse.GetReplicateItemInfo(i)))
end

local function processKey()
    if replicateIndex<replicateCount then
        local id=read(replicateID,replicateIndex)
        replicateIndex=replicateIndex+1
        if id then track(id,true) end
    elseif #sources>0 then
        local source=sources[#sources]
        -- Collection may drop a stale history row between callbacks.
        if cursor and source[cursor]==nil then cursor=nil end
        cursor=next(source,cursor)
        if cursor==nil then sources[#sources]=nil
        else H.TrackHistoryItem(cursor) end
    else return false end
    return true
end

local function index(id,name)
    saved[id]=name
    H.IndexDiscovery(id,name)
    named=named+1
    dirty=true
end

local function retryBatch()
    -- Negative queue entries are cache rechecks, never new load requests.
    local waiting=retry
    retry={}
    C_Timer.After(3,function()
        for _,id in ipairs(waiting) do queue[#queue+1]=-id end
        wake()
    end)
end

tick=function()
    if InCombatLockdown() then return end
    local start=debugprofilestop()
    -- Independent ceilings also bound work when the profiling clock is coarse.
    local lookups=0
    for _=1,128 do
        if #candidates>0 then
            -- Restore learned names even when many cold IDs are still queued.
            local id=candidates[#candidates]
            candidates[#candidates]=nil
            if H.HasEnglishName(id) then
                named=named+1
                dirty=true
            else
                local name=clean(saved[id])
                if name then index(id,name) else queue[#queue+1]=id end
            end
        elseif head<=#queue and lookups<4 then
            local key=queue[head]
            head=head+1
            local id=math.abs(key)
            local name,cold=resolve(id,key<0)
            lookups=cold and 4 or lookups+1
            if name then index(id,name)
            elseif cold and key>0 then retry[#retry+1]=id
            else
                if not next(failed) and H.WatchLateNames then H.WatchLateNames(true) end
                failed[id]=time()+60
            end
        elseif not processKey() then break end
        if debugprofilestop()-start>=.5 then break end
    end
    if dirty then
        dirty=false
        if H.RefreshSearchCoverage then H.RefreshSearchCoverage() end
    end
    if #retry>=20 or (#retry>0 and head>#queue) then retryBatch() end
    if head>#queue then
        if head>1 then queue,head={},1 end
        if #candidates==0 and #sources==0 and replicateIndex>=replicateCount then
            ticker:Cancel()
            ticker=nil
        end
    end
end
