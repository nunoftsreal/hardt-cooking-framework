--!strict
--[[
	CookSession: one player cooking one recipe, step by step.

	The session is a small state machine with an injectable clock, so it runs the same
	in a unit test, on the client (for instant feedback) and on the server (as the
	authority). The usual flow:

		server: session = CookSession.new(recipe, { clock = os.clock })
		client: plays the step's mechanic, sends the input
		server: session:submit(input)  -- scores it, advances
		server: if session:isDone() then local result = session:result() end

	A step that isn't submitted within its timeout counts as a 0 (the food burned).
]]

local Steps = require(script.Parent.Steps)
local Scoring = require(script.Parent.Scoring)

export type StepResult = { label: string, kind: string, quality: number }
export type Result = {
	recipe: string,
	quality: number, -- 0..1 average of the steps, weighted
	grade: string, -- S, A, B, C, D or F
	steps: { StepResult },
	output: { id: string, count: number },
	xp: number,
	cash: number,
}

type Options = { clock: (() -> number)?, timeout: number? }

local CookSession = {}
CookSession.__index = CookSession

export type CookSession = typeof(setmetatable(
	{} :: {
		recipe: any,
		index: number,
		results: { StepResult },
		startedAt: number,
		clock: () -> number,
		timeout: number,
		cancelled: boolean,
	},
	CookSession
))

function CookSession.new(recipe: any, options: Options?): CookSession
	local o = options or {}
	for _, spec in recipe.steps do
		Steps.validate(spec)
	end
	local clock = o.clock or os.clock
	local self = setmetatable({
		recipe = recipe,
		index = 1,
		results = {},
		startedAt = clock(),
		clock = clock,
		timeout = o.timeout or 15,
		cancelled = false,
	}, CookSession)
	return self
end

function CookSession.currentStep(self: CookSession): { [string]: any }?
	return self.recipe.steps[self.index]
end

function CookSession.isDone(self: CookSession): boolean
	return self.cancelled or self.index > #self.recipe.steps
end

--[[ Seconds the current step has been running. ]]
function CookSession.elapsed(self: CookSession): number
	return self.clock() - self.startedAt
end

local function record(self: CookSession, spec: { [string]: any }, quality: number)
	table.insert(self.results, { label = spec.label or spec.kind, kind = spec.kind, quality = quality })
	self.index += 1
	self.startedAt = self.clock()
end

--[[ Score the current step from the player's input and move on. Returns that step's
	quality, or nil if the session is already finished. ]]
function CookSession.submit(self: CookSession, input: any): number?
	local spec = self:currentStep()
	if not spec or self.cancelled then
		return nil
	end
	local quality = if self:elapsed() > self.timeout then 0 else Steps.score(spec, input)
	record(self, spec, quality)
	return quality
end

--[[ Call every so often on the server: times out an abandoned step with a 0. ]]
function CookSession.tick(self: CookSession): boolean
	local spec = self:currentStep()
	if spec and not self.cancelled and self:elapsed() > self.timeout then
		record(self, spec, 0)
		return true
	end
	return false
end

function CookSession.cancel(self: CookSession)
	self.cancelled = true
end

function CookSession.result(self: CookSession): Result?
	if self.cancelled or not self:isDone() then
		return nil
	end
	local total, weights = 0, 0
	for i, r in self.results do
		local w = self.recipe.steps[i].weight or 1
		total += r.quality * w
		weights += w
	end
	local quality = if weights > 0 then total / weights else 0
	local grade = Scoring.grade(quality)
	local mult = Scoring.rewardMultiplier(grade)
	return {
		recipe = self.recipe.id,
		quality = quality,
		grade = grade,
		steps = table.clone(self.results),
		output = self.recipe.output,
		xp = math.floor(self.recipe.xp * mult + 0.5),
		cash = math.floor(self.recipe.cash * mult + 0.5),
	}
end

return CookSession
