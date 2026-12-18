"""Check Collection's name coverage in the offline settings harness."""


def verify_search_counter(lua):
    lua.execute("""
    local controls={}
    for _,f in ipairs(frames) do
        if rawget(f,'text') then controls[f.text]=f end
    end
    local button=controls['Refresh status']
    local card=button:GetParent()
    local panel=controls.Collection:GetParent():GetParent()
    local original=H.SearchCoverage
    local named,tracked,reads=nil,nil,0
    local timerCount=#timers
    H.SearchCoverage=function()
        reads=reads+1
        return named,tracked
    end
    panel:Show()
    controls.Graph.scripts.OnClick()
    H.RefreshSearchCoverage()
    assert(reads==0)
    controls.Collection.scripts.OnClick()
    local counter,state
    for _,f in ipairs(card.children) do
        if f:GetText()=='Searchable items: not ready yet.' then counter=f end
        if f:GetText()==H.SettingsStatus() then state=f end
    end
    assert(counter and counter:IsVisible() and reads==1)
    -- Leave room for both lines of last-scan information and the button.
    local function top(f) return -select(5,f:GetPoint(1)) end
    assert(top(state)+30<=top(counter) and top(counter)+16<=top(button))
    assert(top(button)+button:GetHeight()<card:GetHeight())
    assert(top(card)+card:GetHeight()<=card:GetParent():GetHeight())
    named,tracked=0,0
    button.scripts.OnClick()
    assert(counter:GetText()=='Searchable items: 0 / 0 tracked IDs' and reads==2)
    named,tracked=12345,23456
    H.RefreshSearchCoverage()
    assert(counter:GetText()=='Searchable items: 12345 / 23456 tracked IDs' and reads==3)
    panel:Hide()
    named=23456
    H.RefreshSearchCoverage()
    assert(reads==3)
    panel:Show()
    H.OpenSettings()
    assert(counter:GetText()=='Searchable items: 23456 / 23456 tracked IDs' and reads==4)
    H.SearchCoverage=nil
    button.scripts.OnClick()
    assert(counter:GetText()=='Searchable items: not ready yet.' and #timers==timerCount)
    H.SearchCoverage=original
    controls['Price Sharing'].scripts.OnClick()
    panel:Hide()
    closeSettings()
    """)
    print("PASS: searchable item counts, settings layout, refresh and hidden-panel behavior")
