local ADDON, private = ...
local resources = private and private.Resources
local typography = private.Typography
local resourceTimer=0
local defaults = {width=560, scale=1, opacity=.8, fov=180, range=2500, smooth=true, zone=true, names=true, degrees=false, hideCombat=false, locked=true, enabled=true, edges=true, x=0, y=-60, quests=true, turnins=true, available=true, waypoint=true, poi=true, taxi=true, party=false, corpse=true, custom=true}
local categories = {{'quests','Quest objectives'},{'turnins','Quest turn-ins'},{'available','Available quests (native pins)'},{'waypoint','World map waypoint'},{'poi','Points of interest'},{'taxi','Flight masters'},{'party','Party members'},{'corpse','Corpse location'},{'custom','Custom waypoint'}}
local kinds = {quests={'objective',1,.80,.32,3},turnins={'turnin',1,.85,.35,2},available={'available',.95,.9,.55,6},waypoint={'diamond',.52,.83,1,1},poi={'landmark',.86,.85,.79,7},taxi={'flight',.61,.87,.63,8},party={'party',.55,.85,1,5},corpse={'corpse',1,.55,.55,0},custom={'diamond',.75,.65,1,1}}
local services = {
 {"auction","Auctioneer","Auctioneer","Auctioneer",{"AUCTIONEER"}},
 {"bank","Banker","Banker","Banker",{"BANKER"}},
 {"battle","Battlemaster","Battlemaster","BattleMaster",{"BATTLEMASTER","BATTLE_MASTER"}},
 {"inn","Innkeeper","Innkeeper","Innkeeper",{"INNKEEPER","INN_KEEPER"}},
 {"mail","Mailbox","Mailbox","Mailbox",{}},
 {"classTrainer","Class Trainer","TrainerClass","Class",{"TRAINER_CLASS","CLASS_TRAINER"}},
 {"professionTrainer","Profession Trainers","TrainerProfession","Profession",{"TRAINER_PROFESSION","PROFESSION_TRAINER","TRAINER_TRADE_SKILL","TRAINER_TRADESKILL","TRADESKILL_TRAINER"}},
 {"repair","Repair","Repair","Repair",{"REPAIR","REPAIRER"}},
 {"stable","Stable Master","Stablemaster","StableMaster",{"STABLEMASTER","STABLE_MASTER"}},
}
local serviceByKind = {}
for _,c in ipairs(services) do defaults[c[1]]=true; categories[#categories+1]={c[1],c[2]}; kinds[c[1]]={"landmark",1,1,1,9}; serviceByKind[c[1]]=c end
defaults.minimal=false; defaults.style='classic'; defaults.lowQuests=true; defaults.serviceRange=350; defaults.snapCenter=false; defaults.questGlow=true; defaults.iconSize=1; defaults.iconEnlarge=.40; defaults.textScale=1; defaults.glowStrength=1
categories[#categories+1]={"lowQuests","Low-Level Quests"}
-- New categories use only native map positions, never guessed coordinates.
local landmarkKinds={{'settlement','Towns and settlements','settlement'},{'cave','Caves and mines','cave'},{'tower','Towers and forts','tower'},{'entrance','Dungeon / instance entrances','entrance'},{'raidEntrance','Raid entrances','raidEntrance'}}
for _,c in ipairs(landmarkKinds) do
    defaults[c[1]]=true; categories[#categories+1]={c[1],c[2]}; kinds[c[1]]={c[3],.91,.85,.72,7}
end
defaults.edgeDetails=true; defaults.arrivalPulse=true; defaults.focusMode=false; defaults.distanceFade=false
defaults.cardinals=true; defaults.clickThrough=false
defaults.distanceScale=false; defaults.distanceScaleMin=.80; defaults.distanceScaleMax=1.15; defaults.markerDensity="all"
local resourceKinds={herbs=true,ores=true}
defaults.herbs=false; defaults.ores=false; defaults.resourceConfirmed=false; defaults.resourceRange=150
categories[#categories+1]={'herbs','Herbalism nodes (QuestieDB)'}; categories[#categories+1]={'ores','Mining nodes (QuestieDB)'}
kinds.herbs={'herb',.64,1,.61,12}; kinds.ores={'ore',1,.86,.65,12}
local colorDefaults={barTint={1,1,1}, directionColor={.95,.93,.87}, trackedColor={1,.43,.09}, questColor={.10,.50,1}, arrivalColor={1,.57,.13}}
local DB, frame, menu, panel, category, heading, refreshSettings
local dirty=true
local issues, issueOrder = {}, {}
local ready, preview = false, false
local lastFacing = "not sampled"
local function guarded(stage, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then
        if not issues[stage] then
            issueOrder[#issueOrder+1]=stage
            print("|cffd9bd80Azerim - Compass:|r "..stage.." failed: "..tostring(err))
        end
        issues[stage]=tostring(err)
    end
    return ok
end
local mapID, mapW, mapH, px, py
local static, dynamic, candidates = {}, {}, {}
local arrivalPins, arrivalSeen = {}, {}
local distanceLabelPositions = {}
local nearestByKind = {} -- Reused by the closest-marker display modes.
local ticks, markers = {}, {}
local markerScales, nextScales = {}, {}
local blobQuest, blobInside, blobSource, blobPulse, blobLevel = nil, false, "not sampled", 0, 0
local arrivalStates, arrivalMap, arrivalPulse, arrivalName = {}, nil, 0, nil
local trackedQuestID
local tau=math.pi*2
local function clean(v) return not (type(issecretvalue)=='function' and issecretvalue(v)) end
local function num(v) return clean(v) and type(v)=='number' and v==v and math.abs(v)<math.huge end
local function str(v) return clean(v) and type(v)=='string' and v or nil end
local function call(fn, ...)
    if type(fn)~='function' then return end
    local ok,a,b,c=pcall(fn,...)
    if ok and clean(a) and clean(b) and clean(c) then return a,b,c end
end
local function api(ns,key,...) return call(ns and ns[key],...) end
local function xy(v)
    if not clean(v) or type(v)~='table' then return end
    local x,y=v.x,v.y
    if not num(x) or not num(y) then x,y=call(v.GetXY,v) end
    if num(x) and num(y) and x>=0 and x<=1 and y>=0 and y<=1 then return x,y end
end
local function clamp(v,a,b) return math.max(a,math.min(b,v)) end
-- Distance fade and size share the effective range for each tracking category.
local function distanceFraction(p)
    local range=resourceKinds[p.kind] and math.min(DB.range,DB.resourceRange) or (serviceByKind[p.kind] and math.min(DB.range,DB.serviceRange) or DB.range)
    return clamp(p.distance/math.max(1,range),0,1)
end
local densityNames={all='All',perType='Closest per type',closest='Closest only'}
local densityButtons={}
local function refreshDensityButtons()
    for _,b in ipairs(densityButtons) do b:SetText('Density: '..(densityNames[DB.markerDensity] or densityNames.all)) end
end
local function color(key)
    local c=DB[key] or colorDefaults[key]; return c[1],c[2],c[3]
end
local function validateColors(reset)
    for key,base in pairs(colorDefaults) do
        local c=not reset and DB[key] or nil
        if type(c)~='table' or not num(c[1]) or not num(c[2]) or not num(c[3]) then c=base end
        DB[key]={clamp(c[1],0,1),clamp(c[2],0,1),clamp(c[3],0,1)}
    end
end
local function wrap(a) return (a+math.pi)%tau-math.pi end
local function bearing(dx,dy) -- map X east, Y south; clockwise from north
    if dy==0 then return dx>=0 and math.pi/2 or -math.pi/2 end
    local a=math.atan(dx/(-dy))
    if dy>0 then a=a+math.pi end
    return wrap(a)
end
local function list(v) return clean(v) and type(v)=='table' and v or {} end
local function printAC(s) print('|cffd9bd80Azerim - Compass:|r '..s) end
local appearanceButtons = {}
local appearanceNames = {classic='Classic', minimal='Minimal', minimal2='Minimal2',edge='Gilded Edge',nordic='Frostforged',imperial='Imperial Relic',frontier='Frontier',vaultline='Vaultline',ranger='Mojave Ranger',wasteland='Wasteland',horizon='Skytrail'}
local appearanceOrder={'classic','minimal','minimal2','edge','nordic','imperial','frontier','vaultline','ranger','wasteland','horizon'}
-- Original rail and emissive masks share exactly the same geometry. Positions
-- are in UI units relative to the center, so all width/scale options still work.
local themes={
 edge={height=40,inset=20,icon=17,edgeIcon=15,markerY=-15,tickY=3,tick=false,cardY=9,above=true,family='etched',rgb={.91,.85,.72},font='Fonts\\FRIZQT__.TTF'},
 nordic={height=42,inset=30,icon=19,edgeIcon=16,markerY=16,tick=false,cardY=0,family='norse',rgb={.83,.90,.94}},
 imperial={height=54,inset=22,icon=21,edgeIcon=18,markerY=12,tick=true,tickY=-22,tickUp=true,cardY=-9,family='brass',rgb={.98,.87,.65},pointer=true},
 frontier={height=44,inset=20,icon=18,edgeIcon=16,markerY=17,tick=true,tickY=-5,cardY=-13,numbers=true,family='frontier',rgb={.94,.87,.74},font='Fonts\\FRIZQT__.TTF'},
 vaultline={height=40,inset=18,icon=17,edgeIcon=15,markerY=13,tick=true,tickY=-5,tickUp=true,cardY=-6,family='retro',rgb={.43,.96,.56},font='Fonts\\ARIALN.TTF'},
 ranger={height=40,inset=18,icon=17,edgeIcon=15,markerY=13,tick=true,tickY=-5,tickUp=true,cardY=-6,family='retro',rgb={1,.74,.29},font='Fonts\\ARIALN.TTF'},
 wasteland={height=44,inset=20,icon=20,edgeIcon=17,markerY=12,tick=false,cardY=-14,distances=true,family='bracket',rgb={.98,.76,.30},font='Fonts\\ARIALN.TTF'},
 horizon={height=40,inset=24,icon=18,edgeIcon=16,markerY=16,tick=true,tickY=2,cardY=-9,family='tech',rgb={.68,.87,.95},font='Fonts\\ARIALN.TTF'},
}
local activeTheme, appearancePicker, pickerOwner
local styleUsage='classic|minimal|minimal2|edge|nordic|imperial|frontier|vaultline|ranger|wasteland|horizon' 
local function getStyle()
    local s = type(DB)=='table' and DB.style or nil
    if appearanceNames[s] then return s end
    if type(DB)=='table' and DB.minimal then return 'minimal' end
    return 'classic'
end
local function styleFlags()
    local s = getStyle()
    return s=='minimal', s=='minimal2', s
end
local function assignStyle(style)
    if not appearanceNames[style] then style='classic' end
    DB.style = style
    DB.minimal = (style=='minimal')
end
local function refreshAppearanceButtons()
    local text = 'Appearance: '..(appearanceNames[getStyle()] or 'Classic')
    for _,b in ipairs(appearanceButtons) do if b and b.SetText then b:SetText(text) end end
end
local function add(out,kind,name,x,y,focus,questID)
    if not DB[kind] or not num(x) or not num(y) or x<0 or x>1 or y<0 or y>1 or (x==0 and y==0) then return end
    name=str(name) or kind
    out[#out+1]={kind=kind,name=name,x=x,y=y,map=mapID,focus=focus,questID=questID,
        key=kind..":"..tostring(questID or name)..":"..tostring(x)..":"..tostring(y)}
end
local function addVector(out,kind,name,v,focus)
    local x,y=xy(v); add(out,kind,name,x,y,focus)
end
-- Read native icon artwork only; never consult or change minimap preferences.
local filters={taxi='TaxiNode'}
for _,c in ipairs(services) do filters[c[1]]=c[3] end
local nativeIcons={}
local function refreshNative()
    local e=Enum and Enum.MinimapTrackingFilter
    local n=api(C_Minimap,'GetNumTrackingTypes')
    if num(n) then
        for i=1,math.min(n,150) do
            local f=api(C_Minimap,'GetTrackingFilter',i)
            local info=api(C_Minimap,'GetTrackingInfo',i)
            if type(f)=='table' and type(info)=='table' then
                for k,v in pairs(filters) do
                    if e and num(e[v]) and clean(f.filterID) and f.filterID==e[v] then
                        if num(info.textureFileID) or str(info.textureFileID) then nativeIcons[k]=info.textureFileID end
                    end
                end
            end
        end
    end
end
local function tracking(k)
    return DB[k]
end
-- MapTaxiNode.faction uses Enum.FlightPathFaction (0 neutral, 1 Horde, 2 Alliance).
-- Only known friendly/neutral pins are accepted; missing/restricted data is not guessed.
local taxiUnknown, taxiOpposing = 0, 0
local function taxiAllowed(value, faction)
    if not num(value) then return false, 'unknown' end
    local e=Enum and Enum.FlightPathFaction
    local neutral=e and num(e.Neutral) and e.Neutral or 0
    local horde=e and num(e.Horde) and e.Horde or 1
    local alliance=e and num(e.Alliance) and e.Alliance or 2
    if value==neutral then return true end
    if value==horde then return faction=='Horde', faction=='Alliance' and 'opposing' or 'unknown' end
    if value==alliance then return faction=='Alliance', faction=='Horde' and 'opposing' or 'unknown' end
    return false, 'unknown'
end
-- Optional QuestieDB provider. Index once, in small batches, never scan all NPCs per render.
local serviceIndex, providerJob, providerStatus = {}, nil, 'QuestieDB not installed'
local providerStarted=false
local providerRetry=0
local function hasFlag(flags,mask)
    return num(flags) and num(mask) and mask>0 and math.floor(flags/mask)%2==1
end
local function friendly(value,faction)
    return type(value)=='string' and faction and value:find(faction,1,true)~=nil
end
local function indexProvider()
    local lib=LibQuestieDB
    if providerStarted or type(lib)~='table' then return end
    providerStarted=true
    if not call(lib.RequireContract,4) then providerStatus='QuestieDB contract 4 required'; return end
    local npc, obj=lib.Npc,lib.Object
    local enum=lib.Enum and lib.Enum.npcFlags
    local zones=lib.Support and call(lib.Support.Get,'ZoneDB')
    local mapping=zones and zones.private and zones.private.areaIdToUiMapId
    if type(mapping)=='string' then
        local loader=loadstring or load; local fn=loader and call(loader,mapping); mapping=call(fn)
        if type(mapping)~='table' then
            local fn2=loader and call(loader,'return '..(zones.private.areaIdToUiMapId)); mapping=call(fn2)
        end
    end
    if type(npc)~='table' or type(enum)~='table' or type(mapping)~='table' then providerStatus='QuestieDB schema unavailable'; return end
    local ids=call(npc.GetAllIds)
    if type(ids)~='table' then providerStatus='QuestieDB NPC IDs unavailable'; return end
    local faction=call(UnitFactionGroup,'player'); faction=faction=='Alliance' and 'A' or faction=='Horde' and 'H' or nil
    if not faction then providerStarted=false; providerStatus='Waiting for player faction'; return end
    local function store(kind,name,spawns)
        if type(spawns)~='table' then return end
        for area,coords in pairs(spawns) do
            local id=mapping[area]
            if num(id) and type(coords)=='table' then
                for _,xy in ipairs(coords) do
                    if type(xy)=='table' and num(xy[1]) and num(xy[2]) and xy[1]>=0 and xy[1]<=100 and xy[2]>=0 and xy[2]<=100 then
                        serviceIndex[id]=serviceIndex[id] or {}; local t=serviceIndex[id]
                        t[#t+1]={kind=kind,name=name,x=xy[1]/100,y=xy[2]/100}
                    end
                end
            end
        end
    end
    providerStatus='Indexing QuestieDB services...'
    providerJob=coroutine.create(function()
        for i,nid in ipairs(ids) do
            local flags=call(npc.Get,nid,'npcFlags')
            if num(flags) and flags>0 and friendly(call(npc.Get,nid,'friendlyToFaction'),faction) then
                local roles={}
                for _,c in ipairs(services) do
                    for _,key in ipairs(c[5]) do if hasFlag(flags,enum[key]) then roles[c[1]]=true; break end end
                end
                -- Classic often uses a single TRAINER flag. Classify only recognizable trainer titles.
                if hasFlag(flags,enum.TRAINER) then
                    local title=(str(call(npc.Get,nid,'subName')) or ''):lower()
                    local classNames={'warrior','paladin','hunter','rogue','priest','shaman','mage','warlock','druid'}
                    local professions={'alchemy','alchemist','blacksmith','cooking','cook','enchant','engineering','engineer','first aid','fishing','herbal','leatherwork','mining','skinning','tailor'}
                    for _,word in ipairs(classNames) do if title:find(word,1,true) and title:find('trainer',1,true) then roles.classTrainer=true end end
                    for _,word in ipairs(professions) do if title:find(word,1,true) then roles.professionTrainer=true end end
                end
                if hasFlag(flags,enum.FLIGHTMASTER) or hasFlag(flags,enum.FLIGHT_MASTER) or hasFlag(flags,enum.TAXI) then roles.taxi=true end
                if next(roles) then
                    local name=str(call(npc.Get,nid,'name')) or 'Service NPC'
                    local spawns=call(npc.Get,nid,'spawns')
                    for kind in pairs(roles) do store(kind,name,spawns) end
                end
            end
            if i%100==0 then coroutine.yield() end
        end
        -- Mailboxes are world objects, not NPCs. Use exact database name matches.
        if type(obj)=='table' then
            local name=MAILBOX or 'Mailbox'; local mail=call(obj.IdsByName,name)
            if type(mail)~='table' and name~='Mailbox' then mail=call(obj.IdsByName,'Mailbox') end
            for i,oid in ipairs(list(mail)) do
                local side=call(obj.Get,oid,'friendlyToFaction')
                if side==nil or friendly(side,faction) then store('mail',name,call(obj.Get,oid,'spawns')) end
                if i%100==0 then coroutine.yield() end
            end
        end
        providerStatus='QuestieDB services indexed'; dirty=true
    end)
end
local function stepProvider(elapsed)
    if not providerStarted then
        providerRetry=providerRetry-elapsed
        if providerRetry<=0 then providerRetry=1; indexProvider() end
    end
    if providerJob then
        local ok,err=coroutine.resume(providerJob)
        if not ok then providerStatus='QuestieDB indexing failed: '..tostring(err); providerJob=nil; serviceIndex={}; dirty=true
        elseif coroutine.status(providerJob)=='dead' then providerJob=nil end
    end
end
local function refreshPosition()
    if not mapID then px,py=nil,nil; return end
    px,py=xy(api(C_Map,'GetPlayerMapPosition',mapID,'player'))
end
local function setBlobInside(inside)
    if blobInside~=inside then blobInside=inside; blobPulse=1 end
end
local function refreshBlob(eventQuest,eventInside)
    local qid=api(C_SuperTrack,'GetSuperTrackedQuestID')
    if not num(qid) or qid<=0 or not DB.questGlow or not DB.quests then
        blobQuest=nil; blobSource='no active quest or glow disabled'; setBlobInside(false); return
    end
    if qid~=blobQuest then
        blobQuest=qid; blobSource='waiting for blob state'; setBlobInside(false)
    end
    if eventQuest==qid and type(eventInside)=='boolean' then
        blobSource='native event'; setBlobInside(eventInside); return
    end
    local inside=api(C_Minimap,'IsInsideQuestBlob',qid)
    if type(inside)=='boolean' then
        blobSource='native API'; setBlobInside(inside)
    elseif blobSource~='native event' then
        blobSource='blob state unavailable'; setBlobInside(false)
    end
end
local function refreshMap()
    local id=api(C_Map,'GetBestMapForUnit','player')
    if not num(id) or id<=0 then if mapID then dirty=true end; mapID=nil; mapW,mapH=nil,nil; dynamic={}; px=nil; py=nil; return end
    if id~=mapID then
        mapID=id; dynamic={}; mapW,mapH=api(C_Map,'GetMapWorldSize',id); dirty=true
    end
    refreshPosition()
    if not num(mapW) or not num(mapH) or mapW<=0 or mapH<=0 then
        mapW,mapH=api(C_Map,'GetMapWorldSize',id)
    end
end
-- Classify only identifiable native map pins. Unrecognized POIs stay generic.
local function landmarkKind(p, isEntrance)
    local atlas=(str(p.atlasName) or ''):lower()
    local name=(str(p.name) or ''):lower()
    if atlas:find('raid',1,true) then return 'raidEntrance' end
    if isEntrance or atlas:find('dungeon',1,true) or atlas:find('instance',1,true) then return 'entrance' end
    local function matches(words)
        for _,word in ipairs(words) do
            if atlas:find(word,1,true) or name:find('%f[%a]'..word..'%f[%A]') then return true end
        end
    end
    if matches({'cave','cavern','caverns','mine','mines','grotto','burrow'}) then return 'cave' end
    if matches({'tower','fort','fortress','keep','citadel','watchtower'}) then return 'tower' end
    if matches({'town','village','city','camp','outpost','harbor','harbour','settlement','crossroads','refuge','landing','goldshire','stormwind','ironforge','orgrimmar','darnassus','undercity','thunder bluff'}) then return 'settlement' end
    return 'poi'
end
local function rebuild()
    static={}; arrivalPins={}; dirty=false; trackedQuestID=nil
    if not mapID then return end
    local id=mapID
    local focus=api(C_SuperTrack,'GetSuperTrackedQuestID'); trackedQuestID=num(focus) and focus>0 and focus or nil
    if DB.quests or DB.turnins or DB.available then
        for _,q in ipairs(list(api(C_QuestLog,'GetQuestsOnMap',id))) do
            if type(q)=='table' and clean(q) and num(q.questID) then
                local qid=q.questID
                local inLog=api(C_QuestLog,'IsOnQuest',qid)
                local isStart=clean(q.isQuestStart) and q.isQuestStart==true
                local completed=api(C_QuestLog,'ReadyForTurnIn',qid)==true
                local kind
                if isStart and not inLog then kind='available'
                elseif completed then kind='turnins'
                else kind='quests' end
                local name=api(C_QuestLog,'GetTitleForQuestID',qid) or ('Quest '..qid)
                if kind~='available' or api(C_QuestLog,'IsQuestTrivial',qid)~=true or tracking('lowQuests') then add(static,kind,name,q.x,q.y,qid==focus,qid) end
            end
        end
    end
    local entranceIDs, landmarkSeen = {}, {}
    local function landmark(p,kind)
        if not clean(p) or type(p)~='table' then return end
        local x,y=xy(p.position); if not x then return end
        local name=str(p.name) or 'Landmark'
        local key=name..':'..math.floor(x*10000+.5)..':'..math.floor(y*10000+.5)
        if landmarkSeen[key] then return end
        landmarkSeen[key]=true
        add(static,kind,name,x,y)
    end
    if DB.entrance or DB.raidEntrance or DB.poi or DB.settlement or DB.cave or DB.tower then
        for _,p in ipairs(list(api(C_EncounterJournal,'GetDungeonEntrancesForMap',id))) do
            if clean(p) and type(p)=='table' then
                if num(p.areaPoiID) then entranceIDs[p.areaPoiID]=true end
                landmark(p,landmarkKind(p,true))
            end
        end
        for _,pid in ipairs(list(api(C_AreaPoiInfo,'GetAreaPOIForMap',id))) do
            if num(pid) and not entranceIDs[pid] then
                local p=api(C_AreaPoiInfo,'GetAreaPOIInfo',id,pid)
                if clean(p) and type(p)=='table' then landmark(p,landmarkKind(p,false)) end
            end
        end
        for _,p in ipairs(list(api(C_Map,'GetMapLinksForMap',id))) do
            if clean(p) and type(p)=='table' and not (num(p.areaPoiID) and entranceIDs[p.areaPoiID]) then
                local kind=landmarkKind(p,false)
                if kind~='poi' then landmark(p,kind) end
            end
        end
    end
    taxiUnknown,taxiOpposing=0,0
    local opposingTaxi={}
    if tracking('taxi') then
        local faction=call(UnitFactionGroup,'player')
        for _,p in ipairs(list(api(C_TaxiMap,'GetTaxiNodesForMap',id))) do
            if clean(p) and type(p)=='table' then
                local allowed,reason=taxiAllowed(p.faction,faction)
                if allowed then addVector(static,'taxi',p.name,p.position)
                elseif reason=='opposing' then
                    taxiOpposing=taxiOpposing+1
                    local x,y=xy(p.position); if x and y then opposingTaxi[#opposingTaxi+1]={x=x,y=y} end
                else taxiUnknown=taxiUnknown+1 end
            end
        end
    end
    if DB.waypoint then
        local wp=api(C_Map,'GetUserWaypoint')
        if clean(wp) and type(wp)=='table' and num(wp.uiMapID) and wp.uiMapID==id then
            addVector(static,'waypoint','Map waypoint',wp.position,true)
        elseif clean(wp) and type(wp)=='table' then
            addVector(static,'waypoint','Map waypoint',api(C_Map,'GetUserWaypointPositionForMap',id),true)
        end
    end
    if DB.corpse and call(UnitIsDeadOrGhost,'player') then
        addVector(static,'corpse','Your corpse',api(C_DeathInfo,'GetCorpseMapPosition',id),true)
    end
    for _,p in ipairs(serviceIndex[id] or {}) do
        if tracking(p.kind) then
            local duplicate=false
            if p.kind=='taxi' then
                for _,old in ipairs(static) do if old.kind=='taxi' and math.abs(old.x-p.x)<.005 and math.abs(old.y-p.y)<.005 then duplicate=true; break end end
                if not duplicate then for _,old in ipairs(opposingTaxi) do if math.abs(old.x-p.x)<.005 and math.abs(old.y-p.y)<.005 then duplicate=true; break end end end
            end
            if not duplicate then add(static,p.kind,p.name,p.x,p.y) end
        end
    end
    local w=DB.customPoint
    if DB.custom and type(w)=='table' and w.map==id then add(static,'custom',w.name or 'Custom waypoint',w.x,w.y,true) end
    for _,p in ipairs(static) do
        if p.focus and (p.kind=='custom' or p.kind=='waypoint' or p.kind=='turnins') then arrivalPins[#arrivalPins+1]=p end
    end
end
local function refreshParty()
    dynamic={}
    if not DB.party or not mapID then return end
    for i=1,4 do
        local u='party'..i
        if call(UnitExists,u) then
            addVector(dynamic,'party',call(UnitName,u) or u,api(C_Map,'GetPlayerMapPosition',mapID,u))
        end
    end
end
local path='Interface\\AddOns\\AzerothCompass\\Media\\'
local function font(parent,size,layer)
    local f=parent:CreateFontString(nil,layer or 'OVERLAY')
    local ok, result=pcall(f.SetFont,f,STANDARD_TEXT_FONT or 'Fonts\\FRIZQT__.TTF',size,'OUTLINE')
    if not ok or result==false then f:SetFont('Fonts\\FRIZQT__.TTF',size,'OUTLINE') end
    f:SetTextColor(.91,.90,.85); return f
end
local function updateHudFonts()
    if not frame then return end
    local theme=activeTheme and activeTheme.font
    typography.Apply(frame.heading,DB,'heading',10,theme)
    typography.Apply(frame.detail,DB,'detail',12,theme)
    typography.Apply(frame.zone,DB,'zone',10,theme)
    typography.Apply(frame.status,DB,'status',12,theme)
    for _,t in ipairs(ticks) do if t.text then typography.Apply(t.text,DB,'cardinal',t.baseSize or 12,theme) end; if t.number then typography.Apply(t.number,DB,'ruler',9,theme) end end
    for _,m in ipairs(markers) do if m.edgeDistance then typography.Apply(m.edgeDistance,DB,'distance',10,theme) end end
end
local function line(parent,layer,r,g,b,a)
    local t=parent:CreateTexture(nil,layer or 'ARTWORK'); t:SetColorTexture(r,g,b,a); return t
end
local function label(parent,text,size,point,relative,relpoint,x,y)
    local f=font(parent,size); f:SetPoint(point,relative,relpoint,x,y); f:SetText(text); return f
end
local function edgeAlpha(delta,half) return clamp((1-math.abs(delta)/half)*3,0,1) end
local function updateVisibility()
    if DB.enabled and not (DB.hideCombat and call(InCombatLockdown)) then
        if not frame:IsShown() then dirty=true; px,py=nil,nil; heading=nil end
        frame:Show()
    else frame:Hide(); if menu then menu:Hide() end; if appearancePicker then appearancePicker:Hide() end end
end
-- Addon-local destination only. Do not modify native waypoints or quest tracking.
local function canPin(p)
    return p and p.kind~='party' and p.kind~='quests' and p.kind~='custom' and num(p.map) and num(p.x) and num(p.y) and p.x>=0 and p.x<=1 and p.y>=0 and p.y<=1 and (p.x~=0 or p.y~=0)
end
local function pinMarker(p)
    if DB.clickThrough or preview or not canPin(p) then return end
    local current=api(C_Map,'GetBestMapForUnit','player')
    if current~=p.map or mapID~=p.map then printAC('Location changed; try again.'); return end
    DB.customPoint={map=p.map,x=p.x,y=p.y,name=p.name}; DB.custom=true
    arrivalStates={}; arrivalPulse=0; arrivalName=nil; dirty=true
    if refreshSettings then guarded('Settings refresh',refreshSettings) end
    printAC('Compass destination: '..p.name..' (/ac clear to remove).')
end
local function applyColors()
    local r,g,b=color('barTint')
    for _,t in ipairs({frame.bg,frame.minLine,frame.minLeft,frame.minRight,frame.m2Glow}) do t:SetVertexColor(r,g,b) end
    if activeTheme then
        local tr,tg,tb=r,g,b
        if r==1 and g==1 and b==1 then tr,tg,tb=activeTheme.rgb[1],activeTheme.rgb[2],activeTheme.rgb[3] end
        frame.themeRail:SetVertexColor(tr,tg,tb); frame.pointer:SetVertexColor(tr,tg,tb)
    else frame.pointer:SetVertexColor(1,1,1) end
    frame.m2Line:SetColorTexture(.76*r,.74*g,.70*b,.72); frame.m2Core:SetColorTexture(.98*r,.97*g,.93*b,.95)
    r,g,b=color('directionColor')
    -- A theme supplies its native palette only while the global color is at default.
    local def=colorDefaults.directionColor
    if activeTheme and r==def[1] and g==def[2] and b==def[3] then r,g,b=activeTheme.rgb[1],activeTheme.rgb[2],activeTheme.rgb[3] end
    for _,t in ipairs(ticks) do
        if t.text then t.text:SetTextColor(r,g,b) end
        if t.number then t.number:SetTextColor(r,g,b) end
        if activeTheme then t.line:SetColorTexture(r,g,b,.85) else t.line:SetColorTexture(.82,.81,.74,.85) end
    end
    if activeTheme then frame.heading:SetTextColor(r,g,b); frame.detail:SetTextColor(r,g,b); frame.zone:SetTextColor(r,g,b)
    else frame.heading:SetTextColor(.91,.90,.85); frame.detail:SetTextColor(.91,.90,.85); frame.zone:SetTextColor(.72,.73,.72) end
end
local function applyMouse()
    frame:EnableMouse(not DB.clickThrough)
    for _,m in ipairs(markers) do m:EnableMouse(not DB.clickThrough) end
    if DB.clickThrough then
        if menu then menu:Hide() end
        if GameTooltip and GameTooltip.GetOwner then
            local owner=GameTooltip:GetOwner()
            for _,m in ipairs(markers) do if owner==m then GameTooltip:Hide(); break end end
        end
    end
end
local function apply()
    local minimal, minimal2, style = styleFlags()
    activeTheme=themes[style]
    local theme=activeTheme
    frame:SetSize(DB.width,theme and theme.height or (minimal2 and 40 or (minimal and 28 or 48))); frame:SetScale(DB.scale)
    if DB.snapCenter then DB.x=0 end
    frame:ClearAllPoints(); frame:SetPoint('TOP',UIParent,'TOP',DB.x,DB.y)
    frame.bg:SetAlpha(DB.opacity); frame.bg:SetShown(not theme and not minimal and not minimal2)
    frame.themeRail:SetShown(not not theme); frame.themeRail:SetAlpha(DB.opacity)
    if theme then frame.themeRail:SetTexture(path..'Themes\\'..style..'\\rail') end
    frame.minLine:SetShown(minimal); frame.minLine:SetAlpha(DB.opacity)
    frame.minLeft:SetShown(minimal); frame.minRight:SetShown(minimal)
    frame.minLeft:SetAlpha(DB.opacity); frame.minRight:SetAlpha(DB.opacity)
    -- Match each effect to the artwork of its own appearance, not a shared beam.
    local inset = minimal2 and 20 or (minimal and 10 or 0)
    local effect = minimal2 and 'Minimal2' or (minimal and 'Minimal' or 'Classic')
    frame.blobGlow:SetTexture(path..'blob'..effect..(effect=='Classic' and 'Wash' or 'Halo'))
    frame.blobLine:SetTexture(path..'blob'..effect..(effect=='Classic' and 'Rails' or 'Rail'))
    for _,t in ipairs({frame.blobGlow,frame.blobLine}) do
        t:ClearAllPoints(); t:SetPoint('LEFT',frame,'LEFT',inset,0); t:SetPoint('RIGHT',frame,'RIGHT',-inset,0)
    end
    frame.blobGlow:SetHeight(minimal2 and 10 or (minimal and 16 or 48))
    frame.blobLine:SetHeight(minimal2 and 2 or (minimal and 6 or 48))
    if not minimal then frame.blobCapLeft:Hide(); frame.blobCapRight:Hide() end
    frame.m2Line:SetShown(minimal2); frame.m2Line:SetAlpha(DB.opacity*.72)
    frame.m2Core:SetShown(minimal2); frame.m2Core:SetAlpha(DB.opacity)
    frame.m2Glow:SetShown(minimal2); frame.m2Glow:SetAlpha(DB.opacity*.95)
    frame.centerTick:SetShown(not theme and not minimal and not minimal2)
    frame.pointer:SetShown(not minimal2)
    frame.pointer:ClearAllPoints(); frame.pointer:SetPoint('BOTTOM',frame,'TOP',0,minimal and -5 or -2)
    frame.heading:ClearAllPoints(); frame.detail:ClearAllPoints(); frame.zone:ClearAllPoints()
    if minimal2 then
        frame.heading:SetPoint('BOTTOM',frame,'TOP',0,11+math.max(0,typography.Size(DB,'detail',12)-12))
        frame.detail:SetPoint('BOTTOM',frame,'TOP',0,-1)
        if DB.names then frame.zone:SetPoint('TOP',frame,'BOTTOM',0,-3) else frame.zone:SetPoint('TOP',frame,'BOTTOM',0,-1) end
    else
        frame.heading:SetPoint('BOTTOM',frame.pointer,'TOP',0,1)
        frame.detail:SetPoint('TOP',frame,'BOTTOM',0,-4)
        if DB.names then frame.zone:SetPoint('TOP',frame.detail,'BOTTOM',0,-3) else frame.zone:SetPoint('TOP',frame,'BOTTOM',0,-4) end
    end
    if theme then
        local base=path..'Themes\\'..style..'\\'
        frame.pointer:SetTexture(base..'pointer'); frame.pointer:SetShown(not not theme.pointer)
        for _,pair in ipairs({{frame.blobGlow,'halo'},{frame.blobLine,'beam'}}) do
            local t=pair[1]; t:SetTexture(base..pair[2]); t:ClearAllPoints(); t:SetAllPoints(frame)
        end
        frame.heading:ClearAllPoints(); frame.detail:ClearAllPoints(); frame.zone:ClearAllPoints()
        if theme.above then
            frame.detail:SetPoint('BOTTOM',frame,'TOP',0,1)
            frame.heading:SetPoint('BOTTOM',frame,'TOP',0,DB.names and (typography.Size(DB,'detail',17)+2) or 1)
            frame.zone:SetPoint('TOP',frame,'BOTTOM',0,-15)
        else
            frame.heading:SetPoint('BOTTOM',frame,'TOP',0,theme.distances and (typography.Size(DB,'distance',18)+12) or (theme.pointer and 10 or 2))
            frame.detail:SetPoint('TOP',frame,'BOTTOM',0,-4)
            if DB.names then frame.zone:SetPoint('TOP',frame.detail,'BOTTOM',0,-3) else frame.zone:SetPoint('TOP',frame,'BOTTOM',0,-4) end
        end
    else frame.pointer:SetTexture(path..'pointer') end
    frame.detail:SetWidth(theme and math.max(260,DB.width) or 450); frame.zone:SetWidth(theme and math.max(240,DB.width) or 400)
    for _,t in ipairs(ticks) do t.line:Hide(); if t.number then t.number:Hide() end end
    frame.zone:SetShown(DB.zone); frame.detail:SetShown(DB.names)
    for _,m in ipairs(markers) do
        m.edgeDistance:ClearAllPoints()
        if theme and theme.distances then m.edgeDistance:SetPoint('BOTTOM',m,'TOP',0,1)
        else m.edgeDistance:SetPoint('TOP',m,'BOTTOM',0,-2) end
    end
    updateHudFonts(); applyColors(); applyMouse()
    frame:SetMovable(true); frame:SetClampedToScreen(true)
    if frame.SetUserPlaced then pcall(frame.SetUserPlaced,frame,false) end
    refreshAppearanceButtons()
    dirty=true; updateVisibility()
end
local function makeFrame()
    frame=CreateFrame('Frame','AzerothCompassHUD',UIParent)
    frame:SetFrameStrata('MEDIUM'); frame:EnableMouse(true); frame:RegisterForDrag('LeftButton')
    frame:SetSize(DB.width,48); frame:SetPoint('TOP',UIParent,'TOP',DB.x,DB.y)
    frame.bg=frame:CreateTexture(nil,'BACKGROUND'); frame.bg:SetAllPoints(); frame.bg:SetTexture(path..'strip')
    frame.themeRail=frame:CreateTexture(nil,'BACKGROUND'); frame.themeRail:SetAllPoints(frame); frame.themeRail:Hide()
    frame.minLine=frame:CreateTexture(nil,'BACKGROUND'); frame.minLine:SetTexture(path..'minimalLine'); frame.minLine:SetPoint('LEFT',frame,'LEFT',10,0); frame.minLine:SetPoint('RIGHT',frame,'RIGHT',-10,0); frame.minLine:SetHeight(6); frame.minLine:Hide()
    frame.minLeft=frame:CreateTexture(nil,'ARTWORK'); frame.minLeft:SetTexture(path..'minimalCap'); frame.minLeft:SetSize(34,22); frame.minLeft:SetPoint('LEFT',frame,'LEFT',-5,0); frame.minLeft:Hide()
    frame.minRight=frame:CreateTexture(nil,'ARTWORK'); frame.minRight:SetTexture(path..'minimalCap'); frame.minRight:SetSize(34,22); frame.minRight:SetPoint('RIGHT',frame,'RIGHT',5,0); frame.minRight:Hide()
    frame.m2Line=line(frame,'BACKGROUND',.76,.74,.70,.72); frame.m2Line:SetPoint('LEFT',frame,'LEFT',20,0); frame.m2Line:SetPoint('RIGHT',frame,'RIGHT',-20,0); frame.m2Line:SetHeight(2); frame.m2Line:Hide()
    frame.m2Core=line(frame,'ARTWORK',.98,.97,.93,.95); frame.m2Core:SetPoint('CENTER',frame,'CENTER',0,0); frame.m2Core:SetSize(94,2); frame.m2Core:Hide()
    frame.m2Glow=frame:CreateTexture(nil,'ARTWORK'); frame.m2Glow:SetTexture(path..'minimalLine'); frame.m2Glow:SetPoint('CENTER',frame,'CENTER',0,0); frame.m2Glow:SetSize(120,10); frame.m2Glow:Hide()
    frame.blobGlow=frame:CreateTexture(nil,'ARTWORK'); frame.blobGlow:SetTexture(path..'questGlow'); frame.blobGlow:SetPoint('LEFT',frame,'LEFT',0,0); frame.blobGlow:SetPoint('RIGHT',frame,'RIGHT',0,0); frame.blobGlow:SetHeight(48); frame.blobGlow:SetVertexColor(.10,.50,1); frame.blobGlow:SetBlendMode('ADD'); frame.blobGlow:Hide()
    frame.blobLine=frame:CreateTexture(nil,'ARTWORK'); frame.blobLine:SetTexture(path..'questGlow'); frame.blobLine:SetPoint('LEFT',frame,'LEFT',0,0); frame.blobLine:SetPoint('RIGHT',frame,'RIGHT',0,0); frame.blobLine:SetHeight(3); frame.blobLine:SetVertexColor(.28,.72,1); frame.blobLine:SetBlendMode('ADD'); frame.blobLine:Hide()
    frame.blobCapLeft=frame:CreateTexture(nil,'ARTWORK',nil,2); frame.blobCapLeft:SetTexture(path..'minimalCap'); frame.blobCapLeft:SetAllPoints(frame.minLeft); frame.blobCapLeft:SetVertexColor(.18,.65,1); frame.blobCapLeft:SetBlendMode('ADD'); frame.blobCapLeft:Hide()
    frame.blobCapRight=frame:CreateTexture(nil,'ARTWORK',nil,2); frame.blobCapRight:SetTexture(path..'minimalCap'); frame.blobCapRight:SetAllPoints(frame.minRight); frame.blobCapRight:SetVertexColor(.18,.65,1); frame.blobCapRight:SetBlendMode('ADD'); frame.blobCapRight:Hide()
    frame.pointer=frame:CreateTexture(nil,'OVERLAY'); frame.pointer:SetTexture(path..'pointer'); frame.pointer:SetSize(14,12); frame.pointer:SetPoint('BOTTOM',frame,'TOP',0,-2)
    frame.centerTick=line(frame,'OVERLAY',.95,.86,.65,1); frame.centerTick:SetSize(2,8); frame.centerTick:SetPoint('TOP',frame,'TOP',0,0)
    frame.heading=label(frame,'',10,'BOTTOM',frame.pointer,'TOP',0,1)
    frame.detail=label(frame,'',12,'TOP',frame,'BOTTOM',0,-4)
    frame.zone=label(frame,'',10,'TOP',frame.detail,'BOTTOM',0,-3); frame.zone:SetTextColor(.72,.73,.72)
    frame.zone:SetWidth(400); frame.detail:SetWidth(450)
    frame.status=label(frame,'Initializing compass...',12,'CENTER',frame,'CENTER',0,0)
    for i=0,23 do
        local t={angle=math.rad(i*15)}
        t.line=line(frame,'ARTWORK',.82,.81,.74,.85); t.line:SetSize(1,i%3==0 and 8 or 4)
        if i%3==0 then
            local names={'N','NE','E','SE','S','SW','W','NW'}
            t.baseSize=i%6==0 and 17 or 12; t.text=font(frame,t.baseSize); t.text:SetText(names[i/3+1]); t.text:SetTextColor(.95,.93,.87)
        else t.number=font(frame,9); t.number:SetText(tostring(i*15)); t.number:Hide()
        end
        ticks[#ticks+1]=t
    end
    for i=1,28 do
        local m=CreateFrame('Frame',nil,frame); m:SetSize(19,19); m:EnableMouse(true)
        -- The best-priority candidate uses slot 1 and stays above lower-priority icons.
        m:SetFrameLevel(frame:GetFrameLevel()+29-i)
        m.icon=m:CreateTexture(nil,'ARTWORK'); m.icon:SetAllPoints()
        m.edgeDistance=label(m,'',10,'TOP',m,'BOTTOM',0,-2); m.edgeDistance:SetTextColor(1,.79,.45); m.edgeDistance:Hide()
        m:SetScript('OnEnter',function(self)
            if DB.clickThrough or not self.data then return end
            GameTooltip:SetOwner(self,'ANCHOR_BOTTOM'); GameTooltip:SetText(self.data.name)
            GameTooltip:AddLine(string.format('%d yd',math.floor(self.data.distance+.5)),.8,.8,.8); if serviceByKind[self.data.kind] then GameTooltip:AddLine('Known service location (QuestieDB)',.72,.72,.72) end; if resourceKinds[self.data.kind] then GameTooltip:AddLine(self.data.resourceMatch and 'Live object matched to a known spawn (estimated)' or (self.data.resourceAge and ('Last seen %ds ago - current presence unverified'):format(self.data.resourceAge) or 'Possible spawn - presence unverified'),.72,.72,.72) end; if canPin(self.data) then GameTooltip:AddLine('Shift + left click: set compass destination',.85,.76,.53) end; GameTooltip:Show()
        end)
        m:SetScript('OnLeave',function() GameTooltip:Hide() end)
        m:SetScript('OnMouseUp',function(self,button)
            if DB.clickThrough then return end
            if button=='LeftButton' and call(IsShiftKeyDown) then pinMarker(self.data)
            elseif button=='RightButton' and menu and type(menu.ToggleMenu)=='function' then menu:ToggleMenu() end
        end)
        m:Hide(); markers[i]=m
    end
    frame:SetScript('OnDragStart',function(self) if not DB.locked and not DB.clickThrough then self:StartMoving() end end)
    frame:SetScript('OnDragStop',function(self)
        self:StopMovingOrSizing()
        local x,y=self:GetCenter(); local pscale=UIParent:GetEffectiveScale(); local s=self:GetEffectiveScale()/pscale
        if x and y then DB.x=DB.snapCenter and 0 or x-UIParent:GetWidth()/(2*s); DB.y=y+self:GetHeight()/2-UIParent:GetHeight()/s end
        apply()
    end)
    frame:SetScript('OnMouseUp',function(_,button) if not DB.clickThrough and button=='RightButton' and menu and type(menu.ToggleMenu)=='function' then menu:ToggleMenu() end end)
end
local function updateArrival(elapsed)
    arrivalPulse=math.max(0,arrivalPulse-elapsed/1.1)
    if not DB.arrivalPulse or preview or not heading or not px or not py or not num(mapW) or not num(mapH) or mapW<=0 or mapH<=0 or not mapID then
        arrivalStates={}; arrivalMap=nil; arrivalPulse=0; arrivalName=nil; return
    end
    if arrivalMap~=mapID then arrivalStates={}; arrivalMap=mapID; arrivalPulse=0; arrivalName=nil end
    local seen=arrivalSeen; for key in pairs(seen) do seen[key]=nil end
    for _,p in ipairs(arrivalPins) do
            local dx,dy=(p.x-px)*mapW,(p.y-py)*mapH
            local dist=math.sqrt(dx*dx+dy*dy)
            local state=arrivalStates[p.key]; seen[p.key]=true
            if not state then state={armed=dist>=18}; arrivalStates[p.key]=state end
            if dist>=18 then state.armed=true end
            if dist<=8 and state.armed then state.armed=false; arrivalPulse=1; arrivalName=p.name end
    end
    for key in pairs(arrivalStates) do if not seen[key] then arrivalStates[key]=nil end end
end
local function drawBlob(elapsed)
    local target=(DB.questGlow and not preview and heading and blobInside) and 1 or 0
    blobLevel=blobLevel+(target-blobLevel)*(1-math.exp(-elapsed*7))
    blobPulse=math.max(0,blobPulse-elapsed/0.85)
    -- A short soft flash at either boundary, followed by a steady blue glow inside.
    local pulse=math.sin(math.pi*blobPulse)*.66
    local strength=DB.questGlow and not preview and heading and clamp(blobLevel*.58+pulse,0,1)*DB.opacity*DB.glowStrength or 0
    local minimal,minimal2=styleFlags()
    local gold=DB.arrivalPulse and not preview and arrivalPulse>0 and strength<=.005
    if gold then strength=math.sin(math.pi*arrivalPulse)*DB.opacity*DB.glowStrength end
    if strength<=.005 and not frame.effectVisible then return end
    frame.effectVisible=strength>.005
    local r,g,b=color(gold and 'arrivalColor' or 'questColor')
    frame.blobGlow:SetVertexColor(r,g,b)
    -- Preserve the original brighter rails and caps at default colors.
    local lr,lg,lb=clamp(r+(gold and 0 or .18),0,1),clamp(g+(gold and .25 or .22),0,1),clamp(b+(gold and .27 or 0),0,1)
    local cr,cg,cb=clamp(r+(gold and 0 or .08),0,1),clamp(g+(gold and .16 or .15),0,1),clamp(b+(gold and .12 or 0),0,1)
    frame.blobLine:SetVertexColor(lr,lg,lb)
    frame.blobCapLeft:SetVertexColor(cr,cg,cb); frame.blobCapRight:SetVertexColor(cr,cg,cb)
    frame.blobGlow:SetAlpha(clamp(strength*(minimal2 and .65 or (minimal and .9 or .82)),0,1))
    frame.blobLine:SetAlpha(clamp(strength*(minimal2 and .88 or 1),0,1))
    frame.blobGlow:SetShown(strength>.005); frame.blobLine:SetShown(strength>.005)
    frame.blobCapLeft:SetAlpha(clamp(strength,0,1)); frame.blobCapRight:SetAlpha(clamp(strength,0,1))
    frame.blobCapLeft:SetShown(minimal and strength>.005); frame.blobCapRight:SetShown(minimal and strength>.005)
end
local function render(elapsed)
    local f=call(GetPlayerFacing)
    lastFacing=num(f) and ('%.3f rad'):format(f) or (type(GetPlayerFacing)=='function' and 'restricted or nil' or 'API missing')
    if preview then f=0 end
    if not num(f) then
        heading=nil; frame.heading:SetText(''); frame.status:SetText('Direction unavailable here'); frame.detail:SetText('')
        for _,t in ipairs(ticks) do t.line:Hide(); if t.text then t.text:Hide() end; if t.number then t.number:Hide() end end
        for _,m in ipairs(markers) do m:Hide(); m.data=nil end
        return
    end
    frame.status:SetText('')
    local target=(-f)%tau
    if not heading or not DB.smooth then heading=target else heading=(heading+wrap(target-heading)*(1-math.exp(-elapsed*22)))%tau end
    local minimal, minimal2 = styleFlags()
    local theme=activeTheme
    local half=math.rad(DB.fov/2); local radius=DB.width/2-(theme and theme.inset or ((minimal and 32) or (minimal2 and 20) or 15))
    frame.heading:SetText(DB.degrees and string.format('%03d°',math.floor(math.deg(heading)+.5)%360) or '')
    for _,t in ipairs(ticks) do
        local delta=wrap(t.angle-heading); local a=edgeAlpha(delta,half)
        if a>0 then
            local x=delta/half*radius; t.line:ClearAllPoints()
            if theme then
                t.line:SetPoint(theme.tickUp and 'BOTTOM' or 'TOP',frame,'CENTER',x,theme.tickY or 0)
                t.line:SetShown(not not theme.tick)
            else t.line:SetPoint('TOP',frame,'TOP',x,-3); t.line:SetShown(not minimal and not minimal2) end
            t.line:SetAlpha(a)
            if t.number then
                t.number:ClearAllPoints(); t.number:SetPoint('CENTER',frame,'CENTER',x,theme and theme.cardY or 0)
                t.number:SetAlpha(a); t.number:SetShown(theme and theme.numbers==true or false)
            end
            if t.text then
                t.text:ClearAllPoints()
                if theme then t.text:SetPoint('CENTER',frame,'CENTER',x,theme.cardY)
                elseif minimal then
                    t.text:SetPoint('CENTER',frame,'CENTER',x,0)
                elseif minimal2 then
                    t.text:SetPoint('CENTER',frame,'CENTER',x,-6)
                else
                    t.text:SetPoint('TOP',frame,'TOP',x,-12)
                end
                t.text:SetAlpha(a); t.text:SetShown(DB.cardinals)
            end
        else t.line:Hide(); if t.text then t.text:Hide() end; if t.number then t.number:Hide() end end
    end
    return half,radius
end
local function renderMarkers(half,radius,elapsed)
    if not half then return end
    for i=#candidates,1,-1 do candidates[i]=nil end
    local best,bestScore
    local edgeLeft,edgeRight,hasTracked
    local density=DB.markerDensity
    local nearest
    if density=="perType" then for k in pairs(nearestByKind) do nearestByKind[k]=nil end end
    if not preview and px and py and num(mapW) and num(mapH) and mapW>0 and mapH>0 then
        for sourceIndex=1,3 do
            local source=sourceIndex==1 and static or (sourceIndex==2 and dynamic or (resources and resources.Pins() or {}))
            for _,p in ipairs(source) do
                local dx,dy=(p.x-px)*mapW,(p.y-py)*mapH
                local dist=math.sqrt(dx*dx+dy*dy); p.distance=dist
                if p.questID and p.questID==trackedQuestID and p.focus then hasTracked=true end
                if ((not resourceKinds[p.kind] or (p.map==mapID and DB[p.kind] and dist<=DB.resourceRange and (not DB.resourceConfirmed or p.resourceMatch))) and dist<=DB.range and (not serviceByKind[p.kind] or dist<=DB.serviceRange)) or p.focus then
                    local delta=dist<2 and 0 or wrap(bearing(dx,dy)-heading)
                    local edge=math.abs(delta)>=half
                    if not edge or (DB.edges and p.focus) then
                        p.delta=delta; p.edge=edge; p.drawX=clamp(delta/half,-1,1)*radius
                        p.score=(p.focus and -10 or (p.resourceMatch and 4 or (p.resourceAge and 10 or kinds[p.kind][5])))*10000+dist
                        candidates[#candidates+1]=p
                        -- Only ordinary visible markers compete for nearest. Focused
                        -- destinations retain their usual visibility and edge behavior.
                        if not p.focus then
                            if density=='closest' then
                                if not nearest or dist<nearest.distance or (dist==nearest.distance and p.key<nearest.key) then nearest=p end
                            elseif density=='perType' then
                                local previous=nearestByKind[p.kind]
                                if not previous or dist<previous.distance or (dist==previous.distance and p.key<previous.key) then nearestByKind[p.kind]=p end
                            end
                        end
                    end
                end
            end
        end
    end
    -- Compact in place before selecting facing labels and edge indicators.
    -- This prevents a hidden pin from stealing the facing enlargement or label.
    local kept=0
    for _,p in ipairs(candidates) do
        if density=='all' or p.focus or (density=='closest' and p==nearest) or (density=='perType' and p==nearestByKind[p.kind]) then
            kept=kept+1; candidates[kept]=p; p.drawOrder=kept
            if p.edge and p.focus then
                local priority=(p.questID==trackedQuestID and p.questID~=nil) and -1000000+p.distance or p.score
                p.edgePriority=priority
                if p.delta<0 then if not edgeLeft or priority<edgeLeft.edgePriority then edgeLeft=p end
                else if not edgeRight or priority<edgeRight.edgePriority then edgeRight=p end end
            end
            local score=math.abs(p.delta)+(p.focus and -.06 or 0)+(resourceKinds[p.kind] and (p.resourceMatch and 0 or (p.resourceAge and .04 or .08)) or 0)
            if not p.edge and math.abs(p.delta)<math.rad(12) and (not bestScore or score<bestScore) then best,bestScore=p,score end
        end
    end
    for i=#candidates,kept+1,-1 do candidates[i]=nil end
    -- Deterministic order for equal scores keeps exact overlaps from flickering.
    table.sort(candidates,function(a,b)
        if a==b then return false end
        if a==best then return true elseif b==best then return false end
        if DB.edgeDetails then
            local ae=(a==edgeLeft or a==edgeRight); local be=(b==edgeLeft or b==edgeRight)
            if ae~=be then return ae end
        end
        if a.score==b.score then return a.drawOrder<b.drawOrder end; return a.score<b.score
    end)
    for k in pairs(nextScales) do nextScales[k]=nil end
    local minimal, minimal2 = styleFlags()
    local ease=1-math.exp(-(elapsed or 1/60)*18)
    local used=0
    local lastLabelX=activeTheme and activeTheme.distances and DB.names and distanceLabelPositions
    if lastLabelX then for i=#lastLabelX,1,-1 do lastLabelX[i]=nil end end
    for _,p in ipairs(candidates) do
        if used<#markers then
            used=used+1
            local m=markers[used]; local k=kinds[p.kind]; m.data=p
            local activeQuest=p.focus and p.questID and (p.kind=='quests' or p.kind=='turnins')
            local base=activeQuest and 1.23 or (p.resourceMatch and 1.18 or 1)
            local goal=base+((p==best) and DB.iconEnlarge*(activeQuest and 1.05 or 1) or 0)
            local fraction
            if DB.distanceScale or (DB.distanceFade and not p.focus and p~=best) then fraction=distanceFraction(p) end
            -- Multiply, rather than replace, the existing quest/resource/facing bonuses.
            local distanceMultiplier=DB.distanceScale and (DB.distanceScaleMax+(DB.distanceScaleMin-DB.distanceScaleMax)*fraction) or 1
            goal=goal*distanceMultiplier
            local scale=markerScales[p.key] or base*distanceMultiplier
            scale=scale+(goal-scale)*ease; nextScales[p.key]=scale
            local theme=activeTheme
            local size=(theme and (p.edge and theme.edgeIcon or theme.icon) or (minimal2 and (p.edge and 13 or 15) or 19))*DB.iconSize*scale
            m:ClearAllPoints()
            if theme then m:SetPoint('CENTER',frame,'CENTER',p.drawX,theme.markerY)
            elseif minimal then
                m:SetPoint('CENTER',frame,'CENTER',p.drawX,16.5)
            elseif minimal2 then
                m:SetPoint('CENTER',frame,'CENTER',p.drawX,1)
            else
                m:SetPoint('CENTER',frame,'BOTTOM',p.drawX,11)
            end
            m:SetSize(size,size)
            local service=serviceByKind[p.kind]; local icon=path..(p.edge and (p.delta<0 and 'left' or 'right') or (p.resourceAge and resourceKinds[p.kind] and (k[1]..'Recent') or k[1])); if not p.edge and service then icon=nativeIcons[p.kind] or ('Interface\\Minimap\\Tracking\\'..service[4]) elseif not p.edge and p.kind=='taxi' then icon=nativeIcons.taxi or 'Interface\\Minimap\\Tracking\\FlightMaster' end; 
            if theme then
                local glyph=p.edge and (p.delta<0 and 'left' or 'right') or (p.kind=='quests' and 'objective' or p.kind=='turnins' and 'turnin' or p.kind)
                icon=path..'Themes\\Icons\\'..theme.family..'\\'..glyph
            end
            if m.lastIcon~=icon then m.icon:SetTexture(icon); m.lastIcon=icon end
            local r,g,b=k[2],k[3],k[4]; if activeQuest then r,g,b=color('trackedColor') elseif p.resourceAge and resourceKinds[p.kind] then r,g,b=1,1,1 end
            if theme and not activeQuest then
                if resourceKinds[p.kind] then if p.resourceAge then r,g,b=.96,.73,.27 end
                else r,g,b=theme.rgb[1],theme.rgb[2],theme.rgb[3] end
            end
            if m.lastR~=r or m.lastG~=g or m.lastB~=b then m.icon:SetVertexColor(r,g,b); m.lastR,m.lastG,m.lastB=r,g,b end
            local alpha=p.edge and .9 or math.max(.15,edgeAlpha(p.delta,half))
            if DB.distanceFade and not p.focus and p~=best then
                alpha=alpha*(1-.65*fraction)
            end
            if resourceKinds[p.kind] and not p.resourceMatch then alpha=alpha*(p.resourceAge and .85 or .38) end
            if DB.focusMode and hasTracked and not activeQuest then alpha=alpha*(p==best and .75 or .35) end
            local edgeLabel=DB.edgeDetails and (p==edgeLeft or p==edgeRight)
            if edgeLabel then
                m.edgeDistance:SetText(string.format('%d yd',math.floor(p.distance+.5)))
                alpha=alpha*(.82+.18*math.sin((call(GetTime) or 0)*4))
            end
            -- Wasteland's instrument layout also supports ordinary distances.
            -- Do not add unreadable overlapping labels; higher-priority pins win.
            local showDistance=edgeLabel
            if lastLabelX then
                local fits=true
                for _,x in ipairs(lastLabelX) do if math.abs(x-p.drawX)<typography.Size(DB,'distance',52) then fits=false; break end end
                if edgeLabel or (fits and not p.edge and DB.names) then
                    showDistance=true; lastLabelX[#lastLabelX+1]=p.drawX
                    if not edgeLabel then m.edgeDistance:SetText(string.format('%d yd',math.floor(p.distance+.5))) end
                end
            end
            m.edgeDistance:SetShown(not not showDistance)
            m:SetAlpha(alpha); m:Show()
        end
    end
    for i=used+1,#markers do markers[i]:Hide(); markers[i].data=nil end
    markerScales,nextScales=nextScales,markerScales
    frame.detail:SetText(preview and 'Preview only — north fixed' or (arrivalPulse>0 and arrivalName and ('|cffffd27aArrived:|r '..arrivalName) or (best and string.format('%s  |cffaaa9a4· %d yd|r',best.name..(resourceKinds[best.kind] and (best.resourceMatch and " |cff8de58c[Matched]|r" or (best.resourceAge and (" |cffdfbd60[Last seen %ds]|r"):format(best.resourceAge) or " |cff999999[Possible]|r")) or ""),math.floor(best.distance+.5)) or '')))
end
local function change(key,value)
    DB[key]=value
    if key=='distanceScale' or key=='distanceFade' or key=='markerDensity' then
        -- Render-only preferences require neither a layout rebuild nor map rescan.
        refreshDensityButtons()
    else apply() end
    if refreshSettings then guarded('Settings refresh',refreshSettings) end
end
local function cycleDensity()
    local current=DB.markerDensity
    change('markerDensity',current=='all' and 'perType' or (current=='perType' and 'closest' or 'all'))
end
local function setAppearance(style, quiet)
    assignStyle(style)
    apply()
    if refreshSettings then guarded('Settings refresh',refreshSettings) end
    if not quiet then printAC((appearanceNames[getStyle()] or 'Classic')..' appearance.') end
end
local function cycleAppearance()
    local s=getStyle()
    for i,id in ipairs(appearanceOrder) do if id==s then setAppearance(appearanceOrder[i%#appearanceOrder+1],true); break end end
    printAC((appearanceNames[getStyle()] or 'Classic')..' appearance.')
end
local function openSettings()
    if appearancePicker then appearancePicker:Hide() end
    if menu then menu:Hide() end
    if category and Settings and Settings.OpenToCategory then Settings.OpenToCategory(category:GetID())
    elseif panel and InterfaceOptionsFrame_OpenToCategory then InterfaceOptionsFrame_OpenToCategory(panel)
    else printAC('Settings unavailable; use /ac debug for details.') end
end
local function resetPosition() DB.x=0; DB.y=-60; apply() end
local function button(parent,text,w,h,fn)
    local b=CreateFrame('Button',nil,parent,'UIPanelButtonTemplate'); b:SetSize(w,h); b:SetText(text); b:SetScript('OnClick',fn); return b
end
-- Direct selector: two columns, no cycling through eleven styles.
local function showAppearancePicker(owner)
    if not owner then cycleAppearance(); return end
    if appearancePicker and appearancePicker:IsShown() and pickerOwner==owner then appearancePicker:Hide(); return end
    if not appearancePicker then
        local f=CreateFrame('Frame',nil,UIParent,'BackdropTemplate'); appearancePicker=f
        f:SetSize(374,218); f:SetFrameStrata('TOOLTIP'); f:SetClampedToScreen(true); f:EnableMouse(true)
        f:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1}); f:SetBackdropColor(.045,.047,.052,.98); f:SetBackdropBorderColor(.54,.48,.35,1)
        local title=label(f,'CHOOSE APPEARANCE',12,'TOPLEFT',f,'TOPLEFT',12,-10); title:SetTextColor(.94,.80,.52)
        f.choices={}
        for i,id in ipairs(appearanceOrder) do
            local selected=id
            local b=button(f,appearanceNames[id],170,25,function() f:Hide(); setAppearance(selected) end)
            b:SetPoint('TOPLEFT',f,'TOPLEFT',12+((i-1)%2)*180,-32-math.floor((i-1)/2)*29); f.choices[id]=b
        end
        if pcall(f.RegisterEvent,f,'GLOBAL_MOUSE_DOWN') then f:SetScript('OnEvent',function(self)
            if self:IsShown() and not self:IsMouseOver() and not (pickerOwner and pickerOwner:IsMouseOver()) then self:Hide() end
        end) end
        f:Hide()
    end
    pickerOwner=owner; appearancePicker:ClearAllPoints(); appearancePicker:SetPoint('TOPLEFT',owner,'BOTTOMLEFT',0,-4)
    for id,b in pairs(appearancePicker.choices) do b:SetText((id==getStyle() and '> ' or '')..appearanceNames[id]) end
    appearancePicker:Show()
end
local tips={
 herbs='Show known herb spawn locations from optional QuestieDB.',ores='Show known mining spawn locations from optional QuestieDB.',resourceConfirmed='Hide possible and last-seen spawns; show only a unique estimated match to the currently detected interaction object.',resourceRange='Maximum resource marker distance. Also limited by the overall tracking distance.',
 enabled='Show or hide the compass. /ac always opens settings.',locked='Prevent dragging the compass. Icons and menus still work.',smooth='Ease direction changes instead of snapping instantly.',hideCombat='Hide the compass during combat.',zone='Show your current subzone or zone below the compass.',names='Show the name and distance of the marker you are facing.',degrees='Show your heading in degrees from north.',edges='Keep focused destinations visible when outside the field of view.',snapCenter='Keep the compass horizontally centered while allowing vertical movement.',questGlow='Illuminate the compass inside the actively tracked quest objective area.',cardinals='Show N, NE, E, SE, S, SW, W and NW. Tick marks and icons remain available.',clickThrough='Allow mouse input to pass through the compass and all its markers. Use /ac to restore interaction.',
 edgeDetails='Show distance and a gentle pulse on the most important destination at either edge.',arrivalPulse='Pulse when approaching a pinned destination or tracked quest turn-in.',focusMode='Dim other markers while a tracked quest is on the current map.',distanceFade='Gradually dim distant non-focused markers, except the marker you are facing.',distanceScale='Smoothly scale icons between the configured nearby maximum and distant minimum. Existing quest, resource and facing size bonuses remain.',distanceScaleMin='Size multiplier at the effective tracking limit. Applies only when distance-based icon scaling is enabled.',distanceScaleMax='Size multiplier at close range. Applies only when distance-based icon scaling is enabled.',markerDensity='All: normal tracking. Closest per type: nearest visible marker in each category. Closest only: nearest ordinary visible marker. Focused quests and destinations are retained in all modes.',
 width='Horizontal width of the compass before UI scaling.',scale='Scale the entire compass, including text and icons.',iconSize='Scale all marker icons relative to the chosen appearance.',iconEnlarge='Extra marker size when facing it. Zero disables the extra enlargement.',opacity='Opacity of the compass artwork, not the marker icons.',textScale='Scale compass direction letters, names, zone text and edge distances.',glowStrength='Adjust the intensity of quest-area and arrival illumination.',fov='Angular field of view across the compass.',range='Maximum ordinary marker distance. Focused destinations can remain visible farther away.',serviceRange='Maximum range for nearby service markers, also limited by tracking distance.',
 quests='Show quest objective pins exposed by the game.',turnins='Show quest turn-in locations.',available='Show available quest pins exposed by the game.',waypoint='Display the existing native map waypoint; does not change it.',poi='Show generic points of interest from native map data.',taxi='Show friendly and neutral flight masters, including undiscovered routes.',party='Show party members when map coordinates are available.',corpse='Show your corpse location when available.',custom='Show the addon-only custom destination. Shift-click a fixed marker or use /ac way.',lowQuests='Include available quest pins identified as trivial.',settlement='Show settlement locations exposed by native map data.',cave='Show cave and mine locations exposed by native map data.',tower='Show tower and fort locations exposed by native map data.',entrance='Show native dungeon and other instance entrances.',raidEntrance='Show native raid entrances when their type is available.',
 barTint='Tint artwork in all appearances. White restores the selected theme palette.',directionColor='Color of the cardinal and intercardinal letters. The default uses the selected theme palette.',trackedColor='Color of the actively tracked quest icon.',questColor='Base color of the quest objective-area glow.',arrivalColor='Base color of the destination arrival pulse.'}
for _,c in ipairs(services) do tips[c[1]]='Show known '..c[2]..' locations when optional QuestieDB data is available.' end
local function tip(widget,title,description)
    widget:SetScript('OnEnter',function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self,'ANCHOR_RIGHT'); GameTooltip:SetText(title)
        GameTooltip:AddLine(description,.92,.92,.92,true); GameTooltip:Show()
    end)
    widget:SetScript('OnLeave',function(self) if GameTooltip then GameTooltip:Hide() end end)
end
local checkID=0
local function check(parent,text,key,x,y,callback)
    checkID=checkID+1
    local b=CreateFrame('CheckButton','AzerothCompassCheck'..checkID,parent,'UICheckButtonTemplate'); b:SetSize(24,24); b:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y)
    local t=label(b,text,12,'LEFT',b,'RIGHT',2,0); t:SetTextColor(.93,.93,.90)
    b:SetHitRectInsets(0,-math.max(0,t:GetStringWidth()+4),0,0)
    b:SetScript('OnClick',function(self) change(key,self:GetChecked() and true or false); if callback then callback() end end)
    b.key=key; tip(b,text,tips[key] or "Show this compass category."); return b
end
local function makeMenu()
    local rows=math.ceil(#categories/2)
    local trackingTop, rowStep = 50, 25
    local dividerY = trackingTop + (rows-1)*rowStep + 24 + 6
    local quickTop = dividerY + 37
    local quickStep, quickRows = 26, 5
    local footerDivider = quickTop + (quickRows-1)*quickStep + 24 + 12
    local menuHeight = footerDivider + 12 + 24 + 12
    menu=CreateFrame('Frame',nil,UIParent,'BackdropTemplate'); menu:SetSize(530,menuHeight); menu:SetFrameStrata('DIALOG'); menu:EnableMouse(true)
    menu:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1,insets={left=1,right=1,top=1,bottom=1}})
    menu:SetBackdropColor(.045,.047,.052,.97); menu:SetBackdropBorderColor(.47,.43,.34,.95); menu:SetClampedToScreen(true)
    local title=label(menu,'AZERIM - COMPASS',13,'TOPLEFT',menu,'TOPLEFT',13,-12); title:SetTextColor(.91,.78,.51)
    local section=label(menu,'TRACKING CATEGORIES',12,'TOPLEFT',menu,'TOPLEFT',12,-31); section:SetTextColor(.83,.76,.57)
    local controls={}
    for i,c in ipairs(categories) do local col=i<=rows and 0 or 1; local row=(i-1)%rows; controls[#controls+1]=check(menu,c[2],c[1],10+260*col,-trackingTop-row*rowStep) end
    local l1=line(menu,'ARTWORK',.5,.46,.35,.6); l1:SetPoint('TOPLEFT',12,-dividerY); l1:SetPoint('TOPRIGHT',-12,-dividerY); l1:SetHeight(1)
    local section2=label(menu,'QUICK OPTIONS',12,'TOPLEFT',menu,'TOPLEFT',12,-(dividerY+15)); section2:SetTextColor(.83,.76,.57)
    controls[#controls+1]=check(menu,'Lock position','locked',10,-(quickTop+0*quickStep))
    controls[#controls+1]=check(menu,'Snap to screen center','snapCenter',270,-(quickTop+0*quickStep))
    controls[#controls+1]=check(menu,'Quest objective area glow','questGlow',10,-(quickTop+1*quickStep))
    controls[#controls+1]=check(menu,'Focus mode','focusMode',270,-(quickTop+1*quickStep))
    controls[#controls+1]=check(menu,'Edge distance and pulse','edgeDetails',10,-(quickTop+2*quickStep))
    controls[#controls+1]=check(menu,'Distance-based fading','distanceFade',270,-(quickTop+2*quickStep))
    controls[#controls+1]=check(menu,'Destination arrival pulse','arrivalPulse',10,-(quickTop+3*quickStep))
    local appearance=button(menu,'',240,22,showAppearancePicker); appearance:SetPoint('TOPLEFT',menu,'TOPLEFT',270,-(quickTop+3*quickStep+1)); appearanceButtons[#appearanceButtons+1]=appearance
    controls[#controls+1]=check(menu,'Distance-based icon scaling','distanceScale',10,-(quickTop+4*quickStep))
    local density=button(menu,'',240,22,cycleDensity); density:SetPoint('TOPLEFT',menu,'TOPLEFT',270,-(quickTop+4*quickStep+1)); densityButtons[#densityButtons+1]=density; tip(density,'Marker density',tips.markerDensity)
    local footerLine=line(menu,'ARTWORK',.5,.46,.35,.6); footerLine:SetPoint('TOPLEFT',12,-footerDivider); footerLine:SetPoint('TOPRIGHT',-12,-footerDivider); footerLine:SetHeight(1)
    local settings=button(menu,'Addon settings',150,24,openSettings); settings:SetPoint('BOTTOMLEFT',10,12)
    local close=button(menu,'Close',76,24,function() menu:Hide() end); close:SetPoint('BOTTOMRIGHT',-10,12)
    function menu:ToggleMenu()
        if appearancePicker then appearancePicker:Hide() end
        if self:IsShown() then self:Hide(); return end
        for _,b in ipairs(controls) do b:SetChecked(DB[b.key]) end
        refreshAppearanceButtons(); refreshDensityButtons()
        self:ClearAllPoints(); self:SetPoint('TOP',frame,'BOTTOM',0,-38); self:Show()
    end
    menu:SetScript('OnHide',function() if appearancePicker then appearancePicker:Hide() end end)
    menu:Hide()
    if type(menu.RegisterEvent)=='function' then
        local ok=pcall(menu.RegisterEvent,menu,'GLOBAL_MOUSE_DOWN')
        if ok then menu:SetScript('OnEvent',function(self)
            if self:IsShown() and not self:IsMouseOver() and not frame:IsMouseOver() and not (appearancePicker and appearancePicker:IsShown() and appearancePicker:IsMouseOver()) then self:Hide(); if appearancePicker then appearancePicker:Hide() end end
        end) end
    end
end
local function chooseColor(key,refresh)
    local picker=ColorPickerFrame
    if not picker then printAC('Color picker unavailable on this client.'); return end
    local r,g,b=color(key)
    local function write(rr,gg,bb)
        if not num(rr) or not num(gg) or not num(bb) then return end
        DB[key]={clamp(rr,0,1),clamp(gg,0,1),clamp(bb,0,1)}
        applyColors(); refresh()
    end
    local function changed()
        local rr,gg,bb=call(picker.GetColorRGB,picker); write(rr,gg,bb)
    end
    local function cancelled() write(r,g,b) end
    if type(picker.SetupColorPickerAndShow)=='function' then
        guarded('Color picker',picker.SetupColorPickerAndShow,picker,{r=r,g=g,b=b,hasOpacity=false,swatchFunc=changed,cancelFunc=cancelled})
    elseif type(picker.SetColorRGB)=='function' and type(picker.GetColorRGB)=='function' then
        guarded('Color picker',function()
            picker:Hide(); picker.func=nil; picker.opacityFunc=nil; picker.cancelFunc=nil
            picker.hasOpacity=false; picker.previousValues={r=r,g=g,b=b}
            picker:SetColorRGB(r,g,b); picker.func=changed; picker.cancelFunc=cancelled; picker:Show()
        end)
    else printAC('Color picker unavailable on this client.') end
end
local function makeSettings()
    panel=CreateFrame('Frame'); panel.name='Azerim - Compass'
    local scroll=CreateFrame('ScrollFrame',nil,panel,'UIPanelScrollFrameTemplate'); scroll:SetPoint('TOPLEFT',8,-8); scroll:SetPoint('BOTTOMRIGHT',-28,8)
    local content=CreateFrame('Frame',nil,scroll); content:SetSize(510,2580); scroll:SetScrollChild(content)
    local title=label(content,'Azerim - Compass',22,'TOPLEFT',content,'TOPLEFT',16,-12); title:SetTextColor(.94,.80,.52)
    label(content,'Skyrim-inspired navigation for WoW: Forever  |  v1.2.1',12,'TOPLEFT',content,'TOPLEFT',16,-41)
    local controls,sliders,swatches={},{},{}
    local refreshTypography,closeFontPicker
    local function addCheck(text,key,x,y) controls[#controls+1]=check(content,text,key,x,y) end
    local function section(text,y)
        local t=label(content,text,14,'TOPLEFT',content,'TOPLEFT',16,y); t:SetTextColor(.94,.80,.52)
        local l=line(content,'ARTWORK',.42,.38,.30,.55); l:SetPoint('TOPLEFT',content,'TOPLEFT',16,y-22); l:SetPoint('TOPRIGHT',content,'TOPRIGHT',-24,y-22); l:SetHeight(1)
        return t
    end
    section('GENERAL',-67)
    addCheck('Enable compass','enabled',16,-95); addCheck('Lock position','locked',260,-95)
    addCheck('Smooth rotation','smooth',16,-124); addCheck('Hide in combat','hideCombat',260,-124)
    addCheck('Show zone name','zone',16,-153); addCheck('Show objective name and distance','names',260,-153)
    addCheck('Show numerical heading','degrees',16,-182); addCheck('Keep focused markers at edges','edges',260,-182)
    addCheck('Snap to screen center','snapCenter',16,-211); addCheck('Quest objective area glow','questGlow',260,-211)
    addCheck('Show cardinal directions','cardinals',16,-240); addCheck('Click-through mode','clickThrough',260,-240)
    section('APPEARANCE',-282)
    local appearance=button(content,'',250,24,showAppearancePicker); appearance:SetPoint('TOPLEFT',content,'TOPLEFT',16,-310); appearanceButtons[#appearanceButtons+1]=appearance; tip(appearance,'Appearance','Choose any of eleven appearances. All navigation options remain available.')
    local jump=button(content,'Typography',220,24,function() scroll:SetVerticalScroll(math.min(2120,scroll:GetVerticalScrollRange())) end); jump:SetPoint('TOPLEFT',content,'TOPLEFT',276,-310); tip(jump,'Typography','Customize individual compass fonts, sizes, outlines, shadows and backdrops.')
    local function slider(text,key,min,max,step,y,format)
        local name=label(content,text,12,'TOPLEFT',content,'TOPLEFT',16,y)
        local value=label(content,'',12,'TOPRIGHT',content,'TOPRIGHT',-25,y)
        local s=CreateFrame('Slider',nil,content,'BackdropTemplate'); s:SetSize(430,18); s:SetPoint('TOPLEFT',content,'TOPLEFT',16,y-20)
        s:SetOrientation('HORIZONTAL'); s:SetMinMaxValues(min,max); s:SetValueStep(step); if s.SetObeyStepOnDrag then pcall(s.SetObeyStepOnDrag,s,true) end
        s:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1}); s:SetBackdropColor(.14,.14,.15,1); s:SetBackdropBorderColor(.33,.33,.34,1)
        s:SetThumbTexture('Interface\\Buttons\\UI-SliderBar-Button-Horizontal'); s:GetThumbTexture():SetSize(20,24); s:EnableMouse(true)
        local entry={widget=s,key=key,value=value,format=format,step=step}; sliders[#sliders+1]=entry
        local function update(v)
            DB[key]=clamp(math.floor(v/step+.5)*step,min,max); value:SetText(format(DB[key]))
            if key=='textScale' then if activeTheme then apply() else updateHudFonts() end; if refreshTypography then refreshTypography() end
            elseif key~='iconSize' and key~='iconEnlarge' and key~='glowStrength' and key~='distanceScaleMin' and key~='distanceScaleMax' then
                local wasDirty=dirty; apply()
                if key~='range' and key~='serviceRange' and key~='resourceRange' then dirty=wasDirty end
            end
        end
        s:SetScript('OnValueChanged',function(_,v) if not panel.syncing then update(v) end end)
        tip(s,text,tips[key])
        local reset=CreateFrame('Button',nil,content); reset:SetSize(22,22); reset:SetPoint('LEFT',s,'RIGHT',8,0)
        reset:SetNormalTexture(path..'reset'); reset:SetHighlightTexture(path..'reset','ADD')
        reset:SetScript('OnClick',function() panel.syncing=true; s:SetValue(defaults[key]); panel.syncing=false; update(defaults[key]) end)
        tip(reset,'Reset '..text,'Restore the default: '..format(defaults[key]))
    end
    slider('Width','width',320,900,10,-348,function(v) return ('%d px'):format(v) end)
    slider('Scale','scale',.6,1.5,.05,-403,function(v) return ('%d%%'):format(math.floor(v*100+.5)) end)
    slider('Icon size','iconSize',.5,2,.05,-458,function(v) return ('%d%%'):format(math.floor(v*100+.5)) end)
    slider('Icon enlargement when facing','iconEnlarge',0,1,.05,-513,function(v) return ('+%d%%'):format(math.floor(v*100+.5)) end)
    slider('Bar opacity','opacity',0,1,.05,-568,function(v) return ('%d%%'):format(math.floor(v*100+.5)) end)
    slider('Text size','textScale',.8,1.5,.05,-623,function(v) return ('%d%%'):format(math.floor(v*100+.5)) end)
    slider('Glow intensity','glowStrength',.25,1.5,.05,-678,function(v) return ('%d%%'):format(math.floor(v*100+.5)) end)
    slider('Horizontal field of view','fov',90,240,10,-733,function(v) return ('%d°'):format(v) end)
    slider('Tracking distance','range',100,10000,100,-788,function(v) return ('%d yd'):format(v) end)
    slider('Nearby service distance','serviceRange',50,1500,50,-843,function(v) return ('%d yd'):format(v) end)
    section('COLORS',-901)
    local function swatch(text,key,x,y)
        local b=CreateFrame('Button',nil,content,'BackdropTemplate'); b:SetSize(26,20); b:SetPoint('TOPLEFT',content,'TOPLEFT',x,y)
        b:SetBackdrop({bgFile=path..'solid',edgeFile=path..'solid',edgeSize=1}); b:SetBackdropBorderColor(.65,.60,.49,1)
        local t=label(b,text,12,'LEFT',b,'RIGHT',7,0)
        b:SetHitRectInsets(0,-t:GetStringWidth()-8,0,0)
        local function refresh() local r,g,bb=color(key); b:SetBackdropColor(r,g,bb,1) end
        swatches[#swatches+1]=refresh; refresh()
        b:SetScript('OnClick',function() chooseColor(key,refresh) end); tip(b,text,tips[key])
    end
    swatch('Compass bar tint','barTint',16,-929); swatch('Direction letters','directionColor',260,-929)
    swatch('Tracked quest','trackedColor',16,-959); swatch('Quest area glow','questColor',260,-959)
    swatch('Arrival pulse','arrivalColor',16,-989)
    section('IMMERSIVE NAVIGATION',-1032)
    addCheck('Edge distance and pulse','edgeDetails',16,-1060); addCheck('Destination arrival pulse','arrivalPulse',260,-1060)
    addCheck('Focus mode','focusMode',16,-1089); addCheck('Distance-based fading','distanceFade',260,-1089)
    addCheck('Distance-based icon scaling','distanceScale',16,-1118)
    local density=button(content,'',225,24,cycleDensity); density:SetPoint('TOPLEFT',content,'TOPLEFT',260,-1118); densityButtons[#densityButtons+1]=density; tip(density,'Marker density',tips.markerDensity)
    slider('Distance scaling minimum (far)','distanceScaleMin',.25,1,.05,-1160,function(v) return ('%d%%'):format(math.floor(v*100+.5)) end)
    slider('Distance scaling maximum (near)','distanceScaleMax',1,2,.05,-1215,function(v) return ('%d%%'):format(math.floor(v*100+.5)) end)
    section('TRACKING CATEGORIES',-1293)
    for i,c in ipairs(categories) do local col=(i-1)%2; local row=math.floor((i-1)/2); addCheck(c[2],c[1],16+244*col,-1321-row*29) end
    local note=label(content,'Service pins require optional QuestieDB (contract 4+).\nKnown locations, not live minimap dots.\nLandmarks and entrances depend on native map data.\nCompass tracking is independent of your minimap settings.',12,'TOPLEFT',content,'TOPLEFT',16,-1714); note:SetJustifyH('LEFT'); note:SetTextColor(.69,.69,.69)
    local providerLabel=label(content,'',11,'TOPLEFT',content,'TOPLEFT',16,-1792); providerLabel:SetTextColor(.83,.76,.57)
    section('RESOURCE TRACKING (QUESTIEDB)',-1830)
    addCheck('Only show matched resources','resourceConfirmed',16,-1858)
    slider('Resource tracking distance','resourceRange',25,300,25,-1895,function(v) return ('%d yd'):format(v) end)
    local resourceNote=label(content,'Faded = possible spawn. Bright = estimated live match.\nGold = last seen within 60s; current presence unknown.\nRequires QuestieDB. Diagnostics: /ac resources',11,'TOPLEFT',content,'TOPLEFT',16,-1950); resourceNote:SetJustifyH('LEFT'); resourceNote:SetTextColor(.69,.69,.69)
    local resourceLabel=label(content,'',11,'TOPLEFT',content,'TOPLEFT',16,-2002); resourceLabel:SetTextColor(.83,.76,.57)
    local reset=button(content,'Reset position',140,26,resetPosition); reset:SetPoint('TOPLEFT',16,-2030); tip(reset,'Reset position','Move the compass to its original position without changing other settings.')
    local unlock=button(content,'Reset all settings',150,26,function() for k,v in pairs(defaults) do DB[k]=v end; validateColors(true); typography.Validate(DB,true); DB.customPoint=nil; arrivalStates={}; arrivalPulse=0; arrivalName=nil; apply(); refreshSettings() end); unlock:SetPoint('LEFT',reset,'RIGHT',10,0); tip(unlock,'Reset all settings','Restore all addon defaults, including colors and the current custom destination.')
    label(content,'Right-click for tracking options. Shift-click a fixed marker to pin it.\n/ac opens settings, even in click-through mode. /ac clear removes the pin.',11,'TOPLEFT',content,'TOPLEFT',16,-2072)
    section('TYPOGRAPHY',-2128)
    refreshTypography,closeFontPicker=typography.Build(content,DB,function()
        local wasDirty=dirty; apply(); dirty=wasDirty
    end,function() return activeTheme and activeTheme.font end)
    refreshSettings=function()
        panel.syncing=true
        providerLabel:SetText(providerStatus)
        resourceLabel:SetText(resources and resources.Status() or "Resource module unavailable")
        for _,b in ipairs(controls) do b:SetChecked(DB[b.key]) end
        for _,s in ipairs(sliders) do s.widget:SetValue(DB[s.key]); s.value:SetText(s.format(DB[s.key])) end
        for _,refresh in ipairs(swatches) do refresh() end
        refreshAppearanceButtons(); refreshDensityButtons()
        if refreshTypography then refreshTypography() end
        panel.syncing=false
    end
    panel:SetScript('OnShow',refreshSettings); panel:SetScript('OnHide',function() if appearancePicker then appearancePicker:Hide() end; if closeFontPicker then closeFontPicker() end end); refreshSettings()
    if Settings and type(Settings.RegisterCanvasLayoutCategory)=='function' and type(Settings.RegisterAddOnCategory)=='function' then
        category=Settings.RegisterCanvasLayoutCategory(panel,'Azerim - Compass'); Settings.RegisterAddOnCategory(category)
    elseif type(InterfaceOptions_AddCategory)=='function' then InterfaceOptions_AddCategory(panel) end
end
local function slash(msg)
    msg=msg or ''; local cmd,rest=msg:match('^%s*(%S*)%s*(.-)%s*$'); cmd=cmd:lower()
    if cmd=='' or cmd=='settings' then openSettings()
    elseif cmd=='lock' then change('locked',not DB.locked); printAC(DB.locked and 'Position locked.' or 'Position unlocked; drag the bar.')
    elseif cmd=='center' then change('snapCenter',not DB.snapCenter); printAC(DB.snapCenter and 'Horizontal center snap enabled.' or 'Horizontal center snap disabled.')
    elseif cmd=='toggle' then change('enabled',not DB.enabled)
    elseif cmd=='reset' then resetPosition(); printAC('Position reset.')
    elseif cmd=='clear' then DB.customPoint=nil; arrivalStates={}; arrivalPulse=0; arrivalName=nil; dirty=true; printAC('Custom waypoint cleared.')
    elseif cmd=='way' then
        local x,y,name=rest:match('^(%d+%.?%d*)[%s,]+(%d+%.?%d*)%s*(.*)$'); x,y=tonumber(x),tonumber(y)
        refreshMap()
        if x and y and x>=0 and x<=100 and y>=0 and y<=100 and (x~=0 or y~=0) and mapID then
            DB.customPoint={map=mapID,x=x/100,y=y/100,name=name~='' and name or 'Custom waypoint'}; arrivalStates={}; arrivalPulse=0; arrivalName=nil; DB.custom=true; dirty=true; if refreshSettings then guarded('Settings refresh',refreshSettings) end; printAC(('Waypoint set: %.1f, %.1f'):format(x,y))
        else printAC('Usage: /ac way 42.5 67.2 Optional name (current zone)') end
    elseif cmd=='minimal' then
        setAppearance(getStyle()=='minimal' and 'classic' or 'minimal')
    elseif cmd=='minimal2' then
        setAppearance(getStyle()=='minimal2' and 'classic' or 'minimal2')
    elseif cmd=='style' then
        local style = (rest or ''):lower()
        if appearanceNames[style] then setAppearance(style) else printAC('Usage: /ac style '..styleUsage) end
    elseif cmd=='preview' then
        preview=not preview; heading=nil; printAC(preview and 'Preview ON: fixed north, no tracking.' or 'Preview OFF: live facing.'); if preview then frame.detail:Show() else frame.detail:SetShown(DB.names) end
    elseif cmd=='resources' then
        if resources then
            guarded('Resource diagnostic map',refreshMap)
            guarded('Resource sample',resources.Sample,DB,mapID,px,py,mapW,mapH)
            printAC(resources.Status()); printAC(resources.Debug())
            printAC('Herbs='..tostring(DB.herbs)..' | Ore='..tostring(DB.ores)..' | Matched only='..tostring(DB.resourceConfirmed)..' | Range='..DB.resourceRange)
        else printAC('Resource module unavailable') end
    elseif cmd=='debug' then
        printAC('v1.2.1 | HUD: '..tostring(ready)..' | Menu: '..tostring(menu and type(menu.ToggleMenu)=='function' or false)..' | Settings: '..tostring(refreshSettings~=nil)..' | Last facing: '..lastFacing)
        guarded('Native icon lookup',refreshNative); guarded('Map position',refreshMap); guarded('Map pins',rebuild); printAC(providerStatus); printAC('Style: '..tostring(getStyle())..' | Center snap: '..tostring(DB.snapCenter)..' | Text size: '..tostring(DB.textScale)..' | Glow: '..tostring(DB.glowStrength))
        for _,stage in ipairs(issueOrder) do printAC(stage..': '..issues[stage]) end
        if #issueOrder==0 then printAC('No caught errors.') end
        printAC('Navigation: focus='..tostring(DB.focusMode)..' | distance fade='..tostring(DB.distanceFade)..' | distance scale='..tostring(DB.distanceScale)..(' (%d%%–%d%%)'):format(math.floor(DB.distanceScaleMin*100+.5),math.floor(DB.distanceScaleMax*100+.5))..' | density='..DB.markerDensity..' | edge details='..tostring(DB.edgeDetails)..' | arrival='..tostring(DB.arrivalPulse))
        printAC('Quest blob: '..tostring(blobQuest)..' | Inside: '..tostring(blobInside)..' | '..blobSource)
        printAC('Preview: '..tostring(preview)); local counts={}; for _,p in ipairs(static) do counts[p.kind]=(counts[p.kind] or 0)+1 end
        local f=call(GetPlayerFacing); printAC('Map: '..tostring(mapID)..' | Facing: '..(num(f) and ('%.2f'):format(f) or 'unavailable')..' | Pins: '..#static)
        if px and py then printAC(('Position: %.2f, %.2f'):format(px*100,py*100)) end
        for _,c in ipairs(categories) do printAC(c[2]..': '..(counts[c[1]] or 0)) end
        printAC('Flight masters filtered: opposing='..taxiOpposing..' | unknown faction='..taxiUnknown)
        if resources then printAC(resources.Status()); printAC(resources.Debug()) end
        local h=_G.AzerimCollection; printAC('Collection: '..(type(h)=='table' and tostring(h.revision or '?') or 'unavailable'))
    else printAC('/ac settings | lock | center | toggle | reset | way X Y [name] | clear | minimal | minimal2 | style NAME | preview | resources | debug') end
end
local driver=CreateFrame('Frame'); driver:RegisterEvent('ADDON_LOADED')
local mapTimer,posTimer,partyTimer,scanTimer,drawTimer,drawElapsed=0,0,0,0,0,0
-- Preserve fractional time so high-FPS clients do not lose entire update intervals.
local MAP_INTERVAL,POSITION_INTERVAL,PARTY_INTERVAL,DRAW_INTERVAL=.15,1/60,.05,1/120
local function onUpdate(_,elapsed)
    if not ready then return end
    if providerJob or not providerStarted then guarded('Service index',stepProvider,elapsed) end
    if not frame:IsShown() then if resources then resources.Clear() end; return end
    if resources and (DB.herbs or DB.ores) then guarded('Resource index',resources.Step,elapsed,DB) end
    mapTimer=mapTimer+elapsed; posTimer=posTimer+elapsed; partyTimer=partyTimer+elapsed
    scanTimer=scanTimer+elapsed; drawTimer=drawTimer+elapsed; drawElapsed=drawElapsed+elapsed
    -- Resolve map and zone at the old rate. Sample player position up to 60 Hz.
    if mapTimer>=MAP_INTERVAL then
        mapTimer=mapTimer%MAP_INTERVAL
        if not guarded('Map position',refreshMap) then px,py=nil,nil end
        posTimer=posTimer%POSITION_INTERVAL
        guarded('Quest blob state',refreshBlob)
        guarded('Zone text',function()
            local z=call(GetSubZoneText); if not z or z=='' then z=call(GetZoneText) end; frame.zone:SetText(str(z) or '')
        end)
    elseif posTimer>=POSITION_INTERVAL then
        posTimer=posTimer%POSITION_INTERVAL
        if not guarded('Player position',refreshPosition) then px,py=nil,nil end
    end
    if partyTimer>=PARTY_INTERVAL then
        partyTimer=partyTimer%PARTY_INTERVAL
        guarded('Party positions',refreshParty)
    end
    if dirty or scanTimer>=3 then
        scanTimer=0; dirty=false
        guarded('Map pins',rebuild)
    end
    if resources then
        resourceTimer=resourceTimer+elapsed
        if resourceTimer>=.2 then
            resourceTimer=resourceTimer%.2
            if not guarded('Resource sample',resources.Sample,DB,mapID,px,py,mapW,mapH) then resources.Clear() end
        end
    end
    -- Render after position sampling; actual elapsed time controls rotation smoothing.
    if drawTimer>=DRAW_INTERVAL then
        local dt=drawElapsed; drawElapsed=0; drawTimer=drawTimer%DRAW_INTERVAL
        local half,radius
        local drawn=guarded('Direction draw',function() half,radius=render(dt) end)
        guarded('Destination arrival',updateArrival,dt)
        guarded('Quest area glow',drawBlob,dt)
        if drawn and half then guarded('Marker draw',renderMarkers,half,radius,dt) end
        if typography.HasBackdrops() then guarded('Text backdrops',typography.SyncBackdrops) end
    end
end
local events={'PLAYER_INSIDE_QUEST_BLOB_STATE_CHANGED','PLAYER_ENTERING_WORLD','MINIMAP_UPDATE_TRACKING','ZONE_CHANGED','ZONE_CHANGED_INDOORS','ZONE_CHANGED_NEW_AREA','QUEST_LOG_UPDATE','QUEST_WATCH_LIST_CHANGED','QUEST_POI_UPDATE','SUPER_TRACKING_CHANGED','USER_WAYPOINT_UPDATED','AREA_POIS_UPDATED','TAXIMAP_OPENED','TAXI_NODE_STATUS_CHANGED','GROUP_ROSTER_UPDATE','PLAYER_DEAD','PLAYER_ALIVE','PLAYER_UNGHOST','PLAYER_REGEN_DISABLED','PLAYER_REGEN_ENABLED'}
driver:SetScript('OnEvent',function(self,event,arg,arg2)
    if event=='ADDON_LOADED' then
        if arg~=ADDON then if ready then guarded('Font refresh',updateHudFonts); typography.Watch(function() guarded('SharedMedia font refresh',updateHudFonts) end) end; return end
        AzerothCompassDB=type(AzerothCompassDB)=='table' and AzerothCompassDB or {}; DB=AzerothCompassDB
        if not appearanceNames[DB.style] then DB.style = DB.minimal and 'minimal' or 'classic' end
        if DB.poi==false then for _,c in ipairs(landmarkKinds) do if DB[c[1]]==nil then DB[c[1]]=false end end end
        for k,v in pairs(defaults) do if type(DB[k])~=type(v) then DB[k]=v end end
        if not densityNames[DB.markerDensity] then DB.markerDensity=defaults.markerDensity end
        DB.minimal = (DB.style=='minimal'); validateColors(false); typography.Validate(DB,false)
        for _,b in ipairs({{'width',320,900},{'scale',.6,1.5},{'opacity',0,1},{'fov',90,240},{'range',100,10000},{'serviceRange',50,1500},{'iconSize',.5,2},{'iconEnlarge',0,1},{'textScale',.8,1.5},{'glowStrength',.25,1.5},{'resourceRange',25,300},{'distanceScaleMin',.25,1},{'distanceScaleMax',1,2}}) do local k=b[1]; DB[k]=num(DB[k]) and clamp(DB[k],b[2],b[3]) or defaults[k] end
        if not num(DB.x) then DB.x=0 end; if not num(DB.y) then DB.y=-60 end
        SLASH_AZEROTHCOMPASS1='/ac'; SLASH_AZEROTHCOMPASS2='/azerothcompass'; SlashCmdList.AZEROTHCOMPASS=slash
        for _,e in ipairs(events) do pcall(self.RegisterEvent,self,e) end
        guarded('Native icon lookup',refreshNative)
        ready=guarded('HUD setup',makeFrame)
        if ready then
            guarded('HUD layout',apply)
            typography.Watch(function() guarded('SharedMedia font refresh',updateHudFonts) end)
            guarded('Initial direction draw',render,0)
            self:SetScript('OnUpdate',onUpdate)
        end
        if not guarded('Context menu setup',makeMenu) then if menu then menu:Hide() end; menu=nil end
        guarded('Settings setup',makeSettings)
        if type(private)=='table' and type(private.RegisterCollection)=='function' then
            guarded('Collection registration',private.RegisterCollection,{
                isEnabled=function() return DB and DB.enabled==true end,
                setEnabled=function(value)
                    if type(value)~='boolean' or not DB or not ready or call(InCombatLockdown) then return false end
                    change('enabled',value); return true
                end,
                status=function()
                    if not ready then return 'HUD unavailable | /ac debug for details' end
                    if not DB.enabled then return 'Compass disabled' end
                    if DB.hideCombat and call(InCombatLockdown) then return 'Compass hidden in combat' end
                    return 'Compass enabled | '..(appearanceNames[getStyle()] or 'Classic')
                end,
                openSettings=function()
                    if call(InCombatLockdown) or not (category or (panel and InterfaceOptionsFrame_OpenToCategory)) then return false end
                    openSettings(); return true
                end,
            })
        end
    elseif event=='PLAYER_INSIDE_QUEST_BLOB_STATE_CHANGED' then
        if ready and num(arg) and clean(arg2) then guarded('Quest blob event',refreshBlob,arg,arg2) end
    else
        dirty=true
        if event=='MINIMAP_UPDATE_TRACKING' or event=='PLAYER_ENTERING_WORLD' then guarded('Native icon lookup',refreshNative) end
        if ready and event=='PLAYER_ENTERING_WORLD' then guarded('Font refresh',updateHudFonts) end
        if ready and (event=='SUPER_TRACKING_CHANGED' or event=='PLAYER_ENTERING_WORLD' or event=='ZONE_CHANGED_NEW_AREA') then
            if event~='SUPER_TRACKING_CHANGED' then blobQuest=nil; blobSource='waiting for blob state'; setBlobInside(false) end
            guarded('Quest blob state',refreshBlob)
        end
        if ready and (event=='PLAYER_REGEN_DISABLED' or event=='PLAYER_REGEN_ENABLED') then updateVisibility() end
    end
end)
