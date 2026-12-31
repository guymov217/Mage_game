extends Control
## A small sign over whatever can be used near the player: its kind in a round badge, the same badges as on the map, and its name
## once it is close (docs/tech/academy_guidance.md, "Signs"). The one the compass leads to has its gold mark instead, first of all. Nothing is signed that
## cannot be used now, never more than MOST at once, and nothing through a wall.
const Ink := preload("res://scripts/ordan/hub/academy_map_ink.gd")
const MOST := 5
const LOOKS_PER_FRAME := 2
## Kind -> the word beside its prompt, and whether it is beside the story (a thing nobody has to do).
const SORTS := {"story": ["Story", false], "class": ["Classes", true], "practice": ["Practice", true], "trial": ["Creature trials", true],
	"duel": ["Duel", false], "gear": ["Look and wand", false], "book": ["The Library", false]}
var session: Node
var shown: Array[HubSpot] = []       # signed in the last frame, the nearest first
var _open := {}                      # spot -> nothing stands between the eye and it
var _fade := {}                      # spot -> 0..1
var _turn := 0
var _ink := Ink.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## The words under a prompt: "Story", or what it is and that it can wait.
static func note(sort: String) -> String:
	if not SORTS.has(sort):
		return ""
	var word := Loc.t(SORTS[sort][0])
	return Loc.t("Optional") + "   ·   " + word if SORTS[sort][1] else word


## What a sign calls the thing: the person, the place, or what is done there.
static func name_of(s: HubSpot) -> String:
	return s.who if s.who != "" else Loc.t(s.title if s.title != "" else s.verb)


## The kind a thing is for this player now: whatever the compass is for belongs to the story.
func sort_of(s: HubSpot) -> String:
	return "story" if is_goal(s) else s.sort


func is_goal(s: HubSpot) -> bool:
	var guide: Node3D = session.guide if is_instance_valid(session.guide) else null
	if guide == null or guide.step.is_empty() or not String(guide.step.kind) in guide.Path.STORY:
		return false
	return s.sort != "" and s.global_position.distance_to(guide.goal_of(guide.step)) < 0.6


## The compass leads here: the story's next, or what the player picked.
func is_marked(s: HubSpot) -> bool:
	var guide: Node3D = session.guide if is_instance_valid(session.guide) else null
	return guide != null and guide.led and not guide.step.is_empty() and s.global_position.distance_to(guide.goal_of(guide.step)) < 0.6


func _process(dt: float) -> void:
	var hub := session.scene as AcademyHub if session != null and is_instance_valid(session.scene) and session.scene is AcademyHub else null
	visible = hub != null and session.state == "hub" and hub.wizard != null and session.overlay == null and session.ui.book == null \
		and hub.queued == "" and not session._busy and not session.ui.paused
	if not visible:
		_fade.clear()
		return
	var near := _near(hub)
	_look(hub, near)
	var keep := {}
	for s: HubSpot in near.slice(0, MOST):
		keep[s] = true
	for s: HubSpot in near:
		var on: bool = keep.has(s) and _open.get(s, false) and s != session.focus
		_fade[s] = move_toward(float(_fade.get(s, 0.0)), 1.0 if on else 0.0, dt * 4.0)
	shown.assign(near.filter(func(s: HubSpot) -> bool: return float(_fade.get(s, 0.0)) > 0.0))
	queue_redraw()


## Everything with a sign within reach of the eye, the nearest first.
func _near(hub: AcademyHub) -> Array[HubSpot]:
	var here := hub.player_pos()
	var far := Tuning.f("guide.sign_far_m")
	var out: Array[HubSpot] = []
	for s: HubSpot in hub.spots:
		if s.enabled and s.sort != "" and s.is_visible_in_tree() and s.global_position.distance_to(here) < far:
			out.append(s)
	out.sort_custom(func(a: HubSpot, b: HubSpot) -> bool: return is_marked(a) if is_marked(a) != is_marked(b) else a.global_position.distance_squared_to(here) < b.global_position.distance_squared_to(here))
	return out


## Two looks a frame are enough for a handful of signs.
func _look(hub: AcademyHub, near: Array[HubSpot]) -> void:
	var cam: Camera3D = hub.magister
	if near.is_empty() or not is_instance_valid(cam):
		return
	var space := hub.get_world_3d().direct_space_state
	for i in LOOKS_PER_FRAME:
		_turn = (_turn + 1) % near.size()
		var s := near[_turn]
		var to := over(s)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, to, VoxelPart.LAYER_WORLD))
		_open[s] = hit.is_empty() or (hit.position as Vector3).distance_to(to) < 1.0


## Where the sign hangs: over a head, or over the middle of a thing.
static func over(s: HubSpot) -> Vector3:
	return s.global_position + s.head + Vector3.UP * (0.75 if s.who != "" else 0.95)


func _draw() -> void:
	var hub := session.scene as AcademyHub
	var cam: Camera3D = hub.magister if hub != null else null
	if not is_instance_valid(cam):
		return
	var k := minf(size.x / 1400.0, size.y / 790.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * k)
	_ink.on = self
	var here := hub.player_pos()
	var far := Tuning.f("guide.sign_far_m")
	var face := HubFonts.face(true)
	var px := HubFonts.size_for(17)
	for i in range(shown.size() - 1, -1, -1):
		var s := shown[i]
		var at := over(s)
		if cam.is_position_behind(at):
			continue
		var gap := s.global_position.distance_to(here)
		var p := cam.unproject_position(at) / k
		if not Rect2(Vector2.ZERO, size / k).grow(80.0).has_point(p):   # beside the camera a sign lands a mile off the screen
			continue
		var a := float(_fade[s]) * smoothstep(far, far * 0.8, gap)
		modulate.a = 1.0
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * k)
		_ink.fade = a
		if is_marked(s):
			_ink.at = Vector2.ZERO
			_ink.goal(p, lerpf(19.0, 13.0, clampf(gap / far, 0.0, 1.0)), a)
		else:
			_ink.icon(sort_of(s), p, lerpf(15.0, 9.0, clampf(gap / far, 0.0, 1.0)))
		var word := a * smoothstep(Tuning.f("guide.sign_name_m"), Tuning.f("guide.sign_name_m") * 0.8, gap)
		if word > 0.01:
			var text := name_of(s)
			var w := face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			var q := p + Vector2(-w * 0.5, 34.0)
			draw_string_outline(face, q, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(0.03, 0.02, 0.05, 0.8 * word))
			draw_string(face, q, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(1.0, 0.95, 0.85, word))
