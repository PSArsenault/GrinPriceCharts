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
