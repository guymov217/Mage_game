extends Node3D
## One paid cast of a unique pair. The form chooses where the matter starts; the pair chooses what the matter does.
## Subclasses define a method per form (bolt, burst, beam, wall, nova, rune, raise, imbue) and answer the counters
## (water, flame, blade). Every blow goes through HitQueue, every hold through RuneTrap.claim_control.
## Sent by this cast after the recoil and the visible body effect have been applied.
## A drawing, queued blow, obstacle, or intercepted shot alone cannot emit it.
signal body_affected(target: Fighter)

const Growth := preload("res://scripts/duel/pairs/growth.gd")
const Grip := preload("res://scripts/duel/pairs/grip.gd")
const Carrier := preload("res://scripts/duel/pairs/carrier.gd")
const Payoff := preload("res://scripts/duel/pairs/payoff.gd")
const Rules := preload("res://scripts/duel/party_rules.gd")
const UP := Vector3.UP
const MASK := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE

var home: Node                       # UniquePairs
var ev: CastEvent
var spec: SpellSpec
var source: Fighter
var court: Courtyard
var duel: DuelMatch                   # null in a story room
var cfg: Dictionary
var budget := 0.0                    # N s of the whole cast, the room's own cap
var share := {}                      # school -> power
var cast_id := 0
var _last_surface := {}
var trial_id := 0                    # its number among a story room's spells
var rng: RandomNumberGenerator
var age := 0.0
var lasting := false                 # counts toward combo.max_zones_per_player
var retired := false
var told := {}                       # what happened, for tests and the bot
var blocked := {}                    # fighters whose Ward took this cast
var struck := {}


func start() -> void:
	if not has_meta(&"rolled_arrival"):
		call(spec.form)


func water(_at: Vector3, _r: float) -> void: pass
func cold(at: Vector3, r: float) -> void: water(at, r)
func flame(_at: Vector3, _r: float) -> void: pass
func blade(_a: Vector3, _b: Vector3, _r: float) -> void: pass
func arcane(_at: Vector3, _r: float) -> void: pass
func shade(_at: Vector3, _r: float) -> void: pass
func gust(_at: Vector3, _r: float) -> void: pass
func shatter(at: Vector3, r: float) -> void: flame(at, r)   # ice that rings itself to pieces is as gone as melted ice
func spark(_at: Vector3, _r: float) -> void: pass
func felt(_school: String, _at: Vector3, _r: float, _energy: float, _from: Vector3) -> void: pass   # every contact, before its own counter
func meets() -> bool: return false             # its thrown matter counters another cast's as an ordinary spell does
func obscures(_a: Vector3, _b: Vector3) -> bool: return false
func hazard(_at: Vector3) -> Vector3: return Vector3.INF   # where a bot standing at `at` would be hurt
func release_look() -> Dictionary: return {"chunks": [Color("8d8a86"), Color("5f5c5a")], "sparks": [spec.color], "light": spec.color}
func burning_roots() -> Growth: return null   # wood that can pass fire to, or take it from, another cast's wood
func ice_points() -> Array: return []          # shining ice of ours that light can split in or bounce off
## Two Blood recipes let Life close their own casting cut. Only match
## the correct arm, with a clear path to the contacting spell.
func casting_arm() -> VoxelPart:
	if not is_instance_valid(source) or not source.arm.has(CastBody.side_of(ev.hand)):
		return null
	var p: VoxelPart = source.arm[CastBody.side_of(ev.hand)].fore
	return p if is_instance_valid(p) and not p.severed and not p.missing else null


func close_price(at: Vector3, r: float, event: String) -> void:
	var p := casting_arm()
	ev.sync_cut(p)
	if ev.open_cut <= 0.0 or p.global_position.distance_to(at) > r or not sees(at, p.global_position):
		return
	var saved := minf(ev.open_cut, p.bleed)
	p.bleed -= saved
	ev.sync_cut(p)
	ev.open_cut = 0.0
	note(event, saved)
	cue("orb_seat", p.global_position)


## What a cast says when the place it was meant for is taken, and what it may have said before it found that out.
const NO_PLACE := ["occupied", "no_room", "blocked_floor", "blocked_site", "crowded", "cramped", "tight"]
const BEFORE := ["lifted", "breach"]


