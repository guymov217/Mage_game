extends "res://scripts/duel/pairs/light_bearer.gd"
## Hold the light in the air, never its victim. Each impact gets one
## palm print and each drawing at most one daze per exposed body.
const Art := preload("res://scripts/duel/pairs/shutter_art.gd")
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const Glare := preload("res://scripts/duel/pairs/glare_flash.gd")
var palms := []
var stars := []
var marked := {}
var _armed := INF
var _until := INF
var _look := []
var _opening := ""
var _turned := false
var _contact := false


func release_look() -> Dictionary:
	return {"chunks": Art.KNUCKLE, "sparks": [Art.SUN], "light": Art.RIM, "n": 11}


func bolt() -> void:
	var p := throw_body("telekinesis", budget, _land, Art.flight, ev.tip, ev.aim_dir, float(cfg.strike_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.can_sever = false
		p.g = 0.0
	cue("hand_out", ev.tip)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	if is_instance_valid(hit.get("fighter")) and not _hit(hit.fighter, hit.part, hit.at, hit.dir, Art.print_style()):
		return
	_close(hit.at + hit.normal * 0.17)


func burst() -> void:
	_pending = true


func nova() -> void:
	_pending = true


func wall() -> void:
	_pending = true


func rune() -> void:
	# Its palm waits for a gesture. Footfalls cannot trigger it.
	_pending = true


func raise() -> void:
	_pending = true


func beam() -> void:
	super()
	cue("hand_out", ev.tip)


func imbue() -> void:
	set_coat(_shed)
	cue("orb_seat", ev.tip)


func _close(at: Vector3) -> void:
	if not at.is_finite():
		return
	if palms.is_empty():
		_armed = age + (float(cfg.arm_s) if spec.form == "rune" else 0.09)
		_until = age + Tuning.f("combo.tk_light.shutter_s")
		note("closed", at)
		cue("hand_close", at)
	palms.append({"at": at, "born": age, "when": INF})


func open_form() -> void:
	match spec.form:
		"burst":
			var fan := deg_to_rad(float(cfg.fan_deg))
			for i in range(-1, 2):
				var way := flat_aim().rotated(UP, i * fan)
				var to := ev.tip + way * float(cfg.burst_m)
				var hit := SpellPhysics.beam_contact(ev.tip, to, source)
				if not hit.is_empty() and ev.tip.distance_to(hit.at) <= float(cfg.burst_m):
					to = hit.at - way * 0.18
				if sees(ev.tip, to):
					_close(to)
					_range(to, float(cfg.burst_m) * 0.68)
		"nova":
			var foot := feet_point()
			_close(foot + UP * 0.36)
			_range(foot + UP, float(cfg.nova_m))
		"wall":
			_wall()
			for p: Vector3 in anchors:
				_close(p)
		"raise", "rune":
			var foot := spot_ahead()
			var post := spec.form == "raise"
			var point := foot + UP * (1.59 if post else 0.22)
			if point.is_finite() and sees(ev.tip, point):
				_close(point)
				if post:
					anchors.append(point)
				else:
					cue("rune_carve", point)


func reach(f: Fighter, part: VoxelPart, at: Vector3, dir: Vector3) -> void:
	_hit(f, part, at, dir, Art.print_style())


func touched(at: Vector3) -> void:
	_close(at + UP * 0.28)
	_open("grip")


func _open(why: String) -> void:
	if _opening != "" or palms.is_empty():
		return
	_opening = why
	note(why)
	for i in palms.size():
		palms[i].when = age + (i * float(cfg.step_s) if spec.form == "burst" else 0.0)


func _flare(e: Dictionary) -> void:
	var at: Vector3 = e.at
	palms.erase(e)
	anchors.erase(at)
	if spec.form == "rune":
		_range(at + UP * 0.61, float(cfg.rune_m))
	if e.get("dim", false):
		splash(at, UP, 9, 1.3, 0.065, Art.KNUCKLE)
		cue("hand_open", at)
		note("dimmed", at)
		note("opened", int(told.get("opened", 0)) + 1)
		return
	var radius := float(cfg.flash_m)
	var span := float(cfg.blind_s) * Tuning.f("combo.payload_share") * clampf(spec.power, 0.5, 1.0)
	Glare.flash(self, at, radius, span)
	for f: Fighter in others():
		if _eligible(f) and f.torso.global_position.distance_to(at) <= radius and sees(at, f.torso.global_position):
			Reveal.mark(self, f)
			marked[f.get_instance_id()] = {"f": f, "end": age + float(cfg.show_s)}
	if is_instance_valid(home.lab()) and home.lab().perception != null:
		home.lab().perception.reveal_at(at)
	for other: Node in home._alive():
		if other != self and not other.retired and other.spec.subject in ["illusion", "shadow"]:
			other.felt("light", at, radius, 0.0, at)
	stars.append({"at": at, "born": age})
	if not told.has("opened") or spec.form == "burst":
		cue("hand_open", at)
	note("opened", int(told.get("opened", 0)) + 1)


# A shadow touching one fist smothers its light. Neighbouring fists
# keep their separate flashes and the TK impact keeps its own budget.
func shade(at: Vector3, r: float) -> void:
	for e: Dictionary in palms:
		if not e.get("dim", false) and at.distance_to(e.at) <= r + float(cfg.touch_m) and sees(at, e.at):
			e.dim = true
			note("shaded", e.at)


func arcane(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and not _turned and p.pos.distance_to(at) <= r + p.radius and sees(at, p.pos):
			p.vel = p.vel.rotated(UP, float(cfg.turn_rad))
			_turned = true
			note("deflected", p.pos)
	for e: Dictionary in palms:
		if at.distance_to(e.at) <= r + float(cfg.touch_m) and sees(at, e.at):
			_open("arcane_open")
			break


func _disturb() -> void:
	for p: SolidPieces.Piece in court.solid.pieces:
		if not p.in_flight() or p in thrown or p.ward_hit or p.kind != "blunt":
			continue
		for e: Dictionary in palms:
			var near_point := Geometry3D.get_closest_point_to_segment(e.at, p.prev, p.pos)
			if near_point.distance_to(e.at) <= p.radius + float(cfg.touch_m) and sees(near_point, e.at):
				_open("struck_open")
				return


func _flick() -> void:
	var hand: Caster = home.room.hand(ev.slot)
	if not is_instance_valid(hand) or not is_instance_valid(hand.input) or not is_instance_valid(hand.input.cam):
		return
	var ci := hand.input
	if ci.drawing or ci.charged() or ci.ward_held() or ci.fire_held or not is_instance_valid(source) or not source.alive:
		_look.clear()
		return
	var dir := ci.cam.look_dir()
	while not _look.is_empty() and age - float(_look[0].t) > float(cfg.flick_s):
		_look.pop_front()
	for sample: Dictionary in _look:
		if dir.angle_to(sample.dir) >= deg_to_rad(float(cfg.flick_deg)):
			_open("flick")
			return
	_look.append({"t": age, "dir": dir})


func _shine(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty():
		_open("release")
		return
	if _contact or jet.hit.is_empty():
		return
	_contact = true
	if is_instance_valid(jet.hit.get("fighter")) and not _hit(jet.hit.fighter, jet.hit.part, jet.to, jet.dir, Art.print_style()):
		return
	_close(jet.to - jet.dir * 0.15)


func during(dt: float) -> void:
	if held >= 0.0:
		_shine(dt)
	if not palms.is_empty() and _opening == "":
		_disturb()
		if age >= _until:
			_open("timeout")
		elif age >= _armed and spec.form != "beam":
			_flick()
	for e: Dictionary in palms.duplicate():
		if float(e.when) <= age:
			_flare(e)
	stars = stars.filter(func(e): return age - float(e.born) < 0.32)
	_unmark(false)


func _unmark(all_: bool) -> void:
	for id in marked.keys():
		var e: Dictionary = marked[id]
		if all_ or age >= float(e.end) or not is_instance_valid(e.f) or not e.f.alive:
			if is_instance_valid(e.f):
				Reveal.clear(self, e.f)
			marked.erase(id)


func left() -> bool:
	return not palms.is_empty() or not stars.is_empty() or not marked.is_empty()


func glows() -> Array:
	var out := []
	for e: Dictionary in stars:
		out.append({"at": e.at, "c": Art.SUN, "e": 1.47, "r": float(cfg.flash_m)})
	for e: Dictionary in palms:
		if e.get("dim", false):
			continue
		out.append({"at": e.at, "c": Art.RIM, "e": 0.68, "r": 1.24})
	return out


func paint(out: Array) -> void:
	Art.paint(self, out)


func retire() -> void:
	super()
	_unmark(true)
	palms.clear()
	stars.clear()


func _exit_tree() -> void:
	_unmark(true)
	super()
