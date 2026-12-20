from pathlib import Path
import sys
root=Path(__file__).resolve().parent
sys.path.insert(0,str(root.parent/'test-runtime'))
from lupa.lua54 import LuaRuntime
l=LuaRuntime(unpack_returned_tuples=True)
h=l.table(); l.globals().H=h
for f in ['History.lua','Providers.lua']:
    l.execute((root/'GrinPrices'/f).read_text(),'GrinPrices',h)
l.execute('''
GrinPricesDB={}
assert(H.ReadPrices(1)==nil)
Auctionator={API={v1={GetAuctionPriceByItemID=function(caller,id) assert(caller=='GrinPriceCharts'); return 50 end}}}
local low,value,source=H.ReadPrices(1); assert(low==50 and value==nil and source=='Auctionator')
TSM_API={GetCustomPriceValue=function(key) return key=='DBMarket' and 120 or 100 end}
local low,_,source=H.ReadPrices(1); assert(low==100 and source=='TSM')
local low,_,source=H.ReadPrices(1,'Auctionator'); assert(low==50 and source=='Auctionator')
GrinPricesDB.priceProvider='TSM'; assert(H.ReadPrices(1,'Auctionator')==100)
GrinPricesDB.priceProvider='Auctionator'; assert(H.ReadPrices(1)==50)
Auctionator.API.v1.GetAuctionPriceByItemID=function() error('unavailable') end
assert(H.ReadPrices(1)==nil)
GrinPricesDB.priceProvider='Auto'; assert(H.ReadPrices(1,'Auctionator')==100)
local m={}; H.Record(m,1,3600,100,120,'TSM'); H.Record(m,1,5400,50,nil,'Auctionator')
local p=H.Points(m[1]); assert(p[1].source=='TSM' and p[2].source=='Auctionator' and p[2].value==nil)
''')
print('PASS: single-provider installs, automatic fallback, source selection, API failures, history provenance')

l.execute("""
GrinPricesDB={intervalMinutes=15}
prices={tsm=10996,market=10399,atr=11500,days=1,ages=0}
TSM_API.GetCustomPriceValue=function(key,id)
    assert(id=='i:7069')
    if key=='DBMarket' then return prices.market end
    return prices.tsm
end
local api=Auctionator.API.v1
api.GetAuctionPriceByItemID=function(caller,id) assert(id==7069); return prices.atr end
api.GetAuctionAgeByItemID=function(caller,id)
    assert(id==7069 and caller=='GrinPriceCharts')
    prices.ages=prices.ages+1
    return prices.days
end
m={}; start=1800000000
function sample(offset,observed,displayed)
    H.SamplePrices(m,7069,start+offset,observed,displayed)
    local rows=H.Points(m[7069])
    local low,value
    for i,p in ipairs(rows) do
        if i>1 then assert(p.t>rows[i-1].t) end
        if p.low then low=p end
        if p.value then value=p end
    end
    return low,value
end
assert(sample(0).low==10996)
local low,value=sample(1,24400)
assert(low.low==24400 and low.source=='Observed' and not H.ShareablePoint(low))
assert(value.value==10399 and low.t==start+1)
for i=1,8 do assert(sample(300*i).t==start+1) end
assert(prices.ages==1) -- no repeated Auctionator history sorting
prices.market=10403
low,value=sample(2410)
assert(low.low==24400 and low.t==start+1 and value.value==10403 and value.t==start+2410)
prices.atr=24400; prices.days=0
assert(sample(2420).t==start+1) -- delayed catch-up does not refresh the AH timestamp
prices.atr=5000; prices.days=3
assert(sample(2430).low==24400) -- older auction cache
prices.atr=24000; prices.days=0
assert(sample(2440,nil,24400).low==24400) -- currently displayed results win
prices.atr=24600
low,value=sample(2450)
assert(low.low==24600 and low.source=='Auctionator' and value.value==10403)
assert(H.ShareablePoint(low).value==nil and low.value==10403)
prices.tsm=24900
assert(sample(2460).source=='TSM')
assert(sample(2461).low==24900)
-- Both upward and downward refreshes, including same-second events.
assert(sample(2500,26000).low==26000)
assert(sample(2500,10000).low==10000)
assert(sample(2500).low==10000)
GrinPricesDB.priceProvider='TSM'
assert(sample(2600,23400).low==23400)
GrinPricesDB.priceProvider='Auto'
prices.atr=9000
assert(sample(2610).low==23400)
prices.atr=nil; prices.tsm=nil; prices.market=nil
assert(sample(2620,25500).low==25500)
prices.tsm=11000; prices.atr=11100; prices.market=10500
assert(sample(2700).low==25500)
assert(sample(2800,24400).low==24400)
""")
# Simulate the addon loading again with the same SavedVariables and a new
# TSM download of unknown age. Only a subsequent confirmed change can win.
l.execute((root/'GrinPrices/Providers.lua').read_text(),'GrinPrices',h)
l.execute("""
prices.tsm=11200; prices.atr=11400
assert(sample(4000).low==24400 and sample(5000).low==24400)
prices.atr=22000
assert(sample(5100).low==22000)
local other={}
H.SamplePrices(other,7069,start+5200,7000)
assert(sample(5200).low==22000 and H.Points(other[7069])[1].low==7000)
GrinPricesDB.priceProvider='TSM'
sample(5300,23000)
""")
for i in range(2):
    l.execute((root/'GrinPrices/Providers.lua').read_text(),'GrinPrices',h)
    l.execute(f"prices.tsm={12000+i}; assert(sample({6000+i*3600}).low=={[23000,12001][i]})")
print('PASS: Elemental Air live prices, market-only updates, Auto changes, missing providers, reload and market isolation')
