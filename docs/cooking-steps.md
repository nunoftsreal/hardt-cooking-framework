# Cooking steps

A recipe's `steps` list is its mechanic. Each step has a `kind`, which decides what the player does and how it's scored from 0 to 1.

| Kind | Player does | Spec fields | Input the client sends |
|---|---|---|---|
| `Tap` | Presses once while a moving marker crosses a zone | `window = { start, finish }` as fractions of `duration` (default 1.6 s) | `{ at = seconds since the step began }` |
| `Hold` | Holds a button to heat or sear, releases on time | `target` seconds, `tolerance` seconds of full marks | `{ held = seconds }` |
| `Sequence` | Presses keys in order (whisk, chop, plate) | `keys = { "Q", "E", ... }`, `timeLimit` | `{ pressed = { ... }, took = seconds }` |
| `Amount` | Pours or seasons up to a line | `target` 0 to 1, `tolerance` | `{ amount = 0..1 }` |

Every step also accepts `label` (shown to the player) and `weight` (how much it counts toward the grade, default 1).

## Scoring rules worth knowing

- **Tap:** the middle third of the window is perfect (1.0), anywhere else inside it is 0.85, and misses fade from 0.6 to 0.
- **Hold:** undercooking is punished harder than overcooking, because raw food is worse than a dark crust.
- **Sequence:** wrong keys cost accuracy and extra presses cost half a key each. Speed only matters past the time limit.
- **Amount:** full marks within the tolerance, fading to 0 over another 0.3.

Malformed input (a string where a number belongs, a missing field) scores 0 instead of throwing, because it comes from clients.

## Grades

| Grade | Quality | Reward multiplier |
|---|---|---|
| S | 0.93+ | 1.5× |
| A | 0.82+ | 1.2× |
| B | 0.68+ | 1.0× |
| C | 0.50+ | 0.75× |
| D | 0.30+ | 0.5× |
| F | below | 0.25× |

## Your own step kind

Register a kind with a validator (runs when a session is created) and a scorer:

```lua
Hardt.Cooking.Steps.register("Stir", {
	validate = function(spec)
		assert(type(spec.turns) == "number", "Stir needs turns")
	end,
	score = function(spec, input)
		-- input.turns: full circles the player drew; input.took: seconds
		local accuracy = 1 - math.abs((input.turns or 0) - spec.turns) / spec.turns
		return math.clamp(accuracy, 0, 1)
	end,
})
```

Keep scorers pure: same spec and input, same score. That way the client can preview a score for instant feedback while the server stays the authority.
