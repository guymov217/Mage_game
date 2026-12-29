extends "res://scripts/duel/pairs/pair_forms.gd"
## Ice then Psychic. A skating rink, not a visual trigger.
## The ice decides where the effect exists, every physics tick.
const Mind := preload("res://scripts/duel/pairs/mind_motion.gd")
const Bank := preload("res://scripts/duel/pairs/icicle_bank.gd")
const Art := preload("res://scripts/duel/pairs/mirror_rink_art.gd")
var bank := Bank.new()
var tips := []
var echoes := {}
var ray := {}
var _used := {}
var _touching := {}
var _melted := {}
var _centres := {}
var _next := 0.0
var _reply := {}
var _radius := 0.0


func start() -> void:
	_radius = Tuning.f("combo.ice_psychic.radius_m")
	make_ice(float(cfg.sheet_s), float(cfg.flow_mps))
	ice.cap = int(cfg.max_cells)
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks":Art.ICE, "sparks":[Art.ROSE, Art.FROST], "light": Art.FROST, "n":15}


func _patch(at: Vector3, radius: float) -> void:
	if not at.is_finite() or radius <= 0.0 or ice.cells.size() >= ice.cap:
		return
	var centre := ground(at + UP * 0.12)
	if not centre.is_finite():
		return
	var key := Zone.key_of(centre)
	if _centres.has(key) or _melted.has(key):
		return
	if spec.form == "beam" and _centres.size() >= int(cfg.beam_sites):
		return
	_centres[key] = centre
	ice.pour(centre, radius)
	if not told.has("patch"):
		cue("ice_grow",centre)
	note("patch", centre)


func _tip(a: Vector3, b: Vector3, k := 1.0) -> void:
	tips.append({"a":a,"b":b,"size":k,"born":age})


func bolt() -> void:
	var p := throw_body("ice",budget * float(cfg.hit_k),_impact,Art.flight,ev.tip,ev.aim_dir,float(cfg.strike_mps))
	if p != null:
		p.mass_kg = float(cfg.shard_kg)
		p.hits = p.bounces + 1
		p.heat = -1.0
		p.kind = "stab"
		p.g = 0.0
		p.can_sever = false
	cue("shard_out",ev.tip)


func _impact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward",false):
		note("ward")
		return
	if hit.get("fighter") != null:
		_stab(hit.fighter,hit.part,hit.at,hit.dir,1.0,1.0)
	elif hit.get("normal",UP).y > 0.48:
		_patch(hit.at,_radius)
	else:
		note("stone",hit.at)
	shards(hit.at)


func _stab(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, _scale: float, k: float, _spur := false) -> void:
	if f == source or not home.can_hit(f) or DuelDodge.passing(f) or not is_instance_valid(p) or p.severed or p.missing:
		return
	var first := not struck.has(f.get_instance_id())
	var d := flat_aim() if way.is_zero_approx() else way.normalized()
	if (not first and spec.form != "beam") or warded(f,d,at,"ice"):
		return
	var h := blow(f,p,at,d,budget * float(cfg.hit_k) * k,"ice","stab")
	if h == null:
		return
	h.set_meta(&"mind_cast", cast_id)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	h.set_meta(&"wsz",0.56)
	KnockbackModel.set_push(h,float(cfg.drive_k))
	eats(h,float(cfg.pit_m) * (1.0 if first else 0.47))
	# Record cold on the edge, without giving the initial puncture
	# a second control effect through the generic freeze status.
	var cold_k := minf(1.0, sqrt(spec.power)) * float(cfg.cold_k) * k
	if is_instance_valid(Matter.current):
		Matter.current.add_part(p,"cold",cold_k)
	if not f is Creature:
		ClothLayer.frost(f,p,h.point,cold_k)
	if not first:
		return
	var dir := d.slide(UP).normalized()
	if dir.is_zero_approx():
		dir = flat_aim()
	var speed := float(cfg.push_mps) * clampf(sqrt(spec.power),0.76,1.0) / maxf(0.1,Tuning.f("knockback.gain_hit"))
	if spec.form == "bolt":
		var near_foot := p.global_position if f is Creature else f.torso.global_position
		var spot := ground(near_foot + dir * 0.28)
		if spot.is_finite() and sees(near_foot,spot + UP * 0.13):
			_patch(spot,_radius)
	pay_off(f,dir,speed,Art.dust(),"ice")
	cue("impact_ice_body",h.point)
	note("stab",p)


