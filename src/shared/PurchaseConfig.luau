--!strict
-- Replace these placeholders with IDs from this experience before registering or prompting.

local PurchaseConfig = {
	Products = table.freeze({
		ExampleProduct = 0,
	}),
	Passes = table.freeze({
		ExamplePass = 0,
	}),
}

return table.freeze(PurchaseConfig)
