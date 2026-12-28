extends "res://scripts/duel/pairs/hot_blood.gd"
## Single paid impact for the two orders. The clock either belongs to
## the material (Rekindle) or to the occupied volume (Kiln).
const Lantern := preload("res://scripts/duel/pairs/ember_hour_art.gd")
var oven := false
var pending := {}
var bursts := []
var silence := false


func start() -> void:
	oven = spec.subject == "time"
	lasting = true
	court.hits.landed.connect(_accepted)
	super()


func release_look() -> Dictionary:
	oven = spec.subject == "time"
	return {"chunks": Lantern.AMBER if oven else Lantern.COAL, "sparks":[Lantern.GOLD, Lantern.SEED],
		"light":Lantern.GOLD if oven else Lantern.FIRE, "n":15}


func bolt() -> void:
	fly(spec.subject, _land, Lantern.orb if oven else Lantern.bird)
	cue("fire_in", ev.tip)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or silence or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	if is_instance_valid(f):
		if not impact_once(f, hit.part, hit.at, hit.dir):
			return
	else:
		heat_prop(hit.get("collider"), hit.at)
	touch_down(hit.at + hit.normal * 0.048, hit.dir)


func burst() -> void:
	sweep(float(cfg.burst_m), true)
	plume(true)


func nova() -> void:
	sweep(float(cfg.nova_m), false)
	plume(false)


func imbue() -> void:
	set_coat(worn)
	cue("palm_runes_seal", ev.tip)


func touch_down(_at: Vector3, _dir: Vector3) -> void: pass
func heat_prop(_col: Object, _at: Vector3) -> void: pass
func plume(_cone: bool) -> void: pass
func spring(_at: Vector3, _radius: float, _kind: String) -> void: pass
func fired(_q: Dictionary) -> void: pass


static func live(p: VoxelPart) -> bool:
	return is_instance_valid(p) and not p.missing and not p.severed and p.alive_count > 0


func wet_now(f: Fighter, p: VoxelPart) -> bool:
	if is_instance_valid(Matter.current) and float(Matter.current.read(p).wet) >= Tuning.f("matter.douse_wet"):
		return true
	if not f.in_air():
		for at: Vector3 in Growth.feet(f):
			if home.soaked(at):
				return true
	return false


func flash(at: Vector3, r: float) -> void:
	bursts.append({"at":at, "r":r, "born":age})
	if bursts.size() == 1 or float(bursts[-2].born) < age - 0.047:
		cue("fire_wave" if oven else "wildfire_blast", at)


func impact_once(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, late := false) -> bool:
	if retired or silence or not supports(f) or not live(p):
		return false
	var way := d.normalized() if not d.is_zero_approx() else flat_aim()
	if warded(f, way, at, spec.subject):
		return false
	var k := Tuning.f("combo.payload_share") if late else 1.0
	var h := blow(f, p, at, way, budget * float(cfg.hit_k) * k, spec.subject)
	if h == null:
		return false
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"ember_hour", get_instance_id())
	eats(h, float(cfg.pit_m) * sqrt(k))
	var flat := way.slide(UP).normalized()
	var dv := float(cfg.push_mps) * k * clampf(spec.power, 0.69, 1.14) / maxf(0.1, Tuning.f("knockback.gain_hit"))
	pay_off(f, flat if not flat.is_zero_approx() else flat_aim(), dv, Lantern.mark(oven), spec.subject)
	var q := {"p":p, "f":f, "lp":p.to_local(h.point), "at":h.point, "dir":way, "late":late, "end":age + 0.44}
	if f is Creature:
		q.before = (f as Creature).lost_fraction()
	pending[f.get_instance_id()] = q
	flash(h.point, 0.38)
	note("baked" if oven else "struck_ash", p)
	return true


func receive(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3) -> void:
	if spec.form == "imbue":
		var hand := brushes(f, source.torso.global_position, float(cfg.reply_m))
		if hand != null and sees(source.torso.global_position, hand.global_position):
			p = hand
			at = hand.global_position
	if impact_once(f, p, at, d) and spec.form == "imbue":
		touch_down(at, d)


func _accepted(h: HitEvent, f: Fighter, p: VoxelPart, res: Dictionary) -> void:
	if retired or silence or f is Creature or not is_instance_valid(f) or h.get_meta(&"ember_hour", 0) != get_instance_id():
		return
	var id := f.get_instance_id()
	if not pending.has(id):
		return
	var q: Dictionary = pending[id]
	pending.erase(id)
	if res.is_empty() or res.get("blocked", false) or res.get("clot", false) or res.get("cocoon", false):
		return
	if p == q.p and live(p) and home.can_hit(f):
		q.at = p.to_global(q.lp)
		fired(q)


func _cross() -> void:
	if not trap.is_empty():
		var intruding := intruder()
		if intruding != null:
			var sole := leg(intruding)
			receive(intruding, sole, sole.global_position, flat_aim())
			spring(trap.at, float(trap.r), "rune")
			trap = {}
	if line.is_empty() or age < cross_at:
		return
	cross_at = age + float(cfg.scan_s)
	for q: Dictionary in line:
		if not q.has("lit"):
			q.lit = true
			spring(q.at, float(q.r), "raise" if q.post else "wall")
		var a: Vector3 = q.at + UP * 0.86
		for item: Array in near(a, float(q.r)):
			var f: Fighter = item[0]
			var p: VoxelPart = leg(f) if not oven and not q.post else item[2]
			if live(p):
				var d := a.direction_to(p.global_position).slide(UP).normalized() if q.post else flat_aim()
				receive(f, p, p.global_position, d)


func work(dt: float) -> void:
	super(dt)
	bursts = bursts.filter(func(q): return age - float(q.born) < 0.43)
	for id: int in pending.keys():
		var q: Dictionary = pending[id]
		if retired or silence or age > float(q.end) or not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.p) or not live(q.p):
			pending.erase(id)
			continue
		if q.f is Creature and q.f.last_spell_id == trial_id and q.f.lost_fraction() > float(q.before):
			pending.erase(id)
			if not q.f.boss and not q.f.reactor().guarded():
				q.at = q.p.to_global(q.lp)
				fired(q)


func busy() -> bool:
	return super() or not pending.is_empty() or not bursts.is_empty()


func retire() -> void:
	super()
	pending.clear()
	silence = true


func paint(out: Array) -> void:
	Lantern.common(self, out)
