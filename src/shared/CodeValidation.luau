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

return table.freeze(CodeValidation)
