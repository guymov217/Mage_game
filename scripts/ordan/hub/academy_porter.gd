extends Node3D
## Bram, the porter by the arrival arch: greets whoever comes in, says one line, then points his lantern along the path.
## [E] beside him opens the journal. Scenery like the pupils: no body, no part in any match.
const Path := preload("res://scripts/ordan/hub/academy_path.gd")
const NAME := 'Bram'
const MAP_KNOWN := "academy_map_known" # he has told of the map, or the player has opened it
const AT := Vector2(-1.5, 2.6)      # plan: left of the arrival, clear of the walkers' lane
const HEIGHT := 1.5
const ARM := Vector3(0.258, -0.572, 0.779) # the way the scholars' free arm hangs (academy_life._scholar_pair)
enum { WAITING, GREETING, POINTING }

var guide: Node3D
var life: Node3D
var spot: HubSpot
var mood := WAITING
var _told := ""                     # the step he spoke of last
var _t := 0.0
var _yaw := PI
var _row: Array = []                # academy_life's scholar: [body, from, to, yaw, arm index, sleeve, hand]
var _book: Node3D
var _lantern: MultiMeshInstance3D


func setup(g: Node3D, l: Node3D) -> void:
	guide = g
	life = l
	name = NAME
	position = HubKit.at(AT.x, AT.y)
	spot = HubSpot.make(self, Vector3.UP * HEIGHT, "use", "Ask the way", "", "", 0.55, func() -> void: guide.session.open_class())
	spot.who = NAME
	if life == null:
		return
	var pair: Array = life.call("_scholar_pair", position, position, 2, _yaw, 4, "dfa035")
	_row = pair[0]
	_book = pair[1]
	_book.visible = false
	# The lantern on its staff, in the hand he does not wave with.
	life.call("_bar", Vector3(-0.5, 0.05, 0.12), Vector3(-0.5, 2.05, 0.12), 0.055, Color("cd8946"), 0.3)
	life.call("_bar", Vector3(-0.5, 2.0, 0.12), Vector3(-0.8, 2.0, 0.12), 0.05, Color("cd8946"), 0.3)
	life.call("_box", Vector3(-0.77, 1.74, 0.12), Vector3(0.2, 0.26, 0.2), Color("ffd27a"), 2.2)
	for y: float in [1.59, 1.9]:
		life.call("_box", Vector3(-0.77, y, 0.12), Vector3(0.26, 0.05, 0.26), Color("8a5a2c"), 0.3)
	_lantern = life.call("_batch", "porter_lantern", position, true)


func show_for(on: bool) -> void:
	spot.enabled = on
	visible = on
	for n in [_row[0] if not _row.is_empty() else null, _lantern]:
		if n != null:
			(n as Node3D).visible = on


## His line for a step, in the player's language.
static func line_for(step: Dictionary) -> String:
	match String(step.get("kind", "")):
		"":
			return Loc.t("Every page is written. The academy is yours.")
		"lesson":
			return Loc.t("Welcome! Your first lesson is in the Lab Tower.")
		"trials", "master", "place":
			return Loc.t("Follow the star.")
		"rector":
			return Loc.t("The Rector is waiting for you. Follow the star.")
	return Loc.t("%s is waiting for you. Follow the star.") % String(step.who)


## The player asked: he says it again.
func again() -> void:
	_told = ""


func tick(dt: float) -> void:
	_t += dt
	if not spot.enabled or guide.hub.wizard == null:
		return
	var player: Vector3 = guide.hub.player_pos()
	var gap := player.distance_to(global_position)
	var id := String(guide.step.get("id", "none"))
	if not guide.led:
		mood = WAITING
	elif guide.active() and gap < Tuning.f("guide.greet_m") and _told != id and not guide.session._busy:
		_told = id
		mood = GREETING
		_t = 0.0
		guide.say(NAME, line_for(guide.step), global_position + Vector3.UP * 2.35)
	elif mood == GREETING and _t > 2.4:
		mood = POINTING
	elif mood == POINTING and _t > Tuning.f("guide.map_hint_s") and gap < Tuning.f("guide.greet_m") and guide.active() \
			and Path.newcomer() and not bool(Save.get_value(MAP_KNOWN, false)):
		Save.set_value(MAP_KNOWN, true)
		guide.say(NAME, Loc.t("Lost? Press %s for the map.") % ('View' if guide.session.ui.pad else 'M'), global_position + Vector3.UP * 2.35)
	_pose(player, gap)


func _pose(player: Vector3, gap: float) -> void:
	if _row.is_empty():
		return
	var body: MultiMeshInstance3D = _row[0]
	var to := player - global_position
	var still: bool = guide._still
	var face := atan2(to.x, to.z)
	var point := Vector3.INF
	if mood == POINTING and guide.way.size() > 1 and gap > 1.9:
		# Half turned: his face is still the player's, his arm is the path's.
		var ahead: Vector2 = guide.way[1] - Vector2(AT.x, AT.y)
		point = Vector3(ahead.x, 0.0, -ahead.y).normalized()
		face = lerp_angle(face, atan2(point.x, point.z), 0.4)
	_yaw = lerp_angle(_yaw, face, 1.0 if still else 0.09)
	var lift := 0.0
	var sway := 0.0
	if mood == GREETING:
		lift = smoothstep(0.0, 0.3, minf(_t, 2.4 - _t))
		sway = 0.0 if still else 0.44 * sin(_t * 11.0)
	var turn := Basis(Vector3.BACK, -lift * (0.55 + sway)) * Basis(Vector3.RIGHT, -1.7 * lift)
	if point.is_finite():
		var level := point.rotated(Vector3.UP, -_yaw) + Vector3.UP * (0.12 + (0.0 if still else 0.05 * sin(_t * 2.6)))
		turn = Basis(Quaternion(ARM, level.normalized()))
	var pivot := Vector3(0.23, 1.14, 0)
	var motion := Transform3D(turn, pivot - turn * pivot)
	body.multimesh.set_instance_transform(_row[4], motion * _row[5])
	body.multimesh.set_instance_transform(_row[4] + 1, motion * _row[6])
	body.rotation = Vector3(0.0, _yaw, 0.0 if still else 0.02 * sin(_t * 1.7))
	var cam := get_viewport().get_camera_3d()
	body.visible = cam != null and cam.global_position.distance_squared_to(global_position + Vector3.UP) > 1.6
	_lantern.visible = body.visible
	_lantern.transform = body.transform
