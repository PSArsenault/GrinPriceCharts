local _,H=...
-- Only discovery uses social channels. Item IDs and prices travel by private
-- addon message, after the other side answers on the same authorized route.
local prefix='GrinPeers1'
local packetBytes,maxPackets=190,44
local frame=CreateFrame('Frame')
local registered,ticker,query,offer,contacts
local nextQuery,nextOffer,nextSend,cursor=0,0,0,0
local asked={}
local generation={GUILD=0,PARTY=0}
local function secret(v)
    return issecretvalue and issecretvalue(v)
end
local function plain(v)
    if not secret(v) then return v end
end
local function blocked(fn)
    if not fn then return false end
    local value=fn()
    return secret(value) or value
end
local function currentMarket()
    if not registered or not H.PeerOption('enabled') or blocked(InCombatLockdown)
        or blocked(InChatMessagingLockdown) or blocked(C_ChatInfo.InChatMessagingLockdown)
        or blocked(C_ChatInfo.AreOutgoingAddonChatMessagesRestricted) then return end
    local market=H.CurrentMarket()
    if not secret(market) and type(market)=='string' and #market<=180 and not market:find('[%c|]') then
        return market
    end
end

local function clean(s)
    if not secret(s) and type(s)=='string' and #s>0 and #s<=128 and not s:find('[%c|#]') then return s end
end
local function isSelf(sender)
    -- Forever can return the surname separately. Ignore our own guild or
    -- party echo whether its sender is qualified with a realm or not.
    local first,last=(UnitNameUnmodified or UnitName)('player')
    if not clean(first) or secret(last) then return true end
    local name=sender:match('^[^%-]+')
    if name==first then return true end
    local separators=Constants and Constants.CharacterNameSeparatorConsts
    local space=separators and plain(separators.CHARACTERNAME_SURNAME_SEPARATOR) or ' '
    return clean(last) and name==first..space..last
end
local function rule(s)
    if not clean(s) then return end
    local key=s:upper():gsub('[%s%-]','')
    key=key:match('^CAMWOW[A-Z]+%d+REALM%d+(%a+)$') or key
    if key=='PVE' then return 'NORMAL' end
    if key=='NORMAL' or key=='PVP' or key=='RP' or key=='RPPVP' or key=='HARDCORE' then return key end
end
-- Forever names can include a surname, and the local realm can be empty.
-- Only remove a realm suffix when it identifies our market.
local function localName(name,realm,ruleset)
    if not clean(name) or name:find('^%s') or name:find('%s$') then return end
    local base,suffix=name:match('^([^%-]+)%-(.+)$')
    if not suffix then return name end
    local normalized=GetNormalizedRealmName and clean(GetNormalizedRealmName())
    if suffix==normalized or suffix==realm or suffix==realm:gsub('%s','') or (realm=='' and ruleset and rule(suffix)==ruleset) then
        return base
    end
end
local function matchesAccount(info,realm,ruleset,faction)
    if not WOW_PROJECT_ID or plain(info.isOnline)~=true or plain(info.wowProjectID)~=WOW_PROJECT_ID
        or secret(info.clientProgram) or (info.clientProgram and info.clientProgram~='WoW')
        or plain(info.isInCurrentRegion)~=true or plain(info.factionName)~=faction then return false end
    local presence=clean(info.richPresence)
    local status=presence and rule(presence:match('^Forever %-%s*(.-)%s+%-'))
    local name,display=rule(info.realmName),rule(info.realmDisplayName)
    if not (status or name or display) or (status and status~=ruleset) or (name and name~=ruleset)
        or (display and display~=ruleset) then return false end
    return realm=='' or clean(info.realmName)==realm or clean(info.realmDisplayName)==realm
end
local function count(n,limit)
    return not secret(n) and type(n)=='number' and math.min(n,limit) or 0
