extends Node3D
## Bram, the porter by the arrival arch: greets whoever comes in, says one line, then points his lantern along the path.
## [E] beside him opens the journal. Scenery like the pupils: no body, no part in any match.
const Path := preload("res://scripts/ordan/hub/academy_path.gd")
const NAME := 'Bram'
const MAP_KNOWN := "academy_map_known" # he has told of the map, or the player has opened it
const AT := Vector2(-1.5, 2.6)      # plan: left of the arrival, clear of the walkers' lane
const HEIGHT := 1.5
const LIGHT := Color("ffc77d")
enum { WAITING, GREETING, POINTING }

var guide: Node3D
var life: Node3D
var spot: HubSpot
var mood := WAITING
var _told := ""                     # the step he spoke of last
var _t := 0.0
var _yaw := PI
var _body: AcademyPerson            # his lantern on its staff and all (data/academy_people.json "bram")


func setup(g: Node3D, l: Node3D) -> void:
	guide = g
	life = l
	name = NAME
	position = HubKit.at(AT.x, AT.y)
	spot = HubSpot.make(self, Vector3.UP * HEIGHT, "use", "Ask the way", "", "", 0.55, func() -> void: guide.session.open_class())
	spot.who = NAME
	if life == null:
		return
	_body = AcademyPerson.make("bram")
	_body.position = position
	life.add_child(_body)
	_body.solid()
	var flame := OmniLight3D.new()
	flame.position = _body.mesh.get_meta("lamp") + Vector3(0, 0, 0.1)
	flame.light_color = LIGHT
	flame.light_energy = Tuning.f("guide.lantern_energy")
	flame.omni_range = Tuning.f("guide.lantern_m")
	_body.add_child(flame)


func show_for(on: bool) -> void:
	spot.enabled = on
	visible = on
	if _body != null:
		_body.visible = on


## His line for a step, in the player's language.
static func line_for(step: Dictionary) -> String:
	match String(step.get("kind", "")):
		"":
			return Loc.t("Every page is written. The academy is yours.")
		"lesson":
			return Loc.t("Welcome! Your first lesson is in the Lab Tower.")
		"trials", "master", "place":
			return Loc.t("Follow the compass.")
		"rector":
			return Loc.t("The Rector is waiting for you. Follow the compass.")
	return Loc.t("%s is waiting for you. Follow the compass.") % String(step.who)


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
	if not guide.voiced:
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
	if _body == null:
		return
	var to := player - global_position
	var still: bool = guide._still
	var face := atan2(to.x, to.z)
	var eyes := get_viewport().get_camera_3d()
	if eyes != null and gap < Tuning.f("guide.greet_m") * 2.0:
		# Turned to whoever is watching, so his staff does not stand before his face.
		var seen := eyes.global_position - global_position
		face = lerp_angle(face, atan2(seen.x, seen.z), 0.9)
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
	if point.is_finite():
		_body.point(point.rotated(Vector3.UP, -_yaw) + Vector3.UP * (0.12 + (0.0 if still else 0.05 * sin(_t * 2.6))))
	else:
		_body.reach(Basis(Vector3.BACK, -lift * (0.35 + sway)) * Basis(Vector3.RIGHT, -1.9 * lift), Basis(Vector3.RIGHT, -0.75 * lift))
	_body.rotation = Vector3(0.0, _yaw, 0.0 if still else 0.02 * sin(_t * 1.7))
	if gap < Tuning.f("guide.greet_m") * 2.0:
		_body.look(_body.transform.affine_inverse() * (player + Vector3.UP * 0.45), 1.0 if still else 0.1)
	else:
		_body.ahead(0.05)
	var cam := get_viewport().get_camera_3d()
	_body.visible = cam != null and cam.global_position.distance_squared_to(global_position + Vector3.UP) > 1.6
