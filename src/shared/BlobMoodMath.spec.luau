--!strict
--[[
Run from the Studio command bar:

	require(game.ReplicatedStorage.Shared["BlobMoodMath.spec"])()
]]

local Config = require(script.Parent.Config)
local BlobMoodMath = require(script.Parent.BlobMoodMath)

local function eq(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)), 2)
	end
end

local NOW = 1_000_000

local function base(): BlobMoodMath.Inputs
	return {
		serverNow = NOW,
		proudUntil = 0,
		readyToPop = false,
		lastFedAt = nil,
		awaySeconds = 0,
		bornAt = NOW - 5,
		mass = 10,
		popMass = 100,
		frenzyFeeders = 0,
	}
end

local CASES: { { name: string, run: () -> () } } = {
	{
		name = "priority proud then ready",
		run = function()
			local proud = base()
			proud.proudUntil = NOW + 1
			eq(BlobMoodMath.Choose(proud), "Proud", "proud")
			local ready = base()
			ready.readyToPop = true
			eq(BlobMoodMath.Choose(ready), "Ready", "ready")
		end,
	},
	{
		name = "happy after feed and frenzy party",
		run = function()
			local fed = base()
			fed.lastFedAt = NOW - 1
			eq(BlobMoodMath.Choose(fed), "Happy", "recent feed")
			local frenzy = base()
			frenzy.lastFedAt = NOW - Config.FrenzyWindowSeconds + 1
			frenzy.frenzyFeeders = Config.BlobFrenzyHappyFeeders
			eq(BlobMoodMath.Choose(frenzy), "Happy", "frenzy party")
		end,
	},
	{
		name = "sleepy hungry stuffed idle",
		run = function()
			local sleepy = base()
			sleepy.awaySeconds = Config.BlobSleepySeconds
			eq(BlobMoodMath.Choose(sleepy), "Sleepy", "away")
			local hungry = base()
			hungry.bornAt = NOW - Config.BlobHungrySeconds - 1
			eq(BlobMoodMath.Choose(hungry), "Hungry", "no feed")
			local stuffed = base()
			stuffed.mass = Config.BlobStuffedRatio * stuffed.popMass
			eq(BlobMoodMath.Choose(stuffed), "Stuffed", "full bar")
			eq(BlobMoodMath.Choose(base()), "Idle", "default")
		end,
	},
	{
		name = "priority between moods",
		run = function()
			local happySleepy = base()
			happySleepy.lastFedAt = NOW - 1
			happySleepy.awaySeconds = Config.BlobSleepySeconds
			eq(BlobMoodMath.Choose(happySleepy), "Happy", "happy beats sleepy")
			local hungryStuffed = base()
			hungryStuffed.bornAt = NOW - Config.BlobHungrySeconds - 1
			hungryStuffed.mass = hungryStuffed.popMass
			eq(BlobMoodMath.Choose(hungryStuffed), "Hungry", "hungry beats stuffed")
			local stuffedFrenzy = base()
			stuffedFrenzy.mass = stuffedFrenzy.popMass
			stuffedFrenzy.lastFedAt = NOW - Config.BlobHappySeconds - 1
			stuffedFrenzy.frenzyFeeders = Config.BlobFrenzyHappyFeeders
			eq(BlobMoodMath.Choose(stuffedFrenzy), "Stuffed", "stuffed beats frenzy happy")
			local staleFrenzy = base()
			staleFrenzy.lastFedAt = NOW - Config.FrenzyWindowSeconds - 1
			staleFrenzy.bornAt = NOW
			staleFrenzy.frenzyFeeders = Config.BlobFrenzyHappyFeeders
			eq(BlobMoodMath.Choose(staleFrenzy), "Idle", "frenzy outside window")
		end,
	},
}

return function(): number
	for _, case in CASES do
		local ok, err = pcall(case.run)
		if not ok then
			error(("BlobMoodMath.spec failed in %q: %s"):format(case.name, tostring(err)), 0)
		end
	end
	print(("BlobMoodMath.spec: %d passed"):format(#CASES))
	return #CASES
end
