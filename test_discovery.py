"""Exercise index backfill and passive auction discovery without a game client."""
from pathlib import Path


def verify_discovery(runtime):
    root = Path(__file__).resolve().parent / "GrinPrices"
    lua = runtime(unpack_returned_tuples=True)
    lua.execute("""
    active=nil; delays={}; now=100; combat=false; clock=0; cost=0
    function debugprofilestop() clock=clock+cost; return clock end
    function time() return now end
    function InCombatLockdown() return combat end
    function issecretvalue(n) return n=='secret' end
    function GetLocale() return locale or 'enUS' end
    C_Timer={
        NewTicker=function(delay,fn)
            assert(delay==.1 and not active)
            active=fn
            return {Cancel=function() active=nil end}
        end,
        After=function(delay,fn) assert(delay>=3); delays[#delays+1]=fn end
    }
    function drain(limit)
        for i=1,limit or 200 do
            if not active then return end
            active()
        end
        assert(not active,'worker did not stop')
    end
    function coverage(a,b)
        local n,t=H.SearchCoverage()
        assert(n==a and t==b,('coverage %d/%d expected %d/%d'):format(n,t,a,b))
    end
    function match(q,id)
        local results=H.SearchItemNames(q)
        assert(#results==(id and 1 or 0) and (not id or results[1].id==id),q)
    end
    names={[400001]='Gloves of the Silver Wolf',[400002]='Quill of the West',
           [400003]='Brute Hammer',[400004]='Quill of the West'}
    reads,requests,tsm,scans=0,0,0,0
    C_Item={
        DoesItemExistByID=function(id) return id~=999999 end,
        IsItemDataCachedByID=function(id) return names[id]~=nil end,
        GetItemNameByID=function(id) reads=reads+1; return names[id] end,
        RequestLoadItemDataByID=function(id) requests=requests+1 end
    }
    TSM_API={GetItemName=function(key)
        tsm=tsm+1
        if key=='i:400005' then return 'Crystal Hilt' end
        error('name unavailable')
    end}
    GrinPricesDB={markets={a={[400001]={},['v:400002:-22']={},[400006]={}},
        b={[400001]={},[400003]={},[400004]={}}},extraItems={[400005]=true}}
    """)

    def load():
        ns=lua.table()
        lua.globals().H=ns
        for script in ("Catalog", "ItemNames", "Search", "Discovery"):
            lua.execute((root / (script + ".lua")).read_bytes(), "GrinPrices", ns)
        lua.execute("H.InitializeDiscovery(); H.StartDiscovery()")

    load()
    lua.execute("""
    base=#H.Catalog-1
    combat=true; active(); assert(reads+tsm+requests==0)
    combat=false; drain()
    coverage(base+5,base+6)
    assert(requests==1 and reads==4 and #delays==1)
    assert(#H.Catalog==base+1 and not GrinPricesDB.extraItems[400001])
    match('sil wol',400001); match('silverwolf',400001)
    match('cry hi',400005)
    local dup=H.SearchItemNames('Brute Hammer')
    assert(#dup==2 and dup[1].id==15464 and dup[2].id==400003)
    assert(#H.SearchItemNames('quill of the west')==2)
    assert(#H.SearchItemNames('qu west')==2)
    GrinPricesDB.smartSearch=false
    match('sil wol'); match('Gloves of the Silver Wolf',400001)
    GrinPricesDB.smartSearch=true
    assert(requests==1 and reads==4 and tsm==2 and not active)
    delays[1](); delays={}; drain()
    assert(#delays==0 and requests==1)
    H.ItemNameReady(400006,false); H.ItemNameReady(400006,'secret')
    H.ItemNameReady(400004,true); assert(not active)
    names[400006]='Late Delivery'
    H.ItemNameReady(400006,true); H.ItemNameReady(400006,true); drain()
    match('lat del',400006); coverage(base+6,base+6)
    -- No double count or new lookup when a history-only ID is later selected.
    H.LearnItem(400001); H.LearnItem(400001); H.LearnItem(400002)
    assert(#H.Catalog==base+3 and not active)
    coverage(base+6,base+6)
    for _,id in ipairs({0,-1,2.5,999999,2147483648,'secret','3'}) do assert(not H.LearnItem(id)) end
    assert(not active)
    -- Persist independently of any price retention, and ignore stale labels
    -- if an update provided an official English name for the same ID.
    GrinPricesDB.markets={}
    GrinPricesDB.learnedNames.enUS[10627]='Obsolete Alias'
    GrinPricesDB.learnedNames.enUS[400007]='|cffffffffBad markup'
    names={[400007]='Fresh Sprig'}; TSM_API=nil; reads=0
    """)
    load()
    lua.execute("""
    drain(); assert(reads==1); coverage(base+7,base+7)
    match('fresh spr',400007); match('late del',400006); match('sil wol',400001)
    match('obsolete alias'); match('grin dog',10627)
    -- Duplicate rows, a protected ID, and a transient read failure. Use
    -- only the base ID, never a seller, a link or a variant display name.
    C_AuctionHouse={
        GetNumReplicateItems=function() return 500 end,
        GetReplicateItemInfo=function(i)
            scans=scans+1
            if i==1 then error('unavailable') end
            return 'Bogus',2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,i==2 and 'secret' or 400008
        end
    }
    names[400008]='Whispering Ash'
    H.ObserveScan(); combat=true; active(); assert(scans==0)
    combat=false; cost=.3; active(); assert(scans<=2)
    cost=0; active(); assert(scans<=130)
    drain(); assert(scans==500 and reads==2)
    match('whis ash',400008); coverage(base+8,base+8)
    H.ObserveScan(); H.EndScan(); drain(); assert(scans==500)
    -- A known name outside the base catalog should cost zero item reads.
    local marked={}
    for _,id in ipairs(H.Catalog) do marked[id]=true end
    for text in H.EnglishItemIndex:gmatch('\\t(%d+)') do
        local id=tonumber(text)
        if not marked[id] then H.LearnItem(id); break end
    end
    drain(); coverage(base+9,base+9); assert(reads==2)
    locale='frFR'; GrinPricesDB.learnedNames.frFR=false
    names={[400001]='Gants du loup'}
    """)
    load()
    lua.execute("""
    drain(); match('gants lou',400001); match('sil wol')
    assert(GrinPricesDB.learnedNames.enUS[400001]=='Gloves of the Silver Wolf')
    """)
    print("PASS: discovery, saved names, collisions, locale, combat, late replies and passive scan limits")

    lua.execute("""
    active=nil; delays={}; reads=0; tsm=0; requests=0; locale='enUS'
    GrinPricesDB={markets={a={}},extraItems={},learnedNames={enUS={[490001]='Retained Name'}}}
    for i=1,10000 do GrinPricesDB.extraItems[500000+i]=true end
    GrinPricesDB.extraItems[490001]=true
    for _,id in ipairs(H.Catalog) do GrinPricesDB.markets.a[id]={} end
    """)
    load()
    lua.execute("""
    for i=1,85 do
        local before=requests
        active()
        assert(requests-before<=1)
    end
    match('ret nam',490001)
    assert(requests<=85 and requests>0)
    H.ObserveScan(); active(); assert(scans>500)
    """)
    print("PASS: saved names and current auction rows stay responsive with 10,000 cold IDs")
