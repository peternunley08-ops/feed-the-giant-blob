--!strict
-- Studio command bar: require(game.ReplicatedStorage.Shared["GloopYawnTweens.spec"])()

local GloopYawnTweens = require(script.Parent.GloopYawnTweens)

return function()
	local registry: { any } = {}
	local cancelled: { number } = {}

	local function fakeTween(id: number)
		return {
			id = id,
			Cancel = function(self)
				table.insert(cancelled, id)
				local index = table.find(registry, self)
				if index then
					table.remove(registry, index)
				end
			end,
		}
	end

	local first = fakeTween(1)
	local second = fakeTween(2)
	table.insert(registry, first)
	table.insert(registry, second)

	local active = GloopYawnTweens.detachActive(registry)
	assert(#registry == 0, "registry cleared before cancel")
	assert(#active == 2, "both tweens detached")

	for _, tween in active do
		tween:Cancel()
	end

	assert(#cancelled == 2, "cancel while both active must stop both tweens")
	assert(#registry == 0, "completion must not leave a stale tween registered")
end
