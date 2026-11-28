--!strict

local Startup = {}
-- Longer than PlayerData's 15 second load, so a late profile still reaches the HUD.
local WAIT_SECONDS = 20

function Startup.Wait(parent: Instance?, name: string, component: string): Instance?
	if not parent then
		return nil
	end

	local child = parent:WaitForChild(name, WAIT_SECONDS)
	if not child then
		warn(("[%s] Timed out waiting for %s.%s"):format(component, parent:GetFullName(), name))
	end
	return child
end

return table.freeze(Startup)
