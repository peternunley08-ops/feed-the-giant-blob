--!strict
-- Studio command bar: require(game.ReplicatedStorage.Shared["CodeValidation.spec"])()

local Config = require(script.Parent.Config)
local CodeValidation = require(script.Parent.CodeValidation)

return function()
	local code, reward = CodeValidation.Lookup(" \tblobMas\r\n ")
	assert(
		code == "BLOBMAS" and reward and reward.Coins == 500,
		"normalize and look up launch code"
	)
	assert(CodeValidation.Lookup("BLOB MAS") == nil, "reject unknown codes with internal spaces")
	assert(CodeValidation.Lookup(" \t ") == nil, "reject blank codes")
	assert(CodeValidation.Lookup({ Coins = 500 }) == nil, "reject non-string payloads")
	assert(
		CodeValidation.Lookup(string.rep(" ", Config.RedeemCodeMaxLength) .. "BLOBMAS") == nil,
		"reject oversized payloads before trimming"
	)
	print("CodeValidation.spec: 5 passed")
end