## Paid for, and nothing came of it because its place was taken: its mana goes back (UniquePairs._left).
func in_vain() -> bool:
	if not struck.is_empty() or not blocked.is_empty():
		return false
	if told.is_empty():
		return not retired and spec.form in ["wall", "rune", "raise"] and age < Tuning.f("combo.vain_s")
	var none := false
	for event: String in told:
		none = none or event in NO_PLACE
		if event not in NO_PLACE and event not in BEFORE:
			return false
	return none


func retire() -> void: retired = true
func over() -> bool: return true
func step(_dt: float) -> void: pass


func _physics_process(dt: float) -> void:
	age += dt
	if not home.room.stands():
		queue_free()
		return
	step(dt)
	if over() or (retired and age > float(cfg.get("life_s", 12.0)) + spec.duration_s):
		queue_free()


func note(event: String, value: Variant = true) -> void:
	told[event] = value
	home.said.emit(self, event)


## How hard it was met (inside `felt`), N s: the body's own momentum on the way in, or what a bare energy comes to at `mps`.
func blow_J(energy: float, mps: float) -> float:
	return maxf(float(home.met_J), 2.0 * energy / mps)


func cue(id: String, at: Vector3) -> void:
	home.play(id, at, cast_id + told.size())


func by_size(key: String) -> float:
	return float((cfg[key] as Array)[clampi(spec.size_class, 0, 2)])


func foe() -> Fighter:
	for f: Fighter in Growth.bodies():
		if f != source and home.can_hit(f):
			return f
	return null


func other_gust(f: Fighter) -> bool:
	if ev!=null and ev.has_meta(&"ord_floor_draw") and is_instance_valid(f):
		if f.in_air() or not is_instance_valid(f.torso):
			return true
		var tile := ground(f.torso.global_position)
		if not tile.is_finite() or absf(tile.y-float(ev.get_meta(&"ord_floor_draw")))>0.42:
			return true
	if get_meta(&"rolled_receipt","")=="chaos+levitation" and is_instance_valid(f) and f!=source and is_instance_valid(source):
		if f is Creature:
			var owner_slot := int(f.memory.get("summoner",-1))
			if owner_slot>=0 and (owner_slot==source.slot or SpellHits.teammate(owner_slot,source)):
				return true
		elif SpellHits.teammate(source.slot,f):
			return true
	return ev!=null and ev.has_meta(&"single_gust") and (not is_instance_valid(f) or f.get_instance_id()!=int(ev.get_meta(&"single_gust")))


func others() -> Array:
	return Growth.bodies().filter(func(f): return f != source and home.can_hit(f) and not other_gust(f))


func flat_aim() -> Vector3:
	var d := ev.aim_dir.slide(UP)
	return d.normalized() if d.length() > 0.01 else Vector3(sin(ev.caster.face_yaw), 0, cos(ev.caster.face_yaw))


func sees(a: Vector3, b: Vector3) -> bool:
	if a.distance_squared_to(b) < 0.0001:
		return true
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, MASK)).is_empty()


func ground(at: Vector3, reach := 3.0) -> Vector3:
	if reach == 3.0:
		reach = maxf(reach, home.room.drop_m())
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + UP * 0.25, at - UP * reach, MASK))
	return hit.position if not hit.is_empty() and (hit.normal as Vector3).y > 0.5 else Vector3.INF


## Whether somebody at `at` is inside `r` of `spot`, or about to step into it.
func near_flat(spot: Vector3, at: Vector3, r: float) -> bool:
	return (spot - at).slide(UP).length() <= r + float(Tuning.value("lab.pairs").touch_m) * 0.5


## How far his body is from `at` over the floor. A man is where his trunk is; a great beast is wherever a part of it hangs over.
func flat_gap(f: Fighter, at: Vector3) -> float:
	var best := (f.torso.global_position - at).slide(UP).length()
	if f is Creature:
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.severed and not p.missing:
				best = minf(best, maxf(0.0, (p.global_position - at).slide(UP).length() - minf(p.half_ext.x, p.half_ext.z)))
	return best


## The part of a beast nearest to `at` when it is within `reach` of it, or null.
func brushes(f: Fighter, at: Vector3, reach: float) -> VoxelPart:
	var best: VoxelPart = null
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		var out := ((p.global_transform.affine_inverse() * at).abs() - p.half_ext).max(Vector3.ZERO).length()
		if out <= reach:
			reach = out
			best = p
	return best


