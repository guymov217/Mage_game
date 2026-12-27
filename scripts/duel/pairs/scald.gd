extends "res://scripts/duel/pairs/hot_blood.gd"
## Hot, wet blood clings to a patch of skin. No fire status, no spread
## to fuel and no acceleration of its clock on a roll.
const Wash := preload("res://scripts/duel/pairs/thaw_water.gd")
const Art := preload("res://scripts/duel/pairs/scald_art.gd")
var patches := []
var starved := false
var thaw_at := 0.0


func release_look() -> Dictionary:
	return {"chunks":Art.SYRUP, "sparks":[Art.ROSE, Art.HOT], "light":Art.HOT, "n":13}


func bolt() -> void:
	fly("blood", _land, Art.dart)
	if not thrown.is_empty():
		var p: SolidPieces.Piece = thrown[0]
		p.kind = "cut"
		p.mass_kg = float(cfg.mass_kg)
	cue("rain_blown", ev.tip)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or starved or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	if p.has_meta(&"washed"):
		return
	var a: Vector3 = hit.at + hit.normal * 0.11
	if hit.get("fighter") != null:
		receive(hit.fighter, hit.part, hit.at, hit.dir)
	else:
		_melt(a, float(cfg.splash_m))
		var prop := SolidPieces.breakable_of(hit.get("collider"))
		if is_instance_valid(prop) and is_instance_valid(Matter.current):
			Matter.current.contact_prop(prop, hit.at, "water")
		if not home.soaked(a):
			for item: Array in near(a, float(cfg.catch_m)):
				var part: VoxelPart = item[2]
				receive(item[0], part, part.global_position, hit.dir)
	splash(a, UP - hit.dir, 15, 2.67, 0.061, Art.SYRUP, 0.41, 0.88)


func burst() -> void:
	# Wide upper-body spray, including someone directly behind.
	sweep(float(cfg.burst_m), false)
	cue("rain_blown", ev.tip)


func nova() -> void:
	# A spreading low ring gets under a raised sleeve.
	var a := feet_point()
	for f: Fighter in others():
		if supports(f) and on_bed(f, a, float(cfg.nova_m)):
			var p := leg(f)
			receive(f, p, p.global_position, (p.global_position - a).slide(UP))
	flashes.append({"at":a + UP * 0.18, "dir":flat_aim(), "cone":false, "r":float(cfg.nova_m), "born":age})
	cue("steam_hiss", a)


func imbue() -> void:
	lasting = true
	set_coat(worn)
	coat = minf(coat, float(cfg.coat_s))
	_thaw_self()


func _thaw_self() -> void:
	thaw_at = age + float(cfg.beat_s)
	for p: VoxelPart in source.parts:
		if Wash.live(p) and (p.frozen_until > VoxelPart.clock() or p.spots.any(func(s): return s.kind == "frost")):
			Wash.wash(self, source, p, p.global_position, float(cfg.wet))
			splash(p.global_position, UP, 6, 1.21, 0.038, Art.PINK, 0.66)


func _melt(at: Vector3, r: float) -> void:
	for other: Node in home._alive():
		if other == self or other.retired or other.spec == null:
			continue
		if other.spec.subject == "ice" or other.spec.payload == "ice":
			if other.spec.subject != "fire" and other.spec.payload != "fire":
				other.flame(at, r)


func _sleeve(f: Fighter, at: Vector3, d: Vector3) -> VoxelPart:
	if f is Creature or d.is_zero_approx():
		return null
	var a := at - d.normalized() * 0.64
	for limb: Dictionary in f.arm.values():
		var p: VoxelPart = limb.fore
		if Wash.live(p):
			var near_ := Geometry3D.get_closest_point_to_segment(p.global_position, a, at)
			var reach := minf(float(cfg.hand_m), p.half_ext.length() + 0.042)
			if near_.distance_to(p.global_position) <= reach and (at - p.global_position).dot(d) > 0.0:
				return p
	return null


func _protected(f: Fighter, p: VoxelPart) -> bool:
	if f is Creature:
		return false
	for limb: Dictionary in f.arm.values():
		if p == limb.fore or p == limb.upper:
			return true
	return false


func _coat_skin(q: Dictionary, f: Fighter, p: VoxelPart, at: Vector3) -> void:
	if not Wash.live(p) or q.parts.has(p) or q.parts.size() >= int(cfg.spread_n):
		return
	var lp := p.to_local(at).clamp(-p.half_ext, p.half_ext)
	var contact := p.to_global(lp)
	q.parts[p] = lp
	Wash.wash(self, f, p, contact, float(cfg.wet))
	if not f is Creature:
		ClothLayer.scorch(f, p, contact, 0.29)
	splash(contact, UP, 3, 1.23, 0.044, Art.SYRUP, 0.27, 0.78)


func _spread(q: Dictionary, f: Fighter, first: VoxelPart, at: Vector3) -> void:
	var r := float(cfg.jet_m if spec.form == "beam" else cfg.splash_m)
	var screened := _protected(f, first)
	if screened:
		note("sleeve", first)
	_coat_skin(q, f, first, at)
	for p: VoxelPart in f.parts:
		if not Wash.live(p) or p == first or (screened and p == f.head):
			continue
		var to := p.to_global(p.to_local(at).clamp(-p.half_ext, p.half_ext))
		if at.distance_to(to) < r and sees(at, to):
			_coat_skin(q, f, p, at)
	_melt(at, r)


