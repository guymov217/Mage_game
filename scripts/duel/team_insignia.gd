extends RefCounted
## Private teams sit together. Show the same sign in the hall, the score
## and the world, so identifying a target never depends on hue alone.
const Vision := preload("res://scripts/ordan/vision.gd")
const LETTERS := "ABCDEFGH"
const ALLY := Color("94ecd9")
const FOE := Color("ffb19b")
const BASE := Color("0a1424", 0.92)


## Deathmatch uses one score per wizard. Stable seat order breaks display
## ties only; the referee decides the outcome.
static func score_order(scores: Array, departed := 0) -> Array:
	var order := range(scores.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var left_a := (departed & (1 << a)) != 0
		var left_b := (departed & (1 << b)) != 0
		if left_a != left_b:
			return left_b
		return a < b if scores[a] == scores[b] else scores[a] > scores[b])
	return order


static func time_text(seconds: float) -> String:
	var left := maxi(0, ceili(seconds))
	return "%d:%02d" % [floori(left / 60.0), left % 60]


static func title(players: int) -> String:
	var members := players >> 1
	return Loc.t("Team battle") + "    %d × %d" % [members, members]


static func lineup(seat: int, players: int) -> String:
	var first := RoundRules.team_leader(seat, players)
	var badges := PackedStringArray()
	for i in (players >> 1):
		badges.append(LETTERS[first + i])
	return " + ".join(badges)


## Left in the hall, top in the HUD. Keep the local team first.
static func leader(seat: int, side: int, players: int) -> int:
	var own := RoundRules.team_leader(seat, players)
	return own if side == 0 else (players >> 1) - own


static func tint(ally: bool) -> Color:
	return Vision.tone(Vision.mode(),not ally,ALLY if ally else FOE)


static func mark(canvas: CanvasItem, at: Vector2, r: float, ally: bool, faded := false) -> void:
	var profile := Vision.mode()
	var ink := Vision.tone(profile,not ally,ALLY if ally else FOE)
	if faded:
		ink.a = 0.41
	var stroke := maxf(1.2, r * 0.10)
	if profile!="standard":
		stroke = maxf(1.2,r*0.15)
		var edge := Color(Vision.RIM,0.63 if faded else 1.0)
		if ally:
			canvas.draw_arc(at,r,0,TAU,36,edge,stroke+2.15,true)
		else:
			var x := Vector2.RIGHT*r*1.2
			var y := Vector2.DOWN*r*1.2
			canvas.draw_polyline(PackedVector2Array([at-y,at+x,at+y,at-x,at-y]),edge,stroke+2.15,true)
	if ally:
		canvas.draw_circle(at, r, BASE, true, -1.0, true)
		canvas.draw_arc(at, r, 0, TAU, 36, ink, stroke, true)
	else:
		var d := r * 1.20
		var corners := PackedVector2Array([at + Vector2.UP * d, at + Vector2.RIGHT * d, at + Vector2.DOWN * d, at + Vector2.LEFT * d])
		canvas.draw_colored_polygon(corners, BASE)
		corners.append(corners[0])
		canvas.draw_polyline(corners, ink, stroke, true)