## The place on a body that `from` finds first: a man's chest, of a beast the nearest point of its skin.
func skin_at(f: Fighter, from: Vector3) -> Vector3:
	return meets_at(f, from, Vector3.ZERO, 0.0)[0] if f is Creature else f.torso.global_position


## Where a breath from `from` along `dir` first finds a body: a man's chest; of a beast the skin nearest to it, or nearest to its line (the middle
## of a great beast lies far behind both).
func meets_at(f: Fighter, from: Vector3, dir: Vector3, far: float) -> Array:
	if not f is Creature:
		return [f.torso.global_position]
	var out := []
	for p: Vector3 in [from, from + dir * clampf((f.torso.global_position - from).dot(dir) * 0.7, 0.0, far)]:
		var part := brushes(f, p, 99.0)
		if part != null:
			var t := part.global_transform
			out.append(t * (t.affine_inverse() * p).clamp(-part.half_ext, part.half_ext))
	return out


## A beast that hangs in the air: how high its underside is over the floor, and that lowest point. {} for whoever stands.
func afloat(f: Fighter) -> Dictionary:
	if not f is Creature:
		return {}
	var low := Vector3(0, INF, 0)
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed and not p.missing and p.global_position.y - p.half_ext.y < low.y:
			low = p.global_position - UP * p.half_ext.y
	var t: Dictionary = Tuning.value("pairs.afloat")
	var under := ground(low, float(t.top_m)) if low.is_finite() else Vector3.INF
	if not under.is_finite() or low.y - under.y < float(t.from_m):
		return {}
	return {"high": low.y - under.y, "low": low, "under": under}


func feet_point() -> Vector3:
	var at := ground(source.torso.global_position)
	return at if at.is_finite() else Vector3(source.torso.global_position.x, 0.0, source.torso.global_position.z)


## Whether his raised Ward takes something of this cast coming along `way`. The pane pays once per cast.
func mark_blade_roll(h: HitEvent) -> void:
	var order := String(get_meta(&"rolled_receipt",""))
	if order=="chaos+animation":
		h.set_meta(&"pair",order)
		h.set_meta(&"ord_shift_cast",cast_id)
		return
	if order=="chaos+alchemy":
		# Razor and ordinary PairCast contacts both pass this point.
		# A second quilt by this wizard has the same order and slot.
		h.set_meta(&"pair",order)
		h.set_meta(&"ord_quilt_cast",cast_id)
		return
	if order not in ["blades+chaos","chaos+blades"]:
		return
	h.set_meta(&"blade_draw",cast_id)
	h.set_meta(&"native_edge",spec.subject+"+"+spec.payload)
	h.set_meta(&"pair",order)
	if order=="chaos+blades":
		h.can_sever = false
		h.set_meta(&"bone_safe",true)
		if has_meta(&"dull_lottery"):
			h.set_meta(&"blunt_lottery",true)


func fuel_soaked(f: Fighter) -> bool:
	if get_meta(&"rolled_receipt","")!="chaos+fire" or not is_instance_valid(f):
		return false
	var fire_die: Variant = load("res://scripts/duel/pairs/fire_lots.gd")
	if not fire_die.soaked(f):
		return false
	if not told.has("smothered"):
		note("smothered",f)
		cue("steam_hiss",f.torso.global_position)
	return true


func warded(f: Fighter, way: Vector3, at: Vector3, school: String) -> bool:
	if f.has_meta(&"ord_clear_mind") and (school in ["psychic","illusion"] or spec.subject in ["psychic","illusion"]):
		note("clear_mind",f.get_instance_id())
		return true
	if other_gust(f):
		return true
	if fuel_soaked(f):
		return true
	if blocked.has(f.get_instance_id()):
		return true
	if f.has_meta(&"frost_cocoon") and f.get_meta(&"frost_cocoon").absorb(at):
		blocked[f.get_instance_id()] = true
		note("caught_by_frost")
		return true
	if not DuelWard.covers(f, way):
		return false
	blocked[f.get_instance_id()] = true
	DuelWard.take(f, float(Tuning.arr("defense.ward_bolt_damage")[0]) * clampf(spec.power, 0.0, 1.5), at, school)
	Knockback.push_only(f, budget * Tuning.f("defense.ward_push"), way, at, school, true)
	note("ward")
	return true


