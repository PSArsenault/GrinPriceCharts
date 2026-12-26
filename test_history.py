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
local min,low=H.AuctionMinimum({{itemLink=eagle,buyoutAmount=100,quantity=2},
 {itemLink=eagle,buyoutAmount=90,quantity=1},{itemLink=bear,buyoutAmount=500},
 {itemLink=eagle,buyoutAmount=0},{itemLink=eagle,bidAmount=1},
 {itemLink=eagle,buyoutAmount=2,quantity=0},{itemLink=eagle,buyoutAmount=3,quantity=-1}},
 'v:123:42')
assert(low==90 and min['v:123:42']==90 and min['v:123:43']==500)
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
# The old grouped buyout was stored without the original count. Exercise
# quarantine with an isolated runtime so fake metadata cannot leak into UI tests.
repair=LuaRuntime(unpack_returned_tuples=True)
repair.globals().H=repair.table()
for name in ('History','Providers'):
    repair.execute((root/'GrinPrices'/(name+'.lua')).read_bytes(),'GrinPrices',repair.globals().H)
repair.execute('''
local m,b={},{}
GrinPricesDB={markets={test=m,other=b},intervalMinutes=5}
local clock,combat,tick,redraw=100000,true,nil,0
function time() return clock end
function InCombatLockdown() return combat end
function debugprofilestop() return 0 end
C_Timer={NewTicker=function(_,run) assert(not tick); tick=run; return {Cancel=function() tick=nil end} end}
local function refresh() redraw=redraw+1 end
local function finish()
    for i=1,100 do if not tick then return end; clock=clock+1; tick() end
    error('cleanup did not stop')
end
local cold=0
C_AuctionHouse={MakeItemKey=function(id) return {itemID=id} end,
    GetItemKeyInfo=function(key)
        if key.itemID==10 then return nil end
        if key.itemID==11 then return {} end
        if key.itemID==12 then error('unavailable') end
        if key.itemID==13 then cold=cold+1; if cold==1 then return end end
        if key.itemID==14 then return {isCommodity='secret'} end
        return {isCommodity=key.itemID==9}
    end}
function issecretvalue(value) return value=='secret' end
local function history()
    return {data='90000:18000:11111:TSM;93000:19000:11222:Auctionator;96000:91:11250:Observed;99000:163:11337:Observed;',
        last=99000,origins='90000L3000L3000L3000L',source='Observed',preferred='Auctionator',
        tsmLow=16893,atrLow=19000,liveAt=99000,liveLow=163,liveMarket=11337,rechecked=true}
end
for i=1,18 do m[i]=history() end
for i=100,500 do m[i]={data='100:10:2:TSM;'} end
local variant='v:1:-42'
m[variant]=history()
b[1]=history(); b[1].atrLow=170
m[2].origins='90000L3000L3000I3000I'
m[3].origins='90000L3000L'
m[4].origins='90000I3000I3000L3000L'
m[5].data=m[5].data:gsub('93000:19000','93000:175')
m[6].data=m[6].data:gsub('96000:91','96000:19000') -- single ambiguous low
m[7].data=m[7].data:gsub('96000:91','96000:19000'):gsub('99000:163','99000:18800')
m[8].data=m[8].data:gsub(':11337:', '::'):gsub(':11250:', '::')
m[15].data=m[15].data:gsub('96000:91','98800:19000')
m[15].origins='90000L3000L5800L200L' -- abrupt fall with two earlier provider readings
m[16].data=m[16].data:gsub('96000:91','96000:3001'):gsub('99000:163','99000:3101')
local original=history()
H.StartGroupedRepair(refresh)
local state=GrinPricesDB.groupedRepair
tick(); assert(state.count==0 and not state.done and redraw==0)
-- A fresh result during the repair must survive, even if it looks just as low.
H.SamplePrices(m,17,clock,45)
combat=false; tick(); assert(tick and not state.done)
finish()
assert(state.done and redraw==1 and cold==2 and state.count==9)
local item=m[1]
assert(not item.liveAt and not item.liveLow and not item.rechecked and not item.liveMarket)
assert(item.origins==original.origins and item.atrLow==19000 and item.tsmLow==16893)
assert(item.data=='90000:18000:11111:TSM;93000:19000:11222:Auctionator;96000::11250:Observed;99000::11337:Observed;')
assert(not H.ShareablePoint(H.Points(item)[4]))
assert(m[15].data:find('98800:19000:11250:Observed;99000::11337:Observed;',1,true))
assert(m[17].liveLow==45 and m[17].liveAt==state.before)
for _,id in ipairs({2,3,4,5,6,7,8,9,10,11,12,14,16,variant}) do assert(m[id].liveLow==163,id) end
assert(m[variant].data==original.data and b[1].data==original.data)
H.StartGroupedRepair(refresh); assert(not tick)
assert(state.pending.test[10] and not state.pending.test[9])
H.ConfirmGroupedItem('test',10); H.ConfirmGroupedItem('test',10)
assert(state.count==11 and not m[10].liveLow)
-- The former live guard cannot block the next provider observation.
Auctionator={API={v1={GetAuctionPriceByItemID=function() return 19000 end}}}
H.SamplePrices(m,13,clock+1)
assert(m[13].data:find((clock+1)..':19000::Auctionator;',1,true))
H.SamplePrices(m,10,clock+1,19500)
m[18].origins='90000L3000L3000L3000I' -- foreign replacement
H.UndoGroupedRepair()
assert(state.restored==10 and not next(state.pending))
for k,v in pairs(original) do assert(item[k]==v,k) end
assert(m[10].liveLow==19500 and m[17].liveLow==45 and not m[13].liveAt)
assert(m[18].data:find('99000::11337:Observed;',1,true))
H.StartGroupedRepair(refresh); H.UndoGroupedRepair(); assert(not tick and state.restored==10)
''')
print('PASS: bounded grouped-price repair, provenance, commodity and cache checks, cutoff, guard release, undo and newer prices')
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

from test_rulesets import verify_ruleset_collection
verify_ruleset_collection(lua)
