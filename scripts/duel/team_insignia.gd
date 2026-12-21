extends RefCounted
## Private teams sit together. Show the same sign in the hall, the score
## and the world, so identifying a target never depends on hue alone.
const LETTERS := "ABCDEF"
const ALLY := Color("94ecd9")
const FOE := Color("ffb19b")
const BASE := Color("0a1424", 0.92)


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


static func mark(canvas: CanvasItem, at: Vector2, r: float, ally: bool, faded := false) -> void:
	var ink := ALLY if ally else FOE
	if faded:
		ink.a = 0.41
	var stroke := maxf(1.2, r * 0.10)
	if ally:
		canvas.draw_circle(at, r, BASE, true, -1.0, true)
		canvas.draw_arc(at, r, 0, TAU, 36, ink, stroke, true)
	else:
		var d := r * 1.20
		var corners := PackedVector2Array([at + Vector2.UP * d, at + Vector2.RIGHT * d, at + Vector2.DOWN * d, at + Vector2.LEFT * d])
		canvas.draw_colored_polygon(corners, BASE)
		corners.append(corners[0])
		canvas.draw_polyline(corners, ink, stroke, true)
