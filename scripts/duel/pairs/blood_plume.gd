extends "res://scripts/duel/pairs/hot_blood.gd"
## Fire carries a red seed. The robe can catch on an unwounded body,
## but the bleed beacon is tied to one real, attached wound.
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const Art := preload("res://scripts/duel/pairs/blood_plume_art.gd")
const TOKEN := &"plume_wound"
var marks := []
var hot := []
var throat: Fighter
var mist: VoxelShape


func start() -> void:
	super()
	if is_instance_valid(vox):
		# A late energy pass remains legible against dark smoke while
		# ordinary world depth still hides a body behind hard cover.
		mist = VoxelShape.new()
		mist.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(mist)
		mist.set_fade(0.972, 1.12)


func release_look() -> Dictionary:
	return {"chunks":Art.FLAME, "sparks":[Art.GOLD, Art.RED], "light":Art.GOLD, "n":13}


func bolt() -> void:
	fly("fire", _land, Art.ball)
	cue("wildfire_catch", ev.tip)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	if p.has_meta(&"plume_doused"):
		return
	if hit.get("fighter") != null:
		receive(hit.fighter, hit.part, hit.at, hit.dir)
	else:
		kindle(hit)
	splash(hit.at, UP, 15, 2.8, 0.059, Art.FLAME, 0.66)


func burst() -> void:
	sweep(float(cfg.burst_m), true)
	cue("wildfire_catch", ev.tip)


func nova() -> void:
	sweep(float(cfg.nova_m), false)
	cue("wildfire_catch", ev.tip)


func imbue() -> void:
	var p := casting_arm()
	if not is_instance_valid(p):
		return
	# Fire still pays its own mana. Wearing the blood coat opens a
	# small real wound, once. Don't charge a second cut on a debt cast.
	if ev.wound_bleed <= 0.0:
		var price := float(Grammar.school("blood").base_cost) * Tuning.f("blood.debt_rate") * Tuning.f("blood.debt_bleed_per_mana")
		ev.price_cut(p, price)
		p.open_wound(Vector3.RIGHT * p.half_ext.x, Vector3.RIGHT, false)
		note("coat_price", price)
	lasting = true
	set_coat(worn)


func _nearest(f: Fighter, at: Vector3) -> VoxelPart:
	for p: VoxelPart in Suture.wounds(f, at):
		if p.bleed + p.artery > 0.0 and not SpellHits.cauterized(p):
			return p
	return null


func _light(f: Fighter, p: VoxelPart, at: Vector3) -> void:
	var heat := clampf(spec.power * SpellHits.damage_scale(source.slot, f), 0.0, 1.18)
	if heat <= 0.0:
		return
	var took := not f is Creature and ClothLayer.ignite(f, p, at, heat)
	if not took:
		took = not Fire.add_spot(p, "fire", float(cfg.flame_s) * heat, at).is_empty()
	if took:
		hot.append({"part":p, "until":age + Tuning.f("matter.burn_spot_s")})
		note("ignited", p)
		cue("wildfire_catch", at)


func _boil(f: Fighter, p: VoxelPart) -> void:
	if not is_instance_valid(p) or p.bleed + p.artery <= 0.0:
		return
	# A second cast on the same wound can ignite the garment, but
	# never doubles the already multiplied flow or takes its marker.
	if p.has_meta(TOKEN):
		var old: Node = (p.get_meta(TOKEN) as WeakRef).get_ref()
		if is_instance_valid(old) and not old.retired:
			return
	var flow := p.bleed + p.artery
	var target := minf(Tuning.f("blades.wound_bleed_cap"), flow * Tuning.f("blades.serrated_bleed_mult"))
	p.bleed += maxf(0.0, target - flow)
	p.set_meta(TOKEN, weakref(self))
	marks.append({"f":f, "p":p, "start":age, "next":age, "stream":false})
	Reveal.mark(self, f)
	note("boiled", p)
	note("flow", p.bleed + p.artery)
	cue("steam_hiss", p.global_position)


