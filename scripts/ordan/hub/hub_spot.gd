class_name HubSpot
extends Node3D
## Something in the hub a wizard can use (docs/style/hud_hub.md B3, B6): it has brass fittings, and when he is within
## hub.use_reach_m and looks at it (hub.use_cone_deg, its own size added) a soft brass light comes up on it and the
## prompt shows beside it: the device's glyph and one verb (Loc). A plaque spot also carries a card (title and body,
## Loc) that rises by itself the first hub.plaque_auto_times he stops there, then on [E] Read.
## All its words are English catalog keys (i18n/catalog.json), translated when shown.

var kind := "use"                # "use" (verb + action), "plaque" (a card), "door" (closed: the card says why)
var verb := ""                   # the prompt's verb (catalog key)
var who := ""                    # who offers it (a name, shown before the verb)
var title := ""                  # the card's title (catalog key)
var body := ""                   # the card's body (catalog key)
var sort := ""                   # what kind of thing it is (hub_signs.gd SORTS): its sign and the word beside its prompt; "" for none
var head := Vector3.ZERO        # where the one who offers it stands, from the spot itself
var reach := 3.0
var size := 0.5                  # its half-size (m): a big thing is easier to look at
var action := Callable()         # what [E] does (for "use")
var enabled := true
var seen := 0                    # how many times its card rose by itself
var focus_k := 0.0               # 0..1, the rim light
var _glow: OmniLight3D


static func make(parent: Node3D, pos: Vector3, kind_: String, verb_: String, title_ := "", body_ := "", size_ := 0.5, action_ := Callable()) -> HubSpot:
	var s := HubSpot.new()
	s.kind = kind_
	s.verb = verb_
	s.title = title_
	s.body = body_
	s.size = size_
	s.action = action_
	s.reach = Tuning.f("hub.plaque_reach_m") if kind_ == "plaque" else Tuning.f("hub.use_reach_m")
	s.name = "Spot_" + (verb_ if verb_ != "" else title_).replace(" ", "_").left(24)
	parent.add_child(s)
	s.position = pos
	if DisplayServer.get_name() != "headless":
		s._glow = OmniLight3D.new()
		s._glow.light_color = Color(1.0, 0.8, 0.5)
		s._glow.light_energy = 0.0
		s._glow.omni_range = 1.6 + size_
		s._glow.shadow_enabled = false
		s._glow.position = Vector3(0, 0.3, 0.6)
		s.add_child(s._glow)
	return s


## How well `cam` looks at it from `from` (the wizard): the angle (deg) off the look past its own size, or INF when out of
## reach or behind.
func look_angle(cam: Camera3D, from: Vector3) -> float:
	if not enabled or not is_inside_tree():
		return INF
	var p := global_position
	if Vector2(p.x - from.x, p.z - from.z).length() > reach + size:
		return INF
	var fwd := -cam.global_transform.basis.z
	var to := p - cam.global_position
	var d := to.length()
	if d < 0.01:
		return 0.0
	var ang := rad_to_deg(fwd.angle_to(to / d)) - rad_to_deg(atan2(size, d))
	return maxf(ang, 0.0)


## The verb shown in the prompt (a plaque's is "Read").
func prompt_verb() -> String:
	if kind == "plaque" or kind == "door":
		return "Read"
	return verb


## What it covers on `cam`'s screen: whoever offers it from hat to belt, or the thing itself (Rect2() behind the camera).
func screen_box(cam: Camera3D) -> Rect2:
	var mid := global_position + head
	var half := Vector2(0.38, 0.55) if who != "" else Vector2(1.0, 0.7) * minf(size, 0.8)
	var out := Rect2()
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p := mid + cam.global_basis.x * c.x * half.x + Vector3.UP * c.y * half.y
		if cam.is_position_behind(p):
			return Rect2()
		var q := cam.unproject_position(p)
		out = Rect2(q, Vector2.ZERO) if c == Vector2(-1, -1) else out.expand(q)
	return out


func _process(dt: float) -> void:
	if _glow != null:
		_glow.light_energy = move_toward(_glow.light_energy, focus_k * 0.9, dt * 3.0)
