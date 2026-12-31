from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent.parent/'test-runtime'))
from lupa.lua54 import LuaRuntime
root=Path(__file__).resolve().parent
l=LuaRuntime(unpack_returned_tuples=True)
l.execute('''
unpack=table.unpack or unpack
frames={}; hooks={}; timers={}; SlashCmdList={}; UISpecialFrames={}
local methods={}
function methods:SetPoint(p,r,rp,x,y)
 if type(r)=='number' then x,y,r,rp=r,rp,self.parent,p end
 for i,v in ipairs(self.points) do if v[1]==p then self.points[i]={p,r,rp,x or 0,y or 0}; return end end
 self.points[#self.points+1]={p,r,rp,x or 0,y or 0}
end
function methods:GetPoint(i) return unpack(self.points[i]) end
function methods:GetNumPoints() return #self.points end
function methods:ClearAllPoints() self.points={} end
function methods:SetSize(w,h) self.w,self.h=w,h end
function methods:SetMouseMotionEnabled(v) self.motion=v end
function methods:SetMouseClickEnabled(v) self.clicks=v end
function methods:SetWidth(w) self.w=w end
function methods:SetHeight(h) self.h=h end
function methods:SetColorTexture(r,g,b,a) self.rgba={r,g,b,a} end
function methods:GetWidth() return rawget(self,'w') or 600 end
function methods:GetHeight() return rawget(self,'h') or 300 end
function methods:GetChildren() return unpack(self.children) end
function methods:GetParent() return self.parent end
function methods:SetParent(p) self.parent=p end
function methods:IsShown() return not rawget(self,'hidden') end
function methods:IsVisible() return self:IsShown() and (not rawget(self,'parent') or self.parent:IsVisible()) end
function methods:IsForbidden() return rawget(self,'forbidden') or false end
function methods:Hide()
 local shown=self:IsShown()
 self.hidden=true
 if shown and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function methods:Show() self.hidden=false end
function methods:SetShown(visible) if visible then self:Show() else self:Hide() end end
function methods:SetVerticalScroll(offset) self.scrollOffset=offset end
function methods:SetFrameStrata(value) self.strata=value end
function methods:GetFrameStrata() return rawget(self,'strata') or 'MEDIUM' end
function methods:GetFrameLevel() return 10 end
function methods:SetScript(k,f) self.scripts[k]=f end
function methods:HookScript(k,f)
 local previous=self.scripts[k]
 self.scripts[k]=function(...) if previous then previous(...) end; f(...) end
end
function methods:IsObjectType(t) return self.kind==t end
function methods:SetText(t)
 self.text=t
 if self.kind=='EditBox' and self.scripts.OnTextChanged then self.scripts.OnTextChanged(self,false) end
end
function methods:SetEnabled(value) self.enabled=value end
function methods:GetText() return self.text end
function methods:SetCursorPosition(pos) self.cursor=pos end
function methods:HighlightText(start,stop) self.selection={start,stop} end
function methods:GetFontString() return self end
function methods:SetChecked(value) self.checked=value end
function methods:GetChecked() return self.checked end
function methods:HasFocus() return rawget(self,'focused') or false end
function methods:SetFocus()
 if self:HasFocus() then return end
 self.focused=true
 if self.scripts.OnEditFocusGained then self.scripts.OnEditFocusGained(self) end
end
function methods:ClearFocus()
 if not self:HasFocus() then return end
 self.focused=false
 if self.scripts.OnEditFocusLost then self.scripts.OnEditFocusLost(self) end
end
function methods:CreateFontString() return CreateFrame('FontString',nil,self) end
function methods:CreateTexture() return CreateFrame('Texture',nil,self) end
function methods:CreateLine(_,layer)
 local line=CreateFrame('Line',nil,self)
 line.layer=layer
 return line
end
function methods:SetStartPoint(_,_,x,y) self.x1,self.y1=x,y end
function methods:SetEndPoint(_,_,x,y) self.x2,self.y2=x,y end
setmetatable(methods,{__index=function() return function() end end})
function CreateFrame(kind,name,parent,template)
 local f=setmetatable({kind=kind,parent=parent,points={},children={},scripts={}}, {__index=methods})
 if parent then parent.children[#parent.children+1]=f end
 if name then _G[name]=f end
 frames[#frames+1]=f
 if template=='ScrollFrameTemplate' then f.ScrollBar=CreateFrame('Frame',nil,f) end
 if template=='InputScrollFrameTemplate' then
  f.CharCount=f:CreateFontString()
  f.EditBox=CreateFrame('EditBox',nil,f)
  f.EditBox:SetScript('OnTextChanged',function() f.layoutUpdated=true end)
 end
 return f
end
UIParent=CreateFrame('Frame')
AuctionHouseFrame=CreateFrame('Frame',nil,UIParent)
local ah=AuctionHouseFrame
ah.CommoditiesBuyFrame=CreateFrame('Frame',nil,ah)
local c=ah.CommoditiesBuyFrame
c.ItemList=CreateFrame('Frame',nil,c); c.ItemList:SetPoint('TOPLEFT',c,'TOPLEFT',0,0); c.ItemList:SetPoint('BOTTOMLEFT',c,'BOTTOMLEFT',0,0)
c.SetItemIDAndPrice=function() end
ah.ItemBuyFrame=CreateFrame('Frame',nil,ah); ah.ItemBuyFrame:Hide()
ah.ItemBuyFrame.SetItemKey=function() end; ah.SelectBrowseResult=function() end
ah.CommoditiesSellFrame=CreateFrame('Frame',nil,ah); ah.CommoditiesSellFrame:Hide()
ah.ItemSellFrame=CreateFrame('Frame',nil,ah); ah.ItemSellFrame:Hide()
ah.CommoditiesSellFrame.SetItem=function() end; ah.ItemSellFrame.SetItem=function() end
ah.CommoditiesSellList=CreateFrame('Frame',nil,ah)
ah.ItemSellList=CreateFrame('Frame',nil,ah)
ah.ItemSellList:SetPoint('TOPLEFT',ah.ItemSellFrame,'TOPRIGHT',1,0)
ah.ItemSellList:SetPoint('RIGHT',ah,'RIGHT',-5,0)
ah.ItemSellList:SetPoint('BOTTOMLEFT',ah.ItemSellFrame,'BOTTOMRIGHT',1,0)
ah.CommoditiesSellList:SetPoint('TOPLEFT',ah.ItemSellList,'TOPLEFT',0,0)
ah.CommoditiesSellList:SetPoint('BOTTOMRIGHT',ah.ItemSellList,'BOTTOMRIGHT',0,0)
for _,list in ipairs({ah.ItemSellList,ah.CommoditiesSellList}) do
 list.ScrollBox=CreateFrame('Frame',nil,list)
 function list.ScrollBox:GetDataProviderSize() return self.rows end
 list.ScrollBox.rows=0
end
function hooksecurefunc(obj,name,fn)
 if type(obj)=='string' then hooks[obj]=name else
  hooks[name]=fn
  hooks[obj]=hooks[obj] or {}
  hooks[obj][name]=fn
 end
end
function HandleModifiedItemClick() end
function SetItemRef() end
function IsControlKeyDown() return ctrl or false end
function IsShiftKeyDown() return shift or false end
function IsAltKeyDown() return alt or false end
function time() return 1000000 end
function date() return 'test date' end
function debugprofilestop() return 0 end
function InCombatLockdown() return false end
function UnitFactionGroup() return 'Horde' end
function GetRealmName() return 'Normal' end
function GetCurrentRegion() return 1 end
Enum={GameRule={HardcoreRuleset=1,PvPRuleset=2,RPRuleset=3},TooltipDataType={Item=0}}
C_GameRules={IsGameRuleActive=function() return false end}
TSM_API={GetCustomPriceValue=function() return 100 end,IsUIVisible=function() return false end}
C_Timer={After=function() end,NewTicker=function(_,f) local t={run=f,Cancel=function(self) self.cancelled=true end}; timers[#timers+1]=t; return t end}
C_Item={GetItemInfo=function() return 'Test Item' end}
BACKPACK_CONTAINER=0; NUM_TOTAL_EQUIPPED_BAG_SLOTS=5
GameTooltip=CreateFrame('GameTooltip',nil,UIParent)
TooltipDataProcessor={AddTooltipPostCall=function(kind,f) assert(kind==0); itemPostCall=f end}
C_AuctionHouse={SendSearchQuery=function() end,SendSellSearchQuery=function() end}
''')
ns=l.table(Catalog=l.table_from([123]))
for f in ['ItemNames.lua','Search.lua','Discovery.lua','History.lua','PeerHistory.lua','Providers.lua','Variants.lua','AuctionatorDock.lua','Dock.lua','Main.lua']:
    l.execute((root/'GrinPrices'/f).read_text(encoding='utf-8'),'GrinPrices',ns)
