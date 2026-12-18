"""Exercise the hourly peer cache offline with synthetic markets and observations."""
from pathlib import Path
import sys

root = Path(__file__).resolve().parent
sys.path.insert(0, str(root.parent / 'test-runtime'))
from lupa.lua54 import LuaRuntime

lua = LuaRuntime(unpack_returned_tuples=True)
lua.globals().H = lua.table()
for name in ('History.lua', 'PeerHistory.lua'):
    lua.execute((root / 'GrinPrices' / name).read_text(encoding='utf-8'), 'GrinPrices', lua.globals().H)

lua.execute("""
local market,other='1 /  / Normal / Horde','1 /  / PvP / Horde'
local current=market
function H.CurrentMarket() return current end
local m={}
local db={markets={[market]=m,[other]={}},extraItems={}}
GrinPricesDB=db
local hour,base=3600,1980000000
local now=base+3300
local function price(t,n) return {t=t,low=n,source='Auctionator'} end
local function packed(points)
    local lines={}
    for i,p in ipairs(points) do lines[i]=H.EncodePoint(p,'Unknown') end
    return {data=table.concat(lines),origins=H.EncodeOrigins(points)}
end

-- Filter each observation before selecting the newest eligible one per hour.
m[1]=packed({
    {t=base-167*hour-1,low=1,source='TSM',origin='L'},
    {t=base-167*hour,value=2,source='TSM',origin='L'},
    {t=base-3*hour,low=3,source='TSM'},
    {t=base-2*hour,low=4,source='Observed',origin='L'},
    {t=base-hour,low=5,source='TSM',origin='L'},
    {t=base-hour+1800,low=6,source='Auctionator',origin='L'},
    {t=base-hour+2700,low=7,source='TSM',origin='I'},
    {t=now,low=8,value=9,source='TSM',origin='L'},
    {t=now+1,low=10,source='TSM',origin='L'},
})
local offer=H.PeerOffer(market,1,now)
assert(#offer==3 and offer[1].value==2 and offer[1].low==nil)
assert(offer[2].source=='Auctionator' and offer[2].low==6)
assert(offer[3].low==8 and offer[3].value==9 and offer[3].origin==nil)
m[2]={data=now..':42::;',origins=now..'L'}
m[3]={points={{t=now,low=42,source='Auctionator'}}}
assert(#H.PeerOffer(market,2,now)==0 and #H.PeerOffer(market,3,now)==0)
assert(#H.PeerOffer(other,1,now)==0 and not H.PeerNeedsData(other,1,now))
for _,id in ipairs({0,1.5,-1,2147483648,'1','v:1:3'}) do
    assert(#H.PeerOffer(market,id,now)==0 and not H.PeerNeedsData(market,id,now))
    assert(H.PeerStore(market,id,offer,now)==0)
end

-- Every existing observation blocks the entire hour, including imports and legacy rows.
local original=m[1].data
assert(H.PeerStore(market,1,{price(base-3*hour+12,11),price(base-2*hour+5,12),
    price(base-hour+3,13),price(now-5,14)},now)==0)
assert(H.PeerStore(market,1,{price(base-4*hour,15)},now)==1)
assert(m[1].data==original and #H.PeerOffer(market,1,now)==3)
assert(H.PeerStore(market,1,{price(base-4*hour+1,99)},now)==0)
assert(H.PeerGaps(market,1,now,7)[1].low==15)

-- Peer points are available for charting only. A later local sample takes priority.
assert(H.PeerStore(market,4,offer,now)==3 and m[4]==nil and not next(db.extraItems))
assert(#H.PeerOffer(market,4,now)==0)
local gaps=H.PeerGaps(market,4,now,1)
assert(#gaps==2 and gaps[1].low==6 and gaps[1].origin=='P' and gaps[2].value==9)
gaps[1].low=999
H.Record(m,4,now-1,35,nil,'Auctionator')
gaps=H.PeerGaps(market,4,now,1)
assert(#gaps==1 and gaps[1].low==6)
assert(#H.PeerOffer(market,4,now)==1 and H.PeerOffer(market,4,now)[1].low==35)
current=other
assert(#H.PeerGaps(market,4,now,7)==0 and #H.PeerGaps(other,4,now,7)==0)
assert(H.PeerStore(market,5,offer,now)==0)
assert(H.PeerStore(other,4,{price(now,17)},now)==1)
assert(H.PeerGaps(other,4,now,7)[1].low==17)
current=market
assert(#H.PeerGaps(market,4,now,7)==2)
H.ClearPeerHistory()
assert(#H.PeerGaps(market,4,now,7)==0 and m[1].data==original and m[4])

-- Reject the complete batch if any row fails validation.
local good=price(base-hour,10)
for _,bad in ipairs({
    price(now+1,1),price(base-167*hour-1,1),price(now-.5,1),price(now,0),
    price(now,-1),price(now,2^53),price(now,math.huge),price(now,0/0),
    price(now,1.5),price(now,'1'),price(now,nil),price(good.t+1,5),
    {t=now,value=9,source='Auctionator'},{t=now,low=2,value=9,source='Auctionator'},
    {t=now,low=4,source='Observed'},{t=now,low=1,source='TSM',origin='P'},
    {t=now,low=1,source='TSM',origin='I'},'invalid',
}) do
    assert(H.PeerStore(market,5,{good,bad},now)==0)
end
assert(H.PeerStore(market,5,{[2]=good},now)==0)
assert(H.PeerStore(market,5,{[169]=good},now)==0)
assert(db.peerHistory==nil)

-- Cap each item at seven UTC days, including the current partial hour.
local week={}
for i=0,167 do week[i+1]=price(base-i*hour,2^53-1) end
H.Record(m,5,now,100,200,'TSM')
assert(H.PeerNeedsData(market,5,now))
assert(H.PeerStore(market,5,week,now)==167)
assert(not H.PeerNeedsData(market,5,now))
gaps=H.PeerGaps(market,5,now,90)
assert(#gaps==167 and gaps[1].t==base-167*hour and gaps[167].low==2^53-1)
assert(H.PeerNeedsData(market,5,now+hour) and #H.PeerGaps(market,5,now+hour,7)==166)
assert(#H.PeerGaps(market,5,now+7*H.DAY,90)==0)

-- The item cap spans all markets. A successful update refreshes an item's position.
for id=6,132 do assert(H.PeerStore(market,id,{good},now)==1) end
assert(#db.peerHistory==128)
assert(H.PeerStore(market,6,{price(now,30)},now)==1 and #db.peerHistory==128)
current=other
assert(H.PeerStore(other,6,{good},now)==1 and #db.peerHistory==128)
current=market
assert(#H.PeerGaps(market,5,now,7)==0 and #H.PeerGaps(market,6,now,7)==2)
assert(H.PeerStore(market,7,{price(now+7*H.DAY,3)},now+7*H.DAY)==1)
assert(#db.peerHistory==1 and H.PeerGaps(market,7,now+7*H.DAY,7)[1].low==3)
""")
print('PASS: local provider exports, hourly peer gaps, validation, market isolation, retention and cache limits')