func burst() -> void:
	var from := ev.tip
	var spread := deg_to_rad(float(cfg.fan_deg))
	var target := ground(ev.lock_point)
	var range_m := clampf((target - feet_point()).slide(UP).length(),1.21,float(cfg.burst_m) - 0.3) if target.is_finite() else float(cfg.burst_m) * 0.71
	for j: int in [-1,0,1]:
		var way := flat_aim().rotated(UP,spread * 0.83 * j)
		var p := ground(feet_point() + way * (range_m - float(cfg.split_m) * absf(j) * 0.37))
		if p.is_finite() and sees(from,p+UP*0.09):
			_patch(p,_radius * float(cfg.chip_k))
			_tip(from,p+UP*0.15)
	for who: Array in near(from,float(cfg.burst_m)):
		var p: VoxelPart = who[2]
		var d := from.direction_to(p.global_position)
		if flat_aim().angle_to(d.slide(UP)) <= spread:
			_stab(who[0],p,p.global_position,d,1.0,1.0)


func beam() -> void:
	super()
	cue("ice_grow",ev.tip)


func _trace(dt: float) -> void:
	ray = stream(dt)
	if ray.is_empty() or age < _next:
		return
	_next = age + float(cfg.beat_s)
	var h: Dictionary = ray.hit
	if h.get("fighter") != null:
		_stab(h.fighter,h.part,ray.to,ray.dir,1.0,float(cfg.beam_k)/float(cfg.hit_k))
		if blocked.has(h.fighter.get_instance_id()):
			return
	var a: Vector3 = ray.from
	var b: Vector3 = ray.to
	var n := clampi(ceili(a.distance_to(b)/float(cfg.beam_wide_m)),1,int(cfg.beam_sites))
	for i in n:
		var p := b.lerp(a,float(i)/n)
		if sees(a,p.lerp(a,0.03)):
			_patch(p,float(cfg.beam_wide_m))


func scale_at(m: float) -> float:
	return lerpf(0.74,2.0,clampf(m/float(cfg.grow_range_m),0.0,1.0))


func wall() -> void:
	var centre := spot_ahead()
	if not centre.is_finite():
		return
	var n := flat_aim()
	for foot: Vector3 in row(int(cfg.wall_n),spec.radius_m):
		if sees(centre+UP*0.12,foot+UP*0.12):
			for sign_: int in [-1,1]:
				var edge := foot + n * sign_ * 0.43
				if sees(foot + UP * 0.19,edge + UP * 0.19):
					_patch(edge,_radius*0.56)
	bank.line(self)


func raise() -> void:
	var centre := spot_ahead()
	if not centre.is_finite():
		return
	for j in 5:
		var edge := centre + flat_aim().rotated(UP, TAU * j/5.0) * 0.72
		if sees(centre + UP * 0.23,edge + UP * 0.23):
			_patch(edge,_radius * 0.94)
	bank.spire(self)


func nova() -> void:
	var from := feet_point() + UP * 0.38
	for p: Vector3 in ring(12,float(cfg.nova_m) * 0.718):
		_patch(p,_radius * 0.66)
		_tip(from,p+UP*0.24)
	for who: Array in near(from,float(cfg.nova_m)):
		var p: VoxelPart = who[2]
		_stab(who[0],p,p.global_position,from.direction_to(p.global_position),1.0,1.0)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at,float(cfg.rune_m))
		cue("rune_carve",at)


func _etch() -> void:
	var f := sprung(true)
	if f == null:
		return
	var p := leg(f)
	var at: Vector3 = trap.at + UP * 0.16
	if p != null and sees(at,p.global_position):
		_stab(f,p,p.global_position,(flat_aim()+UP*0.3).normalized(),1.0,1.0)
		_patch(trap.at,_radius)
		_tip(at,p.global_position + UP * 0.08)
	trap.clear()


