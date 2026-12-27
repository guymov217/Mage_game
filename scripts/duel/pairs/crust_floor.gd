extends "res://scripts/duel/pairs/ice_floor.gd"
## Keep the standard cell spread and shared ice ownership. One slick
## contact window per rider. A landing is measured independently at
## the first non-foot part that actually reaches a live crystal.
const Art := preload("res://scripts/duel/pairs/red_rime_art.gd")
var entered := {}
var lifted := {}
var fallen := {}
var touched := {}
var melted := {}
var timer := 0.0
var _limit := 1


func _init(owner: Node3D, speed := 5.5) -> void:
	super(owner, speed)
	grip = float(owner.cfg.grip)
	life = float(owner.cfg.floor_s)
	_limit = Tuning.i("combo.zone_control_hits")
	for f: Fighter in owner.Growth.bodies():
		if is_instance_valid(f) and _down(f):
			fallen[f.get_instance_id()] = true


static func _down(f: Fighter) -> bool:
	return (f as Creature).reactor().lying() if f is Creature else f.state == "down"


func _reach(k: Vector2i) -> void:
	if not melted.has(k):
		super(k)


func melt(at: Vector3, r: float) -> bool:
	# Remember only actual cells. Their spread front cannot recolonize
	# them, and a fire high over a future patch leaves no invisible scar.
	var hot := around(at, r)
	for k: Vector2i in hot:
		melted[k] = true
		cells.erase(k)
	return not hot.is_empty()


func ride(dt: float) -> void:
	if cast.retired:
		return
	timer += dt
	grow(dt)
	for k: Vector2i in cells.keys():
		if float(cells[k].t) > life * (0.8 + 0.35 * float(int(cells[k].n) % 97) / 97.0):
			cells.erase(k)
	for id: int in riders.keys():
		var body: Variant = riders[id]
		if not is_instance_valid(body) or not cast.home.can_hit(body) or timer >= float(lifted[id]) \
				or body.in_air() or under(body).is_empty():
			_off(id)
	if cells.is_empty():
		return
	for f: Fighter in cast.Growth.bodies():
		if not cast.home.can_hit(f) or DuelDodge.passing(f):
			continue
		var id := f.get_instance_id()
		if _down(f):
			if not fallen.has(id) and not touched.has(id):
				_landing(f)
			continue
		fallen.erase(id)
		if f.in_air() or f.has_meta(ON) or int(entered.get(id, 0)) >= _limit or Knockback.guarded(f) or under(f).is_empty():
			continue
		if f is Creature and (cast.home.room.yields(f) <= 0.0 or (f as Creature).reactor().guarded()):
			continue
		var span := float(cast.cfg.slide_s) * float(cast.home.room.dazes(f))
		if not RuneTrap.claim_control(f, span):
			continue
		entered[id] = int(entered.get(id, 0)) + 1
		lifted[id] = timer + span
		riders[id] = f
		f.set_meta(ON, cast.cast_id)
		f.mods.accel = float(f.mods.get("accel", 1.0)) * grip
		cast.note("slips", f)
		var velocity := f.torso.linear_velocity.slide(UP)
		if f is Creature:
			f.stagger = maxf(f.stagger, float(cast.cfg.slip_s) * cast.home.room.dazes(f))
			f.torso.apply_central_impulse(velocity.limit_length(1.3) * f.torso.mass * cast.home.room.yields(f))
		elif f.state == "stand" and velocity.length() > float(cast.cfg.rush_mps):
			# A runner can lose his footing. A walk or a motionless stance
			# can never create a knockdown. Do not lengthen an existing fall.
			f.slip(minf(float(cast.cfg.fall_s), span))
			cast.note("skidded", f)


func _landing(f: Fighter) -> void:
	var best := 0.115
	var limb: VoxelPart
	var point := Vector3.INF
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.missing or p.severed or (not f is Creature and p.part_name.begins_with("shin")):
			continue
		var axis := p.global_basis.inverse() * Vector3.DOWN
		var low := p.to_global(axis.sign() * p.half_ext)
		var key := key_of(low)
		if not cells.has(key):
			continue
		var gap := absf(low.y - float(cells[key].y))
		if gap < best and cast.sees(low + UP * 0.08, p.global_position):
			best = gap
			point = low
			limb = p
	if limb != null and cast.land_cut(f, limb, point):
		touched[f.get_instance_id()] = true


func paint(out: Array) -> void:
	for k: Vector2i in cells:
		var c: Dictionary = cells[k]
		var step := int(c.n)
		var t := float(c.t)
		var pos := place(k)
		var seam := posmod(k.x + k.y, 4) == 0
		var grow_k := clampf(t * 10.0 + 0.17, 0.17, 1.0)
		var tint: Color = Art.RUBY[step % 3]
		out.append(VoxelShape.cube(pos - UP * 0.074, CELL * 1.04, tint, 0.13, 1.0, 0.91))
		if step % 6 == 0 or seam:
			var lean := Vector3.RIGHT.rotated(UP, step * 1.19)
			var length := 0.059 + 0.097 * float(step % 7) / 6.0
			for i in 3:
				var a := pos + (lean * 0.034 + UP * length * 0.5) * i * grow_k
				out.append(VoxelShape.cube(a + UP * 0.046, (0.092 - i * 0.023) * grow_k,
					Art.WHITE if i == 2 else Art.VEIN, 0.28 + i * 0.27, 1.0, 0.95))
