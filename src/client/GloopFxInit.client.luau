--!strict
-- The Great Gloop (issue #80): the statue animation and the HUD.

local GloopUI = require(script.Parent.GloopUI)
local GloopFx = require(script.Parent.GloopFx)

task.spawn(GloopUI.Init)
GloopFx.Init()