func receive(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3) -> void:
	if not supports(f):
		return
	# Select before HitQueue opens any new injury. Only the ankle
	# Rune is allowed to start a new cut for its own boil.
	var wound := _nearest(f, at)
	var h := point(f, p, at, d, Art.mark())
	if h == null:
		return
	if Wet.wet(self, f):
		cue("steam_hiss", h.point)
		note("wet", f)
		return
	if f is Creature and (f as Creature).boss:
		h.heat = clampf(spec.power, 0.0, 1.0)
		return
	_light(f, p, h.point)
	if spec.form == "rune" and wound == null and not SpellHits.cauterized(p):
		p.bleed = maxf(p.bleed, float(cfg.ankle_cut) * clampf(spec.power, 0.4, 1.18))
		p.open_wound(p.to_local(at), UP, false)
		wound = p
		note("ankle", p)
	_boil(f, wound)


func spray(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty() or age < beat_at:
		return
	beat_at = age + float(cfg.beat_s)
	var f: Fighter = jet.hit.get("fighter")
	if not is_instance_valid(f):
		return
	if not is_instance_valid(throat):
		receive(f, jet.hit.part, jet.to, jet.dir)
		if struck.has(f.get_instance_id()):
			throat = f
	if f != throat or DuelWard.covers(f, jet.dir):
		return
	for q: Dictionary in marks:
		if q.f == f and is_instance_valid(q.p):
			q.stream = true
			# Maintain a visible live boil on this one wound. The
			# physical rise in flow is never applied a second time.
			splash(q.p.global_position, UP, 4, 2.02, 0.047, Art.PULSE, 0.71)


func _close(q: Dictionary) -> void:
	marks.erase(q)
	if is_instance_valid(q.p) and q.p.has_meta(TOKEN) and (q.p.get_meta(TOKEN) as WeakRef).get_ref() == self:
		q.p.remove_meta(TOKEN)
	if is_instance_valid(q.f):
		Reveal.clear(self, q.f)


func work(dt: float) -> void:
	super(dt)
	hot = hot.filter(func(q): return age < float(q["until"]) and is_instance_valid(q.part))
	for q: Dictionary in marks.duplicate():
		if retired or not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.p) or q.p.missing or q.p.severed or q.p.bleed + q.p.artery <= 0.0:
			_close(q)
			continue
		var p: VoxelPart = q.p
		if age >= float(q.next):
			q.next = age + 0.26
			splash(p.global_position, UP, 3, 1.28, 0.041, Art.PULSE, 0.41)


func water(at: Vector3, r: float) -> void:
	wet_field(at, r)
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or at.distance_to(p.pos) > r + p.radius or p.has_meta(&"plume_doused") or not sees(at, p.pos):
			continue
		p.set_meta(&"plume_doused", true)
		var side := p.vel.normalized().cross(UP)
		p.vel = p.vel.rotated(UP, float(cfg.deflect_rad) * (-1.0 if side.dot(p.pos - at) > 0.0 else 1.0)) * 0.67
		note("deflected")
		cue("steam_hiss", p.pos)
	for q: Dictionary in hot.duplicate():
		if is_instance_valid(q.part) and at.distance_to(q.part.global_position) < r + 0.25 and sees(at, q.part.global_position):
			Matter.douse_part(q.part)
			hot.erase(q)
			note("doused")


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school != "life":
		return
	for q: Dictionary in marks.duplicate():
		if is_instance_valid(q.p) and at.distance_to(q.p.global_position) < r + 0.23 and sees(at, q.p.global_position):
			Suture.close(q.p)
			_close(q)
			note("sealed")


func busy() -> bool:
	return super() or not marks.is_empty() or not hot.is_empty()


func retire() -> void:
	for q: Dictionary in marks.duplicate():
		_close(q)
	hot.clear()
	super()


func _exit_tree() -> void:
	for q: Dictionary in marks.duplicate():
		_close(q)
	super()


func paint(out: Array) -> void:
	Art.draw(self, out)
	if is_instance_valid(mist):
		var trail := []
		Art.plumes(self, trail)
		mist.set_cubes(Eye.clear_eye(trail, get_viewport().get_camera_3d()))


func glows() -> Array:
	var result := []
	for q: Dictionary in marks.slice(0, 2):
		if is_instance_valid(q.p):
			result.append({"at":q.p.global_position + UP * 0.53, "c":Art.RED, "e":0.54, "r":1.57})
	if not line.is_empty():
		result.append({"at":line[0].at + UP * 0.72, "c":Art.GOLD, "e":0.76, "r":2.18})
	return result
