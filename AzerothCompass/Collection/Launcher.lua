-- Shared native AddOn Compartment launcher. No minimap frame manipulation.
-- May add the launcher to an older API-1 host without replacing its UI.
local addonName=...
local H=_G.AzerimCollection
if type(H)~='table' or H.api~=1 or type(H.Open)~='function' or H._compartmentLauncher then return end
if type(addonName)~='string' then return end
local state={status='waiting'}
H._compartmentLauncher=state
local icon='Interface\\AddOns\\'..addonName..'\\Collection\\Assets\\compass'
local events=CreateFrame('Frame')
local function stopEvents() events:UnregisterAllEvents(); events:SetScript('OnEvent',nil) end
local function register()
 if state.status~='waiting' then return end
 if type(InCombatLockdown)=='function' and InCombatLockdown() then return end
 local drawer=_G.AddonCompartmentFrame
 if not drawer or type(drawer.RegisterAddon)~='function' then return end
 -- Set before invoking the API to prevent duplicate registration, even on re-entry.
 state.status='registering'
 local ok,result=pcall(drawer.RegisterAddon,drawer,{
  text='Azerim Collection',icon=icon,notCheckable=true,
  func=function() H.Open() end,
 })
 state.status=(ok and result~=false) and 'registered' or 'unavailable'
 -- Do not retry an API failure: it may already have inserted an entry.
 stopEvents()
end
events:SetScript('OnEvent',register)
events:RegisterEvent('PLAYER_LOGIN')
events:RegisterEvent('ADDON_LOADED')
events:RegisterEvent('PLAYER_REGEN_ENABLED')
-- Also supports loading after login. No OnUpdate or recurring timer.
if type(IsLoggedIn)=='function' and IsLoggedIn() then register() end
