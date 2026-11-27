-- Optional QuestieDB resource locations. No native settings are written.
local _, private = ...
local R = {}; private.Resources = R
local names = {
    herbs={'Silverleaf','Peacebloom','Earthroot','Mageroyal','Briarthorn','Stranglekelp','Bruiseweed','Wild Steelbloom','Grave Moss','Kingsblood','Liferoot','Fadeleaf','Goldthorn','Khadgar\'s Whisker','Wintersbite','Firebloom','Purple Lotus','Arthas\' Tears','Sungrass','Blindweed','Ghost Mushroom','Gromsblood','Golden Sansam','Dreamfoil','Mountain Silversage','Plaguebloom','Icecap','Black Lotus'},
    ores={'Copper Vein','Tin Vein','Silver Vein','Iron Deposit','Gold Vein','Mithril Deposit','Truesilver Deposit','Small Thorium Vein','Rich Thorium Vein','Dark Iron Deposit','Ooze Covered Silver Vein','Ooze Covered Gold Vein','Ooze Covered Mithril Deposit','Ooze Covered Truesilver Deposit','Ooze Covered Thorium Vein','Ooze Covered Rich Thorium Vein','Lesser Bloodstone Deposit','Incendicite Mineral Vein','Indurium Mineral Vein','Thorium Vein'},
}
local index, seen, job, loadedLib = {}, {}, nil, nil
local status, total, idsCount = 'Not requested', 0, 0
local retry=0
local pins, scratch = {}, {}
local recent, recentMap = {}, nil
local MATCH_RADIUS, MEMORY_SECONDS = 20, 60
local diag='Not sampled'
local function clean(v) return not (type(issecretvalue)=='function' and issecretvalue(v)) end
local function num(v) return clean(v) and type(v)=='number' and v==v and math.abs(v)<math.huge end
local function str(v) return clean(v) and type(v)=='string' and v or nil end
local function tbl(v) return clean(v) and type(v)=='table' and v or nil end
local function call(fn,...)
    if type(fn)~='function' then return end
    local ok,v=pcall(fn,...); if ok and clean(v) then return v end