l.globals().H=ns
l.execute('''
local event=frames[#frames].scripts.OnEvent
auctionEvent=event
event(nil,'ADDON_LOADED','GrinPrices'); event(nil,'PLAYER_LOGIN'); event(nil,'AUCTION_HOUSE_SHOW')
do
    local savedPrint,message=print
    print=function(s) message=s end
    SlashCmdList.GRINPRICES('cleanup')
    assert(message:find('No matching outliers',1,true))
    SlashCmdList.GRINPRICES('cleanup undo')
    assert(GrinPricesDB.groupedRepair.done and not GrinPricesDB.groupedRepair.restored)
    print=savedPrint
end
-- The first Sell selection may already have prices cached. Prepare before it.
local _,_,_,_,inset=AuctionHouseFrame.ItemSellList:GetPoint(3)
assert(inset==138)
AuctionHouseFrame.CommoditiesSellList.ScrollBox.rows=25
hooks.SetItemIDAndPrice(AuctionHouseFrame.CommoditiesBuyFrame,123)
assert(GrinPricesFrame:GetParent()==AuctionHouseFrame.CommoditiesBuyFrame)
local list=AuctionHouseFrame.CommoditiesBuyFrame.ItemList
local _,_,_,_,y=list:GetPoint(2); assert(y==138)
event(nil,'AUCTION_HOUSE_CLOSED')
local _,_,_,_,restored=list:GetPoint(2); assert(restored==0)
-- A TSM result scroll container reserves space above the existing purchase footer.
local host=CreateFrame('Frame',nil,UIParent)
local scroll=CreateFrame('ScrollFrame',nil,host)
scroll.TSMSetScript=function() end; scroll:SetSize(800,450)
scroll:SetPoint('TOPLEFT',host,'TOPLEFT',0,0); scroll:SetPoint('BOTTOMRIGHT',host,'BOTTOMRIGHT',0,0)
TSM_API.IsUIVisible=function() return true end
-- Forbidden frames must never be inspected or traversed, even while visible.
local forbidden=CreateFrame('Frame',nil,UIParent)
forbidden.forbidden=true
forbidden.IsShown=function() error('forbidden IsShown called') end
forbidden.GetChildren=function() error('forbidden subtree traversed') end
assert(H.Dock(GrinPricesFrame))
assert(GrinPricesFrame:GetParent()==host)
local _,_,_,_,offset=scroll:GetPoint(2); assert(offset==138)
-- A cached result may become forbidden between docking ticks.
scroll.forbidden=true
scroll.IsShown=function() error('forbidden cached scroll queried') end
scroll.ClearAllPoints=function() error('forbidden scroll restored') end
H.Dock(GrinPricesFrame)
scroll.forbidden=false; scroll.IsShown=nil; scroll.ClearAllPoints=nil
-- Recreate the original anchor after simulating the now-inaccessible host.
scroll:SetPoint('BOTTOMRIGHT',host,'BOTTOMRIGHT',0,0)
assert(H.Dock(GrinPricesFrame))
H.RestoreDock(); local _,_,_,_,offset=scroll:GetPoint(2); assert(offset==0)
TSM_API.IsUIVisible=function() return false end
AuctionHouseFrame.CommoditiesBuyFrame:Hide(); AuctionHouseFrame.CommoditiesSellFrame:Show()
assert(H.Dock(GrinPricesFrame))
assert(GrinPricesFrame:GetParent()==AuctionHouseFrame.CommoditiesSellFrame)
local point,relative,relativePoint,x,y=GrinPricesFrame:GetPoint(1)
assert(point=='TOPLEFT' and relative==AuctionHouseFrame.ItemSellList and relativePoint=='BOTTOMLEFT' and x==4 and y==-8)
local p,right,corner,dx,dy=GrinPricesFrame:GetPoint(2)
assert(p=='TOPRIGHT' and right==AuctionHouseFrame.ItemSellList and corner=='BOTTOMRIGHT' and dx==-18 and dy==-8)
local _,base,_,_,offset=AuctionHouseFrame.CommoditiesSellList:GetPoint(2)
assert(base==AuctionHouseFrame.ItemSellList and offset==0)
H.Expanded=true; assert(H.Dock(GrinPricesFrame)); assert(GrinPricesFrame:GetHeight()==280)
local point,relative,relativePoint,_,y=GrinPricesFrame:GetPoint(1)
assert(point=='TOPLEFT' and relative==AuctionHouseFrame and relativePoint=='BOTTOMLEFT' and y==-34)
H.RestoreDock(); H.Detached=true
GrinPricesFrame:SetParent(UIParent); GrinPricesFrame:SetSize(800,400)
assert(H.Dock(GrinPricesFrame) and GrinPricesFrame:GetWidth()==800 and GrinPricesFrame:GetHeight()==400)
event(nil,'AUCTION_HOUSE_CLOSED'); H.Detached=false
AuctionHouseFrame:Hide(); TSM_API.IsUIVisible=function() return false end
SlashCmdList.GRINPRICES('|Hitem:123|h[Test Item]|h')
assert(H.Detached and GrinPricesFrame:IsShown() and GrinPricesFrame:GetParent()==UIParent)
local controls={}
for _,f in ipairs(frames) do if rawget(f,'text') then controls[f.text]=f end end
assert(controls.Settings:IsVisible() and not controls.Expand:IsShown() and not controls.Detach:IsShown())
-- Compare the item actually sampled through each slash-command entry point.
local originalInfo,originalPrices=C_Item.GetItemInfo,H.ReadPrices
local sampled
local leather='|Hitem:12810|h[Enchanted Leather]|h'
H.ReadPrices=function(id,...) sampled=id; return originalPrices(id,...) end
C_Item.GetItemInfo=function(query)
    if query=='Enchanted Leather' or query==12810 or query==leather then return 'Enchanted Leather',leather end
    if query==14344 then return nil end
    if query==123 then return 'Nom local' end
    if type(query)=='number' then return 'Test Item' end
end
C_Item.GetItemInfoInstant=function() return nil end
C_Item.IsItemDataCachedByID=function() return false end
for _,argument in ipairs({'  Enchanted Leather ','12810',leather}) do
    sampled=nil; SlashCmdList.GRINPRICES(argument)
    assert(sampled==12810 and GrinPricesFrame:IsShown() and H.Detached)
end
local tickerCount=#timers
sampled=nil; SlashCmdList.GRINPRICES('[enchanted   leather]')
assert(sampled==12810 and #timers==tickerCount)
GrinPricesFrame:Hide(); sampled=nil
SlashCmdList.GRINPRICES('  Large   Brilliant Shard  ')
assert(sampled==14344 and GrinPricesFrame:IsShown() and H.Detached and #timers==tickerCount)
local headerFound=false
for _,f in ipairs(frames) do if rawget(f,'text')=='Large Brilliant Shard' then headerFound=true end end
assert(headerFound)
GrinPricesFrame:Hide(); sampled=nil
local originalPrint,message=print,nil
print=function(s) message=s end
SlashCmdList.GRINPRICES("Recruit's Shirt")
print=originalPrint
assert(not message and not sampled and GrinPricesFrame:IsShown())
local duplicateIDs={}
for _,f in ipairs(frames) do
    if f.kind=='Button' and f:IsVisible() and rawget(f,'id') then duplicateIDs[f.id.text]=true end
end
assert(duplicateIDs['#38'] and duplicateIDs['#6120'])
GrinPricesFrame:Hide()
C_Item.IsItemDataCachedByID=function(id) return id==123 end
SlashCmdList.GRINPRICES('Nom local'); timers[#timers].run()
assert(sampled==123 and GrinPricesFrame:IsShown())
GrinPricesFrame:Hide(); sampled=nil
SlashCmdList.GRINPRICES('Unknown item'); timers[#timers].run()
assert(not sampled and not GrinPricesFrame:IsShown())
SlashCmdList.GRINPRICES('unknown'); local pending=timers[#timers]
SlashCmdList.GRINPRICES('123'); assert(pending.cancelled and sampled==123)
C_Item.GetItemInfo=originalInfo; H.ReadPrices=originalPrices
GrinPricesFrame:Hide(); ctrl=true; shift=false
hooks.HandleModifiedItemClick('|Hitem:123|h[Test Item]|h'); assert(not GrinPricesFrame:IsShown())
shift=true; hooks.HandleModifiedItemClick('|Hitem:123|h[Test Item]|h'); assert(GrinPricesFrame:IsShown())
GrinPricesFrame:Hide(); hooks.SetItemRef('item:123','|Hitem:123|h[Test Item]|h'); assert(GrinPricesFrame:IsShown())
event(nil,'AUCTION_HOUSE_SHOW'); assert(not H.Detached and controls.Expand:IsShown() and controls.Detach:IsShown())
assert(not controls.Settings:IsShown())
''')
from test_auctionator import verify_auctionator
verify_auctionator(l)

