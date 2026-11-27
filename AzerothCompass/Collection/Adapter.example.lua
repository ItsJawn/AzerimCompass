-- EXAMPLE ONLY: copy into a module-specific adapter and wire actual callbacks.
-- Load after Collection/Core.lua, Collection/UI.lua and the module's code.
local addonName = ...
local function RegisterExample(callbacks)
 local H = _G.AzerimCollection
 if type(H) ~= "table" or H.api ~= 1 or type(H.RegisterModule) ~= "function" then return false end
 return H.RegisterModule({
  id = "example", -- choose a unique stable ID
  name = "Example",
  version = "1.0.0",
  description = "Describe the module in one short sentence.",
  icon = "Interface\\AddOns\\" .. addonName .. "\\Collection\\Assets\\mark",
  openSettings = callbacks.openSettings, -- required; false on refusal
  isEnabled = callbacks.isEnabled, -- optional; returns boolean
  setEnabled = callbacks.setEnabled, -- optional; receives boolean
  status = callbacks.status, -- optional; "Ready | details"
  quickLabel = callbacks.quickLabel,
  quickAction = callbacks.quickAction,
  capabilities = callbacks.capabilities, -- optional table of read-only snapshot getters
 })
end
-- Replace this example with a call to RegisterExample using real module callbacks.
-- Keep module SavedVariables independent; callbacks must enforce their own safety.
-- Optional interoperability: H.ReadCapability("other-id", "capability-name")
-- Register a patch only when its adapter actually exists (see API.txt).