func strike(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, J: float, school: String, kind := "blunt", heat := 0.0) -> HitEvent:
	if other_gust(f):
		return null
	if fuel_soaked(f):
		return null
	if J <= 0.0 or not is_instance_valid(HitQueue.current) or not is_instance_valid(part):
		return null
	if not f is Creature:
		if f.has_meta(&"frost_cocoon") and f.get_meta(&"frost_cocoon").absorb(at):
			blocked[f.get_instance_id()] = true
			note("caught_by_frost")
			return null
		if SpellHits.turned_by_ice(part, kind, school):
			note("deflected", part)
			return null
		# Only a synthetic centre target needs an entry face. A ShapeCast may
		# hit a recessed voxel, cuff or shoulder inside the limb's box.
		if at.is_equal_approx(part.global_position):
			at = _comes_in(part, at, way)
	if get_meta(&"rolled_receipt","")=="chaos+blood" and spec.form=="imbue":
		var owner_bid := get_parent()
		if not is_instance_valid(owner_bid) or not owner_bid.has_method(&"pay_cuff") or not owner_bid.pay_cuff(self,f):
			return null
	# High Draw splits Burst into paid lines, each with its own actor.
	# The first legal native strike claims that body for its own line.
	if get_meta(&"rolled_receipt","")=="chaos+arcane" and ev.has_meta(&"ord_high_lines"):
		var winners: Dictionary = ev.get_meta(&"ord_high_lines")
		if winners.get(f.get_instance_id(),get_instance_id())!=get_instance_id():
			return null
		winners[f.get_instance_id()] = get_instance_id()
	_last_surface[f.get_instance_id()] = [part, at, Engine.get_physics_frames()]
	var h := HitEvent.new()
	h.caster_id = source.slot if is_instance_valid(source) else -1
	h.spell_name = spec.name
	h.school = school
	h.kind = kind
	h.heat = heat
	h.point = at
	h.part = String(part.part_name)
	h.normal = -way
	h.velocity = way.normalized() * float(cfg.strike_mps)
	h.mass_kg = J / float(cfg.strike_mps)
	h.can_sever = false
	h.set_meta("no_auto_ignite", true)
	h.set_meta(&"pair", get_meta(&"rolled_receipt",spec.subject + "+" + spec.payload))
	mark_blade_roll(h)
	if get_meta(&"rolled_receipt","")=="chaos+blood":
		h.set_meta(&"ord_bid_cast",cast_id)
	if spec.subject=="telekinesis" and spec.payload=="sound" and has_meta(&"clap_side"):
		h.set_meta(&"clap_side",get_meta(&"clap_side"))
	if get_meta(&"rolled_receipt","")=="chaos+beasts" and has_meta(&"direct_fang"):
		set_meta(&"direct_fang",{"f":f,"p":part,"a":at,"d":way,"impact":h})
	if kind in ["blunt","push"] and is_instance_valid(source):
		const GemSocket := preload("res://scripts/duel/pairs/emerald_socket.gd")
		if GemSocket.focus(h,f,part,at,source):
			set_meta(&"ord_push_focus",{"id":f.get_instance_id(),"frame":Engine.get_physics_frames()})
		elif has_meta(&"ord_push_focus"):
			remove_meta(&"ord_push_focus")
	if not home.room.strike(self, f, h, J):
		HitQueue.current.push(h, f, part, J, at, cast_id, way)
	struck[f.get_instance_id()] = true
	return h


## Where a blow along `way` meant for `at`, inside the limb, comes in. (Struck at its middle, a trunk's burn opened the heart:
## one drawing ended a duel.)
func _comes_in(part: VoxelPart, at: Vector3, way: Vector3) -> Vector3:
	var p := part.to_local(at)
	var half := part.half_ext
	if way.length() < 0.01 or absf(p.x) >= half.x or absf(p.y) >= half.y or absf(p.z) >= half.z:
		return at
	var back := (part.to_local(at - way.normalized()) - p)
	var out := INF
	for i in 3:
		if absf(back[i]) > 0.001:
			out = minf(out, (half[i] - p[i] * signf(back[i])) / absf(back[i]))
	return part.to_global(p + back * out)


## THE PAYOFF. When the pair's second half reaches a body it must show: he is thrown back along `way` at `dv` m/s (a stagger,
## through Knockback and his Ward, never above the room's own dv_mps), and `look` climbs him and stays. Returns the Payoff.
func pay_off(f: Fighter, way: Vector3, dv: float, look: Dictionary, school: String) -> Payoff:
	if other_gust(f):
		return null
	if fuel_soaked(f):
		return null
	if not is_instance_valid(f) or not is_instance_valid(f.torso):
		return null
	var point := f.torso.global_position
	var limb: VoxelPart
	var surface: Array = _last_surface.get(f.get_instance_id(),[])
	if not surface.is_empty() and surface[2] == Engine.get_physics_frames() and is_instance_valid(surface[0]) and surface[0].fighter == f and not surface[0].severed:
		limb = surface[0]
		point = surface[1]
	return pay_off_at(f,way,dv,look,school,limb,point)


