--!strict
-- Studio command bar:
-- require(game.ReplicatedStorage.Shared["ObjectiveMath.spec"])()

local ObjectiveMath = require(script.Parent.ObjectiveMath)

return function()
	local list = ObjectiveMath.List()
	local ids: { [string]: boolean } = {}
	for _, objective in list do
		assert(not ids[objective.Id], "duplicate objective " .. objective.Id)
		ids[objective.Id] = true
		assert(
			objective.Target > 0 and objective.Title ~= "" and objective.Hint ~= "",
			objective.Id
		)
	end

	local fresh = ObjectiveMath.Next({})
	assert(
		#fresh == 3 and fresh[1].Id == "feed" and fresh[2].Id == "pop",
		"new player starts at feed"
	)

	local value, target = ObjectiveMath.Progress(list[1], { Feeds = 4 })
	assert(value == 4 and target == 10, "partial progress")
	value = ObjectiveMath.Progress(list[1], { Feeds = 99 })
	assert(value == 10, "progress clamps to the target")
	value = ObjectiveMath.Progress(list[1], { Feeds = 0 / 0 })
	assert(value == 0, "nan counts as zero")

	local after = ObjectiveMath.Next({ Feeds = 10, Pops = 1 }, 2)
	assert(#after == 2 and after[1].Id == "areas", "finished goals drop off")
	local all = ObjectiveMath.Next({
		Feeds = 10,
		Pops = 1,
		AreasVisited = 4,
		BlobsFound = 5,
		ShardsLit = 4,
		Tier = 5,
	})
	assert(#all == 0, "nothing left when everything is done")
	print("ObjectiveMath.spec: passed")
end