func imbue() -> void:
	ice.life = float(cfg.coat_tail_s)
	set_coat(_shed)
	cue("ice_grow",feet_point())


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if coat <= 0.0 or not is_instance_valid(p):
		return
	coat = 0.0
	note("shed",p)
	if h.school != "fire":
		_reply = coat_hit(h, p.global_position)


func _coat() -> void:
	var centre := feet_point()
	if age >= _next:
		_next = age + float(cfg.slide_s)
		_centres.clear()
		_patch(centre,float(cfg.coat_m))
	for w: Wizard in court.wizards:
		if is_instance_valid(w) and (source.grabbed_by == w or source.grabbed_by == w.f):
			_reply = {"slot":w.f.slot,"at":centre + UP * 0.18}
			coat = 0.0
			note("shed",w.f)
			return
	for g: Node in get_tree().get_nodes_in_group(&"pair_grips"):
		if g is Grip and not g.done and g.f == source and is_instance_valid(g.pair) and is_instance_valid(g.pair.source):
			_reply = {"slot":g.pair.source.slot,"at":centre + UP * 0.18}
			coat = 0.0
			note("shed",g.pair.source)
			return


func _answer() -> void:
	var at: Vector3 = _reply.at
	for f: Fighter in others():
		if coat_from(f, _reply) and flat_gap(f,at) < float(cfg.coat_m):
			var p := leg(f)
			if p != null and sees(at,p.global_position):
				_stab(f,p,p.global_position,at.direction_to(p.global_position),1.0,1.0)
				_tip(at,p.global_position)
			break
	_reply.clear()


func _chime(at: Vector3) -> AudioStreamPlayer3D:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(VfxDirector.current):
		return null
	var bank_: SoundCues = VfxDirector.current.cues
	if not is_instance_valid(bank_) or bank_.muted or not SoundBank.enabled or OS.get_environment("ORDAN_SOUND") == "0":
		return null
	var record: Dictionary = bank_.cues.get("charge_hum_rise",{})
	if record.is_empty():
		return null
	var path := bank_._take_path(record, 1)
	if path.is_empty():
		return null
	var stream_ := bank_._one_shot(path)
	if stream_ == null:
		return null
	var bell := AudioStreamPlayer3D.new()
	bell.stream = stream_
	bell.unit_size = 5.0
	bell.bus = &"SFX"
	SoundBank.spatial_level(bell, float(record.db) - 5.0)
	bell.pitch_scale = 1.54
	add_child(bell)
	bell.global_position = at
	bell.set_meta(&"ord_bell_db",bell.volume_db)
	preload("res://scripts/duel/pairs/acoustic_lens.gd").once(bell)
	bell.play()
	return bell


func _hush(id: int) -> void:
	if not echoes.has(id):
		return
	var bell: AudioStreamPlayer3D = echoes[id].bell
	if is_instance_valid(bell):
		bell.stop()
		bell.queue_free()
	echoes.erase(id)


func _let_go(f: Fighter, why: String) -> void:
	if Mind.owns(self,f):
		Mind.clear_cast(self,f)
		note(why,f)
	if is_instance_valid(f):
		_hush(f.get_instance_id())


static func _off_floor(f: Fighter) -> bool:
	return f.in_air() or (not f is Creature and f.jump_t > 0.0 and not f.on_ground)


func _skaters() -> void:
	for id: int in echoes.keys():
		var f: Fighter = echoes[id].f if is_instance_valid(echoes[id].f) else null
		if f == null:
			_hush(id)
		elif not Mind.owns(self,f) or not home.can_hit(f) or _off_floor(f) or ice.under(f).is_empty():
			_let_go(f,"clear")
		elif is_instance_valid(echoes[id].bell):
			var bell: AudioStreamPlayer3D = echoes[id].bell
			bell.global_position = f.torso.global_position
			preload("res://scripts/duel/pairs/acoustic_lens.gd").route(bell, bell.global_position, float(bell.get_meta(&"ord_bell_db",bell.volume_db)))
			bell.pitch_scale = 1.54 + 0.069 * sin((age - float(echoes[id].born)) * 21.0)
	# A shard can glance off a moving boot for a single tick as the
	# sheet grows. Let the ice take hold over one tile of travel before
	# spending the only reversal. A hop or a gap breaks that contact.
	var touching := {}
	for f: Fighter in others():
		var id := f.get_instance_id()
		if _used.has(id) or blocked.has(id) or _off_floor(f) or DuelDodge.passing(f):
			continue
		var soles := ice.under(f)
		if soles.is_empty():
			continue
		var entered := float(_touching.get(id, age))
		if (age - entered) * ice.mps < Zone.CELL:
			touching[id] = entered
			continue
		_used[id] = true
		if Mind.invert(self, f, Mind.span(self)):
			echoes[id] = {"f":f,"born":age,"bell":_chime(ice.place(soles[0]))}
			note("skating",f)
		else:
			note("resisted",f)
	_touching = touching


