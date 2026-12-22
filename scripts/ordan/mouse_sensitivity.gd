extends RefCounted
## A preference is an exact integer percentage. Godot reads saved JSON
## numbers as floats. Unknown values remain neutral on both paths.
const AIM := "mouse_aim_pct"
const DRAW := "mouse_draw_pct"
const STEPS := [50,75,100,125,150,175,200]


static func percent(prefs: Variant, key: String) -> int:
	var n: Variant = prefs.get(key) if prefs is Dictionary else null
	if (n is float or n is int) and n>=STEPS[0] and n<=STEPS[-1] and n==int(n) and int(n) in STEPS:
		return int(n)
	return 100


static func step(prefs: Dictionary, key: String, direction: int) -> int:
	var i := STEPS.find(percent(prefs,key))
	return STEPS[posmod(i+direction,STEPS.size())]


static func gains(prefs: Variant) -> Vector2:
	return Vector2(percent(prefs,AIM),percent(prefs,DRAW))/100.0
