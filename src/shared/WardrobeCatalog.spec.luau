--!strict
--[[
Checks that every reward the game grants is a real Wardrobe item (issue #74). No test runner
is installed, so run this from the Studio command bar:

	require(game.ReplicatedStorage.Shared["WardrobeCatalog.spec"])()

It prints "WardrobeCatalog.spec: N passed" or errors on the first failure. Nothing requires
it in game code.
]]

local Config = require(script.Parent.Config)

local function catalog(): ({ [string]: boolean }, { [string]: boolean })
	local hats, themes = {}, {}
	for _, item in Config.Wardrobe.Hats do
		hats[item.Id] = true
	end
	for _, item in Config.Wardrobe.Themes do
		themes[item.Id] = true
	end
	return hats, themes
end

return function()
	local hats, themes = catalog()
	local passed = 0
	local function check(ok: boolean, label: string)
		if not ok then
			error("WardrobeCatalog.spec: " .. label, 2)
		end
		passed += 1
	end

	-- Blob-dex 2.0 row rewards are hats; column rewards are plot themes.
	for mutation, id in Config.DexRowRewards do
		check(hats[id] == true, ("Dex row %s reward %s is a hat"):format(mutation, id))
	end
	for tier, id in Config.DexColRewards do
		check(themes[id] == true, ("Dex column %s reward %s is a theme"):format(tier, id))
	end
	-- The referral reward and the day-7 streak hat.
	check(
		table.find(Config.Invites.ReferralRewardIds, "BuddyCap") ~= nil,
		"BuddyCap is a referral reward"
	)
	check(hats.BuddyCap == true, "BuddyCap is a hat")
	check(hats[Config.TaskBoard.BonusHatId] == true, "daily board bonus is a hat")
	check(hats[Config.DailyDay7HatId] == true, "the day-7 streak hat is a hat")
	-- The Great Gloop prizes are Wardrobe items (issue #80).
	for _, prize in Config.GreatGloop.Prizes do
		check(hats[prize.Id] == true or themes[prize.Id] == true, prize.Id .. " is a Wardrobe item")
	end
	for _, id in Config.Season.Advent.DoorCosmetics do
		check(hats[id] == true or themes[id] == true, id .. " is an advent cosmetic")
	end
	for _, tier in Config.BlobPass.Tiers do
		for _, reward in { tier.Free :: any, tier.Premium :: any } do
			if reward.Kind == "Cosmetic" then
				check(
					hats[reward.Id] == true or themes[reward.Id] == true,
					reward.Id .. " is a Blob Pass cosmetic"
				)
			end
		end
	end
	-- Every theme has a pad color except Classic, which keeps the plot's own color.
	for _, item in Config.Wardrobe.Themes do
		local hasColor = (item :: any).Color ~= nil
		check(hasColor or item.Id == "Classic", item.Id .. " has a pad color")
	end
	-- Every item that starts locked has a short unlock hint (#291).
	for _, list in { Config.Wardrobe.Hats, Config.Wardrobe.Themes } do
		for _, item in list do
			local entry = item :: any
			if entry.Free ~= true then
				check(
					typeof(entry.How) == "string" and #entry.How > 0,
					entry.Id .. " has a non-empty How unlock hint"
				)
			end
		end
	end

	print(("WardrobeCatalog.spec: %d passed"):format(passed))
end
