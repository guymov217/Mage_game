extends "res://scripts/duel/pairs/bone_hurl.gd"
## One stock search per paid opportunity. Nothing raised from the projectile
## itself. Size first changes the sweep. Size last belongs to the target.
const Ivory := preload("res://scripts/duel/pairs/marrow_print.gd")
var giant := false
var reverse := false
var quiet := false
var scale_k := 1.0
var summoned := false
var pile := Vector3.INF
var pile_t := 0.0
var tried := false
const Witness := preload("res://scripts/duel/pairs/measure_body.gd")
var _receipts := Witness.Contacts.new()
var _beam_bone := {}


func start() -> void:
	court.hits.landed.connect(_bone_receipt)
	giant = spec.subject == "size"
	var n := 0 if giant else 1
	if ev.result != null and ev.result.glyphs.size() > n:
		reverse = ev.result.glyphs[n].polarity == RecognitionResult.Polarity.REVERSED
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	scale_k = Tuning.f("size.min_scale" if reverse else "size.max_scale") if giant else 1.0
	super()


func release_look() -> Dictionary:
	return Ivory.release(spec.subject == "size")


func eligible(f: Fighter) -> bool:
	if retired or not super(f) or f == source or not f.alive:
		return false
	return Witness.hostile(self, f)


func others() -> Array:
	return super().filter(eligible)


func _still_mine(p: SolidPieces.Piece) -> bool:
	return p.caster == source and p.cast == cast_id and not p.has_meta(&"catcher_hold")


func _range(m: float) -> float:
	var u := clampf(m / Tuning.f("size.grow_range_m"),0.0,1.0)
	return lerpf(Tuning.f("size.min_scale"),Tuning.f("size.max_scale"),1.0 - u if reverse else u)


func _weight(k: float) -> float:
	return clampf(k / Tuning.f("size.min_scale"),1.0,Tuning.f("size.max_mass_mult"))


func _shape(p: SolidPieces.Piece) -> void:
	var lens: Dictionary = p.get_meta(&"marrow_size")
	var k := _range(p.pos.distance_to(ev.tip))
	p.set_meta(&"lens_native", k)
	if p.has_meta(&"lens_factor"):
		k = clampf(k * float(p.get_meta(&"lens_factor")), Tuning.f("size.min_scale"), Tuning.f("size.max_scale"))
	if lens.has("turn"):
		k = maxf(Tuning.f("size.min_scale"), float(lens.turn) - p.age * 1.9)
	lens.k = k
	p.mass_kg = float(lens.kg) * _weight(k) / Tuning.f("size.max_mass_mult")
	p.radius = float(cfg.bolt_m) * k
	p.clash_r = p.radius + 0.02
	p.size_m = p.radius * 2.0
	p.half = Vector3.ZERO


func _lance(d: Vector3) -> void:
	var lens := {"k":1.0,"giant":giant,"calm":quiet}
	var index := thrown.size()
	_shot(d,Ivory.flying.bind(lens))
	if thrown.size() > index and giant:
		var p: SolidPieces.Piece = thrown.back()
		lens["kg"] = p.mass_kg
		p.set_meta(&"marrow_size", lens)
		_shape(p)


func bolt() -> void:
	_lance(ev.aim_dir)
	cue("bone_click", ev.tip)


func burst() -> void:
	for i: int in [0,-1,1]:
		_lance(ev.aim_dir.rotated(UP,deg_to_rad(float(cfg.burst_deg)) * i))
	cue("bone_click", ev.tip)


func beam() -> void:
	super()
	cue("bone_click", ev.tip)


func wall() -> void:
	_open = true


func nova() -> void:
	_open = true


func raise() -> void:
	_open = true


func rune() -> void:
	_trap()


func imbue() -> void:
	set_coat(_shed)
	cue("bone_click", ev.tip)


func opening() -> void:
	match spec.form:
		"wall":
			_wall()
		"nova":
			var a := feet_point()
			_nearby(a + UP,float(cfg.nova_m),12)
			if giant:
				build(a)
		"raise":
			var a := spot_ahead()
			if not a.is_finite() or not sees(ev.tip,a + UP * 0.67):
				return
			if build(a).is_empty():
				_nearby(a + UP,float(cfg.raise_m),1)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not _still_mine(p) or not hit.get("first",false) or hit.get("curtain",false):
		return
	if giant:
		scale_k = float(p.get_meta(&"marrow_size").k)
	super(p,hit)
	if giant and not is_instance_valid(hit.get("fighter")) and not p.ward_hit and not hit.get("ward",false):
		build(hit.at + hit.normal * 0.18)


