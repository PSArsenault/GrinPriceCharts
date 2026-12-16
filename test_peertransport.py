"""Exercise peer sync between isolated addon instances without a game client."""
from pathlib import Path
import sys
import zlib

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / 'test-runtime'))
from lupa.lua54 import LuaRuntime

root = Path(__file__).resolve().parent / 'GrinPrices'
prefix = 'GrinPeers1'


class Network:
    def __init__(self, setup='guild=true'):
        self.clients, self.log, self.clock = {}, [], 0
        self.reader = self.add('Blue Fish', setup)
        self.source = self.add('Copper Kettle', setup)
        self.source.execute("""
            for i=167,0,-1 do
                H.Record(m,12345,clock-3600*i,i+1,777777777,'TSM')
            end
            H.Record(m,12345,clock,54321,nil,'Auctionator')
        """)

    def add(self, name, setup):
        lua = LuaRuntime(unpack_returned_tuples=True)
        self.clients[name] = lua
        g = lua.globals()
        g.name = name
        g.elapsed = lambda: self.clock

        def send(tag, data, route, target):
            assert tag == prefix and len(data.encode()) <= 240
            assert route in ('GUILD', 'PARTY', 'WHISPER')
            assert (route == 'WHISPER') == bool(target)
            if route != 'WHISPER':
                assert data[:2] in ('H ', 'A ') and data.endswith(g.market)
            self.log.append((name, data, route, target))
            return 0

        g.send = send
        lua.execute("""
            market='1 /  / Normal / Horde'; clock=1900000000
            H={CurrentMarket=function() return market end,PeerUpdated=function(id)
                updated=id; updates=(updates or 0)+1 end}
            m={}; GrinPricesDB={markets={[market]=m}}
            opt={enabled=true}; GrinPricesDB.peerOptions=opt
            function time() return clock end
            GetTime=elapsed
            function UnitName() return name:match('^(%S+) (.+)$') end
            function InCombatLockdown() return combat end
            function IsInGuild() return guild end
            function IsInRaid() return false end
            LE_PARTY_CATEGORY_INSTANCE=2
            function IsInGroup(k) if k==2 then return instance==true end return party==true end
            function issecretvalue(v) return v=='SECRET' end
            function CreateFrame() return {RegisterEvent=function() end,SetScript=function(_,_,fn) event=fn end} end
            C_Timer={NewTicker=function(interval,fn)
                assert(interval==.35 and not tick)
                tick=fn; return {Cancel=function() tick=nil end} end}
            Enum={SendAddonMessageResult={Success=0,AddonMessageThrottle=2}}
            C_ChatInfo={RegisterAddonMessagePrefix=function(s) tag=s end,
                AreOutgoingAddonChatMessagesRestricted=function() return blocked end,
                InChatMessagingLockdown=function() return lockdown end,
                SendAddonMessage=function(...)
                   if throttle then throttle=nil; return 2 end
                   return send(...)
                end}
            other=name=='Copper Kettle' and 'Blue Fish' or 'Copper Kettle'
            function account(character)
                return {characterName=character,isOnline=true,wowProjectID=20,clientProgram='WoW',
                    isInCurrentRegion=true,factionName='Horde',richPresence='Forever - PvE - Testing'}
            end
            WOW_PROJECT_ID=20; wow={}; bn={}; scans=0
            function BNGetNumFriends() scans=scans+1; return #bn end
            C_BattleNet={GetFriendNumGameAccounts=function() return 1 end,
                GetFriendGameAccountInfo=function(i) return bn[i] end}
            C_FriendList={GetNumFriends=function() return #wow end,
                GetFriendInfoByIndex=function(i) return wow[i] end}
        """)
        for filename in ('History.lua', 'PeerHistory.lua', 'PeerSync.lua'):
            lua.execute((root / filename).read_text(encoding='utf-8'), 'GrinPrices', g.H)
        lua.execute(setup + "; event(nil,'PLAYER_LOGIN')")
        assert g.tag == prefix
        return lua

    def progress(self, steps=90, deliver=True):
        start = len(self.log)
        for _ in range(steps):
            self.clock += .35
            for lua in self.clients.values():
                tick = lua.globals().tick
                if tick:
                    tick()
            if deliver:
                for name, data, route, target in self.log[start:]:
                    for key, lua in self.clients.items():
                        if not target or key == target:
                            lua.globals().event(None, 'CHAT_MSG_ADDON', prefix, data, route, name)
            start = len(self.log)

    def request(self):
        self.reader.execute("H.RequestPeerSync(12345)")

    def no_update(self):
        self.reader.execute("assert(not updated and not GrinPricesDB.peerHistory)")

    def expect_update(self):
        self.reader.execute("""
            local gaps=H.PeerGaps(market,12345,clock,7)
            assert(updated==12345 and updates==1 and #gaps==168 and not m[12345])
            assert(gaps[168].low==54321 and gaps[168].source=='Auctionator')
            assert(gaps[1].origin=='P' and gaps[1].value==777777777)
            assert(#H.PeerOffer(market,12345,clock)==0)
        """)