func step(dt: float) -> void:
	super(dt)
	if not retired:
		_skaters()


func work(dt: float) -> void:
	tips = tips.filter(func(e): return age - float(e.born) < float(cfg.echo_s))
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.ward_hit and not told.has("ward"):
			note("ward")
	if not bank.panels.is_empty():
		bank.step(self,dt)
	if not trap.is_empty():
		_etch()
	if coat > 0.0 and is_instance_valid(source):
		_coat()
	if not _reply.is_empty():
		_answer()
	_trace(dt)


func shards(at: Vector3) -> void:
	splash(at, UP, 11, 2.7, 0.073, Art.ICE, 0.38, 0.95)


func _light(a: Vector3, b: Vector3, r: float, skin: Fighter) -> void:
	for e: Dictionary in echoes.values():
		if not is_instance_valid(e.f) or not is_instance_valid(e.f.torso):
			continue
		var f: Fighter = e.f
		var eye := f.head.global_position if is_instance_valid(f.head) else f.torso.global_position
		var spot := Geometry3D.get_closest_point_to_segment(eye,a,b) if a.distance_to(b) > 0.001 else b
		if skin == f or (eye.distance_to(spot) <= r + 0.13 and sees(eye,spot)):
			_let_go(f,"clarity")


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "light":
		_light(at,at,r,null)


func lit_segment(a: Vector3, b: Vector3, r: float, skin: Fighter = null) -> void:
	_light(a,b,r,skin)


func flame(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) < r + p.radius and sees(at,p.pos):
			p.state = SolidPieces.GONE
			cue("steam_hiss",p.pos)
			note("melted_shot",p.pos)
	bank.melt(self,at,r)
	if not trap.is_empty() and at.distance_to(trap.at) < r:
		trap.clear()
		note("melted",at)
	var radius := r + 0.33
	for key: Vector2i in ice.around(at,radius):
		if sees(at + UP*0.11,ice.place(key)+UP*0.11):
			_melted[key] = true
			ice.cells.erase(key)
			note("melted",at)
	for pour: Dictionary in ice.pours:
		pour.todo = pour.todo.filter(func(x): return (Vector3((x[1].x+0.5)*Zone.CELL,at.y,(x[1].y+0.5)*Zone.CELL) - at).length() > radius)
	for id: int in echoes.keys():
		var f: Fighter = echoes[id].f if is_instance_valid(echoes[id].f) else null
		if f != null and ice.under(f).is_empty():
			_let_go(f,"clear")


func ice_points() -> Array:
	return bank.panels.map(func(q): return q.at + UP * q.size.y * 0.41)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at,at,float(trap.r)):
		return trap.at
	return ice.near(at,0.73)


func busy() -> bool:
	return not bank.panels.is_empty() or not tips.is_empty() or not echoes.is_empty() or not _reply.is_empty() or Mind.busy(self)


func retire() -> void:
	super()
	for f: Fighter in others():
		Mind.clear_cast(self,f)
	for id: int in echoes.keys():
		_hush(id)
	ice.let_go()
	ice.pours.clear()
	bank.clear()
	trap.clear()
	ray.clear()
	_reply.clear()
	held = -1.0
	coat = 0.0
	for p: SolidPieces.Piece in thrown:
		p.state = SolidPieces.GONE


func paint(out: Array) -> void:
	Art.paint(self,out)
