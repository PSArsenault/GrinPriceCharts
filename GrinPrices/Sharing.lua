local _, H = ...
local prefix = 'GrinCharts1'
local packetBytes, offerLifetime, idleTimeout = 200, 180, 30
local frame = CreateFrame('Frame')
local listing, sending, receiving, building, ticker, lastOffer
local offers = {}
local registered = false
local function say(text)
    print('|cffffcc55GrinPriceCharts|r  '..text)
end
local function secret(value)
    return issecretvalue and issecretvalue(value)
end
local function token()
    return ('%x%06x'):format(time(),math.random(0,16777215))
end
local function validToken(s)
    return s and #s<=16 and s:match('^%x+$')
end
local function party()
    if not registered or not IsInGroup() or IsInRaid() or InCombatLockdown() then return end
    if C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then return end
    if C_ChatInfo.AreOutgoingAddonChatMessagesRestricted and C_ChatInfo.AreOutgoingAddonChatMessagesRestricted() then return end
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return end
    local members={}
    for i=1,GetNumSubgroupMembers() do
        local guid=UnitGUID('party'..i)
        if secret(guid) or not guid then return end
        members[#members+1]=guid
    end
    if #members==0 then return end
    table.sort(members)
    return table.concat(members,',')
end
local function send(message)
    if #message>254 then return end
    local ok,result,detail=pcall(C_ChatInfo.SendAddonMessage,prefix,message,'PARTY')
    if secret(detail) then return end
    if detail~=nil then result=detail end
    if not ok or secret(result) then return end
    if result==true or result==nil or result==(Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.Success or 0) then
        return true
    end
    local codes=Enum.SendAddonMessageResult
    if codes and (result==codes.AddonMessageThrottle or result==codes.ChannelThrottle) then
        return false,'throttle'
    end
end
local function copyCode(header,body)
    H.CreateSettings()
    H.OpenShareCode(header..'~'..body)
end
local function clear()
    listing,sending,receiving,building,lastOffer=nil,nil,nil,nil,nil
    offers={}
    if ticker then ticker:Cancel(); ticker=nil end
end
local function cancelled()
    if receiving or sending or building then say('Transfer stopped. You can make a fresh offer.') end
    clear()
end
local function checkContext(state)
    return state and state.party==party() and state.market==H.CurrentMarket()
end
local function timeSlice()
    local start=debugprofilestop()
    return function()
        if debugprofilestop()-start>=5 then
            coroutine.yield()
            start=debugprofilestop()
        end
    end
end
local function tick()
    local now=GetTime()
    if building then
        local job=building
        local ok,header,body=coroutine.resume(job.work)
        if not ok then
            building=nil
            say(tostring(header)..' Try a shorter range with /gpc share 1.')
        elseif coroutine.status(job.work)=='dead' then
            building=nil
            if job.market~=H.CurrentMarket() then say('Market changed. Make a fresh offer.'); return end
            if job.code or not job.party or not checkContext(job) then
                if not job.code then say('Party sharing is unavailable here. Copy this code to share manually.') end
                copyCode(header,body)
            else
                local id=token()
                if send('O '..id..' '..header) then
                    listing={id=id,body=body,untilTime=now+offerLifetime,party=job.party,market=job.market}
                    say('Offer sent. Your party has three minutes to preview and accept.')
                else
                    say('WoW could not send the offer. Copy this code to share manually.')
                    copyCode(header,body)
                end
            end
        end
    end
    if listing and not sending and (now>listing.untilTime or not checkContext(listing)) then listing=nil end
    if sending then
        if not checkContext(listing) or now>sending.deadline then cancelled(); return end
        if sending.retryAt and now<sending.retryAt then return end
        local pos=(sending.seq-1)*packetBytes+1
        local piece=listing.body:sub(pos,pos+packetBytes-1)
        local ok,reason=send(('D %s %s %d %s'):format(listing.id,sending.nonce,sending.seq,piece))
        if ok then
            sending.seq=sending.seq+1
            sending.deadline=now+idleTimeout
            if pos+#piece>#listing.body then
                say('Finished sending market history.')
                sending=nil
            end
        elseif reason=='throttle' then sending.retryAt=now+2
        else cancelled(); return end
    end
    if receiving then
        if not checkContext(receiving.offer) or (not receiving.work and now>receiving.deadline) then cancelled(); return end
        if receiving.work then
            local ok,result=coroutine.resume(receiving.work)
            if not ok or coroutine.status(receiving.work)=='dead' then
                offers[receiving.offer.id]=nil
                receiving=nil
                say(ok and result or 'Unable to merge this offer. '..tostring(result))
            end
        end
    end
    for id,offer in pairs(offers) do
        if now>offer.untilTime or not checkContext(offer) then offers[id]=nil end
    end
    if not (building or sending or receiving or listing or next(offers)) and ticker then ticker:Cancel(); ticker=nil end
end
local function startTimer()
    if not ticker then ticker=C_Timer.NewTicker(.25,tick) end
end
local function accept(offer)
    if not offer or offers[offer.id]~=offer or GetTime()>offer.untilTime or not checkContext(offer) then
        say('This offer expired or your party or market changed. Ask for another offer.')
        return
    end
    if receiving or sending or building then say('A history transfer is already active.'); return end
    local nonce=token()
    if not send('R '..offer.id..' '..nonce) then say('Request failed. Ask the sender for a share code.'); return end
    receiving={offer=offer,nonce=nonce,seq=1,bytes=0,parts={},deadline=GetTime()+idleTimeout}
    say('Receiving history from '..offer.sender..'. Use /gpc sync for progress.')
    startTimer()
end
StaticPopupDialogs['GRINPRICECHARTS_SHARE']={
    text='%s',button1='Import history',button2=CANCEL or 'Cancel',
    OnAccept=function(_,offer) accept(offer) end,
    timeout=0,whileDead=true,hideOnEscape=true,preferredIndex=3,
}
local function preview(id)
    local offer=offers[id]
    if not offer or GetTime()>offer.untilTime or not checkContext(offer) then
        say('No current offer. Ask a party member to type /gpc share.')
        return
    end
    local minutes=math.max(1,math.ceil(offer.meta.size/(packetBytes*4*60)))
    StaticPopup_Show('GRINPRICECHARTS_SHARE',offer.sender..' offers price history.\n\n'..
        H.DescribeShare(offer.meta)..'\nAbout '..minutes..' min in party.\n\nMerge these observations with your history?',nil,offer)
end
local function onLink(link)
    if secret(link) or type(link)~='string' then return end
    local id=link:match('^addon:GrinPriceCharts:(%x+)$')
    if id then preview(id) end
end
local function handleMessage(message,sender)
    if #message>254 or #sender>128 or sender:find('[%c|]') then return end
    local kind,id,rest=message:match('^(%u) (%x+) (.+)$')
    if not validToken(id) then return end
    if kind=='D' then
        local rx=receiving
        if not rx or rx.work or rx.offer.sender~=sender or rx.offer.id~=id then return end
        local nonce,seq,piece=rest:match('^(%x+) (%d+) (.+)$')
        if nonce~=rx.nonce then return end
        seq=tonumber(seq)
        if seq<rx.seq then return end
        local remaining=rx.offer.meta.size-rx.bytes
        if seq~=rx.seq or #piece~=math.min(remaining,packetBytes) or not checkContext(rx.offer) then cancelled(); return end
        rx.parts[seq]=piece
        rx.bytes=rx.bytes+#piece
        rx.seq=seq+1
        rx.deadline=GetTime()+idleTimeout
        if rx.bytes==rx.offer.meta.size then
            local body=table.concat(rx.parts)
            rx.parts=nil
            rx.work=coroutine.create(function() return H.ImportHistory(body,rx.offer.meta,timeSlice()) end)
        end
    elseif kind=='R' then
        if not listing or listing.id~=id or not validToken(rest) or GetTime()>listing.untilTime or not checkContext(listing) then return end
        if sending then
            if sending.nonce~=rest and (not sending.busyAt or GetTime()-sending.busyAt>=3) then
                sending.busyAt=GetTime()
                send('B '..id..' '..rest)
            end
            return
        end
        sending={nonce=rest,seq=1,sender=sender,deadline=GetTime()+idleTimeout}
    elseif kind=='B' then
        if receiving and receiving.offer.id==id and receiving.offer.sender==sender and receiving.nonce==rest then
            receiving=nil
            say('The sender is helping another player. Preview the offer again in a moment.')
        end
    elseif kind=='X' then
        if sending and listing.id==id and sending.nonce==rest and sending.sender==sender then sending=nil end
        if receiving and receiving.offer.id==id and receiving.offer.sender==sender and receiving.nonce==rest then cancelled() end
    elseif kind=='O' then
        if (listing and listing.id==id) or offers[id] then return end
        local meta=H.ParseShareHeader(rest)
        if not meta or meta.market~=H.CurrentMarket() then return end
        local group=party()
        if not group then return end
        for key,offer in pairs(offers) do
            if offer.sender==sender then
                if GetTime()-offer.at<10 then return end
                offers[key]=nil
            end
        end
        local now=GetTime()
        offers[id]={id=id,sender=sender,meta=meta,market=meta.market,party=group,at=now,untilTime=now+offerLifetime}
        lastOffer=id
        say(sender..' shared market history. |Haddon:GrinPriceCharts:'..id..'|h|cff66ccff[Preview history]|r|h')
        startTimer()
    end
end
frame:RegisterEvent('PLAYER_LOGIN')
frame:RegisterEvent('CHAT_MSG_ADDON')
frame:RegisterEvent('GROUP_ROSTER_UPDATE')
frame:RegisterEvent('PLAYER_LEAVING_WORLD')
frame:RegisterEvent('PLAYER_REGEN_DISABLED')
frame:SetScript('OnEvent',function(_,event,channelPrefix,message,channel,sender)
    if event=='PLAYER_LOGIN' then
        if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix and C_ChatInfo.SendAddonMessage then
            C_ChatInfo.RegisterAddonMessagePrefix(prefix)
            registered=not C_ChatInfo.IsAddonMessagePrefixRegistered or C_ChatInfo.IsAddonMessagePrefixRegistered(prefix)
        end
        if EventRegistry then
            EventRegistry:RegisterCallback('SetItemRef',function(_,link) onLink(link) end,frame)
        elseif hooksecurefunc and SetItemRef then
            hooksecurefunc('SetItemRef',onLink)
        end
    elseif event=='CHAT_MSG_ADDON' then
        if secret(channelPrefix) or secret(message) or secret(channel) or secret(sender) then return end
        if channelPrefix==prefix and channel=='PARTY' and type(message)=='string' and type(sender)=='string' then
            handleMessage(message,sender)
        end
    elseif event=='GROUP_ROSTER_UPDATE' then
        if (listing and not checkContext(listing)) or (receiving and not checkContext(receiving.offer)) then cancelled() end
    else
        cancelled()
    end
end)
function H.SharingCommand(command,args)
    if command=='sync' then
        if args=='cancel' then
            if receiving and checkContext(receiving.offer) then send('X '..receiving.offer.id..' '..receiving.nonce) end
            if sending and checkContext(listing) then send('X '..listing.id..' '..sending.nonce) end
            clear()
            say('Sharing cancelled.')
        elseif receiving then
            say(('Received %d%%. Use /gpc sync cancel to stop.'):format(math.floor(100*receiving.bytes/receiving.offer.meta.size)))
        elseif sending then
            say(('Sending %d%%. Use /gpc sync cancel to stop.'):format(math.floor(100*(sending.seq-1)*packetBytes/#listing.body)))
        else
            preview(lastOffer)
        end
        return
    end
    local code=args=='code' or args:match('^code%s')~=nil
    local duration=code and args:sub(5):match('^%s*(.-)%s*$') or args
    local days=duration=='' and 7 or tonumber(duration)
    if not days or days<1 or days>90 or days~=math.floor(days) then say('Use /gpc share [1-90] or /gpc share code [1-90].'); return end
    if sending or receiving or building then say('A history transfer is already active. Use /gpc sync cancel to stop.'); return end
    if InCombatLockdown() then say('Wait until combat ends before sharing history.'); return end
    listing=nil
    building={party=party(),market=H.CurrentMarket(),code=code,work=coroutine.create(function()
        return H.MakeShare(days,timeSlice())
    end)}
    say('Preparing a market history offer…')
    startTimer()
end
