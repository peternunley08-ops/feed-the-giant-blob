--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BabySpecies = require(ReplicatedStorage.Shared.BabySpecies)
local BabyLooks = require(script.Parent.BabyLooks)

return function()
	local illustrated = 0
	for id in BabySpecies do
		local body = Instance.new("Part")
		BabyLooks.Apply(body, id)
		for _, detail in body:GetChildren() do
			assert(
				detail:IsA("BasePart") and not detail.CanCollide and not detail.CanQuery,
				"decoration should be non-interactive"
			)
			assert(
				detail:FindFirstChildOfClass("WeldConstraint"),
				"decoration should follow the body"
			)
		end
		if #body:GetChildren() > 0 then
			illustrated += 1
		end
		body:Destroy()
	end
	assert(illustrated >= 52, "species should have their own details")
end
