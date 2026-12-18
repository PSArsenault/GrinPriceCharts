"""Exercise two independent addon installations over a simulated party channel."""
import base64
from pathlib import Path
import zlib


def verify_sharing(runtime):
    root = Path(__file__).resolve().parent / 'GrinPrices'
    messages = []
    elapsed = 0
    peers = {}

    def send(sender, prefix, data, channel):
        assert prefix == 'GrinCharts1' and channel == 'PARTY' and len(data.encode()) <= 254
        messages.append((sender, data))
        return 0

    def peer(name):
        lua = runtime(unpack_returned_tuples=True)
        g = lua.globals()
        g.now = lambda: elapsed
        g.transmit = lambda *args: send(name, *args)
        g.C_EncodingUtil = lua.table(
            CompressString=lambda s: zlib.compress(s.encode()).hex(),
            DecompressString=lambda h: zlib.decompress(bytes.fromhex(h)).decode(),
            EncodeBase64=lambda h: base64.b64encode(bytes.fromhex(h)).decode(),
            DecodeBase64=lambda s: base64.b64decode(s, validate=True).hex(),
        )
        lua.execute("""
            Enum={SendAddonMessageResult={Success=0,AddonMessageThrottle=2}}
            StaticPopupDialogs={}; clock=1900000000; activeMarket='1 /  / Normal / Horde'
            GrinPricesDB={markets={[activeMarket]={}}, extraItems={}}; m=GrinPricesDB.markets[activeMarket]
            H={CurrentMarket=function() return activeMarket end,FinishHistoryImport=function() merges=(merges or 0)+1 end,
               TrackHistoryItem=function(id) assert(type(id)=='number') end,
                CreateSettings=function() end,OpenShareCode=function(s) code=s end}
            function time() return clock end
            GetTime=now; function debugprofilestop() return 0 end
            function date(_,v) return tostring(v) end
            function IsInGroup() return true end; function IsInRaid() return false end
            function InCombatLockdown() return false end; function UnitGUID() return 'groupmember' end
            function GetNumSubgroupMembers() return 1 end
            C_ChatInfo={SendAddonMessage=transmit,RegisterAddonMessagePrefix=function() end,
                AreOutgoingAddonChatMessagesRestricted=function() return restricted end}
            C_Timer={NewTicker=function(_,fn) tick=fn;return {Cancel=function() tick=nil end} end}
            function CreateFrame() return {RegisterEvent=function() end,SetScript=function(_,_,fn) event=fn end} end
            EventRegistry={RegisterCallback=function(_,_,fn) click=fn end}
            function StaticPopup_Show(_,text,_,offer) preview=text; pending=offer end
            function print(s) log=s end
        """)
        for f in ['History.lua','Transfer.lua','Sharing.lua']:
            lua.execute((root / f).read_text(encoding='utf-8'),'GrinPrices',g.H)
        lua.execute("event(nil,'PLAYER_LOGIN')")
        peers[name] = lua
        return lua

    sender = peer('Copper Kettle')
    receiver = peer('Blue Fish')

    def drain():
        while messages:
            name, data = messages.pop(0)
            for lua in peers.values():
                lua.globals().event(None,'CHAT_MSG_ADDON','GrinCharts1',data,'PARTY',name)

    def step(count=1):
        nonlocal elapsed
        for _ in range(count):
            elapsed += .25
            for lua in peers.values():
                tick = lua.globals().tick
                if tick: tick()
            drain()

    sender.execute("""
        for i=1,500 do
            H.Record(m,i,clock-86400,10*i,nil,'Auctionator')
            H.Record(m,i,clock-3600,11*i,nil,'Auctionator')
            H.Record(m,i,clock-1200,12*i,14*i,'TSM')
        end
        H.Record(m,'v:5:-2',clock-400,77,nil,'Observed')
        m[700]={data=(clock-500)..':51::TSM;'..(clock-300)..':92::Auctionator;',
            origins=(clock-500)..'L200I'}
        m[701]={data=(clock-100)..':93::TSM;',origins=(clock-100)..'I'}
        m[702]={data=(clock-100)..':94::;',origins=(clock-100)..'L'}
        m[999]={data=(clock-100)..':7:8:TSM;'}
        assert(H.OriginLabel(H.Points(m[999])[1])=='Origin unknown')
        GrinPricesDB.markets['1 / Elsewhere / PvP / Alliance']={[888]=m[999]}
        H.SharingCommand('share','7')
    """)
    receiver.execute("H.Record(m,5,clock-1200,987,nil,'Auctionator')")
    step(2)
    receiver.execute("""
        local link=assert(log:match('|H(addon:GrinPriceCharts:%x+)|h'))
        click(nil,link); assert(pending and preview:find(activeMarket,1,true) and preview:find('KiB'))
        assert(not m[1] and not merges)
        StaticPopupDialogs.GRINPRICECHARTS_SHARE.OnAccept(nil,pending)
    """)
    drain()
    step(2)
    receiver.execute("H.SharingCommand('sync',''); assert(log:find('Received') and not merges)")
    # A disconnect discards the partial transfer even if delayed packets arrive.
    receiver.execute("event(nil,'PLAYER_LEAVING_WORLD')")
    step(150)
    receiver.execute("assert(not m[1] and not merges)")
    sender.execute("H.SharingCommand('sync','cancel'); H.SharingCommand('share','7')")
    step(1)
    receiver.execute("H.SharingCommand('sync',''); StaticPopupDialogs.GRINPRICECHARTS_SHARE.OnAccept(nil,pending)")
    drain()
    step(160)
    receiver.execute("""
        assert(merges==1 and m[500] and not m[888])
        local points=H.Points(m[5])
        assert(#points==2 and points[2].low==987 and points[2].origin=='L')
        local p=H.Points(m[1])
        assert(#p==2 and p[1].source=='Auctionator' and p[2].source=='TSM' and p[2].origin=='I')
        assert(p[1].t==clock-86400 and p[2].t==clock-1200)
        assert(not m['v:5:-2'] and not m[999] and not m[701] and not m[702])
        assert(#H.Points(m[700])==1 and H.Points(m[700])[1].low==51)
        local header,payload=H.MakeShare(7)
        assert(H.ParseShareHeader(header).items==1) -- Only our own local item 5.
        local localItem=m[5]; m[5]=nil
        assert(not pcall(H.MakeShare,7))
        m[5]=localItem
        local before=m[1].data
        H.ImportShareString(header..'~'..payload); assert(m[1].data==before)
        local info=H.ParseShareHeader(header)
        local changed=false
        H.ImportHistory(payload,info,function()
            if not changed then H.Record(m,1,clock,321,nil,'TSM'); changed=true end
        end)
        local after=H.Points(m[1])
        assert(changed and after[#after].low==321 and after[#after].origin=='L')
        before=m[1].data
        info.first=info.first-1; assert(not pcall(H.ImportHistory,payload,info) and m[1].data==before)
        activeMarket='1 / Other / Normal / Horde'
        assert(not pcall(H.ImportShareString,header..'~'..payload))
        event(nil,'CHAT_MSG_ADDON','GrinCharts1','O 1234 '..header,'PARTY','Other Player')
        H.SharingCommand('sync',''); assert(log:find('No current offer'))
        activeMarket='1 /  / Normal / Horde'
        restricted=true; H.SharingCommand('share','')
    """)
    step(1)
    assert receiver.globals().code.startswith('GPCS1:')
    sender.globals().reshared = receiver.globals().code
    sender.execute("H.ImportShareString(reshared); assert(H.Points(m[1])[1].origin=='L' and H.Points(m[999])[1].origin==nil)")
    print('PASS: party offer, preview, acceptance, packet limits, interruption, provenance, market isolation and share-code fallback')
