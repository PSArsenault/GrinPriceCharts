local _, H = ...
-- WoW item hyperlink field 7 is the random suffix. Never ask TSM to price
-- this key: its AuctionDB lookup may silently fall back to the base item.
function H.Variant(link)
    if type(link)~='string' then return end
    local body=link:match('item:([^|]+)')
    if not body then return end
    local fields={}
    for field in (body..':'):gmatch('(.-):') do fields[#fields+1]=field end
    local id,suffix=tonumber(fields[1]),tonumber(fields[7])
    if not id then return end
    if suffix and suffix~=0 then return 'v:'..id..':'..suffix,id end
    return id,id
end
local function usable(value)
    if issecretvalue and issecretvalue(value) then return false end
    return type(value)~='table' or not canaccesstable or canaccesstable(value)
end
-- Resolve the result's own identity, independent of the active chart.
-- A partial item key can inherit a suffix from the query, but a conflicting
-- link, different item or different requested level must not pollute it.
local function resultKey(row,query)
    local info,link=row.itemKey,row.itemLink
    if not usable(info) or not usable(link) then return end
    if info and (type(info)~='table' or not usable(info.itemID) or not usable(info.itemLevel)
        or not usable(info.itemSuffix) or not usable(info.battlePetSpeciesID)
        or (info.battlePetSpeciesID or 0)~=0) then return end
    local key,id=H.Variant(link)
    if link and not id then return end
    if id and info and info.itemID and info.itemID~=id then return end
    id=id or (info and info.itemID)
    if type(id)~='number' or id<=0 or (query and id~=query.itemID) then return end
    local level=(info and info.itemLevel) or (query and query.itemLevel)
    if query and (query.itemLevel or 0)>0 and level~=query.itemLevel then return end
    local suffix=info and info.itemSuffix
    if not suffix or suffix==0 then suffix=query and query.itemSuffix end
    if suffix and suffix~=0 then
        if type(suffix)~='number' then return end
        local variant='v:'..id..':'..suffix
        if type(key)=='string' and key~=variant then return end
        key=variant
    end
    if query and (query.itemSuffix or 0)~=0 and key~='v:'..id..':'..query.itemSuffix then return end
    return key or id,level
end
function H.AuctionMinimum(rows,wanted,level,query)
    local result,levels,low={},{}
    for _, row in ipairs(rows) do
        local amount,quantity=row.buyoutAmount,row.quantity
        if usable(amount) and usable(quantity) and type(amount)=='number' and amount>0 and amount<math.huge
            and (quantity==nil or (type(quantity)=='number' and quantity>0)) then
            local key,rowLevel=resultKey(row,query)
            -- Forever groups listings at a unit buyout. Quantity is the
            -- number available at that price, even for non-commodities.
            local n=math.floor(amount)
            if n>0 and key and (key~=wanted or not level or level==0 or rowLevel==level) then
                if not result[key] or n<result[key] then result[key],levels[key]=n,rowLevel or 0 end
                if key==wanted then low=result[key] end
            end
        end
    end
    return result,low,levels
end
