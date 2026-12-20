--!strict
--[[
	Progression: levels and Call of Duty-style prestige, shared by every mode of a game.

	Pure functions over a small data table, so the same XP math runs on the server,
	in UI previews and in tests:

		local p = Progression.newData()
		local levelsGained = Progression.addXp(p, 500)
		if Progression.canPrestige(p) then Progression.prestige(p) end

	Tune the curve with Progression.configure({ maxLevel = 50, ... }).
]]

export type Data = { level: number, xp: number, prestige: number }

local config = {
	maxLevel = 35,
	maxPrestige = 10,
	base = 400, -- XP for level 1 -> 2
	linear = 140, -- extra XP per level
	quadratic = 9, -- extra XP per level squared (keeps late levels meaningful)
	prestigeBonus = 0.05, -- +5% XP per prestige
}

local Progression = {}

function Progression.configure(overrides: { [string]: number })
	for k, v in overrides do
		assert(config[k] ~= nil, `Progression.configure: unknown option "{k}"`)
		config[k] = v
	end
end

function Progression.config()
	return table.clone(config)
end

function Progression.newData(): Data
	return { level = 1, xp = 0, prestige = 0 }
end

--[[ XP needed to go from `level` to the next one. ]]
function Progression.xpToNext(level: number): number
	local l = level - 1
	return config.base + config.linear * l + config.quadratic * l * l
end

--[[ XP after the prestige multiplier. ]]
function Progression.scaled(data: Data, amount: number): number
	return math.floor(amount * (1 + config.prestigeBonus * data.prestige) + 0.5)
end

--[[ Add XP (multiplier applied). Returns how many levels were gained. At max level XP
	stops at the cap, so nothing is lost before a prestige. ]]
function Progression.addXp(data: Data, amount: number): number
	assert(amount >= 0, "Progression.addXp: amount must be >= 0")
	local gained = 0
	data.xp += Progression.scaled(data, amount)
	while data.level < config.maxLevel and data.xp >= Progression.xpToNext(data.level) do
		data.xp -= Progression.xpToNext(data.level)
		data.level += 1
		gained += 1
	end
	if data.level >= config.maxLevel then
		data.xp = math.min(data.xp, Progression.xpToNext(data.level))
	end
	return gained
end

function Progression.canPrestige(data: Data): boolean
	return data.level >= config.maxLevel and data.prestige < config.maxPrestige
end

--[[ Reset to level 1 with prestige + 1. Returns false if not eligible. ]]
function Progression.prestige(data: Data): boolean
	if not Progression.canPrestige(data) then
		return false
	end
	data.prestige += 1
	data.level = 1
	data.xp = 0
	return true
end

--[[ "Level 12", "Prestige 3 · Level 7", or "Master · Level 35". ]]
function Progression.label(data: Data): string
	if data.prestige >= config.maxPrestige and data.level >= config.maxLevel then
		return `Master · Level {data.level}`
	elseif data.prestige > 0 then
		return `Prestige {data.prestige} · Level {data.level}`
	end
	return `Level {data.level}`
end

--[[ 0..1 progress through the current level, for XP bars. ]]
function Progression.progress(data: Data): number
	return math.clamp(data.xp / Progression.xpToNext(data.level), 0, 1)
end

--[[ Clean up a loaded save: wrong types, negatives or out-of-range values are fixed. ]]
function Progression.sanitize(raw: any): Data
	local d = Progression.newData()
	if type(raw) == "table" then
		d.level = math.clamp(math.floor(tonumber(raw.level) or 1), 1, config.maxLevel)
		d.prestige = math.clamp(math.floor(tonumber(raw.prestige) or 0), 0, config.maxPrestige)
		d.xp = math.clamp(math.floor(tonumber(raw.xp) or 0), 0, Progression.xpToNext(d.level))
	end
	return d
end

return Progression
