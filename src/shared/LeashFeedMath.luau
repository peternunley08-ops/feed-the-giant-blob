--!strict
-- Pure rules for Walk-Fed Leash Blobs (issue #245): charge from walking, the teleport filter
-- and the per-minute delivery cap. The server owns every input; the client never sends distance.

export type Settings = {
	WalkChargePerStud: number,
	WalkChargeMax: number,
	WalkChargeDecayPerSecond: number,
	TeleportStepStuds: number,
	DeliveryCooldownSeconds: number,
	DeliveryMaxPerMinute: number,
}

local WINDOW_SECONDS = 60
-- A sample that moved less than this (studs) counts as standing still, so the charge drains.
local IDLE_STEP_STUDS = 0.25

local LeashFeedMath = {}

-- New charge after one sample. Only the flat (X, Z) distance counts, so jumping earns nothing.
-- A step bigger than TeleportStepStuds is a teleport or respawn: charge neither grows nor drains.
-- A full charge holds while standing still, so waiting out the cooldown at your blob keeps it.
function LeashFeedMath.Advance(
	charge: number,
	from: Vector3,
	to: Vector3,
	dt: number,
	settings: Settings
): number
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z).Magnitude
	local next = charge
	if flat > settings.TeleportStepStuds then
		return charge
	elseif flat < IDLE_STEP_STUDS then
		if charge >= settings.WalkChargeMax then
			return charge
		end
		next -= settings.WalkChargeDecayPerSecond * dt
	else
		next += flat * settings.WalkChargePerStud
	end
	return math.clamp(next, 0, settings.WalkChargeMax)
end

-- The delivery times (ascending, os.clock seconds) still inside the one-minute window.
function LeashFeedMath.Recent(history: { number }, now: number): { number }
	local kept: { number } = {}
	for _, at in history do
		if now - at < WINDOW_SECONDS then
			table.insert(kept, at)
		end
	end
	return kept
end

-- `recent` must come from Recent(). True when the cooldown and the per-minute cap both allow it.
function LeashFeedMath.CanDeliver(recent: { number }, now: number, settings: Settings): boolean
	local last = recent[#recent]
	return #recent < settings.DeliveryMaxPerMinute
		and (last == nil or now - last >= settings.DeliveryCooldownSeconds)
end

-- A new list with this delivery added.
function LeashFeedMath.Record(recent: { number }, now: number): { number }
	local nextList = table.clone(recent)
	table.insert(nextList, now)
	return nextList
end

return table.freeze(LeashFeedMath)
