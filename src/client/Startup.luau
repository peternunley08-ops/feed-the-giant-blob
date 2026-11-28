--!strict

local Startup = {}
local WAIT_SECONDS = 10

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