func pay_off_at(f: Fighter, way: Vector3, dv: float, look: Dictionary, school: String, limb: VoxelPart, point: Vector3) -> Payoff:
	var speed := minf(dv, float(home.room.limits().dv_mps))
	if has_meta(&"ord_push_focus"):
		var focus_receipt: Dictionary = get_meta(&"ord_push_focus")
		remove_meta(&"ord_push_focus")
		if focus_receipt.id==f.get_instance_id() and focus_receipt.frame==Engine.get_physics_frames():
			var focus_cap := minf(float(home.room.limits().dv_mps),Tuning.f("combo.max_push")/maxf(1.0,Tuning.f("knockback.gain_hit")))
			speed = maxf(speed,minf(focus_cap,speed*Tuning.f("combo.emerald_lens.focus")))
			note("focus_dv",speed)
	# (a beast heavier than a man takes what a man would, and a boss its own share of that: its rule for a push stands)
	var mass := Knockback.body_mass(f)
	if f is Creature and is_instance_valid(source):
		mass = minf(mass, Knockback.body_mass(source)) * maxf(0.2, home.room.yields(f))
	Knockback.push_only(f, speed * mass / maxf(0.2, Knockback.school_k(school)), way,point,school,false,limb)
	note("paid_off", f)
	var p := Payoff.new()
	p.setup(f,look,limb,point)
	home.add_child(p)     # (it outlives the cast: he carries it)
	body_affected.emit(f)
	return p


func hold(f: Fighter, at: Vector3, seconds: float, look := {}) -> Grip:
	if is_instance_valid(f):
		var hooked: Array = look.get("limbs", [])
		if hooked.is_empty():
			hooked = RuneTrap.shins_of(f)
		for limb: VoxelPart in hooked:
			if is_instance_valid(limb) and limb.has_meta(&"ord_fish_skin"):
				seconds *= Tuning.f("combo.fish.grip_mult")
				if seconds < 0.08:
					return null
				break
	if is_instance_valid(f) and f.has_meta(&"ord_scale_coat"):
		return null
	if not is_instance_valid(f) or not f.alive or f.state != "stand" or Knockback.guarded(f) or not RuneTrap.claim_control(f, seconds):
		return null
	var g := Grip.new()
	g.setup(self, f, at, seconds, look)
	add_child(g)
	return g


## A swept body with the pair's own look. It keeps the ordinary contact law: Ward, cover, clashes and knockback.
func throw_body(school: String, J: float, hit: Callable, look: Callable, from := Vector3.INF, dir := Vector3.INF, mps := -1.0) -> SolidPieces.Piece:
	var a: Vector3 = from if from.is_finite() else ev.tip
	var d: Vector3 = dir if dir.is_finite() else ev.aim_dir
	if mps <= 0.0 and spec.speed_mps < 1.0:
		mps = float(home.throw_mps())   # (only a Bolt's recipe has a flight speed)
	var p := SpellPhysics.bolt({"cast": cast_id, "school": school, "from": a, "to": a + d.normalized(), "size": spec.size_class,
		"charge": spec.charge, "caster": source, "draw": false, "speed": mps if mps > 0.0 else spec.speed_mps, "J": J, "on_contact": hit})
	if p != null:
		p.heat = 0.0
		p.wet = 0.0
		p.charge = 0.0
		p.set_meta(&"school_trial", true)
		p.set_meta(&"unique_pair", self)
		if DisplayServer.get_name() != "headless":
			var c := Carrier.new()
			c.piece = p
			c.paint = look
			if meets():
				c.glow = release_look().light
			add_child(c)
	return p


