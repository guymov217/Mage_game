extends "res://scripts/duel/pairs/psychic_gaze.gd"
## Psychic then Water. The face stays a conductor after the smear
## has cleared. Wiping and drying are consequently different decisions.
const Film := preload("res://scripts/duel/pairs/tear_lens.gd")
const Art := preload("res://scripts/duel/pairs/tear_flow.gd")
const Contacts := preload("res://scripts/duel/pairs/pair_contacts.gd")
const ARC := &"tear_brow"
const VIEW := &"tear_view"
const RANGE_M := &"tear_range_m"
var tears := {}


func start() -> void:
	court.hits.landed.connect(_sparked)
	super()


func core() -> Color:
	return Art.BLUE


func flight(t: float, speed: float) -> Array:
	var out := super(t,speed)
	Art.flight(out,t,speed)
	return out


func _wet(e: Dictionary, at: Vector3, k: float) -> void:
	var f: Fighter = e.f
	var p: VoxelPart = e.p
	var amount := float(cfg.wet) * Tuning.f("combo.payload_share") * k
	if is_instance_valid(Matter.current):
		Matter.current.wet_part(p, amount)
	Matter.douse_part(p)
	if not f is Creature:
		ClothLayer.soak(f,p,at,amount)
		# Some bodies model the neck inside the head. Never substitute
		# their entire torso or the rest of the robe.
		for limb: VoxelPart in f.parts:
			if is_instance_valid(limb) and not limb.severed and not limb.missing and limb != p and limb.part_name.begins_with("neck") and limb.global_position.distance_to(at) < float(cfg.throat_m):
				if is_instance_valid(Matter.current):
					Matter.current.wet_part(limb, amount * float(cfg.neck_k))
	Contacts.wet(self,f,at)


func gazed(f: Fighter, brow: VoxelPart, at: Vector3, first: bool) -> void:
	var id := f.get_instance_id()
	if not first:
		if not tears.has(id):
			return
		var previous: Dictionary = tears[id]
		if previous.p != brow or previous.frost or not previous.blur or previous.wiped:
			return
		if age >= float(previous.next):
			previous.next = age + float(cfg.beam_wet_s)
			_wet(previous, at, 0.26)
		previous.end = minf(float(previous.cap), float(previous.end) + get_physics_process_delta_time())
		return
	var span := Tuning.f("combo.tear_blur.s") * minf(1.0, sqrt(spec.power)) * float(home.room.dazes(f))
	var extra := float(cfg.beam_extra_s) * float(home.room.dazes(f)) if spec.form == "beam" else 0.0
	var ok := span > 0.0 and not Knockback.guarded(f) and not f.has_meta(VIEW) and RuneTrap.claim_control(f,span + extra)
	var e := {"p":brow, "f":f, "born":age, "end":age + span, "cap":age + span + extra,
		"next":age + float(cfg.beam_wet_s), "blur":ok, "view":null, "top":0.0, "hold":0.0, "wiped":false,
		"frost":false, "conductor":true, "until":age + float(cfg.arc_s)}
	tears[id] = e
	f.set_meta(ARC,self)
	_wet(e,at,1.0)
	note("tears", brow)
	cue("rain_fall",at)
	if ok:
		f.set_meta(VIEW,self)
		if f is Creature:
			f.set_meta(RANGE_M, float(cfg.far_m))
		elif home.room.mine(f):
			var quiet := is_instance_valid(court.hud) and court.hud.reduce_motion
			e.top = float(cfg.calm_top if quiet else cfg.top)
			if DisplayServer.get_name() != "headless":
				var view := Film.new()
				view.setup(f.slot,quiet)
				add_child(view)
				e.view = view
		note("smear", f)
	else:
		note("resisted", f)


func _clear(e: Dictionary) -> void:
	e.blur = false
	if is_instance_valid(e.view):
		e.view.visible = false
		e.view.queue_free()
		e.view = null
	if is_instance_valid(e.f) and e.f.has_meta(VIEW) and e.f.get_meta(VIEW) == self:
		e.f.remove_meta(VIEW)
		if e.f is Creature and e.f.has_meta(RANGE_M):
			e.f.remove_meta(RANGE_M)


func _release(e: Dictionary) -> void:
	e.conductor = false
	if is_instance_valid(e.f) and e.f.has_meta(ARC) and e.f.get_meta(ARC) == self:
		e.f.remove_meta(ARC)


func _forget(id: int) -> void:
	var e: Dictionary = tears[id]
	_clear(e)
	_release(e)
	tears.erase(id)


static func _live(e: Dictionary) -> bool:
	return is_instance_valid(e.f) and e.f.alive and is_instance_valid(e.p) and not e.p.severed and not e.p.missing


static func _water(e: Dictionary) -> float:
	return float(Matter.current.read(e.p).wet) if is_instance_valid(Matter.current) and _live(e) else 0.0


