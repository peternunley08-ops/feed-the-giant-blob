--!strict
-- Server-authoritative blob mood from fill, feed timing, owner presence, and frenzy.

local Config = require(script.Parent.Config)

export type Mood = "Idle" | "Happy" | "Hungry" | "Stuffed" | "Ready" | "Sleepy" | "Proud"

export type Inputs = {
	serverNow: number,
	proudUntil: number,
	readyToPop: boolean,
	lastFedAt: number?,
	awaySeconds: number,
	bornAt: number,
	mass: number,
	popMass: number,
	frenzyFeeders: number,
}

local BlobMoodMath = {}

function BlobMoodMath.Choose(input: Inputs): Mood
	if input.serverNow < input.proudUntil then
		return "Proud"
	end
	if input.readyToPop then
		return "Ready"
	end
	local lastFed = input.lastFedAt
	if lastFed and input.serverNow - lastFed < Config.BlobHappySeconds then
		return "Happy"
	end
	if input.awaySeconds >= Config.BlobSleepySeconds then
		return "Sleepy"
	end

	local hungryRef = if lastFed then math.max(lastFed, input.bornAt) else input.bornAt
	if input.serverNow - hungryRef >= Config.BlobHungrySeconds then
		return "Hungry"
	end

	if input.popMass > 0 and input.mass / input.popMass >= Config.BlobStuffedRatio then
		return "Stuffed"
	end

	if
		input.frenzyFeeders >= Config.BlobFrenzyHappyFeeders
		and lastFed
		and input.serverNow - lastFed < Config.FrenzyWindowSeconds
	then
		return "Happy"
	end

	return "Idle"
end

return table.freeze(BlobMoodMath)