end
local function friends(market)
    if contacts and contacts.market==market and GetTime()<contacts.expires then return contacts end
    local realm,label,faction=market:match('^%d+ / (.-) / (.-) / (.+)$')
    local ruleset=rule(label)
    local list={market=market,realm=realm,ruleset=ruleset,expires=GetTime()+30,names={},online={}}
    contacts=list
    if not realm or not ruleset then return list end
    local function add(name)
        name=localName(name,realm,ruleset)
        if name and not list.online[name] then
            list.online[name]=true
            list.names[#list.names+1]=name
        end
    end
    local wow,bn=C_FriendList,C_BattleNet
    if wow and wow.GetNumFriends and wow.GetFriendInfoByIndex then
        for i=1,count(wow.GetNumFriends(),500) do
            local info=plain(wow.GetFriendInfoByIndex(i))
            if info and plain(info.connected)==true then add(info.name) end
        end
    end
    if BNGetNumFriends and bn and bn.GetFriendNumGameAccounts and bn.GetFriendGameAccountInfo then
        for i=1,count(BNGetNumFriends(),1000) do
            for j=1,count(bn.GetFriendNumGameAccounts(i),10) do
                local info=plain(bn.GetFriendGameAccountInfo(i,j))
                if info and matchesAccount(info,realm,ruleset,faction) then add(info.characterName) end
            end
        end
    end
    return list
end
local function friend(name,market)
    local list=friends(market)
    if list.realm then return localName(name,list.realm,list.ruleset) end
end
local function allowed(route,market,name)
    if route=='GUILD' then
        return H.PeerOption('guild') and IsInGuild and plain(IsInGuild())==true
    elseif route=='PARTY' then
        return H.PeerOption('party') and plain(IsInGroup())==true and plain(IsInRaid())==false
            and LE_PARTY_CATEGORY_INSTANCE and plain(IsInGroup(LE_PARTY_CATEGORY_INSTANCE))==false
    elseif route=='WHISPER' and H.PeerOption('friends') then
        local key=friend(name,market)
        return key and friends(market).online[key]
    end
end
local function active(peer,market)
    return peer.generation==generation[peer.route] and allowed(peer.route,market,peer.name)
end
-- At most one packet per tick across discovery, requests and responses.
-- A server throttle pauses this prefix. Other failures abandon the packet.
local function send(message,route,target)
    if #message>240 then return false end
    local ok,result,detail=pcall(C_ChatInfo.SendAddonMessage,prefix,message,route,target)
    if not ok or secret(result) or secret(detail) then return false end
    if detail~=nil then result=detail end
    local codes=Enum and Enum.SendAddonMessageResult
    if result==nil or result==true or result==(codes and codes.Success or 0) then return true end
    if codes and (result==codes.AddonMessageThrottle or result==codes.ChannelThrottle) then
        nextSend=GetTime()+2
        return nil
    end
    return false
end

-- Adler-32 detects damaged batches. Trust comes from the sender and route,
-- never from a checksum or from a claim embedded in a price row.
local function checksum(batch,body)
    local s=batch.nonce..' '..batch.id..' '..batch.market..'\n'..body
    local a,b=1,0
    for i=1,#s do
        a=(a+s:byte(i))%65521
        b=(b+a)%65521
    end
    return ('%04x%04x'):format(b,a)
end
local function price(n)
    return n and ('%.0f'):format(n) or ''
end
local function encode(points)
    local rows={}
    for i,p in ipairs(points) do
        rows[i]=('%d:%s:%s:%s;'):format(p.t,price(p.low),price(p.value),p.source=='TSM' and 'T' or 'A')
    end
    return table.concat(rows)
end
local function decode(body)
    local points,pos={},1
    while pos<=#body do
        local stop=body:find(';',pos,true)
        if not stop or stop-pos>46 or #points>=168 then return end
        local t,low,value,src=body:sub(pos,stop-1):match('^(%d+):(%d*):(%d*):([AT])$')
        if not t or #t>10 or #low>16 or #value>16 then return end
        points[#points+1]={t=tonumber(t),low=tonumber(low),value=tonumber(value),
            source=src=='T' and 'TSM' or 'Auctionator'}
        pos=stop+1
    end
    return points
end
local function receive(q,peer,rest)
    if not peer.requested or peer.done or not active(peer,q.market) then return end
    local id,seq,total,sum,piece=rest:match('^(%d+) (%d+) (%d+) (%x+) ([%d:AT;]+)$')
    if not id or tonumber(id)~=q.id or #sum~=8 then return end
    seq,total=tonumber(seq),tonumber(total)
    if seq<peer.seq then return end
    if seq~=peer.seq or total<seq or total>maxPackets or #piece>packetBytes or (seq<total and #piece~=packetBytes)
        or (peer.sum and (sum~=peer.sum or total~=peer.total)) then peer.done=true; return end
    peer.total,peer.sum,peer.seq=total,sum,seq+1
    peer.parts[seq]=piece
    if seq<total then return end
    peer.done=true
    local body=table.concat(peer.parts)
    if checksum(q,body)~=sum then return end
    local rows=decode(body)
    if rows and H.PeerStore(q.market,q.id,rows,time())>0 then H.PeerUpdated(q.id) end
end

local function stop()
    if ticker then ticker:Cancel(); ticker=nil end
end
local function cancel()
    stop()
    query,offer,contacts=nil,nil,nil
end
function H.ResetPeerSync()
    cancel()
    asked={}
end
local function startQuery(q,now)
    q.routes,q.probed,q.peers,q.count={},{},{},0
    q.nonce=('%x%06x'):format(time(),math.random(0,16777215))
    q.expires=now+35
    for _,route in ipairs({'GUILD','PARTY'}) do
        if allowed(route,q.market) then q.routes[#q.routes+1]={route=route} end
    end
    if H.PeerOption('friends') then
        local names=friends(q.market).names
        for _=1,math.min(#names,3) do
            cursor=cursor%#names+1
            q.routes[#q.routes+1]={route='WHISPER',name=names[cursor]}
        end
    end
    if #q.routes==0 then query=nil; return end
    nextQuery=now+15
    for key,untilTime in pairs(asked) do if untilTime<now then asked[key]=nil end end
    asked[q.id]=now+300
end
local function pollQuery(q)
    for _,peer in pairs(q.peers) do
        if not peer.requested and not peer.done then
            if not active(peer,q.market) then peer.done=true; return end
            local result=send('Q '..q.nonce..' '..q.id,'WHISPER',peer.name)
            if result==true then peer.requested=true elseif result==false then peer.done=true end
            return true
        end
    end
    local probe=q.routes[1]
    if not probe or q.count>=2 then return end
    local route,name=probe.route,probe.name
    if not allowed(route,q.market,name) then table.remove(q.routes,1); return end
    local result=send('H '..q.nonce..' '..q.market,route,name)
    if result~=nil then table.remove(q.routes,1) end
    if result then q.probed[name or route]=generation[route] or true end
    return true
end
local function pollOffer(o)
    if not o.ready then
        local sent=send('A '..o.nonce..' '..o.market,o.route,o.route=='WHISPER' and o.name or nil)
        if sent==false then offer=nil else o.ready=sent end
    elseif o.body then
        local pos=(o.seq-1)*packetBytes+1
        local piece=o.body:sub(pos,pos+packetBytes-1)
        local sent=send(('D %s %d %d %d %s %s'):format(o.nonce,o.id,o.seq,o.total,o.sum,piece),'WHISPER',o.name)
        if sent then o.seq=o.seq+1 end
        if sent==false or o.seq>o.total then offer=nil end
    end
end
local function tick()
    local now,market=GetTime(),currentMarket()
    if not market then cancel(); return end
    if query and (query.market~=market or now>query.expires or
        (H.PeerItemVisible and not H.PeerItemVisible(query.id))) then query=nil end
    if offer and (offer.market~=market or now>offer.expires or not active(offer,market)) then offer=nil end
    if not query and not offer then stop(); return end
    if now<nextSend then return end
    if query and now>=query.start then
        if not query.nonce then startQuery(query,now) end
        if query and pollQuery(query) then return end
    end
    if offer and now>=offer.start then pollOffer(offer) end
end
local function run()
    if not ticker then ticker=C_Timer.NewTicker(.35,tick) end
end
function H.RequestPeerSync(id)
    if secret(id) or type(id)~='number' or id<1 or id>2147483647 or id~=math.floor(id) then return end
    local market=currentMarket()
    if not market then return end
    local now=GetTime()
    if now<(asked[id] or 0) or not H.PeerNeedsData(market,id,time()) then return end
    -- Keep just the latest selection during the discovery cooldown.
    local start=math.max(nextQuery,now+.6)
    query={id=id,market=market,start=start,expires=start+5}
    run()
end
local function acknowledge(q,route,sender)
    if q.count>=2 or q.peers[sender] or not allowed(route,q.market,sender) then return end
    if route=='WHISPER' then
        if not q.probed[friend(sender,q.market)] then return end
    elseif q.probed[route]~=generation[route] then return end
    q.count=q.count+1
    q.peers[sender]={name=sender,route=route,generation=generation[route],parts={},seq=1}
end
local function handle(market,message,route,sender)
    local kind,nonce,rest=message:match('^([HAQD]) (%x+) (.+)$')
    if not nonce or #nonce>16 then return end
    local now=GetTime()
    local q,o=query,offer
    if kind=='H' then
        if rest~=market or o or now<nextOffer or not allowed(route,market,sender) then return end
        nextOffer=now+10
        offer={nonce=nonce,name=sender,route=route,generation=generation[route],market=market,
            start=now+.3+math.random()*2,expires=now+8,others={}}
        run()
    elseif kind=='A' and rest==market then
        -- Let two other responders satisfy a busy guild/party discovery.
        if o and not o.ready and o.route==route and route~='WHISPER' and o.nonce==nonce then
            if next(o.others) and not o.others[sender] then offer=nil else o.others[sender]=true end
        end
        if q and q.nonce==nonce and q.market==market and now<=q.expires then acknowledge(q,route,sender) end
    elseif kind=='Q' and route=='WHISPER' then
        if not o or not o.ready or o.body or o.name~=sender or o.nonce~=nonce or o.market~=market
            or now>o.expires or not active(o,market) or not rest:match('^[1-9]%d*$') then return end
        local id=tonumber(rest)
        if id>2147483647 then return end
        o.id=id
        o.body=encode(H.PeerOffer(market,id,time()))
        o.total=math.ceil(#o.body/packetBytes)
        if o.total==0 or o.total>maxPackets then offer=nil; return end
        o.sum,o.seq,o.expires=checksum(o,o.body),1,now+25
        nextOffer=now+30
    elseif kind=='D' and route=='WHISPER' and q and q.nonce==nonce and q.market==market and now<=q.expires then
        local peer=q.peers[sender]
        if peer then receive(q,peer,rest) end
    end
end
for _,event in ipairs({'PLAYER_LOGIN','CHAT_MSG_ADDON','PLAYER_LEAVING_WORLD','PLAYER_REGEN_DISABLED',
    'PLAYER_GUILD_UPDATE','GUILD_ROSTER_UPDATE','GROUP_ROSTER_UPDATE','FRIENDLIST_UPDATE',
    'BN_FRIEND_INFO_CHANGED','BN_FRIEND_ACCOUNT_ONLINE','BN_FRIEND_ACCOUNT_OFFLINE','BN_FRIEND_LIST_SIZE_CHANGED'}) do
    if not C_EventUtils or not C_EventUtils.IsEventValid or C_EventUtils.IsEventValid(event) then
        frame:RegisterEvent(event)
    end
end
frame:SetScript('OnEvent',function(_,event,tag,message,route,sender)
    if event=='PLAYER_LOGIN' then
        if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix and C_ChatInfo.SendAddonMessage then
            C_ChatInfo.RegisterAddonMessagePrefix(prefix)
            registered=not C_ChatInfo.IsAddonMessagePrefixRegistered or C_ChatInfo.IsAddonMessagePrefixRegistered(prefix)
        end
    elseif event=='CHAT_MSG_ADDON' then
        if secret(tag) or tag~=prefix or secret(message) or type(message)~='string' or #message>240
            or secret(route) or not clean(sender) or sender:find('^%s') or sender:find('%s$') then return end
        local market=currentMarket()
        if not market then return end
        if isSelf(sender) then return end
        handle(market,message,route,sender)
    elseif event=='PLAYER_LEAVING_WORLD' or event=='PLAYER_REGEN_DISABLED' then
        cancel()
    elseif event=='GROUP_ROSTER_UPDATE' then
        generation.PARTY=generation.PARTY+1
    elseif event=='GUILD_ROSTER_UPDATE' or event=='PLAYER_GUILD_UPDATE' then
        generation.GUILD=generation.GUILD+1
    else
        contacts=nil
    end
end)
