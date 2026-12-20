--!strict
--[[
	CookOff: the flow of a head-to-head cooking battle (a shokugeki), as plain state.

		Lobby -> Countdown -> Cooking -> Judging -> Results

	Each contestant cooks the same recipe (or their own pick) in a CookSession. When both
	are done or time runs out, the judge panel scores the plates and a winner is named.
	The match only changes state when you call :update(), so you drive it from a
	Heartbeat loop on the server, or step it by hand in tests.
]]

local CookSession = require(script.Parent.Parent.Cooking.CookSession)
local Scoring = require(script.Parent.Parent.Cooking.Scoring)

export type Phase = "Lobby" | "Countdown" | "Cooking" | "Judging" | "Results"
export type Contestant = { id: string, recipe: any, session: any?, cards: { any }?, total: number? }

type Options = {
	clock: (() -> number)?,
	countdown: number?, -- seconds
	cookTime: number?, -- seconds for the whole dish
	judgeTime: number?, -- seconds of suspense before results
	judges: { Scoring.Judge }?,
}

local DEFAULT_JUDGES: { Scoring.Judge } = {
	{ name = "The Critic", weights = { Hold = 1.5, Amount = 1.2 }, strictness = 0.8 },
	{ name = "The Showman", weights = { Tap = 1.4, Sequence = 1.3 }, strictness = 0.4 },
	{ name = "The Purist", strictness = 0.6 },
}

local CookOff = {}
CookOff.__index = CookOff

function CookOff.new(options: Options?)
	local o = options or {}
	return setmetatable({
		phase = "Lobby" :: Phase,
		clock = o.clock or os.clock,
		countdown = o.countdown or 3,
		cookTime = o.cookTime or 90,
		judgeTime = o.judgeTime or 4,
		judges = o.judges or DEFAULT_JUDGES,
		contestants = {} :: { Contestant },
		phaseAt = 0,
		winner = nil :: string?,
		listeners = {} :: { (string, any) -> () },
	}, CookOff)
end

--[[ fn(event, data): "phase" when the phase changes, "step" when a contestant finishes a step. ]]
function CookOff.onEvent(self, fn: (string, any) -> ())
	table.insert(self.listeners, fn)
end

local function emit(self, event: string, data: any)
	for _, fn in self.listeners do
		task.spawn(fn, event, data)
	end
end

local function setPhase(self, phase: Phase)
	self.phase = phase
	self.phaseAt = self.clock()
	emit(self, "phase", phase)
end

function CookOff.join(self, id: string, recipe: any): boolean
	if self.phase ~= "Lobby" then
		return false
	end
	for _, c in self.contestants do
		if c.id == id then
			return false
		end
	end
	table.insert(self.contestants, { id = id, recipe = recipe })
	return true
end

function CookOff.start(self): boolean
	if self.phase ~= "Lobby" or #self.contestants < 2 then
		return false
	end
	setPhase(self, "Countdown")
	return true
end

function CookOff.contestant(self, id: string): Contestant?
	for _, c in self.contestants do
		if c.id == id then
			return c
		end
	end
	return nil
end

--[[ A contestant's input for their current step. Ignored outside the Cooking phase. ]]
function CookOff.submit(self, id: string, input: any): number?
	if self.phase ~= "Cooking" then
		return nil
	end
	local c = self:contestant(id)
	if not c or not c.session then
		return nil
	end
	local q = c.session:submit(input)
	if q then
		emit(self, "step", { id = id, quality = q, done = c.session:isDone() })
	end
	return q
end

local function judgeAll(self)
	local best, bestTotal, tie = nil, -1, false
	for _, c in self.contestants do
		local steps = if c.session then table.clone(c.session.results) else {}
		-- steps never reached count as burned
		for i = #steps + 1, #c.recipe.steps do
			table.insert(steps, { kind = c.recipe.steps[i].kind, quality = 0, label = "" })
		end
		local cards, total = Scoring.panel(self.judges, steps)
		c.cards, c.total = cards, total
		if total > bestTotal then
			best, bestTotal, tie = c.id, total, false
		elseif total == bestTotal then
			tie = true
		end
	end
	self.winner = if tie then nil else best
end

--[[ Advance timers. Call often (every Heartbeat is fine). ]]
function CookOff.update(self)
	local t = self.clock() - self.phaseAt
	if self.phase == "Countdown" and t >= self.countdown then
		for _, c in self.contestants do
			c.session = CookSession.new(c.recipe, { clock = self.clock, timeout = self.cookTime })
		end
		setPhase(self, "Cooking")
	elseif self.phase == "Cooking" then
		local allDone = true
		for _, c in self.contestants do
			if c.session and not c.session:isDone() then
				allDone = false
			end
		end
		if allDone or t >= self.cookTime then
			judgeAll(self)
			setPhase(self, "Judging")
		end
	elseif self.phase == "Judging" and t >= self.judgeTime then
		setPhase(self, "Results")
	end
end

--[[ Final standings, highest total first. Available once judging has happened. ]]
function CookOff.standings(self): { { id: string, total: number, cards: { any } } }
	local out = {}
	for _, c in self.contestants do
		if c.total then
			table.insert(out, { id = c.id, total = c.total, cards = c.cards or {} })
		end
	end
	table.sort(out, function(a, b)
		return a.total > b.total
	end)
	return out
end

return CookOff