## ArcPath still performs the complete sweep, including Ward, cover,
## grounding, intervening parts and bodies. This changes its target
## point only, never the collision it reports or the damage budget.
func arc_entry(f: Fighter, from: Vector3, fallback: Vector3) -> Vector3:
	var id := f.get_instance_id()
	if retired or not tears.has(id):
		return fallback
	var e: Dictionary = tears[id]
	if not e.conductor or e.frost or _water(e) <= 0.05:
		return fallback
	var at := Sight.point(f)
	if not at.is_finite() or not sees(from, at):
		return fallback
	return at


## The ordinary electric school selects its conductor separately.
## Keep its existing distance and visibility constraints on entry too.
func arc_part(f: Fighter, from: Vector3, reach: float) -> VoxelPart:
	var point := arc_entry(f,from,Vector3.INF)
	if not point.is_finite() or from.distance_to(point) > reach:
		return null
	var part := Sight.brow(f)
	if part == null or part.global_position.distance_to(from) > reach or part.global_position.is_equal_approx(from):
		return null
	return part


func _sparked(h: HitEvent, f: Fighter, p: VoxelPart, res: Dictionary) -> void:
	if retired or not is_instance_valid(f) or (h.school != "lightning" and is_zero_approx(h.charge_e)) or res.get("blocked",false):
		return
	var id := f.get_instance_id()
	if tears.has(id) and tears[id].conductor and p == tears[id].p:
		_release(tears[id])
		note("entered_brow",p)


func _wipe(e: Dictionary, dt: float) -> void:
	if e.wiped or e.f is Creature:
		return
	var guard := DuelWard.of_fighter(e.f)
	e.hold = float(e.hold) + dt if guard != null and guard.up else 0.0
	if float(e.hold) >= float(cfg.wipe_s):
		e.end = age + maxf(0.0,float(e.end) - age) * 0.5
		e.wiped = true
		note("wiped",e.f)


func _advance(e: Dictionary, dt: float) -> void:
	if e.conductor and (_water(e) <= 0.05 or not e.f.has_meta(ARC) or e.f.get_meta(ARC) != self):
		_release(e)
		note("dry",e.p)
	if not e.blur:
		return
	if age >= e.end:
		_clear(e)
		return
	_wipe(e,dt)
	if is_instance_valid(e.view):
		var span := float(cfg.fade_s)
		var elapsed := age - float(e.born)
		var k := smoothstep(0.0,span,elapsed) * smoothstep(0.0,span,float(e.end)-age)
		e.view.level(k * float(e.top),elapsed)


func work(dt: float) -> void:
	super(dt)
	for id: int in tears.keys():
		var e: Dictionary = tears[id]
		if not _live(e) or not home.can_hit(e.f) or age >= e.until:
			_forget(id)
			continue
		_advance(e,dt)
		if not e.blur and not e.frost and not e.conductor:
			_forget(id)


func cold(at: Vector3, r: float) -> void:
	for e: Dictionary in tears.values():
		if e.frost or not _live(e) or _water(e) <= 0.05:
			continue
		var p: VoxelPart = e.p
		if at.distance_to(p.global_position) > r + p.half_ext.length() or not sees(at,p.global_position):
			continue
		_clear(e)
		_release(e)
		e.frost = true
		e.until = age + float(cfg.frost_s)
		Matter.current.add_part(p,"wet",-minf(_water(e),float(cfg.wet) * Tuning.f("combo.payload_share")))
		Matter.current.add_part(p,"cold",float(cfg.chill))
		if not e.f is Creature:
			ClothLayer.frost(e.f,p,p.global_position,0.31)
		note("frost",p)
		cue("ice_grow",p.global_position)


## An AI with watering eyes keeps close targets and their projectiles.
## Only a distant body seen from this specific viewer loses definition.
func obscures(a: Vector3, b: Vector3) -> bool:
	if not is_instance_valid(duel) or a.distance_to(b) <= float(cfg.far_m):
		return false
	for e: Dictionary in tears.values():
		if not e.blur or not _live(e) or e.f is Creature:
			continue
		var slot := int(e.f.slot)
		if slot < 0 or slot >= duel.inputs.size():
			continue
		var cam: Variant = duel.inputs[slot].cam
		if is_instance_valid(cam) and a.is_equal_approx(cam.global_position):
			for other: Wizard in court.wizards:
				if is_instance_valid(other) and is_instance_valid(other.f) and other.f != e.f and is_instance_valid(other.f.torso) and b.is_equal_approx(other.f.torso.global_position):
					return true
	return false


func busy() -> bool:
	return super() or not tears.is_empty()


func retire() -> void:
	super()
	for id: int in tears.keys():
		_forget(id)


func _exit_tree() -> void:
	for id: int in tears.keys():
		_forget(id)
	super()


func paint(out: Array) -> void:
	super(out)
	Art.paint(self,out)
