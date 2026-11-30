--!strict
-- Detach active yawn tweens before Cancel() so synchronous Completed handlers cannot
-- mutate the list while it is being walked (issue #80 / PR #127).

local GloopYawnTweens = {}

function GloopYawnTweens.detachActive(tweens: { any }): { any }
	local active = table.clone(tweens)
	table.clear(tweens)
	return active
end

return table.freeze(GloopYawnTweens)
