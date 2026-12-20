--!strict
--[[
	Scoring: turns quality numbers into grades, rewards and judge scorecards.

	Judges are how a head-to-head cook-off (a shokugeki) is decided: each judge weighs
	the dish's step qualities differently, so the same plate can split the panel.
]]

local Scoring = {}

export type Judge = {
	name: string,
	-- how much this judge cares about each step kind; missing kinds count as 1
	weights: { [string]: number }?,
	-- 0..1, how harshly scores are pulled down (0 = generous, 1 = brutal)
	strictness: number?,
}

local GRADES = {
	{ "S", 0.93 },
	{ "A", 0.82 },
	{ "B", 0.68 },
	{ "C", 0.5 },
	{ "D", 0.3 },
}

function Scoring.grade(quality: number): string
	for _, g in GRADES do
		if quality >= g[2] then
			return g[1]
		end
	end
	return "F"
end

local MULT = { S = 1.5, A = 1.2, B = 1, C = 0.75, D = 0.5, F = 0.25 }
function Scoring.rewardMultiplier(grade: string): number
	return MULT[grade] or 1
end

--[[ One judge's score for a cooked dish, out of 10, to one decimal place. ]]
function Scoring.judge(judge: Judge, steps: { { kind: string, quality: number } }): number
	local total, weights = 0, 0
	for _, s in steps do
		local w = (judge.weights and judge.weights[s.kind]) or 1
		total += s.quality * w
		weights += w
	end
	local q = if weights > 0 then total / weights else 0
	local strict = math.clamp(judge.strictness or 0.5, 0, 1)
	-- strict judges curve scores down; a perfect dish still earns a 10 from anyone
	local curved = q ^ (1 + strict)
	return math.floor(curved * 100 + 0.5) / 10
end

--[[ A full panel: returns each judge's score and the total. ]]
function Scoring.panel(
	judges: { Judge },
	steps: { { kind: string, quality: number } }
): ({ { name: string, score: number } }, number)
	local cards, total = {}, 0
	for _, j in judges do
		local s = Scoring.judge(j, steps)
		table.insert(cards, { name = j.name, score = s })
		total += s
	end
	return cards, math.floor(total * 10 + 0.5) / 10
end

return Scoring
