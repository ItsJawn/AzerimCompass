-- Azerim Collection embedded host, API major 1. Identical copy in each Azerim module.
-- First compatible host owns the frame and slash command; never replace another host.
local addonName=...
local MEDIA='Interface\\AddOns\\'..(type(addonName)=='string' and addonName or '')..'\\Collection\\Assets\\'
local existing=_G.AzerimCollection
if existing~=nil then return end
local H={api=1,revision=4,_owner=addonName}
_G.AzerimCollection=H
local modules,patches={},{}
local function call(fn,...)
 if type(fn)~='function' then return nil end
 local ok,a,b=pcall(fn,...)
 if not ok then return nil end
 if type(issecretvalue)=='function' then if issecretvalue(a) then a=nil end; if issecretvalue(b) then b=nil end end
 return a,b
end
local function msg(s) print('|cffd4b783Azerim:|r '..s) end
local function locked() return call(InCombatLockdown)==true end
local function register(reg,entry)
 if type(entry)~='table' or type(entry.id)~='string' or not entry.id:match('^[%w_-]+$') or type(entry.name)~='string' then return false end
 if reg[entry.id] then return false end
 reg[entry.id]=entry
 if H.Refresh and not locked() then H.Refresh() end
 return true
end
function H.RegisterModule(entry)
 if type(entry)~='table' or type(entry.openSettings)~='function' then return false end
 return register(modules,entry)
end
function H.RegisterPatch(entry) return register(patches,entry) end
function H.HasModule(id) return modules[id]~=nil end
function H.ReadCapability(id,name)
 local m=modules[id]; local fn=m and m.capabilities and m.capabilities[name]
 return call(fn)
end
local function loaded(name)
 local fn=(C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
 local a,b=call(fn,name); return b==true or (b==nil and a==true)
end
local function compassName()
 for _,name in ipairs({'AzerothCompass','AzerimCompass'}) do if loaded(name) then return name end end
end
local function legacySettings()
 -- Never dispatch unrelated slash commands or guess SavedVariable structure.
 if not compassName() then return false end
 local handler
 for key,fn in pairs(SlashCmdList or {}) do
  if type(key)=='string' and type(fn)=='function' then
   for i=1,12 do
    local alias=_G['SLASH_'..key..i]
    if not alias then break end
    if type(alias)=='string' and alias:lower()=='/ac' then
     if handler and handler~=fn then msg('Multiple /ac handlers detected; open Compass manually.'); return false end
     handler=fn
    end
   end
  end
 end
 if handler then return pcall(handler,'') end
 msg('Open Compass with /ac. Its settings handler could not be located.'); return false
end
local function legacy()
 local name=compassName(); if not name or modules.compass then return nil end
 local version=call((C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata,name,'Version') or '1.x'
 return {id='compass',name='Compass',version=version,description='Skyrim-inspired navigation and landmarks.',legacy=true,openSettings=legacySettings,status=function() return 'Loaded | module update needed' end}
end
local function getModule(id) return modules[id] or (id=='compass' and legacy()) end
local function list(reg)
 local t={} for _,m in pairs(reg) do t[#t+1]=m end
 table.sort(t,function(a,b) return a.name==b.name and a.id<b.id or a.name<b.name end); return t
end
local function moduleList()
 local t=list(modules); local c=legacy(); if c then t[#t+1]=c end
 table.sort(t,function(a,b) return a.name==b.name and a.id<b.id or a.name<b.name end); return t
end
function H.OpenModule(id)
 if locked() then msg('Open settings outside combat.'); return false end
 local m=getModule(id); if not m then msg('Module is not loaded: '..tostring(id)); return false end
 local ok,result=pcall(m.openSettings)
 if not ok or result==false then if not m.legacy then msg('Module settings unavailable.') end; return false end
 if H.Hide then H.Hide() end; return true
end
local function toggle(id)
 if locked() then msg('Change module settings outside combat.'); return end
 local m=getModule(id); if not m then return end
 local enabled=call(m.isEnabled)
 if type(enabled)~='boolean' or type(m.setEnabled)~='function' then return end
 local ok,result=pcall(m.setEnabled,not enabled); if not ok or result==false then msg('Module setting was not changed.') end
 if H.Refresh then H.Refresh() end
end
local function quick(id)
 if locked() then msg('Use module controls outside combat.'); return end
 local m=getModule(id); if m and type(m.quickAction)=='function' then local ok=pcall(m.quickAction); if not ok then msg('Module action unavailable.') end end
 if H.Refresh then H.Refresh() end
end
local function patchList()
 local t=list(patches)
 if not patches['compass-minimap'] and (getModule('compass') or modules.minimap) then
  t[#t+1]={id='compass-minimap',name='Compass + Minimap',description='Shared positioning is available to compatible modules; facing is not supplied.',status=function()
   if not modules.minimap or not getModule('compass') then return 'Not connected | both addons required' end
   if not modules.compass then return 'Not connected | Compass module update required' end
   return 'Not connected | compatibility adapter not registered'
  end}
 end
 return t
end

-- Private UI bridge; adapters should use the public API only.
H._uiBridge={media=MEDIA,call=call,msg=msg,locked=locked,moduleList=moduleList,patchList=patchList,toggle=toggle,quick=quick}
SLASH_AZERIMCOLLECTION1='/azerim'
SlashCmdList.AZERIMCOLLECTION=function(arg)
 local cmd=(arg or ''):match('^%s*(%S*)'):lower()
 if getModule(cmd) then H.OpenModule(cmd)
 elseif cmd=='toggle' then local m=modules.minimap; if m and not locked() then call(m.toggleOverlay) elseif locked() then msg('Toggle outside combat.') end
 elseif H.Open then H.Open() end
end
