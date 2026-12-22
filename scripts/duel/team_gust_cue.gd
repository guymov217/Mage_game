extends VoxelShape
## Both sides can see the same feather vanes around one fixed spot on
## live steam. They reveal neither an unseen shooter nor an aiming ray.
const World := preload("res://scripts/duel/duel_world.gd")
const Gust := preload("res://scripts/duel/team_gust.gd")
const Mix := preload("res://scripts/spells/spell_mix.gd")
const GOLD := Color("ffca63")
const MINT := Color("80ffe7")
var tip := ""


static func attach(m: DuelMatch) -> VoxelShape:
	var cue := new()
	cue.name = "TeamGustCue"
	cue.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cue.tip = Loc.t("Two Air Bolts • %.1f s") % Tuning.f("teams.shared_s")
	cue.hide()
	m.court.add_child(cue)
	return cue


## Steam rises faster than the aim tolerance. Hold a common point on its
## leading face and remove it once the rising field no longer covers it.
static func target(v: Dictionary, age: float, cfg: Dictionary, kind: String) -> Vector3:
	if kind not in ["steam_cloud", "steam_lane"] or v.shape not in ["cloud", "corridor"]:
		return Vector3.INF
	var at := Gust.centre(v, 0.0, cfg) + Vector3.UP * minf(float(v.radius) * 0.77, 1.03)
	if Mix.field_obscures(kind, v, age, cfg, at, at + Vector3.RIGHT * 0.01):
		return at
	return Vector3.INF


static func point(effect: Node) -> Vector3:
	if effect is World.Field and effect.age < float(effect.data.life):
		return target(effect.data, effect.age, effect.rules, effect.kind)
	if effect is Mix and effect.kind in ["steam_cloud", "steam_lane"]:
		for field: Dictionary in effect.active:
			if float(field["until"]) > effect.age:
				var at := target(field, effect.age - float(field.born), effect.cfg, effect.kind)
				if at.is_finite():
					return at
	return Vector3.INF


func update_cue(m: DuelMatch, seat: int, camera: Camera3D, fields: Array[Node]) -> void:
	hide()
	if m.phase not in ["fight", "final_test"] or m.decided or m.is_out(seat) or not Gust.enabled(m):
		return
	var ally := false
	for i in m.score.size():
		if i != seat and m.same_team(i, seat) and not m.is_out(i):
			ally = true
			break
	if not ally:
		return
	var eye := camera.global_position
	var anchor := Vector3.INF
	var best := INF
	for effect in fields:
		var at := point(effect)
		if not at.is_finite() or not camera.is_position_in_frustum(at):
			continue
		var gap := eye.distance_squared_to(at)
		if gap > 1.0 and gap < best and Gust.clear_line(m.court, eye, at):
			anchor = at
			best = gap
	if not anchor.is_finite():
		return
	global_position = anchor
	var cubes := []
	var up := Vector3.UP
	var side := camera.global_basis.x
	# Facing feathers leave the middle of the target free. Two bright
	# tips point to the shared aim. Keep the gap legible without colour.
	for sign_: int in [-1, 1]:
		var out := side * sign_
		var shade := GOLD if sign_ < 0 else MINT
		for i in 7:
			var stem := out * (0.18 + 0.062 * i) + up * (0.014 * i * i - 0.024 * i)
			cubes.append(VoxelShape.cube(stem, 0.064, Color.WHITE, 1.13))
			if i in [1, 3, 5]:
				for j in 3:
					var tip_at := stem + (out * 0.074 - up * 0.017) * (j + 1)
					cubes.append(VoxelShape.cube(tip_at, 0.073 - j * 0.011, shade, 1.18))
		cubes.append(VoxelShape.cube(out * 0.24 - up * 0.09, 0.083, shade, 1.36))
	set_cubes(cubes)
	show()
