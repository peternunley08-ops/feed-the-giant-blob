--!strict
-- Pure layout and selection logic for ToolTray.client.luau (issue #233).

export type LayoutSettings = {
	BottomOffset: number,
	NarrowTouchWidth: number,
	NarrowTouchBottomOffset: number,
	TouchBottomOffset: number,
	JumpButtonGap: number,
}

export type GamepadAction = "equip" | "unequip" | "none"

local ToolTrayMath = {}

local function trim(text: string): string
	return string.match(text, "^%s*(.-)%s*$") or ""
end

function ToolTrayMath.FormatCaption(name: string, toolTip: string): string
	local title = trim(name)
	local tip = trim(toolTip)
	local base = if title ~= "" then title else "Tool"
	return if tip ~= "" then base .. "\n" .. tip else base
end

function ToolTrayMath.TrayHeight(count: number, buttonHeight: number, gap: number): number
	return if count > 0 then count * buttonHeight + (count - 1) * gap else 0
end

-- Rows that fit between `bottom` and the reserved right-edge HUD at the top (music, friends);
-- extra tools wrap into more columns to the left, but never past the screen's right half
-- (the left side is the touch thumbstick), so a short screen grows rows instead.
-- Returns (rows, columns).
function ToolTrayMath.Grid(
	count: number,
	viewportWidth: number,
	viewportHeight: number,
	bottom: number,
	topReserve: number,
	buttonWidth: number,
	buttonHeight: number,
	gap: number,
	rightMargin: number
): (number, number)
	if count <= 0 then
		return 0, 0
	end
	local fit = math.floor((viewportHeight - bottom - topReserve + gap) / (buttonHeight + gap))
	local maxCols =
		math.max(1, math.floor((viewportWidth / 2 - rightMargin + gap) / (buttonWidth + gap)))
	local rows = math.clamp(math.max(fit, math.ceil(count / maxCols)), 1, count)
	return rows, math.ceil(count / rows)
end

function ToolTrayMath.BottomOffset(
	viewportWidth: number,
	touchEnabled: boolean,
	jumpClearance: number?,
	settings: LayoutSettings
): number
	local offset = settings.BottomOffset
	if not touchEnabled then
		return offset
	end
	if viewportWidth > 0 and viewportWidth < settings.NarrowTouchWidth then
		offset = math.max(offset, settings.NarrowTouchBottomOffset)
	elseif jumpClearance == nil then
		offset = math.max(offset, settings.TouchBottomOffset)
	end
	if jumpClearance and jumpClearance > 0 then
		offset = math.max(offset, math.ceil(jumpClearance) + settings.JumpButtonGap)
	end
	return offset
end

function ToolTrayMath.PickGamepadTarget<T>(tools: { T }, held: T?, last: T?): (GamepadAction, T?)
	if held ~= nil then
		return "unequip", held
	end
	if last ~= nil and table.find(tools, last) ~= nil then
		return "equip", last
	end
	if #tools > 0 then
		return "equip", tools[#tools]
	end
	return "none", nil
end

return table.freeze(ToolTrayMath)
