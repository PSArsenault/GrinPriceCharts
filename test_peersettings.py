"""Exercise the Price Sharing tab in the offline UI harness from test_ui.py."""


def verify_peer_settings(lua):
    lua.execute("""
    local controls={}
    for _,f in ipairs(frames) do
        if rawget(f,'text') then controls[f.text]=f end
    end
    local function click(title) controls[title].scripts.OnClick() end
    local function box(title)
        local check=controls[title]:GetParent()
        assert(check.kind=='CheckButton')
        return check
    end
    local enabled=box('Share price data')
    local heading=controls['PRICE SHARING  |cffffa65a(Experimental)|r']
    assert(heading and heading:GetParent()==enabled:GetParent())
    assert(not controls.Sync and not controls['Enable automatic peer sync'])
    local edge=0
    for _,name in ipairs({'Collection','Graph','Shortcuts','Price Sharing','Backup'}) do
        local tab=controls[name]
        local _,_,_,left=tab:GetPoint(1)
        assert(left==edge and (name~='Price Sharing' or tab:GetWidth()>=105))
        edge=edge+tab:GetWidth()+1
    end
    assert(edge==420 and controls['Price Sharing']:GetParent():GetWidth()==edge)
    local guild=box('Guild members')
    local friends=box('WoW and Battle.net friends')
    local party=box('Premade party members')
    local page=enabled.parent.parent
    local db=GrinPricesDB
    local changed=H.PeerOptionsChanged
    local changes=0
    H.PeerOptionsChanged=function()
        changes=changes+1
        changed()
    end
    local function toggle(check)
        assert(check.enabled~=false)
        check:SetChecked(not check:GetChecked())
        check.scripts.OnClick(check)
    end
    local function checkDefaults()
        assert(not enabled:GetChecked() and not H.PeerOption('enabled'))
        assert(guild:GetChecked() and friends:GetChecked() and not party:GetChecked())
    end
    click('Price Sharing')
    assert(page:IsShown() and not controls['Price Sharing'].enabled and controls.Backup.enabled)
    assert(page.parent.h==page.h and page.parent.parent.scrollOffset==0)
    checkDefaults()
    local prefs=H.ExportPreferences()
    toggle(guild); toggle(friends); toggle(party)
    assert(not H.PeerOption('enabled') and not H.PeerOption('guild'))
    assert(not H.PeerOption('friends') and H.PeerOption('party'))
    toggle(enabled)
    assert(H.PeerOption('enabled') and changes==4)
    assert(H.ExportPreferences()==prefs)
    H.ImportPreferences(prefs)
    assert(H.PeerOption('enabled') and not H.PeerOption('guild') and H.PeerOption('party'))

    local markets=db.markets
    local previousHistory=db.peerHistory
    db.peerHistory=nil
    local currentMarket=H.CurrentMarket
    local item=20001
    local prices={{t=time(),low=345,source='Auctionator'}}
    assert(H.PeerStore(currentMarket(),item,prices,time())==1)
    H.CurrentMarket=function() return 'Other market' end
    assert(H.PeerStore('Other market',item,prices,time())==1)
    H.CurrentMarket=currentMarket
    local cache=db.peerHistory
    click('Backup')
    assert(not page:IsShown())
    local count=changes
    click('Restore defaults')
    assert(changes>count and db.peerHistory==cache and #cache==2)
    click('Price Sharing')
    checkDefaults()
    local saved=H.ExportHistory()
    count=changes
    click('Clear peer history')
    assert(changes>count and not next(db.peerHistory or {}) and db.markets==markets)
    assert(H.ExportHistory()==saved)
    checkDefaults()
    db.peerHistory=previousHistory
    H.PeerOptionsChanged=changed
    """)
    print("PASS: experimental Price Sharing heading, tab widths, consent, groups, transfers, defaults and cache removal")