from test_native_dock import verify_native_dock
verify_native_dock(LuaRuntime)
for name in ['Transfer.lua','Settings.lua']:
    l.execute((root/'GrinPrices'/name).read_text(encoding='utf-8'), 'GrinPrices', ns)
l.execute('''
local settingsPanel
EventRegistry={RegisterCallback=function(_,name,fn,panel)
 assert(name=='SettingsPanel.OnHide' and not closeSettings)
 closeSettings=function() fn(panel) end
end}
Settings={opens=0,RegisterCanvasLayoutCategory=function(panel)
 settingsPanel=panel; return {GetID=function() return 91 end}
end,RegisterAddOnCategory=function() end,OpenToCategory=function(id)
 assert(id==91); Settings.opens=Settings.opens+1; settingsPanel.scripts.OnShow()
end}
H.CreateSettings(); H.OpenSettings(); closeSettings()
local controls={}
for _,f in ipairs(frames) do if rawget(f,'text') then controls[f.text]=f end end
local pages={Collection=controls['5 min'].parent.parent, Graph=controls['Coin icons'].parent.parent,
    Shortcuts=controls['Ctrl+Shift'].parent.parent, Backup=controls['Import from string'].parent.parent}
local function checkPage(selected)
    for name,page in pairs(pages) do
        assert(page:IsShown()==(name==selected) and controls[name].enabled==(name~=selected))
    end
    assert(pages[selected].parent.h==pages[selected].h and pages[selected].parent.parent.scrollOffset==0)
end
checkPage('Collection')
controls['5 min'].scripts.OnClick(); assert(H.Interval()==300)
controls.Graph.scripts.OnClick(); checkPage('Graph')
controls['Coin icons'].scripts.OnClick()
assert(H.FormatMoney(10203):find('UI-GoldIcon',1,true))
assert(H.FormatMoney(10203):find('UI-SilverIcon',1,true))
assert(H.FormatMoney(10203):find('UI-CopperIcon',1,true))
controls['g / s / c'].scripts.OnClick(); assert(H.FormatMoney(10203)=='1g 2s 3c')
H.SetAppearance('showItemIcon',true); assert(GrinPricesDB.showItemIcon)
controls['30 days'].scripts.OnClick(); assert(GrinPricesDB.defaultDays==30)
local link='|Hitem:123|h[Test Item]|h'
controls.Shortcuts.scripts.OnClick(); checkPage('Shortcuts')
local shortcuts={'Off','Ctrl','Shift','Ctrl+Shift','Alt','Ctrl+Alt','Shift+Alt','Ctrl+Shift+Alt'}
for index, shortcut in ipairs(shortcuts) do
    controls[shortcut].scripts.OnClick()
    assert(GrinPricesDB.clickShortcut==shortcut)
    for mask=0,7 do
        ctrl=mask%2==1; shift=math.floor(mask/2)%2==1; alt=mask>=4
        local shouldOpen = mask>0 and mask==index-1
        GrinPricesFrame:Hide()
        hooks.HandleModifiedItemClick(link)
        assert(GrinPricesFrame:IsShown()==shouldOpen, 'bag: '..shortcut..' / '..mask)
        GrinPricesFrame:Hide()
        hooks.SetItemRef('item:123',link)
        assert(GrinPricesFrame:IsShown()==shouldOpen, 'chat: '..shortcut..' / '..mask)
    end
end
GrinPricesDB.clickShortcut=true; assert(H.ClickShortcut()=='Ctrl+Shift')
GrinPricesDB.clickShortcut=false; assert(H.ClickShortcut()=='Off')
local history=GrinPricesDB.markets
controls.Backup.scripts.OnClick(); checkPage('Backup')
controls['Restore defaults'].scripts.OnClick()
assert(H.ClickShortcut()=='Ctrl+Shift')
assert(H.Interval()==1800 and GrinPricesDB.defaultDays==1 and GrinPricesDB.markets==history)
GrinPricesDB.clickShortcut=false; GrinPricesFrame:Hide()
hooks.HandleModifiedItemClick('|Hitem:123|h[Test Item]|h'); assert(not GrinPricesFrame:IsShown())
SlashCmdList.GRINPRICES('settings')
assert(Settings.opens==2 and not GrinPricesFrame:IsShown())
closeSettings()
''')
print('PASS: graph UI, docking, standalone links, click shortcut, settings controls and history-preserving defaults')

