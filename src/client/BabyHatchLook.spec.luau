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
	local overlay = card:FindFirstChild("HatchFace")
	assert(
		overlay and overlay:IsA("Frame") and overlay.ZIndex > viewport.ZIndex,
		"face layered over portrait"
	)
	for _, child in overlay:GetDescendants() do
		if child:IsA("GuiObject") then
			assert(
				child.ZIndex > viewport.ZIndex,
				"eyes and smile above the viewport in global Z order"
			)
		end
	end
	card:Destroy()
end
