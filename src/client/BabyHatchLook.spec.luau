--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BabySpecies = require(ReplicatedStorage.Shared.BabySpecies)
local BabyHatchLook = require(script.Parent.BabyHatchLook)

return function()
	local card = Instance.new("TextLabel")
	BabyHatchLook.Show(card, "Greatling", BabySpecies.Greatling, true)
	local viewport = card:FindFirstChildOfClass("ViewportFrame")
	assert(viewport and viewport.CurrentCamera, "reduced motion should still show a portrait")
	local model = viewport:FindFirstChildOfClass("Model")
	assert(
		model and model.PrimaryPart and model.PrimaryPart.Color == BabySpecies.Greatling.Color,
		"portrait should match the species"
	)
	card:Destroy()
end
