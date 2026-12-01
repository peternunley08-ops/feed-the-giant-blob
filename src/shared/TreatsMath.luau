--!strict
-- Pure helpers for village treats (issue #230). The server places its invisible prompt anchors
-- with anchorPosition so they sit exactly on the counters the client builds in VillageHomes.

local TreatsMath = {}

export type Verdict = "grant" | "owned" | "cooldown"

-- World position of a room-coordinate offset. Same math as VillageHomes' at(): the slot base
-- is lifted by the ground-snap baseY in world Y, then the offset is applied in the room's frame.
function TreatsMath.anchorPosition(slotBase: CFrame, baseY: number, offset: Vector3): Vector3
	return ((slotBase + Vector3.new(0, baseY, 0)) * CFrame.new(offset)).Position
end

-- Whether a character stands close enough: the prompt distance plus a little lag slack.
function TreatsMath.inReach(a: Vector3, b: Vector3, promptDistance: number, slack: number): boolean
	return (a - b).Magnitude <= promptDistance + slack
end

-- What to do with a trigger. The cooldown is checked first so spamming the prompt stays cheap.
function TreatsMath.decide(now: number, readyAt: number?, alreadyHave: boolean): Verdict
	if now < (readyAt or 0) then
		return "cooldown"
	end
	return if alreadyHave then "owned" else "grant"
end

return table.freeze(TreatsMath)
