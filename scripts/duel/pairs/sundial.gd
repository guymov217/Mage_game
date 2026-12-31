extends "res://scripts/duel/pairs/pair_forms.gd"
## Shadow then Size. His own shadow grows out of his feet for tell_s, black and sharp, as the real lamps throw it, and
## then his body goes to meet it: long makes him big, short makes him small. The reading is taken again at the end of the tell,
## so whoever moves the lamp, or steps out of its light, changes the answer.
const Sun := preload("res://scripts/duel/pairs/shadow_projection.gd")
const Wisp := preload("res://scripts/duel/pairs/shadow_wisp.gd")
const Body := preload("res://scripts/duel/pairs/measure_body.gd")
const Growing := preload("res://scripts/ordan/growing_wizard.gd")
const Plate := preload("res://scripts/duel/pairs/forge_contact.gd")
const Push := preload("res://scripts/duel/pairs/true_push.gd")
const Art := preload("res://scripts/duel/pairs/sundial_art.gd")
var lamps := []
var dark := []
var flares := []
var look := {"bright":false, "haze":false}
var quiet := false
var jet := {}
var teeth := []
var post := Vector3.INF
var block_k := 1.0
var puffs := []
var dials := []
var changes := {}
var _hits := Body.Contacts.new()
var _next := 0.0
var _peek := 0.0
var hand := {}                       # the Rune: what its dial says now
var slab: StaticBody3D               # the Raise: cover as tall as its shadow is long
var slab_J := 0.0


func start() -> void:
	lasting = true
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	look["quiet"] = quiet
	court.hits.landed.connect(_landed)
	super()


func release_look() -> Dictionary:
	return {"chunks":[Art.INK, Art.INDIGO], "sparks":[], "light":Color.BLACK, "n":10}


func eligible(f: Fighter) -> bool:
	return not retired and Body.hostile(self, f) and home.can_hit(f) and court.is_ancestor_of(f) \
		and not f.is_queued_for_deletion() and not blocked.has(f.get_instance_id()) and not DuelDodge.passing(f)


func others() -> Array:
	return super().filter(func(f: Fighter): return eligible(f) and not struck.has(f.get_instance_id()) \
		and (trap.is_empty() or afloat(f).is_empty()))


func _sample(foot: Vector3, height: float, receiver := Vector3.INF) -> Dictionary:
	lamps = Sun.fixtures(court).filter(func(l): return not l.is_queued_for_deletion() and l.light_color.v > 0.0)
	# Stage spotlights can be moved and renamed. Ignore presentation rigs.
	for spot: SpotLight3D in court.find_children("*","SpotLight3D",true,false):
		if spot in lamps or spot.is_queued_for_deletion() or spot.light_color.v <= 0.0 or String(spot.name).begins_with("FxLight"):
			continue
		var branch := spot.get_parent()
		while branch != null and branch != court and not (branch is VfxDirector or branch is Wizard or branch is Fighter):
			branch = branch.get_parent()
		if branch == court:
			lamps.append(spot)
	var sh := Sun.sample(self, foot, height, receiver)
	if not sh.is_empty():
		# A wall beside him bends the shadow up, it does not shorten it.
		var fall: Vector3 = foot - (sh.at as Vector3)
		var run := height * fall.slide(UP).length() / maxf(0.2, -fall.y - height)
		if (sh.dir as Vector3).is_zero_approx():
			run = float(cfg.min_m)
		sh["length"] = clampf(run, float(cfg.min_m), float(cfg.max_m))
		_lay(sh, float(sh.length))
		sh["grow"] = sh.length >= height * Tuning.f("combo.shadow_size.long_ratio")
	return sh


