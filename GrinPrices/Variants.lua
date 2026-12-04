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
function H.AuctionMinimum(rows)
    local result={}
    for _, row in ipairs(rows) do
        local key=H.Variant(row.itemLink)
        local amount,quantity=row.buyoutAmount,row.quantity or 1
        if type(key)=='string' and type(amount)=='number' and amount>0 and quantity>0 then
            local n=math.floor(amount/quantity)
            result[key]=result[key] and math.min(result[key],n) or n
        end
    end
    return result
end
