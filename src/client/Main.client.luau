--!strict
-- Client entry point: UI, input, effects, sounds.
-- The client never changes money or items. It asks the server through RemoteEvents,
-- and the server decides.

local HudController = require(script.Parent.HudController)
HudController.Init()

local SoundFx = require(script.Parent.SoundFx)
SoundFx.Init()

local ThrowController = require(script.Parent.ThrowController)
local BlobLife = require(script.Parent.BlobLife)
local FoodFx = require(script.Parent.FoodFx)
local UpgradeUI = require(script.Parent.UpgradeUI)
local PopFx = require(script.Parent.PopFx)
local Tutorial = require(script.Parent.Tutorial)
local StoreUI = require(script.Parent.StoreUI)
local BlobDex = require(script.Parent.BlobDex)

ThrowController.Init()
BlobLife.Init()
FoodFx.Init()
UpgradeUI.Init()
PopFx.Init()
Tutorial.Init()
StoreUI.Init()
BlobDex.Init()

warn("Feed the Giant Blob client started.")