## Where it lies: along the floor to the first upright thing, and up that.
func _lay(sh: Dictionary, length: float) -> void:
	sh["length"] = length
	sh["climb"] = INF
	sh.tip = (sh.foot as Vector3) + (sh.dir as Vector3) * length
	if (sh.dir as Vector3).is_zero_approx():
		return
	var a: Vector3 = (sh.foot as Vector3) + UP * 0.45
	var q := PhysicsRayQueryParameters3D.create(a, a + (sh.dir as Vector3) * length, MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and absf((hit.normal as Vector3).y) < 0.5:
		sh.climb = maxf(0.1, a.distance_to(hit.position) - 0.05)


func _shadow(f: Fighter) -> Dictionary:
	var foot := ground(f.torso.global_position, float(cfg.drop_m))
	if not foot.is_finite():
		return {}
	var high := foot.y
	for limb: VoxelPart in f.parts:
		if is_instance_valid(limb) and not limb.missing and not limb.severed:
			var b := limb.global_basis
			var vertical := Vector3(b.x.y, b.y.y, b.z.y).abs().dot(limb.half_ext)
			high = maxf(high, limb.global_position.y + vertical)
	if high <= foot.y:
		return {}
	var sh := _sample(foot, high - foot.y, f.torso.global_position)
	if not sh.is_empty():
		Art.snapshot(f, sh)
	return sh


func _contact(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3) -> void:
	if not eligible(f) or struck.has(f.get_instance_id()) or not _attached(f, p):
		return
	var d := flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f, d, at, "shadow"):
		return
	var cells: int = (f as Creature).visual.cell_count() if f is Creature and trial_id <= 0 else 0
	Push.keep_hat(self, f, float(cfg.tell_s))     # (the giant wears it)
	var h := blow(f, p, at, d, budget * float(cfg.hit_k), "shadow")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"gauge_body", true)
	eats(h, float(cfg.pit_m) * minf(1.0, sqrt(spec.power)))
	_hits.watch(h, f, p, cells, self, {"sh":_shadow(f), "dir":d})


func _attached(f: Fighter, p: VoxelPart) -> bool:
	return is_instance_valid(p) and p.fighter == f and not p.is_queued_for_deletion() and not p.missing and not p.severed and not p.stone and not p.freeze