for setup in [
    'guild=true',
    'party=true;opt.party=true',
    "wow={{name=other,connected=true},{name='Away',connected=false},{name='Other-Realm',connected=true}}",
    """bn={account(other),account('BadRealm'),account('Offline'),account('Away'),account('Alliance'),
        account('BadRegion'),account('Conflict'),account('Hidden'),account('Unknown'),account('NotWoW')}
        bn[2].richPresence='Forever - PvP - Testing'; bn[3].isOnline=false; bn[4].wowProjectID=5
        bn[5].factionName='Alliance'; bn[6].isInCurrentRegion=false; bn[7].realmName='Hardcore'
        bn[8].characterName='SECRET'; bn[9].richPresence=nil; bn[10].clientProgram='App'""",
]:
    net = Network(setup)
    net.source.execute('throttle=true')
    net.request()
    net.progress()
    net.expect_update()
    assert not any(sender==target for sender,_,_,target in net.log)
    assert all(not target or target in net.clients for _, _, _, target in net.log)
    assert net.reader.globals().scans <= 1
    n = len(net.log)
    net.request()
    net.progress()
    assert len(net.log) == n

# Only one of these rows is eligible, even after reloading the saved tables.
net = Network()
net.source.execute("""
    local t=clock-10800
    m[12345]={data=t..':43::Auctionator;'..(t+3600)..':900::TSM;'..(t+7200)..':99::TSM;',
              origins=t..'L3600I'}
    assert(H.PeerStore(market,12345,{{t=clock,low=123,source='Auctionator'}},clock)==1)
""")
net.request()
net.progress()
net.reader.execute("""
    local rows=H.PeerGaps(market,12345,clock,7)
    assert(#rows==1 and rows[1].source=='Auctionator' and rows[1].low==43)
    assert(#H.PeerOffer(market,12345,clock)==0)
""")

for setup in ['GrinPricesDB.peerOptions=nil;guild=true', 'party=true', 'party=true;opt.party=true;instance=true',
              'blocked=true;guild=true', 'lockdown=true;guild=true', 'combat=true;guild=true',
              'opt.guild=false;guild=true', 'bn={account(other)};opt.friends=false']:
    net = Network(setup)
    net.request()
    net.progress()
    assert not net.log
    net.no_update()

for setup in ['opt.enabled=false', 'opt.guild=false', "market='1 /  / PvP / Horde'", 'combat=true']:
    net = Network()
    net.source.execute(setup)
    net.request()
    net.progress()
    assert len(net.log) == 1 and net.log[0][1].startswith('H ')
    net.no_update()

for change in ["event(nil,'PLAYER_REGEN_DISABLED')", "event(nil,'GUILD_ROSTER_UPDATE')",
               "event(nil,'PLAYER_LEAVING_WORLD')", "opt.enabled=false;H.ResetPeerSync()",
               "market='1 /  / Normal / Alliance'", 'blocked=true']:
    net = Network()
    net.request()
    net.progress(13)
    assert any(data.startswith('D ') for _, data, _, _ in net.log)
    net.reader.execute(change)
    net.progress()
    net.no_update()

for setup, change in [
    ("bn={account(other)}", "bn={};event(nil,'BN_FRIEND_ACCOUNT_OFFLINE')"),
    ("wow={{name=other,connected=true}}", "wow={};event(nil,'FRIENDLIST_UPDATE')"),
    ("party=true;opt.party=true", "event(nil,'GROUP_ROSTER_UPDATE')"),
]:
    net = Network(setup)
    net.request()
    net.progress(13)
    n = len(net.log)
    net.source.execute(change)
    net.progress()
    assert n == len(net.log)
    net.no_update()

for damage in ('checksum', 'wrong-sender', 'order', 'malformed', 'oversize', 'duplicate'):
    net = Network()
    net.request()
    while not any(data.startswith('Q ') for _, data, _, _ in net.log):
        net.progress(1)
        assert net.clock < 10
    net.progress(deliver=False)
    packets = [data for _, data, _, _ in net.log if data.startswith('D ')]
    assert 2 <= len(packets) <= 44
    sender = 'Copper Kettle'
    if damage == 'checksum':
        packets[-1] = packets[-1].replace('54321', '65432')
    elif damage == 'wrong-sender':
        sender = 'Other Person'
    elif damage == 'order':
        packets.reverse()
    elif damage == 'malformed':
        _, nonce, item, *_ = packets[0].split()
        row = '1900000000:2:3:A;'
        crc = zlib.adler32(f'{nonce} {item} {net.reader.globals().market}\n{row}'.encode())
        packets = [f'D {nonce} {item} 1 1 {crc:08x} {row}']
    elif damage == 'oversize':
        packets[0] += '1' * 240
    for packet in packets:
        for _ in range(2):
            net.reader.globals().event(None, 'CHAT_MSG_ADDON', prefix, packet, 'WHISPER', sender)
    if damage == 'duplicate':
        net.expect_update()
    else:
        net.no_update()

net = Network()
net.reader.execute("H.PeerItemVisible=function(id) return false end")
net.request()
net.progress()
assert not net.log
net = Network()
net.request()
net.progress(2)
net.reader.execute('H.RequestPeerSync(124); H.RequestPeerSync(125)')
net.progress(75)
requests=[(n,data.split()[-1]) for n,data,_,_ in net.log if data.startswith('Q ')]
assert ('Blue Fish','124') not in requests and ('Blue Fish','125') in requests, requests
print('PASS: peer discovery, social boundaries, private requests, checksum, interruptions, throttling and no relay')
