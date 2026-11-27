-- Register the real Compass module after its settings and SavedVariables are ready.
local addonName, private = ...
if type(private)~='table' then return end
function private.RegisterCollection(callbacks)
    local H=_G.AzerimCollection
    if type(H)~='table' or H.api~=1 or type(H.RegisterModule)~='function' then return false end
    return H.RegisterModule({
        id='compass', name='Compass', version='1.1.0',
        description='Skyrim-inspired navigation, quests and landmarks.',
        icon='Interface\\AddOns\\'..addonName..'\\Media\\icon',
        isEnabled=callbacks.isEnabled, setEnabled=callbacks.setEnabled,
        status=callbacks.status, openSettings=callbacks.openSettings,
    })
end
