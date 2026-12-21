extends RefCounted
## Glicko-2, Mark E. Glickman's March 2022 worked example and revised
## volatility solver. https://www.glicko.net/glicko/glicko2.pdf
## One period can contain multiple results. The duel server closes a
## period after each ranked match, using the same pre-match pair twice.

const BASE := 1500.0
const INITIAL_RD := 350.0
const INITIAL_VOLATILITY := 0.06
const SCALE := 173.7178
const VOLATILITY_TAU := 0.5
const EPSILON := 0.000001


static func initial() -> Dictionary:
	return {"rating": BASE, "rd": INITIAL_RD, "volatility": INITIAL_VOLATILITY}


## Step 5, with the Illinois bracket update. Only the server supplies ratings.
static func _f(x: float, a: float, delta_sq: float, phi_sq_v: float) -> float:
	var ex := exp(x)
	var total := phi_sq_v + ex
	return ex * (delta_sq - total) / (2.0 * total * total) - (x - a) / (VOLATILITY_TAU * VOLATILITY_TAU)


static func _volatility(sigma: float, delta_sq: float, phi_sq_v: float) -> float:
	var a := log(sigma * sigma)
	var left := a
	var right := a - VOLATILITY_TAU
	if delta_sq > phi_sq_v:
		right = log(delta_sq - phi_sq_v)
	else:
		while _f(right, a, delta_sq, phi_sq_v) < 0.0:
			right -= VOLATILITY_TAU
	var fl := _f(left, a, delta_sq, phi_sq_v)
	var fr := _f(right, a, delta_sq, phi_sq_v)
	for iteration in 100:
		if absf(right - left) <= EPSILON or fl == fr:
			break
		var mid := left + (left - right) * fl / (fr - fl)
		var fm := _f(mid, a, delta_sq, phi_sq_v)
		if fm * fr <= 0.0:
			left = right
			fl = fr
		else:
			fl *= 0.5
		right = mid
		fr = fm
	return exp(left * 0.5)


## Each result holds the opponent's original rating and RD, and the
## player's score (0, 0.5 or 1). The return value never mutates the input.
static func period(player: Dictionary, results: Array) -> Dictionary:
	var mu := (float(player.rating) - BASE) / SCALE
	var phi := float(player.rd) / SCALE
	var sigma := float(player.volatility)
	var information := 0.0
	var residual := 0.0
	for game: Dictionary in results:
		var other_mu := (float(game.rating) - BASE) / SCALE
		var other_phi := float(game.rd) / SCALE
		var g := 1.0 / sqrt(1.0 + 3.0 * other_phi * other_phi / (PI * PI))
		# Keep the probability strictly inside (0, 1) even at extreme gaps.
		var expected := 1.0 / (1.0 + exp(clampf(g * (other_mu - mu), -35.0, 35.0)))
		information += g * g * expected * (1.0 - expected)
		residual += g * (float(game.score) - expected)
	if not results.is_empty():
		var variance := 1.0 / information
		var delta := variance * residual
		sigma = _volatility(sigma, delta * delta, phi * phi + variance)
	var pre_sq := phi * phi + sigma * sigma
	var new_phi_sq := 1.0 / (1.0 / pre_sq + information)
	return {"rating": BASE + SCALE * (mu + new_phi_sq * residual),
		"rd": SCALE * sqrt(new_phi_sq), "volatility": sigma}