func _landed(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> void:
	if retired or not _hits.waiting.has(h):
		return
	if not f is Creature and float(result.get("dmg", 0.0)) <= 0.0 and result.get("removed", []).is_empty():
		_hits.waiting.erase(h)
		return
	_hits.read(h, f, p, result)


func _collect() -> void:
	for q: Dictionary in _hits.take(self):
		if not eligible(q.f):
			continue
		var limb: VoxelPart = q.p
		if q.has("arrival"):
			limb = q.h.get_meta(&"forge_arrival").get("receiver")
		if not _attached(q.f, limb):
			continue
		var d: Vector3 = q.dir.slide(UP).normalized()
		var speed := maxf(Tuning.f("shadow.impact_floor"), float(cfg.push_mps) * sqrt(spec.power))
		var stain := {"kind":"plaster", "colors":[Art.INK,Art.INDIGO], "cold":[Art.INK], "emit":0.0,
			"size":0.052, "fill":0.12, "climb_s":0.1, "burn_s":0.11, "linger_s":0.24, "top":0.61, "run_m":0.25}
		pay_off(q.f, flat_aim() if d.is_zero_approx() else d, minf(speed,Tuning.f("combo.max_push")) / Tuning.f("knockback.gain_hit"), stain, "shadow")
		note("pressure", q.f.get_instance_id())
		cue("mud_out", q.h.point)
		_trace(q.f, limb, q.sh)


func _factor(sh: Dictionary) -> float:
	return clampf(Tuning.f("size.payload_step_up" if sh.grow else "size.payload_step_down"), Tuning.f("size.min_scale"), Tuning.f("size.max_scale"))


func _trace(f: Fighter, p: VoxelPart, sh: Dictionary) -> void:
	if sh.is_empty():
		note("dark")
		return
	var k := _factor(sh)
	if f is Creature and (f as Creature).boss:
		k = lerpf(1.0, k, float(cfg.boss_k))
	dials.append({"f":f,"p":p,"sh":sh,"k":k,"born":age,"pending":true,"pull":0.0,"tell":float(cfg.own_s) if f == source else float(cfg.tell_s)})
	note("projected", sh.length)


func mobile(f: Fighter) -> bool:
	if f == source:
		return f.alive and home.room.can_cast(f)
	return eligible(f) and not Knockback.guarded(f) and not (f is Creature and (f as Creature).reactor().guarded())


func control(f: Fighter, span: float) -> float:
	span *= clampf(float(home.room.dazes(f)), 0.0, 1.0)
	return span if Tuning.i("combo.zone_control_hits") > 0 and RuneTrap.claim_control(f, span) else 0.0


func measured_stride(f: Creature) -> float:
	var q: Dictionary = changes.get(f.get_instance_id(), {})
	if q.is_empty() or not mobile(f) or age >= q.end or f.boss or q.k > 1.0:
		return 1.0
	return float(cfg.stride_k)


## The dial is alive until it is spent: it follows him and the lamps, and the Ray draws it out by hand.
func _reread(q: Dictionary, dt: float) -> void:
	var held_on: bool = spec.form == "beam" and held >= 0.0 and not jet.is_empty() and jet.hit.get("fighter") == q.f
	if held_on:
		q.pull = float(q.pull) + float(cfg.draw_mps) * dt
	if spec.form == "beam" and held >= 0.0:
		q.born = maxf(float(q.born), age - float(q.tell) * 0.6)
	if age < float(q.get("read", 0.0)) and age < float(q.born) + float(q.tell):
		return
	q["read"] = age + float(cfg.read_s)
	var sh := _shadow(q.f)
	if sh.is_empty():
		q.sh = {}
		return
	if float(q.pull) > 0.0:
		_lay(sh, minf(float(cfg.max_m), float(sh.length) + float(q.pull)))
		sh.grow = sh.length >= float(sh.top) * Tuning.f("combo.shadow_size.long_ratio")
	q.sh = sh
	q.k = _factor(sh)
	if q.f is Creature and (q.f as Creature).boss:
		q.k = lerpf(1.0, q.k, float(cfg.boss_k))


func _follow(dt := 0.0) -> void:
	for q: Dictionary in dials.duplicate():
		if not is_instance_valid(q.f) or not _attached(q.f, q.p) or not mobile(q.f) or age > q.born + float(q.tell) + float(cfg.meet_s):
			dials.erase(q)
			continue
		if not q.pending:
			continue
		_reread(q, dt)
		if age >= q.born + float(q.tell):
			q.pending = false
			# He stepped into the dark, or somebody put the lamp out: nothing to grow into.
			if q.sh.is_empty():
				note("lost")
				dials.erase(q)
				continue
			var span := float(cfg.step_s) * Tuning.f("combo.payload_share")
			if q.f == source:
				span = minf(span, coat)
			if span <= 0.0:
				continue
			# Rune selects the stepper but measures their entire silhouette.
			var w := null if q.f is Creature else ClothLayer.wizard_of(q.f) as Wizard
			if w != null and Growing.grow_by(w, _size(q.k), {"by": self}) == null:
				note("refused", Growing.why)      # (another spell has his size already)
				dials.erase(q)
				continue
			var lease := Body.begin(self, q.f, q.p, q.k, span, true)
			if lease.is_empty():
				Growing.let_go(w, self)
			else:
				changes[lease.id] = lease
				cue("hand_close" if q.k < 1.0 else "hand_open", q.p.global_position)
				cue("ice_crack" if q.k < 1.0 else "charge_hum_rise", q.p.global_position)
	for q: Dictionary in changes.values():
		if age >= q.end or not is_instance_valid(q.f) or not mobile(q.f) or not _attached(q.f,q.p) or q.f.get_meta(Body.BUSY,0) != get_instance_id():
			_restore(q)


func _restore(q: Dictionary) -> void:
	changes.erase(q.id)
	Body.finish(self, q)
	if is_instance_valid(q.f) and not q.f is Creature:
		Growing.let_go(ClothLayer.wizard_of(q.f) as Wizard, self)


## How large he truly becomes: as his shadow promised, a giant or a dwarf (growing_wizard.gd), and as heavy as that.
func _size(k: float) -> float:
	return float(cfg.giant_k if k > 1.0 else cfg.dwarf_k)


func bolt() -> void:
	var p := throw_body("shadow", budget, _impact, Art.flight.bind(look), ev.tip, ev.aim_dir, float(cfg.bolt_mps))
	if p != null:
		Wisp.launch(self, p)


func burst() -> void:
	bolt()


func _impact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not Plate.own_flight(self,p) or p.cast != cast_id or not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward",false):
		note("ward")
		return
	if is_instance_valid(hit.get("fighter")):
		_contact(hit.fighter, hit.part, hit.at, hit.dir)
		if blocked.has(hit.fighter.get_instance_id()):
			return
	if spec.form == "burst":
		_puff(hit.at + hit.normal * 0.08, float(cfg.burst_m))


func _puff(at: Vector3, r: float) -> void:
	puffs.append({"at":at,"r":r,"born":age})
	cue("rain_blown", at)
	for item: Array in near(at,r):
		var p: VoxelPart = item[2]
		_contact(item[0],p,p.global_position,at.direction_to(p.global_position))


func nova() -> void:
	_puff(source.torso.global_position, float(cfg.nova_m))


func wall() -> void:
	teeth = row(int(cfg.wall_n),float(cfg.wall_half))
	cue("rain_blown",ev.tip)


func raise() -> void:
	post = spot_ahead()
	block_k = float(cfg.low_m) / float(cfg.block_m)
	cue("orb_seat",ev.tip)


func rune() -> void:
	var a := spot_ahead()
	if a.is_finite():
		set_trap(a,float(cfg.rune_m))
		cue("rune_carve",a)


func imbue() -> void:
	coat = spec.duration_s
	_trace(source,source.torso,_shadow(source))


func _cross(f: Fighter, a: Vector3, radius: float, height: float) -> bool:
	if flat_gap(f,a) > radius:
		return false
	var origin := a + UP * height * 0.5
	var p := brushes(f, origin, radius + height * 0.5) if f is Creature else (leg(f) if spec.form == "rune" else f.torso)
	if not is_instance_valid(p):
		return false
	var at := p.to_global(p.to_local(origin).clamp(-p.half_ext,p.half_ext))
	if absf(at.y - origin.y) > height * 0.5 or not sees(origin,at):
		return false
	_contact(f,p,at,origin.direction_to(at))
	return true


func _field() -> void:
	if not trap.is_empty():
		hand = _sample(trap.at, 1.75)
		var f := sprung(true)
		if f != null and _cross(f,trap.at,trap.r,float(cfg.block_m)):
			trap.clear()
		return
	if post.is_finite():
		_grow_block()
	if age < float(cfg.arm_s):
		return
	for f: Fighter in others():
		if post.is_finite():
			_cross(f,post,float(cfg.root_m)*maxf(0.75,block_k),float(cfg.block_m)*block_k)
		for a: Vector3 in teeth:
			if _cross(f,a,float(cfg.wall_m),float(cfg.block_m)):
				break


## As tall as its own shadow is long, all the time: push the lamp away and it stands up, bring it over and it sinks.
func _grow_block() -> void:
	var sh := _sample(post, float(cfg.low_m))
	var goal := float(cfg.low_m) if sh.is_empty() else clampf(float(sh.length) * float(cfg.tall_k), float(cfg.low_m), float(cfg.tall_m))
	var h := move_toward(block_k * float(cfg.block_m), goal, float(cfg.stretch_mps) * float(cfg.probe_s))
	block_k = h / float(cfg.block_m)
	note("block", h)
	if age < float(cfg.arm_s):
		return
	var size := Vector3(h * 0.55, h, h * 0.34)
	var turn := Basis.looking_at(flat_aim(), UP)
	if slab == null:
		var free := PhysicsShapeQueryParameters3D.new()
		var probe := BoxShape3D.new()
		probe.size = size
		free.shape = probe
		free.transform = Transform3D(turn, post + UP * (h * 0.5 + 0.06))
		free.collision_mask = VoxelPart.LAYER_BODY
		if not get_world_3d().direct_space_state.intersect_shape(free, 1).is_empty():
			return
		slab = StaticBody3D.new()
		slab.collision_layer = VoxelPart.LAYER_WORLD
		slab.collision_mask = 0
		slab.set_meta(&"spell_solid", self)
		slab.set_meta(&"kind", "stone")
		var cs := CollisionShape3D.new()
		cs.shape = probe
		slab.add_child(cs)
		add_child(slab)
		note("cover", post)
	((slab.get_child(0) as CollisionShape3D).shape as BoxShape3D).size = size
	slab.global_transform = Transform3D(turn, post + UP * h * 0.5)


func _drop_block(why: String) -> void:
	if post.is_finite():
		splash(post + UP * float(cfg.block_m) * block_k * 0.5, UP, 26, 2.4, 0.11, [Art.INK, Art.INDIGO], 0.0)
		cue("crumble", post)
		note(why)
	post = Vector3.INF
	if is_instance_valid(slab):
		slab.queue_free()
	slab = null


func hazard(at: Vector3) -> Vector3:
	if post.is_finite() and near_flat(post,at,float(cfg.root_m)*block_k):
		return post
	if not trap.is_empty() and near_flat(trap.at,at,trap.r):
		return trap.at
	for a: Vector3 in teeth:
		if near_flat(a,at,float(cfg.wall_m)):
			return a
	return Vector3.INF


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	thrown = thrown.filter(func(p): return Plate.own_flight(self,p))
	Wisp.travel(self,look)
	dark = dark.filter(func(a): return a.end > age)
	puffs = puffs.filter(func(a): return age < a.born + 0.45)
	if held >= 0.0:
		jet = stream(dt)
		if not jet.is_empty() and is_instance_valid(jet.hit.get("fighter")):
			_contact(jet.hit.fighter,jet.hit.part,jet.to,jet.dir)
	if age >= (float(cfg.wall_s) if spec.form == "wall" else spec.duration_s):
		teeth.clear()
		if post.is_finite():
			_drop_block("sunk")
	if age >= _next and (not trap.is_empty() or not teeth.is_empty() or post.is_finite()):
		_next = age + float(cfg.probe_s)
		_field()
	_collect()
	_follow(dt)


func busy() -> bool:
	return post.is_finite() or not teeth.is_empty() or not puffs.is_empty() or not dials.is_empty() or not changes.is_empty() or not _hits.waiting.is_empty()


func lit_segment(a: Vector3, b: Vector3, r: float, skin: Fighter = null) -> void:
	if retired or a.is_equal_approx(b):
		return
	for p: SolidPieces.Piece in thrown:
		if Plate.own_flight(self,p) and p.in_flight():
			Wisp.bend(self,look,Geometry3D.get_closest_point_to_segment(p.pos,a,b),r,a)
	if is_instance_valid(skin):
		felt("light",b,r,0.0,a)


func felt(school: String, at: Vector3, r: float, _energy: float, from: Vector3) -> void:
	if retired:
		return
	if school == "shadow":
		if dark.size() >= 16:
			dark.pop_front()
		dark.append({"at":at,"r":r,"end":age+float(cfg.flash_s)})
	if post.is_finite() and is_instance_valid(slab) and _energy > 0.0 and school not in ["light","size"]:
		var mid := post + UP * clampf(at.y - post.y, 0.0, float(cfg.block_m) * block_k)
		if mid.distance_to(at) <= r + float(cfg.block_m) * block_k * 0.34:
			slab_J += blow_J(_energy, float(cfg.blow_mps))
			splash(at, UP, 8, 2.0, 0.09, [Art.INK, Art.INDIGO], 0.0)
			if slab_J >= float(cfg.slab_J):
				_drop_block("broken")
	if school not in ["light","size"]:
		return
	if school == "light":
		thrown = thrown.filter(func(p): return Plate.own_flight(self,p))
		Wisp.bend(self,look,at,r,from)
		if not jet.is_empty() and Geometry3D.get_closest_point_to_segment(at,jet.from,jet.to).distance_to(at) <= r:
			held = -1.0
			jet.clear()
	for q: Dictionary in _hits.waiting.values() + dials.duplicate() + changes.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var centre: Vector3 = q.f.torso.global_position
		if centre.distance_to(at) > r + 0.65 or not sees(at,centre):
			continue
		if q.has("h"):
			q.sh = {}
		elif q.has("pending"):
			dials.erase(q)
		else:
			_restore(q)
		note("cancelled",school)
	if post.is_finite() and near_flat(post,at,float(cfg.root_m)*block_k):
		_drop_block("cancelled_block")
	teeth = teeth.filter(func(a): return not near_flat(a,at,r))
	if not trap.is_empty() and near_flat(trap.at,at,r):
		trap.clear()


func retire() -> void:
	if retired:
		return
	super()
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_landed):
		court.hits.landed.disconnect(_landed)
	for q: Dictionary in changes.values():
		_restore(q)
	for p: SolidPieces.Piece in thrown:
		if Plate.own_flight(self,p) and p.in_flight():
			p.state = SolidPieces.GONE
	_hits.waiting.clear()
	dials.clear()
	puffs.clear()
	teeth.clear()
	trap.clear()
	jet.clear()
	post = Vector3.INF
	if is_instance_valid(slab):
		slab.queue_free()
	slab = null
	held = -1.0
	coat = 0.0


func _exit_tree() -> void:
	retire()
	super()


func paint(out: Array) -> void:
	Art.paint(self,out)