end
local function start(lib)
    if not call(lib.RequireContract,4) then status='QuestieDB contract 4 required'; return end
    local obj=tbl(lib.Object); local support=tbl(lib.Support)
    local zone=support and tbl(call(support.Get,'ZoneDB'))
    local mapping=zone and tbl(zone.private) and zone.private.areaIdToUiMapId
    if str(mapping) then
        local loader=loadstring or load
        local fn=call(loader,mapping); local result=call(fn)
        if not tbl(result) then result=call(call(loader,'return '..mapping)) end
        mapping=result
    end
    if not obj or type(obj.IdsByName)~='function' or not tbl(mapping) or (type(obj.spawns)~='function' and type(obj.Get)~='function') then
        status='QuestieDB resource schema unavailable'; return
    end
    status='Indexing known gathering locations...'
    job=coroutine.create(function()
        for _,kind in ipairs({'herbs','ores'}) do
            for _,name in ipairs(names[kind]) do
                local ids=tbl(call(obj.IdsByName,name)) or {}
                for _,id in ipairs(ids) do
                    if num(id) and id>0 and not seen[id] then
                        seen[id]=true; idsCount=idsCount+1
                        local spawns=tbl(call(obj.spawns,id)) or tbl(call(obj.Get,id,'spawns')) or {}
                        for area,coords in pairs(spawns) do
                            local map=mapping[area]
                            if num(map) and tbl(coords) then
                                index[map]=index[map] or {}; local zonePins=index[map]
                                local unique={}
                                for _,p in ipairs(coords) do
                                    if tbl(p) and num(p[1]) and num(p[2]) and p[1]>=0 and p[1]<=100 and p[2]>=0 and p[2]<=100 and (p[1]~=0 or p[2]~=0) then
                                        local x,y=p[1]/100,p[2]/100
                                        local key=kind..':'..id..':'..x..':'..y
                                        if not unique[key] then
                                            unique[key]=true; total=total+1
                                            zonePins[#zonePins+1]={kind=kind,name=name,id=id,x=x,y=y,map=map,key=key}
                                        end
                                    end
                                end
                            end
                        end
                        coroutine.yield()
                    end
                end
                coroutine.yield()
            end
        end
        -- Area IDs can share one UI map: deduplicate exact same-ID coordinates across areas.
        for _,zonePins in pairs(index) do
            local unique={}; local n=0
            for _,p in ipairs(zonePins) do
                if not unique[p.key] then n=n+1; zonePins[n]=p; unique[p.key]=true else total=total-1 end
            end
            for i=#zonePins,n+1,-1 do zonePins[i]=nil end
            coroutine.yield()
        end
        status=('Indexed %d locations / %d object IDs'):format(total,idsCount)
    end)
end
function R.Clear()
    for i=#pins,1,-1 do pins[i]=nil end
    diag='No current sample'
end
function R.Step(elapsed,db)
    if not (db.herbs or db.ores) then return end
    local lib=tbl(LibQuestieDB)
    if not lib then status='QuestieDB not installed'; return end
    if lib~=loadedLib then
        retry=retry-elapsed; if retry>0 then return end
        loadedLib=lib; index={}; seen={}; total=0; idsCount=0; recent={}; recentMap=nil
        start(lib)
    end
    if job then
        local ok,err=coroutine.resume(job)
        if not ok then status='Resource index failed: '..tostring(err); job=nil; index={}; recent={}; recentMap=nil; R.Clear()
        elseif coroutine.status(job)=='dead' then job=nil end
    end
end
local function sampleObject()
    local guid=str(call(UnitGUID,'softinteract'))
    local name=str(call(UnitName,'softinteract'))
    local id=guid and tonumber(guid:match('^GameObject%-%d+%-%d+%-%d+%-%d+%-(%d+)%-'))
    return id,name
end
function R.Sample(db,map,px,py,w,h)
    R.Clear()
    if not (db.herbs or db.ores) then recent={}; recentMap=nil; diag='Tracking disabled'; return pins end
    if not num(map) or not num(px) or not num(py) or not num(w) or not num(h) or w<=0 or h<=0 then diag='Map position unavailable'; return pins end
    if job then diag='Waiting for resource index'; return pins end
    local zone=index[map] or {}; local id,name=sampleObject()
    if recentMap~=map then recent={}; recentMap=map end
    local now=call(GetTime)
    if not num(now) then now=nil end
    for p,t in pairs(recent) do
        if not now or now<t or now-t>=MEMORY_SECONDS or not db[p.kind] then recent[p]=nil end
    end
    -- A readable object ID confirms presence, not its coordinate. Keep the
    -- candidate search window fixed; the requested CVar is not a measured
    -- detection radius. Multiple points in the window remain unverified.
    local raw=call(C_CVar and C_CVar.GetCVar or GetCVar,'SoftTargetInteractRange')
    local configured=tonumber(raw); if not num(configured) or configured<0 then configured=nil end
    local envelope=MATCH_RADIUS
    local matches, match, nearest, second=0,nil,nil,nil
    for i=#scratch,1,-1 do scratch[i]=nil end
    local range=math.min(db.range,db.resourceRange)
    for _,p in ipairs(zone) do
        if db[p.kind] then
            local dx,dy=(p.x-px)*w,(p.y-py)*h
            local d2=dx*dx+dy*dy
            if id==p.id then
                local d=math.sqrt(d2)
                if not nearest or d<nearest then second=nearest; nearest=d
                elseif not second or d<second then second=d end
                if d<=envelope then matches=matches+1; match=p end
            end
            if d2<=range*range then p.resourceDistance2=d2; scratch[#scratch+1]=p end
        end
    end
    if matches~=1 then match=nil end
    if match and now then recent[match]=now end
    for _,p in ipairs(scratch) do
        p.resourceMatch=(p==match)
        p.resourceAge=not p.resourceMatch and now and recent[p] and math.floor(now-recent[p]) or nil
    end
    table.sort(scratch,function(a,b)
        if a==b then return false elseif a==match then return true elseif b==match then return false end
        if (a.resourceAge~=nil)~=(b.resourceAge~=nil) then return a.resourceAge~=nil end
        if a.resourceDistance2==b.resourceDistance2 then return a.key<b.key end
        return a.resourceDistance2<b.resourceDistance2
    end)
    for _,p in ipairs(scratch) do
        if not db.resourceConfirmed or p.resourceMatch then
            pins[#pins+1]=p; if #pins>=24 then break end
        end
    end
    local remembered=0; for _ in pairs(recent) do remembered=remembered+1 end
    diag=('Map %d | zone nodes %d | showing %d | object %s (%s) | requested range %s | match radius %.0f yd | candidates %d | nearest %s | second %s | %s | remembered %d'):format(map,#zone,#pins,name or 'none',tostring(id or '-'),configured and ('%.0f yd'):format(configured) or 'unknown',envelope,matches,nearest and ('%.1f yd'):format(nearest) or '-',second and ('%.1f yd'):format(second) or '-',match and 'unique estimated match' or 'unverified',remembered)
    return pins
end
function R.Status() return status end
function R.Debug() return diag end
function R.Pins() return pins end