func build(at: Vector3, passenger := Vector3.INF) -> Dictionary:
	if summoned or retired or not at.is_finite():
		return {}
	var spot := ground(at)
	if not spot.is_finite() or not sees(at + UP * 0.07,spot + UP * 0.09):
		return {}
	pile = spot
	pile_t = age
	var stock := Hands.nearest(self,spot,float(cfg.bone_m))
	if stock.is_empty():
		note("bare")
		return {}
	var radius := 1.26 if giant else 0.91
	# For a passenger, try both flanks before moving into the line of recoil.
	var centre := passenger if passenger.is_finite() else spot
	var order := [0, 4, 1, 3, 5, 7, 2, 6, 8] if passenger.is_finite() else range(9)
	for i: int in order:
		var here := spot if i == 8 else ground(centre + flat_aim().rotated(UP,PI * (0.5 + 0.25 * i)) * radius)
		if not here.is_finite() or not sees(spot + UP,here + UP) or not room_for(here):
			continue
		var row_ := assemble(stock,here,flat_aim(),false,health())
		if not row_.is_empty():
			summoned = true
			row_["k"] = scale_k
			prepared(row_)
			note("rose",here)
			return row_
	note("denied")
	return {}


func health() -> float: return 1.0
func room_for(_at: Vector3) -> bool: return true
func prepared(_e: Dictionary) -> void: pass
func custom(_dt: float) -> void: pass


func contact(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float, push: float, again := false, follow := {}) -> bool:
	if not eligible(f) or not is_instance_valid(p) or p.fighter != f:
		return false
	if p.missing or p.severed or p.stone or (not again and struck.has(f.get_instance_id())):
		return false
	var way := flat_aim() if d.is_zero_approx() else d.normalized()
	if warded(f,way,at,spec.subject):
		return false
	var cells: int = (f as Creature).visual.cell_count() if f is Creature and trial_id <= 0 else 0
	var h := blow(f,p,at,way,budget * k,"necromancy")
	if h == null:
		return false
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	var power := clampf(sqrt(spec.power),0.72,1.0)
	eats(h,float(cfg.bite_m) * power * minf(1.0,sqrt(k / float(cfg.hit_k))))
	h.set_meta(&"gauge_body",true)
	_receipts.watch(h,f,p,cells,self,{"at":at, "way":way, "speed":minf(push,Tuning.f("combo.max_push")) * power,
		"scale":scale_k, "follow":follow})
	return true


func _bone_receipt(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> void:
	if not retired and _receipts.read(h,f,p,result) and not f is Creature and is_instance_valid(source):
		_finish_bones()


func _finish_bones() -> void:
	for q: Dictionary in _receipts.take(self):
		var f: Fighter = q.f
		if not eligible(f):
			continue
		if q.has("arrival"):
			var stamp: Dictionary = q.h.get_meta(&"forge_arrival",{})
			var receiver: VoxelPart = stamp.get("receiver")
			if not is_instance_valid(receiver) or receiver.fighter != f or receiver.severed or receiver.missing or receiver.stone or receiver.freeze:
				continue
		var frame: Dictionary = q.follow.get("frame",{})
		if not frame.is_empty() and (frame not in frames or not is_instance_valid(frame.w) or frame.w.dead):
			continue
		var side: Vector3 = q.way.slide(UP).normalized()
		pay_off_at(f,flat_aim() if side.is_zero_approx() else side,float(q.speed) / maxf(0.1,Tuning.f("knockback.gain_hit")),Art.print_of(),"necromancy",q.p,q.at)
		prints.append({"at":q.at, "dir":q.way, "t":age})
		cue("hand_close",q.at)
		note("pressure",f.get_instance_id())
		if spec.form == "imbue":
			note("returned",f.get_instance_id())
		if eligible(f):
			_accepted_bone(q)


func _accepted_bone(_q: Dictionary) -> void: pass


func busy() -> bool:
	return not _receipts.waiting.is_empty() or super()


func retire() -> void:
	if retired:
		return
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_bone_receipt):
		court.hits.landed.disconnect(_bone_receipt)
	_receipts.waiting.clear()
	_beam_bone.clear()
	thrown = thrown.filter(_still_mine)
	super()


func tick(dt: float) -> void:
	_finish_bones()
	if giant:
		for p: SolidPieces.Piece in thrown:
			if p.in_flight() and _still_mine(p):
				_shape(p)
		if not jet.is_empty() and not tried and age > 0.18:
			if is_instance_valid(jet.hit.get("fighter")):
				if _beam_bone.get("f") == jet.hit.fighter and eligible(jet.hit.fighter):
					tried = true
					scale_k = float(_beam_bone.scale)
					build(_beam_bone.at)
			elif not jet.hit.get("ward",false):
				tried = true
				scale_k = _range(jet.from.distance_to(jet.to))
				build(jet.to)
		if not posts.is_empty() and age >= float(cfg.arm_s) and not tried:
			tried = true
			build(posts[posts.size() >> 1])
	if age - pile_t > 0.54:
		pile = Vector3.INF
	custom(dt)


func paint(out: Array) -> void:
	Ivory.paint(self,out)
