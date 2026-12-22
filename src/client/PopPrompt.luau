--!strict
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PopReachMath = require(ReplicatedStorage.Shared.PopReachMath)

-- Keep the HUD and tutorial in sync with the server even while facing away.
return function(blob: Instance?, root: Instance?): (ProximityPrompt?, BasePart?)
	if not blob or blob:GetAttribute("ReadyToPop") ~= true then
		return nil, nil
	end
	local plot = blob.Parent
	if not plot then
		return nil, nil
	end
	for _, pad in CollectionService:GetTagged("PopButton") do
		if pad:IsA("BasePart") and pad:IsDescendantOf(plot) then
			local prompt = pad:FindFirstChild("BlobPopPrompt")
			local anchor = plot:FindFirstChild("BlobAnchor")
			local body = blob:FindFirstChild("Body")
			if
				prompt
				and prompt:IsA("ProximityPrompt")
				and prompt.Enabled
				and anchor
				and anchor:IsA("BasePart")
				and body
				and body:IsA("BasePart")
				and root
				and root:IsA("BasePart")
				and PopReachMath.canPop(
					root.Position,
					root.CFrame.LookVector,
					anchor.Position,
					pad.Position,
					body.Size
				)
			then
				return prompt, pad
			end
			return nil, pad
		end
	end
	return nil, nil
end
