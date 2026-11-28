--!strict
-- Client entry point: UI, input, effects, sounds.
-- The client never changes money or items. It asks the server through RemoteEvents,
-- and the server decides.

local HudController = require(script.Parent.HudController)
HudController.Init()

local ThrowController = require(script.Parent.ThrowController)
local FoodFx = require(script.Parent.FoodFx)
local UpgradeUI = require(script.Parent.UpgradeUI)
local PopFx = require(script.Parent.PopFx)
local Tutorial = require(script.Parent.Tutorial)
local StoreUI = require(script.Parent.StoreUI)
local BlobDex = require(script.Parent.BlobDex)

ThrowController.Init()
FoodFx.Init()
UpgradeUI.Init()
PopFx.Init()
Tutorial.Init()
StoreUI.Init()
BlobDex.Init()
require(script.Parent.InvitePrompt).Init()

warn("Feed the Giant Blob client started.")
