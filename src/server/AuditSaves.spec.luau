--!strict
-- Run from the server command bar in Studio:
-- require(game.ServerScriptService.Server["AuditSaves.spec"])()

local HttpService = game:GetService("HttpService")
local BlobMath = require(game.ReplicatedStorage.Shared.BlobMath)
local OfflineFill = require(script.Parent.OfflineFill)
local PlayerData = require(script.Parent.PlayerData)
local ProfileStore = require(script.Parent.Packages.ProfileStore)
local SnackStand = require(script.Parent.SnackStand)

return function(): number
	local version = require(game.ReplicatedStorage.Shared.Config).SaveSchema
	assert(
		PlayerData.CanLoadSchema(nil) and PlayerData.CanLoadSchema(version),
		"legacy or current save rejected"
	)
	for _, value in { version + 1, -1, 0.5, "1", false, 0 / 0 } do
		assert(not PlayerData.CanLoadSchema(value), "invalid save schema accepted")
	end
	local now = os.time()
	local goal = BlobMath.PopMass(1, 1)
	local data = { Tier = 1, BigBangs = 1, Mass = goal - 1, LastOnline = 0 }
	local _, gained, full = OfflineFill.Apply(data, now - 1)
	assert(data.Mass == goal - 1 and gained == 0 and not full, "quick Big Bang rejoin lost mass")
	_, gained, full = OfflineFill.Apply(data, now - 4 * 3600)
	assert(data.Mass == goal and gained == 1 and full, "long Big Bang rejoin used the wrong goal")

	local profile: any = assert(
		ProfileStore.New("AuditSavesSpec", { LastOnline = 0 }).Mock
			:StartSessionAsync(HttpService:GenerateGUID(false)),
		"mock profile did not load"
	)
	PlayerData.StampOnLastSave(profile)
	profile:EndSession()
	local saved = profile.OnAfterSave:Wait()
	assert(saved.LastOnline >= now, "final save omitted the exit stamp")

	local saveWorks = false
	local active = true
	local receiptProfile: any = {
		Data = { PurchaseIds = {}, Cash = 0 },
		LastSavedData = { PurchaseIds = {}, Cash = 0 },
		IsActive = function()
			return active
		end,
		Save = function(self: any)
			if saveWorks then
				self.LastSavedData = {
					PurchaseIds = table.clone(self.Data.PurchaseIds),
					Cash = self.Data.Cash,
				}
			else
				active = false
			end
		end,
	}
	local function grant(): boolean
		receiptProfile.Data.Cash += 1
		return true
	end
	assert(not PlayerData.ConfirmReceipt(receiptProfile, "id", grant), "failed write acknowledged")
	active, saveWorks = true, true
	assert(PlayerData.ConfirmReceipt(receiptProfile, "id", grant), "saved retry was declined")
	assert(PlayerData.ConfirmReceipt(receiptProfile, "id", grant), "saved replay was declined")
	assert(receiptProfile.LastSavedData.Cash == 1, "grant was not saved exactly once")
	assert(receiptProfile.Data.Cash == 1, "grant repeated")

	local oldSave: any = {}
	SnackStand.RestoreEffects(oldSave, now)
	assert(
		oldSave.ActiveSnackUses == 0
			and oldSave.ActiveSnackId == ""
			and oldSave.FizzySodaEndsAt == 0,
		"old saves should start with neutral effects"
	)
	local effects =
		{ ActiveSnackId = "CrunchyCarrot", ActiveSnackUses = 2, FizzySodaEndsAt = now + 10 }
	SnackStand.RestoreEffects(effects, now)
	assert(
		effects.ActiveSnackUses == 2 and effects.FizzySodaEndsAt == now + 10,
		"rejoin lost a snack"
	)
	SnackStand.RestoreEffects(effects, now + 10)
	assert(
		effects.ActiveSnackId == "CrunchyCarrot" and effects.FizzySodaEndsAt == 0,
		"expiry was not restored"
	)

	print("AuditSaves.spec: 5 passed")
	return 5
end
