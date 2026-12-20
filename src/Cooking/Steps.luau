--!strict
--[[
	Step kinds: the building blocks of a dish's mechanic. Each kind turns what the player
	did into a quality score from 0 to 1. They are pure functions of timing and input,
	so the server can re-check whatever the client reports.

	Tap       Press once while a moving marker is inside a window.
	          fields: window = { start, finish } as fractions 0..1 of `duration` (default 1.6 s)
	          input:  { at = seconds since the step began }

	Hold      Hold a button (heat, sear, simmer) and release near a target time.
	          fields: target (seconds), tolerance (seconds of full marks either side)
	          input:  { held = seconds held }

	Sequence  Press keys in order (chop, season, plate). Mistakes cost marks.
	          fields: keys = { "Q", "E", ... }, timeLimit (seconds, default 1 s per key + 1)
	          input:  { pressed = { "Q", "E", ... }, took = seconds }

	Amount    Pour or season to a target amount (salt, sauce, batter).
	          fields: target (0..1), tolerance (default 0.08)
	          input:  { amount = 0..1 }

	Add your own with Steps.register(kind, { validate = fn(spec), score = fn(spec, input) }).
]]

export type Handler = {
	validate: (spec: { [string]: any }) -> (),
	score: (spec: { [string]: any }, input: { [string]: any }) -> number,
}

local Steps = {}
local kinds: { [string]: Handler } = {}

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

-- falls off linearly from 1 at the edge of full marks to 0 at `fade` further away
local function falloff(distance: number, fade: number): number
	if distance <= 0 then
		return 1
	end
	return clamp01(1 - distance / fade)
end

kinds.Tap = {
	validate = function(spec)
		local w = spec.window
		assert(type(w) == "table" and w[1] < w[2], "Tap step needs window = { start, finish } with start < finish")
	end,
	score = function(spec, input)
		local duration = spec.duration or 1.6
		local at = tonumber(input.at)
		if not at then
			return 0
		end
		local p = at / duration
		local a, b = spec.window[1], spec.window[2]
		local width = b - a
		if p >= a and p <= b then
			-- perfect in the middle third of the window, great anywhere inside it
			local centre = (a + b) / 2
			return if math.abs(p - centre) <= width / 6 then 1 else 0.85
		end
		local miss = if p < a then a - p else p - b
		return 0.6 * falloff(miss, width)
	end,
}

kinds.Hold = {
	validate = function(spec)
		assert(type(spec.target) == "number" and spec.target > 0, "Hold step needs target (seconds) > 0")
	end,
	score = function(spec, input)
		local held = tonumber(input.held)
		if not held then
			return 0
		end
		local tol = spec.tolerance or spec.target * 0.15
		local off = math.abs(held - spec.target) - tol
		-- undercooked fades faster than overcooked is forgiven: raw food is worse than a dark crust
		local fade = if held < spec.target then spec.target * 0.35 else spec.target * 0.6
		return falloff(off, fade)
	end,
}

kinds.Sequence = {
	validate = function(spec)
		assert(type(spec.keys) == "table" and #spec.keys > 0, "Sequence step needs keys = { ... }")
	end,
	score = function(spec, input)
		local pressed = input.pressed
		if type(pressed) ~= "table" then
			return 0
		end
		local keys = spec.keys
		local right = 0
		for i, k in keys do
			if pressed[i] == k then
				right += 1
			end
		end
		local extra = math.max(0, #pressed - #keys)
		local accuracy = clamp01((right - extra * 0.5) / #keys)
		local limit = spec.timeLimit or (#keys + 1)
		local took = tonumber(input.took) or limit
		local speed = if took <= limit then 1 else falloff(took - limit, limit * 0.5)
		return accuracy * (0.8 + 0.2 * speed)
	end,
}

kinds.Amount = {
	validate = function(spec)
		assert(
			type(spec.target) == "number" and spec.target >= 0 and spec.target <= 1,
			"Amount step needs target between 0 and 1"
		)
	end,
	score = function(spec, input)
		local amount = tonumber(input.amount)
		if not amount then
			return 0
		end
		local tol = spec.tolerance or 0.08
		return falloff(math.abs(amount - spec.target) - tol, 0.3)
	end,
}

function Steps.register(kind: string, handler: Handler)
	assert(kinds[kind] == nil, `Step kind "{kind}" is already registered`)
	kinds[kind] = handler
end

function Steps.validate(spec: { [string]: any })
	local h = kinds[spec.kind]
	assert(h, `Unknown step kind "{tostring(spec.kind)}"`)
	h.validate(spec)
end

--[[ Quality 0..1 for one step. Unknown kinds and malformed input score 0 rather than error,
	because input arrives from clients. ]]
function Steps.score(spec: { [string]: any }, input: any): number
	local h = kinds[spec.kind]
	if not h or type(input) ~= "table" then
		return 0
	end
	local ok, result = pcall(h.score, spec, input)
	if not ok or type(result) ~= "number" or result ~= result then
		return 0
	end
	return clamp01(result)
end

function Steps.kinds(): { string }
	local out = {}
	for k in kinds do
		table.insert(out, k)
	end
	table.sort(out)
	return out
end

return Steps
