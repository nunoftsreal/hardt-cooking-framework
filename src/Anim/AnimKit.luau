--!strict
--[[
	AnimKit: small helpers for smooth procedural animation (cooking motions, cutscene
	cameras, quick-time-event feedback). Everything is a pure function of time, so an
	animation can be scrubbed, paused or replayed exactly.

		local k = AnimKit.smoother(AnimKit.seg(t, 1.0, 2.5))  -- 0..1 over that window, eased
		local cam = AnimKit.cframeTrack({ {0, cfA}, {2, cfB}, {4, cfC} })
		camera.CFrame = cam(t)

	Rule of thumb from building cutscenes: ease everything, overlap segments a little,
	and never cut a motion off abruptly unless the moment calls for a snap.
]]

local AnimKit = {}

function AnimKit.clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

--[[ Where t sits between a and b, clamped to 0..1. ]]
function AnimKit.seg(t: number, a: number, b: number): number
	if b <= a then
		return if t >= b then 1 else 0
	end
	return math.clamp((t - a) / (b - a), 0, 1)
end

function AnimKit.smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

--[[ Smootherstep: zero velocity AND acceleration at both ends. The default for bodies. ]]
function AnimKit.smoother(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * x * (x * (x * 6 - 15) + 10)
end

function AnimKit.easeOut(x: number): number
	x = math.clamp(x, 0, 1)
	return 1 - (1 - x) ^ 3
end

function AnimKit.easeIn(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * x
end

--[[ Overshoot and settle, for UI pops and "slam" titles. ]]
function AnimKit.back(x: number, overshoot: number?): number
	x = math.clamp(x, 0, 1)
	local c = overshoot or 1.70158
	return 1 + (c + 1) * (x - 1) ^ 3 + c * (x - 1) ^ 2
end

--[[ 0 -> 1 -> 0 over [a, b], smooth at both ends. Good for a one-off gesture. ]]
function AnimKit.bump(t: number, a: number, b: number): number
	local u = AnimKit.seg(t, a, b)
	return math.sin(u * math.pi) ^ 2
end

--[[ Frame-rate independent exponential smoothing toward a target.
	`speed` is roughly "how many times per second the gap closes by ~63%". ]]
function AnimKit.damp(current: number, target: number, speed: number, dt: number): number
	return target + (current - target) * math.exp(-speed * dt)
end

--[[ A keyframe track over numbers (or anything with + - and * number: Vector3, etc.)
	using Catmull-Rom tangents, so motion passes through every key without kinks.
	keys = { { time, value }, ... } sorted by time. Returns fn(t) -> value. ]]
function AnimKit.track(keys: { { any } }): (number) -> any
	assert(#keys >= 1, "AnimKit.track needs at least one key")
	local n = #keys
	return function(t: number)
		if t <= keys[1][1] then
			return keys[1][2]
		elseif t >= keys[n][1] then
			return keys[n][2]
		end
		local i = 1
		while i < n - 1 and t > keys[i + 1][1] do
			i += 1
		end
		local t0, t1 = keys[i][1], keys[i + 1][1]
		local p0, p1 = keys[i][2], keys[i + 1][2]
		local prev = keys[math.max(1, i - 1)]
		local nxt = keys[math.min(n, i + 2)]
		local dt = t1 - t0
		-- tangents scaled to this segment's duration
		local m0 = (p1 - prev[2]) * (dt / math.max(1e-6, t1 - prev[1]))
		local m1 = (nxt[2] - p0) * (dt / math.max(1e-6, nxt[1] - t0))
		local u = (t - t0) / dt
		local u2, u3 = u * u, u * u * u
		return p0 * (2 * u3 - 3 * u2 + 1) + m0 * (u3 - 2 * u2 + u) + p1 * (-2 * u3 + 3 * u2) + m1 * (u3 - u2)
	end
end

--[[ A CFrame track: smooth position (spline) and smoothly eased rotation (slerp per segment). ]]
function AnimKit.cframeTrack(keys: { { any } }): (number) -> CFrame
	local posKeys = {}
	for _, k in keys do
		table.insert(posKeys, { k[1], (k[2] :: CFrame).Position })
	end
	local pos = AnimKit.track(posKeys)
	local n = #keys
	return function(t: number): CFrame
		local i = 1
		while i < n and t > keys[i + 1][1] do
			i += 1
		end
		local a: CFrame = keys[i][2]
		local b: CFrame = keys[math.min(n, i + 1)][2]
		local u = if i < n then AnimKit.smoother(AnimKit.seg(t, keys[i][1], keys[i + 1][1])) else 1
		local rot = a.Rotation:Lerp(b.Rotation, u)
		return CFrame.new(pos(t)) * rot
	end
end

--[[ Linear blend of two Motor6D poses ({ [jointName] = CFrame }); missing joints use identity. ]]
function AnimKit.lerpPose(a: { [string]: CFrame }, b: { [string]: CFrame }, u: number): { [string]: CFrame }
	local out = {}
	local identity = CFrame.new()
	for name, cf in a do
		out[name] = cf:Lerp(b[name] or identity, u)
	end
	for name, cf in b do
		if out[name] == nil then
			out[name] = identity:Lerp(cf, u)
		end
	end
	return out
end

--[[ Apply a pose to a rig's Motor6Ds by name (sets .Transform, which plays well with
	kinematic cutscene actors). `skip` lets IK or another system own some joints. ]]
function AnimKit.apply(model: Model, pose: { [string]: CFrame }, skip: { [string]: boolean }?)
	for _, m in model:GetDescendants() do
		if m:IsA("Motor6D") and not (skip and skip[m.Name]) then
			local cf = pose[m.Name]
			if cf then
				m.Transform = cf
			end
		end
	end
end

return AnimKit
