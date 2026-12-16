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
-- The first result is the historical series for suffixes. The second is
-- just the lowest loaded buyout matching the open chart, including base gear.
function H.AuctionMinimum(rows,wanted,level)
    local result,low={}
    for _, row in ipairs(rows) do
        local amount,quantity,info=row.buyoutAmount,row.quantity,row.itemKey
        if usable(row.itemLink) and usable(amount) and usable(quantity) and usable(info)
            and type(amount)=='number' and amount>0 and (quantity==nil or quantity>0)
            and (not info or (usable(info.itemID) and usable(info.itemSuffix)
                and usable(info.itemLevel) and usable(info.battlePetSpeciesID) and (info.battlePetSpeciesID or 0)==0)) then
            local key=H.Variant(row.itemLink) or (info and info.itemID)
            if type(key)=='number' and info and (info.itemSuffix or 0)~=0 then
                key='v:'..key..':'..info.itemSuffix
            end
            local n=math.floor(amount/(quantity or 1))
            if type(key)=='string' then result[key]=math.min(result[key] or n,n) end
            if key and key==wanted and (not level or level==0 or (info and info.itemLevel==level)) then
                low=math.min(low or n,n)
            end
        end
    end
    return result,low
end
