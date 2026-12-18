from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent.parent/'test-runtime'))
from lupa.lua54 import LuaRuntime
root=Path(__file__).resolve().parent
lua=LuaRuntime(unpack_returned_tuples=True)
ns=lua.table()
lua.execute((root/'GrinPrices/History.lua').read_text(), 'GrinPrices', ns)
lua.execute((root/'GrinPrices/Variants.lua').read_text(), 'GrinPrices', ns)
lua.execute((root/'GrinPrices/Providers.lua').read_text(), 'GrinPrices', ns)
lua.globals().H=ns
lua.execute('''
local eagle='|Hitem:123:0:0:0:0:0:42:0|h[Test of the Eagle]|h'
local bear='|Hitem:123:0:0:0:0:0:43:0|h[Test of the Bear]|h'
assert(H.Variant(eagle)=='v:123:42' and H.Variant(bear)=='v:123:43')
assert(H.Variant('item:123:0:0:0:0:0:0')==123)
local min=H.AuctionMinimum({{itemLink=eagle,buyoutAmount=100,quantity=2},
 {itemLink=eagle,buyoutAmount=90,quantity=1},{itemLink=bear,buyoutAmount=500},
 {itemLink=eagle,buyoutAmount=0}})
assert(min['v:123:42']==50 and min['v:123:43']==500)
local m={}
assert(H.AxisMaximum(0)==1)
assert(H.AxisMaximum(100)==105)
for _,v in ipairs({1,29,100,25000,9999999}) do
    assert(H.AxisMaximum(v)>v and H.AxisMaximum(v)<=v*1.05+1)
end
assert(H.Record(m,1,3600,nil,nil)==nil and next(m)==nil)
H.Record(m,1,3600,100,200)
H.Record(m,1,3650,110,nil)
assert(#H.Points(m[1])==1 and H.Points(m[1])[1].low==110)
H.Record(m,1,90000,120,220)
assert(#H.Points(m[1])==2)
local p,lo,hi=H.Range(m[1],90000,7)
assert(#p==2 and lo==110 and hi==220)
local other={}; H.Record(other,1,7200,999,1000)
assert(H.Points(m[1])[2].low==120 and H.Points(other[1])[1].low==999)
for i=2,10000 do H.Record(m,i,90000+i,1,2) end
local n=0; for _ in pairs(m) do n=n+1 end
assert(n==10000 and m[1]~=nil)
local many={}
for i=1,200 do H.Record(many,1,i*H.DAY,i,i+1) end
local saved=H.Points(many[1])
assert(#saved==90 and saved[1].low==111 and saved[90].low==200)
assert(#many[1].data<3000)
local thin=H.Thin(saved,30)
assert(#thin==30 and thin[1]==saved[1] and thin[30]==saved[#saved])
local legacy={[1]={last=1,points={{t=1,low=7,value=8}}}}
H.Record(legacy,1,H.DAY+1,9,10)
assert(legacy[1].points==nil and #H.Points(legacy[1])==2)
local recent={}
H.Record(recent,1,3600,10,20); H.Record(recent,1,5400,11,21)
assert(#H.Points(recent[1])==2)
GrinPricesDB={intervalMinutes=5}
assert(H.Interval()==300)
local dense={}
for i=1,2500 do H.Record(dense,1,i*300,i,i) end
local condensed=H.Points(dense[1])
assert(#condensed<=600 and condensed[#condensed].low==2500)
for i=2,#condensed do assert(condensed[i].t>condensed[i-1].t) end
GrinPricesDB=nil
''')
# Compile every shipped Lua file without interacting with a game.
compile_lua=lua.eval('function(s) return assert((loadstring or load)(s)) end')
for path in (root/'GrinPrices').glob('*.lua'): compile_lua(path.read_text(encoding='utf-8'))
lua.execute('''
frames={}; timers={}; afters={}; clock=1000000; combat=false; calls=0
function time() return clock end
function debugprofilestop() return 0 end
function InCombatLockdown() return combat end
function CreateFrame()
 local f={}; function f:RegisterEvent() end
 function f:SetScript(_,callback) self.callback=callback end
 frames[#frames+1]=f; return f
end
C_Timer={After=function(_,f) afters[#afters+1]=f end,
 NewTicker=function(_,f) local t={run=f}; function t:Cancel() self.cancelled=true end
 timers[#timers+1]=t; return t end}
Enum={GameRule={HardcoreRuleset=1,PvPRuleset=2,RPRuleset=3}}
C_GameRules={IsGameRuleActive=function() return false end}
function UnitFactionGroup() return 'Horde' end
function GetRealmName() return 'Normal' end
function GetCurrentRegion() return 1 end
SlashCmdList={}
TSM_API={GetCustomPriceValue=function(_,id) calls=calls+1
 if id=='i:3' then return nil end; return 100 end}
H.Catalog={1,2,3}
''')
for script in ('ItemNames.lua','Search.lua','Discovery.lua','Main.lua'):
    lua.execute((root/'GrinPrices'/script).read_text(encoding='utf-8'), 'GrinPrices', ns)
lua.execute('''
frames[1].callback(nil,'ADDON_LOADED','GrinPrices')
frames[1].callback(nil,'PLAYER_LOGIN')
afters[1]()
local scan=timers[#timers]
combat=true; scan.run(); assert(calls==0)
combat=false; scan.run()
assert(calls==6 and scan.cancelled)
assert(GrinPricesDB.lastScan.priced==2 and GrinPricesDB.lastScan.total==3)
local m=GrinPricesDB.markets['1 / Normal / Normal / Horde']
assert(m[1] and m[2] and not m[3])
-- Discovery of a previously unknown AH item joins subsequent background sweeps.
C_AuctionHouse={GetBrowseResults=function() return {{itemKey={itemID=4}}} end}
frames[1].callback(nil,'AUCTION_HOUSE_BROWSE_RESULTS_UPDATED')
assert(GrinPricesDB.extraItems[4])
local discovery=timers[#timers]
clock=clock+1801; timers[1].run(); timers[#timers].run()
assert(m[4] and GrinPricesDB.lastScan.total==4)
local ready=false
C_Item={IsItemDataCachedByID=function() return ready end,
        GetItemNameByID=function(id) assert(id==4); return 'Starlight Wand' end}
local watched=false
frames[1].RegisterEvent=function(_,event) assert(event=='ITEM_DATA_LOAD_RESULT'); watched=true end
frames[1].UnregisterEvent=function(_,event) assert(event=='ITEM_DATA_LOAD_RESULT'); watched=false end
discovery.run()
assert(discovery.cancelled and not watched and #afters==2)
afters[2](); timers[#timers].run()
assert(watched)
ready=true
local pricesBefore=calls
frames[1].callback(nil,'ITEM_DATA_LOAD_RESULT',4,true)
timers[#timers].run()
assert(not watched and timers[#timers].cancelled and pricesBefore==calls)
assert(H.SearchItemNames('star wan')[1].id==4)
''')
print('PASS: background collection without AH, combat pause, missing-price exclusion, new item discovery, repeat sweeps')
print('PASS: daily deduplication, missing prices, market isolation, 10,000 items, 90-day retention, compact storage, migration, graph cap, Lua syntax')
