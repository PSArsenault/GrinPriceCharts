local _,H=...
local function read(fn,...)
    if type(fn)~='function' then return end
    local ok,value=pcall(fn,...)
    if not ok or (issecretvalue and issecretvalue(value)) then return end
    if type(value)=='number' and value>0 and value<math.huge then return math.floor(value) end
end
function H.ProviderAvailable(name)
    if name=='TSM' then return TSM_API and type(TSM_API.GetCustomPriceValue)=='function' or false end
    local api=Auctionator and Auctionator.API and Auctionator.API.v1
    return api and type(api.GetAuctionPriceByItemID)=='function' or false
end
function H.ProviderStatus()
    return 'TSM: '..(H.ProviderAvailable('TSM') and 'available' or 'not loaded')..'  |  Auctionator: '..(H.ProviderAvailable('Auctionator') and 'available' or 'not loaded')
end
function H.ReadPrices(id,previous)
    local mode=GrinPricesDB and GrinPricesDB.priceProvider or 'Auto'
    local t,a
    if mode~='Auctionator' and H.ProviderAvailable('TSM') then
        local low=read(TSM_API.GetCustomPriceValue,'DBMinBuyout','i:'..id)
        local value=read(TSM_API.GetCustomPriceValue,'DBMarket','i:'..id)
        if low or value then t={low=low,value=value,source='TSM'} end
    end
    if mode~='TSM' and H.ProviderAvailable('Auctionator') then
        local low=read(Auctionator.API.v1.GetAuctionPriceByItemID,'GrinPriceCharts',id)
        if low then a={low=low,source='Auctionator'} end
    end
    -- Neither public price API provides a comparable exact timestamp here.
    -- Keep the previous provider when possible; never pretend poll time is update time.
    local chosen
    if t and a then chosen=(previous=='Auctionator' or not t.low) and a or t else chosen=t or a end
    if chosen then return chosen.low,chosen.value,chosen.source end
end
