local _, H = ...
local altered, host, tsmScroll, wasExpanded
local function usable(frame)
    return frame and not frame:IsForbidden()
end
local function shown(frame)
    return usable(frame) and frame:IsShown()
end
local function restore()
    if altered and usable(altered.frame) then
        altered.frame:ClearAllPoints()
        for _, p in ipairs(altered.points) do altered.frame:SetPoint(unpack(p)) end
    end
    altered,host,tsmScroll,wasExpanded=nil,nil,nil,nil
end
H.RestoreDock=restore
local function reserve(target, offset)
    if not usable(target) then return end
    altered={frame=target,points={}}
    for i=1,target:GetNumPoints() do altered.points[i]={target:GetPoint(i)} end
    for _, p in ipairs(altered.points) do
        if p[1]:find('BOTTOM') then target:SetPoint(p[1],p[2],p[3],p[4],p[5]+offset) end
    end
end
local function tsmHost()
    if not (TSM_API and TSM_API.IsUIVisible and TSM_API.IsUIVisible('AUCTION')) then return end
    if shown(tsmScroll) and shown(host) then return host,tsmScroll end
    -- Only inspect normal addon UI objects. Choose the wide, visible auction
    -- results scroll region; never inspect protected data or game memory.
    local best,area
    local function walk(parent,depth)
        if depth>12 or not usable(parent) then return end
        for _, child in ipairs({parent:GetChildren()}) do
            if child~=GrinPricesFrame and shown(child) then
                if child.TSMSetScript and child:IsObjectType('ScrollFrame') and child:GetWidth()>500 and child:GetHeight()>220 then
                    local a=child:GetWidth()*child:GetHeight()
                    if not area or a>area then best,area=child,a end
                end
                walk(child,depth+1)
            end
        end
    end
    walk(UIParent,0)
    local parent=best and best:GetParent()
    if usable(parent) then return parent,best end
end
local function dockAuctionator(panel,pane,ah)
    local area,base
    if not H.Expanded then area,base=H.AuctionatorLayout(pane) end
    if host~=pane or wasExpanded~=H.Expanded or (altered and altered.frame or nil)~=area then
        restore()
        host,wasExpanded=pane,H.Expanded
        if area then reserve(area,138) end
    end
    panel:SetParent(pane)
    panel:SetFrameStrata(pane:GetFrameStrata())
    panel:SetFrameLevel(pane:GetFrameLevel()+10)
    panel:ClearAllPoints()
    if area then
        panel:SetPoint('BOTTOMLEFT',base,'BOTTOMLEFT',0,3)
        panel:SetPoint('BOTTOMRIGHT',base,'BOTTOMRIGHT',16,3)
        panel:SetHeight(130)
    else
        panel:SetPoint('TOPLEFT',ah,'BOTTOMLEFT',4,-34)
        panel:SetPoint('TOPRIGHT',ah,'BOTTOMRIGHT',-18,-34)
        panel:SetHeight(H.Expanded and 280 or 130)
    end
    return true
end
function H.Dock(panel)
    if H.Detached then return true end
    if InCombatLockdown() then return false end
    local target,scroll=tsmHost()
    local ah=AuctionHouseFrame
    local commodity, sellList
    if not target and shown(ah) then
        local pane=H.AuctionatorPane()
        if pane then return dockAuctionator(panel,pane,ah) end
        if shown(ah.CommoditiesBuyFrame) then
            target=ah.CommoditiesBuyFrame; commodity=true
        elseif shown(ah.ItemBuyFrame) then target=ah.ItemBuyFrame
        elseif shown(ah.CommoditiesSellFrame) then
            target=ah.CommoditiesSellFrame; sellList=ah.CommoditiesSellList
        elseif shown(ah.ItemSellFrame) then
            target=ah.ItemSellFrame; sellList=ah.ItemSellList
        end
    end
    if target then
        if host~=target or wasExpanded~=H.Expanded then
            restore(); host=target; tsmScroll=scroll; wasExpanded=H.Expanded
            if H.Expanded then -- no space reservation while the graph sits below the AH
            elseif scroll then reserve(scroll,138)
            elseif sellList then reserve(sellList,138)
            elseif commodity then reserve(target.ItemList,138)
            elseif target.BuyoutFrame then reserve(target.BuyoutFrame,138) end
        end
        panel:SetParent(target); panel:SetFrameStrata(target:GetFrameStrata())
        panel:SetFrameLevel(target:GetFrameLevel()+10)
        panel:ClearAllPoints(); panel:SetPoint('BOTTOMLEFT',target,'BOTTOMLEFT',4,4)
        panel:SetPoint('BOTTOMRIGHT',target,'BOTTOMRIGHT',-18,4); panel:SetHeight(130)
        if sellList then
            panel:ClearAllPoints(); panel:SetPoint('TOPLEFT',sellList,'BOTTOMLEFT',4,-8)
            panel:SetPoint('TOPRIGHT',sellList,'BOTTOMRIGHT',-18,-8)
            panel:SetHeight(130)
        end
        if H.Expanded then
            -- Unfold below the complete AH frame, leaving buy/sell buttons and tabs clear.
            local outer=target
            while usable(outer:GetParent()) and outer:GetParent()~=UIParent do outer=outer:GetParent() end
            panel:ClearAllPoints()
            if sellList then
                panel:SetPoint('TOPLEFT',sellList,'BOTTOMLEFT',4,-34)
                panel:SetPoint('TOPRIGHT',sellList,'BOTTOMRIGHT',-18,-34)
            else
                panel:SetPoint('TOPLEFT',outer,'BOTTOMLEFT',4,-34)
                panel:SetPoint('TOPRIGHT',outer,'BOTTOMRIGHT',-18,-34)
            end
            panel:SetHeight(280)
        end
        return true
    end
    restore()
    return false
end