func receive(f: Fighter, part: VoxelPart, at: Vector3, d: Vector3) -> void:
	if starved or not eligible(f) or not Wash.live(part) or Suture.friendly(self, f):
		return
	var p := part
	if p == f.head:
		var guard := _sleeve(f, at, d)
		if is_instance_valid(guard):
			p = guard
			at = p.global_position
	if struck.has(f.get_instance_id()):
		if spec.form == "beam" and not DuelWard.covers(f, d):
			for patch: Dictionary in patches:
				if patch.f == f and not patch.parts.has(p):
					_spread(patch, f, p, at)
		return
	var h := point(f, p, at, d, Art.mark())
	if h == null:
		return
	if home.soaked(f.torso.global_position) or Wet.wet(self, f):
		note("cooled")
		Wash.wash(self, f, p, at, float(cfg.wet))
		return
	# A moving jet can enlarge the same patch. It cannot refresh its
	# lifetime or buy a second damage allowance on the same body.
	var q := {"f":f, "born":age, "end":age + Tuning.f("combo.scald.cling_s"), "d":d.normalized(),
		"first":p, "parts":{}, "used":false, "amount":0.0}
	_spread(q, f, p, h.point)
	if q.parts.is_empty():
		return
	patches.append(q)
	note("scalded", p)
	cue("steam_hiss", at)


func _tick(q: Dictionary, dt: float) -> void:
	if not is_instance_valid(q.f) or not home.can_hit(q.f):
		patches.erase(q)
		return
	var f: Fighter = q.f
	if age >= float(q.end) or home.soaked(f.torso.global_position):
		patches.erase(q)
		note("finished" if age >= float(q.end) else "cooled", f)
		return
	for p: Variant in q.parts.keys():
		if not is_instance_valid(p) or not Wash.live(p):
			q.parts.erase(p)
	if q.parts.is_empty():
		patches.erase(q)
		return
	if f is Creature:
		# The director owns guarded boss parts. Deliver a single small
		# second contact from the same budget, never raw creature HP.
		if not q.used and age - float(q.born) > 0.34:
			q.used = true
			var p: VoxelPart = q.parts.keys()[0]
			var h := blow(f, p, p.to_global(q.parts[p]), q.d, budget * float(cfg.beast_k), "blood", "blunt")
			if h != null:
				h.set_meta(&"bone_safe", true)
				h.set_meta(&"school_trial", true)
				eats(h, float(cfg.pit_m) * 0.42)
				note("simmer")
		return
	var k := Tuning.f("combo.payload_share") * clampf(spec.power / Tuning.f("blood.power"), 0.26, 1.2)
	var total := float(cfg.hp_s) * dt * k * SpellHits.damage_scale(ev.slot, f)
	var share := total / float(q.parts.size())
	for p: VoxelPart in q.parts:
		# A shallow scald cannot independently destroy the body part.
		var loss := minf(share, maxf(0.0, p.hp - 1.0))
		p.hp -= loss
		q.amount = float(q.amount) + loss
	if not q.used and q.amount > 0.0:
		q.used = true
		note("simmer")


func water(at: Vector3, r: float) -> void:
	wet_field(at, r)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and at.distance_to(p.pos) <= r + p.radius and sees(at, p.pos):
			p.set_meta(&"washed", true)
			p.state = SolidPieces.GONE
			note("cooled")
	for q: Dictionary in patches.duplicate():
		for p: Variant in q.parts:
			if is_instance_valid(p) and at.distance_to(p.global_position) <= r + 0.21 and sees(at, p.global_position):
				patches.erase(q)
				cue("steam_hiss", at)
				note("cooled")
				break


func _starve() -> void:
	starved = true
	# Stop paying for this channel only. A later cast may already have
	# replaced it while an earlier patch still simmers.
	if spec.form == "beam" and ev.held_fn.is_valid():
		var pen := ev.held_fn.get_object() as Caster
		if pen != null and pen.beam_state().get("ev") == ev:
			pen.beam_state().clear()
	held = -1.0
	jet = {}
	coat = 0.0
	counters.clear()
	line.clear()
	trap = {}
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE
	note("starved")


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "life" and not starved:
		close_price(at, r, "sealed")
		if told.has("sealed"):
			_starve()


func work(dt: float) -> void:
	if not starved and not retired:
		ev.sync_cut(casting_arm())
		if ev.open_cut <= 0.0 and not (ev.wound_bleed <= 0.0 and ev.has_meta(&"paid_from_bowl")):
			_starve()
	super(dt)
	if coat > 0.0 and age >= thaw_at:
		_thaw_self()
	for q: Dictionary in patches.duplicate():
		_tick(q, dt)


func busy() -> bool:
	return super() or not patches.is_empty()


func retire() -> void:
	super()
	patches.clear()


func paint(out: Array) -> void:
	Art.draw(self, out)


func glows() -> Array:
	var result := []
	for q: Dictionary in patches.slice(0, 2):
		if is_instance_valid(q.first):
			result.append({"at":q.first.global_position + UP * 0.35, "c":Art.ROSE, "e":0.41, "r":1.19})
	if not line.is_empty():
		result.append({"at":line[0].at + UP * 0.78, "c":Art.HOT, "e":0.6, "r":1.82})
	return result
