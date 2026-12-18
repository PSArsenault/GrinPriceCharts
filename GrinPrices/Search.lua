local _,H=...
local visibleRows,matchLimit=5,100

function H.ItemQuery(text)
    text=text:match('^%s*(.-)%s*$')
    text=text:match('^%[(.+)%]$') or text
    return (text:match('^%s*(.-)%s*$'):gsub('%s+',' '))
end

-- Search the bundled string in place. Append discoveries to small blocks so
-- learning a single name never copies the full index or rebuilds it on typing.
local blocks,original={H.EnglishItemIndex},{}
function H.IndexDiscovery(id,name)
    if original[id] then return end
    original[id]=name
    local last=#blocks
    if last==1 or #blocks[last]>=4096 then last=last+1; blocks[last]='\n' end
    blocks[last]=blocks[last]..(strlower or string.lower)(name)..'\t'..math.floor(id)..'\n'
end

local function addMatches(out,name,ids)
    local title=name:gsub('(%S+)',function(word)
        if word=='of' or word=='the' or word=='and' then return word end
        return word:sub(1,1):upper()..word:sub(2)
    end)
    for id in ids:gmatch('%d+') do
        if #out==matchLimit then out.more=true; return end
        local number=tonumber(id)
        out[#out+1]={id=number,name=original[number] or title}
    end
end
function H.SearchItemNames(text)
    local wanted=(strlower or string.lower)(H.ItemQuery(text))
    local out={}
    if wanted=='' or #wanted>150 or wanted:find('|',1,true) then return out end
    local ids=H.EnglishItemIDs(wanted)
    if ids then addMatches(out,wanted,ids) end
    if #blocks>1 then
        local key='\n'..wanted..'\t'
        for i=2,#blocks do
            local block,pos=blocks[i],1
            while true do
                local _,stop=block:find(key,pos,true)
                if not stop then break end
                pos=block:find('\n',stop+1,true)
                addMatches(out,wanted,block:sub(stop+1,pos-1))
                if out.more then return out end
            end
        end
    end
    if #out>0 then return out end
    if GrinPricesDB.smartSearch==false or #wanted<2 or wanted:match('^%d+$') then return out end
    local words={}
    for word in wanted:gmatch('%S+') do words[#words+1]=word end
    local index,first=blocks[1],words[1]
    for i=2,#words do words[i]=' '..words[i] end
    -- Bound each group independently so common leading prefixes can't hide
    -- later words. Check only the name portion of each newline-delimited row.
    local leading,later,spacedLeading,spacing,inside,seen={},{},{},{},{},{}
    local compact=wanted:gsub(' ','')
    -- The first two letters can be adjacent or separated by a space. Only
    -- check those candidates, starting at a word boundary, in the same row.
    local function matchesSpacing(hit,stop)
        local previous=index:byte(hit-1)
        if previous~=10 and previous~=32 then return false end
        for i=3,#compact do
            stop=stop+1
            if index:byte(stop)==32 then stop=stop+1 end
            if index:byte(stop)~=compact:byte(i) then return false end
        end
        -- A solid prefix without any spaces was already handled above.
        return #words>1 or stop-hit+1>#compact
    end
    local function rank(tail,group,hit)
        if group==inside then return group end
        if group==spacing then return index:byte(hit-1)==10 and spacedLeading or spacing end
        local cursor=1
        for i=2,#words do
            local _,last=tail:find(words[i],cursor,true)
            if not last then return end
            cursor=last+1
        end
        if cursor>#tail or tail:sub(cursor,cursor)==' ' then return out end
        return group
    end
    local function scan(needle,group)
        local pos=1
        while true do
            local hit,stop=index:find(needle,pos,true)
            if not hit then break end
            if group==spacing and not matchesSpacing(hit,stop) then
                pos=hit+1 -- A later word on the same line can still match.
            else
                pos=index:find('\n',stop+1,true)
                local tab=index:find('\t',stop+1,true)
                if tab and tab<pos and not seen[tab] then
                    local bucket=rank(index:sub(stop+1,tab-1),group,hit)
                    if bucket then
                        seen[tab]=true
                        local start=hit
                        while start>1 and index:byte(start)~=10 do start=start-1 end
                        addMatches(bucket,index:sub(start+1,tab-1),index:sub(tab+1,pos-1))
                        if bucket.more then out.more=true; break end
                    end
                end
            end
        end
    end
    local startWord,laterWord='\n'..first,' '..first
    local joined,split=compact:sub(1,2),compact:sub(1,1)..' '..compact:sub(2,2)
    for i=1,#blocks do
        if i>1 then index,seen=blocks[i],{} end
        scan(startWord,leading)
        scan(laterWord,later)
        -- Keep literal words ahead of spacing variants and compounds.
        if #compact>2 or #words>1 then scan(joined,spacing) end
        scan(split,spacing)
        if #words==1 and #first>=4 then scan(first,inside) end
    end
    for _,group in ipairs({leading,later,spacedLeading,spacing,inside}) do
        for _,item in ipairs(group) do out[#out+1]=item end
    end
    return out
end

function H.CreateItemSearch(parent,submit,pick,cancel)
    local bar=CreateFrame('Frame',nil,parent)
    bar:SetPoint('TOPLEFT',17,-46); bar:SetPoint('TOPRIGHT',-12,-46); bar:SetHeight(24)
    local smart=CreateFrame('CheckButton',nil,bar,'UICheckButtonTemplate')
    smart:SetSize(26,26); smart:SetPoint('RIGHT',-94,0); smart:SetHitRectInsets(0,-92,0,0)
    local caption=smart:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
    caption:SetPoint('LEFT',smart,'RIGHT',2,0); caption:SetText('Smart search')
    local go=CreateFrame('Button',nil,bar,'UIPanelButtonTemplate')
    go:SetSize(72,23); go:SetPoint('RIGHT',smart,'LEFT',-6,0); go:SetText('Search')
    local edit=CreateFrame('EditBox',nil,bar,'InputBoxTemplate')
    edit:SetPoint('LEFT'); edit:SetPoint('RIGHT',go,'LEFT',-10,0); edit:SetHeight(24)
    edit:SetAutoFocus(false); edit:SetMaxLetters(256); edit:SetAltArrowKeyMode(false)
    local hint=edit:CreateFontString(nil,'OVERLAY','GameFontDisableSmall')
    hint:SetPoint('LEFT',4,0); hint:SetPoint('RIGHT',-3,0); hint:SetJustifyH('LEFT'); hint:SetWordWrap(false)
    local menu=CreateFrame('Frame',nil,bar,'BackdropTemplate')
    menu:SetPoint('TOPLEFT',edit,'BOTTOMLEFT',-5,-2); menu:SetPoint('TOPRIGHT',go,'BOTTOMRIGHT',0,-2)
    menu:SetFrameLevel(bar:GetFrameLevel()+8); menu:EnableMouse(true); menu:Hide()
    menu:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=12})
    menu:SetBackdropColor(.04,.035,.025,.99); menu:SetBackdropBorderColor(.65,.50,.20,1)
    local note=menu:CreateFontString(nil,'OVERLAY','GameFontDisableSmall')
    note:SetPoint('BOTTOMLEFT',10,8); note:SetPoint('BOTTOMRIGHT',-8,8); note:SetJustifyH('LEFT'); note:SetWordWrap(false)
    local rows,matches,current,offset={},{},nil,0
    local function highlight(index)
        current=index
        for i,row in ipairs(rows) do row.glow:SetShown(i==index) end
    end
    local function choose(index)
        local item=matches[index]
        if item then pick(item.id,nil,item.name) end
    end
    for i=1,visibleRows do
        local row=CreateFrame('Button',nil,menu)
        row:SetPoint('TOPLEFT',5,-5-(i-1)*23); row:SetPoint('TOPRIGHT',-5,-5-(i-1)*23); row:SetHeight(23)
        row.glow=row:CreateTexture(nil,'BACKGROUND')
        row.glow:SetAllPoints(); row.glow:SetColorTexture(1,.72,.18,.21)
        row.id=row:CreateFontString(nil,'OVERLAY','GameFontDisableSmall')
        row.id:SetPoint('RIGHT',-6,0)
        row.title=row:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
        row.title:SetPoint('LEFT',6,0); row.title:SetPoint('RIGHT',row.id,'LEFT',-10,0)
        row.title:SetWordWrap(false); row.title:SetJustifyH('LEFT')
        -- A row appearing under the cursor must not count as a keyboard selection.
        local hover=row:CreateTexture(nil,'HIGHLIGHT')
        hover:SetAllPoints(); hover:SetColorTexture(1,.85,.5,.12)
        row:SetScript('OnClick',function() choose(offset+i) end)
        rows[i]=row
    end
    local function render(message)
        for i,row in ipairs(rows) do
            local item=matches[offset+i]
            row:SetShown(item~=nil)
            if item then row.title:SetText(item.name); row.id:SetText('#'..item.id) end
        end
        if not message and #matches>visibleRows then
            message=('%d–%d of %d%s   Scroll or keep typing.'):format(offset+1,offset+visibleRows,#matches,matches.more and '+' or '')
        end
        note:SetText(message or 'Click a match or use arrows and Enter.')
        menu:SetHeight(32+23*math.min(#matches,visibleRows))
        menu:SetShown(#matches>0 or message~=nil)
    end
    function bar:Results(list,message)
        matches,offset=list,0
        highlight(nil)
        render(message)
    end
    menu:EnableMouseWheel(true)
    menu:SetScript('OnMouseWheel',function(_,delta)
        local nextOffset=math.max(0,math.min(#matches-visibleRows,offset+(delta>0 and -1 or 1)))
        if offset==nextOffset then return end
        offset=nextOffset
        highlight(nil); render()
    end)
    local filling=false
    local function update(list)
        cancel()
        local text=edit:GetText()
        hint:SetShown(text=='')
        go:SetEnabled(text:find('%S')~=nil)
        bar:Results(list or H.SearchItemNames(text))
    end
    function bar:Refresh()
        smart:SetChecked(GrinPricesDB.smartSearch~=false)
        hint:SetText(GrinPricesDB.smartSearch==false and 'Full item name or ID' or 'Item name or ID')
        if self:IsVisible() and edit:HasFocus() then update() end
    end
    function bar:Blur()
        edit:ClearFocus(); menu:Hide()
    end
    function bar:Reset()
        edit:SetText(''); edit:ClearFocus()
        hint:Show(); go:SetEnabled(false); self:Results({})
    end
    function bar:Focus(text,list)
        filling=true
        edit:SetText(text or ''); edit:SetFocus()
        edit:HighlightText(0,0); edit:SetCursorPosition(#edit:GetText())
        filling=false
        update(list)
    end
    function bar:Preview(active)
        if active then menu:Hide()
        elseif edit:HasFocus() and #matches>0 then menu:Show() end
    end
    local function accept()
        if current and menu:IsShown() then choose(offset+current)
        elseif edit:GetText():find('%S') then submit(edit:GetText(),bar) end
    end
    local function step(delta)
        if #matches==0 then return end
        local index=current and (offset+current-1+delta)%#matches+1
            or (delta>0 and offset+1 or (offset==0 and #matches or offset+visibleRows))
        if index<=offset then offset=index-1
        elseif index>offset+visibleRows then offset=index-visibleRows end
        render(); highlight(index-offset)
    end
    go:SetScript('OnClick',accept)
    smart:SetScript('OnClick',function(self) H.SetAppearance('smartSearch',self:GetChecked()) end)
    edit:SetScript('OnEnterPressed',accept)
    edit:SetScript('OnEscapePressed',function() cancel(); bar:Reset() end)
    edit:SetScript('OnTextChanged',function(_,user) if user then update() end end)
    edit:SetScript('OnArrowPressed',function(_,key)
        if key=='UP' or key=='DOWN' then step(key=='UP' and -1 or 1) end
    end)
    edit:SetScript('OnTabPressed',function() step(IsShiftKeyDown() and -1 or 1) end)
    edit:SetScript('OnEditFocusGained',function() if not filling then update() end end)
    edit:SetScript('OnEditFocusLost',function() if not menu:IsMouseOver() then menu:Hide() end end)
    bar:Reset(); bar:Refresh()
    return bar
end
