--!strict
-- Client entry point: UI, input, effects, sounds.
-- The client never changes money or items. It asks the server through RemoteEvents,
-- and the server decides.

local ThrowController = require(script.Parent.ThrowController)
local FoodFx = require(script.Parent.FoodFx)
local HudController = require(script.Parent.HudController)
local UpgradeUI = require(script.Parent.UpgradeUI)
local PopFx = require(script.Parent.PopFx)
local Tutorial = require(script.Parent.Tutorial)
local StoreUI = require(script.Parent.StoreUI)
local BlobDex = require(script.Parent.BlobDex)

ThrowController.Init()
FoodFx.Init()
HudController.Init()
UpgradeUI.Init()
PopFx.Init()
Tutorial.Init()
StoreUI.Init()
BlobDex.Init()
