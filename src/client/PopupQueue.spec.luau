--!strict
-- Client command bar during a fresh Device Simulator touch playtest:
-- require(game.Players.LocalPlayer.PlayerScripts.Client["PopupQueue.spec"])()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local PopupQueue = require(script.Parent.PopupQueue)

return function()
	assert(
		RunService:IsStudio() and UserInputService.TouchEnabled,
		"Run in Studio with a touch device"
	)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local hud = playerGui:WaitForChild("BlobHUD", 5)
	assert(hud, "Wait for the HUD to load")
	local codes = hud:WaitForChild("Codes", 5)
	local babiesGui = playerGui:WaitForChild("BabiesUI", 5)
	assert(babiesGui, "Wait for the Babies menu to load")
	local babies = babiesGui:WaitForChild("Panel", 5)
	assert(
		codes and codes:IsA("GuiObject") and babies and babies:IsA("GuiObject"),
		"Missing test panels"
	)
	assert(not PopupQueue.IsTopPanelOpen(), "Close all menus before running the check")
	local banners = PopupQueue.TopBanners()

	local ok, reason = pcall(function()
		codes.Visible = true
		task.wait()
		assert(PopupQueue.IsTopPanelOpen() and not banners.Visible, "Codes should hide banners")

		babies.Visible = true
		task.wait()
		assert(not codes.Visible and babies.Visible, "Babies should close Codes")
		assert(
			PopupQueue.IsTopPanelOpen() and not banners.Visible,
			"Keep banners hidden during the switch"
		)

		babies.Visible = false
		task.wait()
		assert(
			not PopupQueue.IsTopPanelOpen() and banners.Visible,
			"Restore banners after the last menu closes"
		)
	end)
	codes.Visible = false
	babies.Visible = false
	assert(ok, reason)
end
