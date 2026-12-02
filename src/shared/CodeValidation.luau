--!strict

local Config = require(script.Parent.Config)

local CodeValidation = {}

function CodeValidation.Lookup(raw: unknown): (string?, Config.CodeReward?)
	if typeof(raw) ~= "string" or #raw > Config.RedeemCodeMaxLength then
		return nil, nil
	end
	local code = raw:match("^%s*(.-)%s*$")
	if not code or code == "" then
		return nil, nil
	end
	code = code:upper()
	local reward = Config.Codes[code]
	if not reward then
		return nil, nil
	end
	return code, reward
end

-- True once a code's end date has passed. `now` is os.time() on the server.
function CodeValidation.IsExpired(reward: Config.CodeReward, now: number): boolean
	return reward.Expires ~= nil and now >= reward.Expires
end

return table.freeze(CodeValidation)
