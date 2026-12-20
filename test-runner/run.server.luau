--[[
	Runs every *.spec in ReplicatedStorage.HardtCookingTests with TestEZ when you press Play
	in the test place (see test.project.json). Install TestEZ with Wally first:
		wally install
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TestEZ = require(ReplicatedStorage.DevPackages.TestEZ)

local results = TestEZ.TestBootstrap:run({ ReplicatedStorage.HardtCookingTests })
if results.failureCount > 0 then
	error(`{results.failureCount} test(s) failed`)
end
print(`HARDT Cooking Framework: {results.successCount} tests passed`)
