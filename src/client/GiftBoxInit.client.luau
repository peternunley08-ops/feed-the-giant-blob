--!strict
-- Starts the welcome gift box and daily streak toast without touching Main.client.luau.

local parent = script.Parent
if parent then
	for _, child in parent:GetChildren() do
		if child.Name == "GiftBox" and child:IsA("ModuleScript") then
			local GiftBox = require(child) :: { Init: () -> () }
			GiftBox.Init()
			break
		end
	end
end