## The solid thing in front of his shins on the way he is drawn: {near, tall} in metres, or {}. A standing man's legs are planted by
## his own steps and meet no wall, so whoever draws him asks first.
func thing_ahead(f: Fighter, way: Vector3, look: float) -> Dictionary:
	var t: Dictionary = Tuning.value("lab.haul")
	var half := float(t.half_m)
	var at := f.torso.global_position
	var low := Vector3(at.x, f.ground_level + float(t.low_m), at.z)
	var space := get_world_3d().direct_space_state
	var near := INF
	var tall := 0.0
	for k in [-1.0, 0.0, 1.0]:
		var from: Vector3 = low + way.cross(UP) * half * k
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from - way * half, from + way * look, VoxelPart.LAYER_WORLD))
		if hit.is_empty() or absf((hit.normal as Vector3).y) > float(t.floor_y):
			continue
		near = minf(near, maxf(0.0, (hit.position - from as Vector3).dot(way)))
		var over: Vector3 = hit.position + way * float(t.lid_m)
		var lid := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(over.x, f.ground_level + float(t.sky_m), over.z), over, VoxelPart.LAYER_WORLD))
		if not lid.is_empty():
			tall = maxf(tall, lid.position.y - f.ground_level)
	return {} if near == INF else {"near": near, "tall": tall}


## PULL. Draws what an End holds along `way` with no lift and no teleport, never faster than `cap`. His feet follow the
## speed the impulse has already made (SchoolTether._pull's rule), so a hauled man slides; he is not carried. A foe who walks
## sets his heels against it. A friend goes along, whichever way he was walking.
func haul(end: RefCounted, way: Vector3, impulse: float, cap: float) -> void:
	if end.fighter != null:
		impulse *= home.room.yields(end.fighter) * end.fighter.plumb_response()
	if impulse <= 0.0 or way.length() < 0.05:
		return
	var dt := get_physics_process_delta_time()
	var d := way.normalized()
	if end.fighter == null:
		var body := end.host as RigidBody3D
		if body != null and not body.freeze:
			body.sleeping = false
			body.apply_central_impulse(d * minf(impulse, body.mass * maxf(0.0, cap - body.linear_velocity.dot(d))))
		return
	var f: Fighter = end.fighter
	if not friend(f) and f.on_ground:
		var it := thing_ahead(f, d, float((Tuning.value("lab.haul") as Dictionary).half_m) * 1.5)
		if not it.is_empty():
			return     # (he is pulled up against it, not through it)
	var along := f.torso.linear_velocity.dot(d)
	var dv := minf(impulse / maxf(0.1, Knockback.body_mass(f)), maxf(0.0, cap - along))
	if (f.last_move.is_zero_approx() or friend(f)) and f.on_ground and f.reel_t <= dt + 0.00001:
		var carried := clampf(along, 0.0, cap)
		f.reel_v = d * carried
		f.reel_s = dt
		f.reel_t = 2.0 * dt
		for foot: Variant in f.feet.values():
			if foot != null and not foot.swing:
				foot.anchor += d * (carried * dt)
	for part: VoxelPart in f.parts:
		if is_instance_valid(part) and not part.severed and not part.missing and not part.freeze:
			part.apply_central_impulse(d * dv * part.mass)


## Ask again at each delayed contact. Unowned wild creatures may
## have a default slot, so only a real summoner can confer allegiance.
func _allied_summon(f: Fighter) -> bool:
	if not is_instance_valid(f) or not f is Creature:
		return false
	var owner := int((f as Creature).memory.get("summoner", -1))
	return owner >= 0 and (not is_instance_valid(source) or owner == source.slot or SpellHits.teammate(owner, source))


func friend(f: Fighter) -> bool:
	return f == source or SpellHits.teammate(source.slot, f)


## A helping hand never strikes the friend it reaches: it is taken out of the air a step before the contact law would
## make a blow of it. Returns the hit a contact would have told, or {}.
func meet_friend(p: SolidPieces.Piece) -> Dictionary:
	if p == null or not p.in_flight():
		return {}
	var next := p.pos + p.vel * get_physics_process_delta_time() * 2.5
	for f: Fighter in Growth.bodies():
		if f == source or not friend(f) or not f.alive:
			continue
		for part: VoxelPart in f.parts:
			if not is_instance_valid(part) or part.severed or part.missing:
				continue
			var near := Geometry3D.get_closest_point_to_segment(part.global_position, p.pos, next)
			if near.distance_to(part.global_position) <= p.radius + part.half_ext.length() * 0.75:
				p.state = SolidPieces.GONE
				return {"first": true, "body": true, "fighter": f, "part": part, "at": near, "normal": -p.vel.normalized(), "collider": part, "dir": p.vel.normalized()}
	return {}