l.execute("assert(SLASH_GRINPRICES1 == '/grinpricecharts' and SLASH_GRINPRICES5 == '/grinpricegraph' and SLASH_GRINPRICES6 == '/gpc')")

from test_transfer import verify_transfer
verify_transfer(l)

from test_peersettings import verify_peer_settings
verify_peer_settings(l)

from test_searchcounter import verify_search_counter
verify_search_counter(l)

from test_auctionpreview import verify_auction_preview
verify_auction_preview(l)

from test_graphsearch import verify_graph_search
verify_graph_search(l)

# The UI harness uses a tiny catalog. Check the actual packaged one separately.
full=l.table()
l.execute((root/'GrinPrices'/'Catalog.lua').read_text(encoding='utf-8'),'GrinPrices',full)
indexed={int(i) for row in ns.EnglishItemIndex.splitlines() if row
         for i in row.split('\t')[1].split(',')}
missing=set(full.Catalog.values())-indexed
assert not missing, f'Catalog items missing from English search: {sorted(missing)}'
assert {i for i in range(max(indexed)+2) if ns.HasEnglishName(i)} == indexed
print(f'PASS: English search covers all {len(full.Catalog)} catalog IDs')

from test_discovery import verify_discovery
verify_discovery(LuaRuntime)

# Open a real graph in the mock UI. Do not let any provider fill the gap.
l.execute("""
local db=GrinPricesDB
local prices=H.ReadPrices
H.ReadPrices=function() end
local calls={}
H.RequestPeerSync=function(id) calls[#calls+1]=id end
local id,key=19973,H.CurrentMarket()
local chart=GrinPricesFrame
SlashCmdList.GRINPRICES(tostring(id))
assert(#calls==0 and H.PeerItemVisible(id))
H.SetPeerOption('enabled',true)
SlashCmdList.GRINPRICES(tostring(id))
assert(#calls==1 and calls[1]==id)
local backup=H.ExportHistory()
assert(H.PeerStore(key,id,{
    {t=time()-7200,low=299,source='Auctionator'},
    {t=time()-3600,low=199,source='Auctionator'}
},time())==2)
H.PeerUpdated(id)
local function display()
    local label,n=nil,0
    for _,child in ipairs(frames) do
        if (child.kind=='Texture' or child.kind=='FontString') and
            (child.parent==chart or child.parent.parent==chart) and child:IsVisible() then
            if rawget(child,'text')=='Auctionator · Price Sharing' then label=true end
            if child.kind=='Texture' and rawget(child,'rgba') and child.rgba[4]==.55 then n=n+1 end
        end
    end
    return label,n
end
local label,n=display()
assert(label and n>0 and H.ExportHistory()==backup and not db.markets[key][id])
assert(#H.PeerOffer(key,id,time())==0)
H.SetPeerOption('enabled',false)
local label,n=display()
assert(not label and n==0)
H.SetPeerOption('enabled',true)
assert(display())
SlashCmdList.GRINPRICES('|Hitem:19973::::::-32|h[Variant]|h')
assert(not display() and #calls==1 and not H.PeerItemVisible(id))
H.ClearPeerHistory()
H.SetPeerOption('enabled',false)
H.ReadPrices=prices
H.RequestPeerSync=nil
""")
print("PASS: opt-in graph requests, labeled peer dots, variant isolation and peer-free private backup")

from test_graphgaps import verify_graph_gaps
verify_graph_gaps(l)

from test_itemtooltip import verify_item_tooltip
verify_item_tooltip(l)

from test_rulesets import verify_ruleset_ui
verify_ruleset_ui(l)

from test_sharing import verify_sharing
verify_sharing(LuaRuntime)
