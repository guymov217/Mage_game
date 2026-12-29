extends RefCounted
## The shared kit of the small_b bestiary group (Mana Leech, Lantern Eater, Glyph Moth, Wandering Echo, Alchemy Toad, Living Bell;
## docs/bestiary/<id>.md on docs/bestiary/FRAMEWORK.md). Nothing here forks the framework: it reads each creature's design file
## (CreatureDef) and turns its pieces into the framework's:
##   wire()        a.def (a per-creature copy), CreatureMoves at the tier's telegraphs, BeastAnimator, the brain; the director
##                 routes the trial's cast and hit to the brain (CreatureDirector._ai)
##   pose tracks   attacks.<id>.anim {anticipation, active, recovery: [{t, j: {channel: rad}, root: [x, y, z]}], hold [h0, h1],
##                 tier_key}: poses registered in the animator, the HOLD stretched by the tier's telegraph (every key after h0 moves
##                 by the difference; the strike, the contact and the physics never change speed), played on CreatureMoves' phases
##   wizard ops    the wand, the stroke, mana, the Ward, blows and blasts on him through HitQueue (the game's own path)
##   fx            telegraph marks and streams for the 12 m read (skipped headless)
## Deterministic: every choice from a seeded RNG (hash of cid, serial and the tick), never randf().

const Animator := preload("res://scripts/creatures/bestiary/beast_animator_b.gd")


# ------------------------------------------------------------------------------------------------ data

static func dig(d: Variant, path: String, fallback: Variant = null) -> Variant:
	var cur: Variant = d
	for k in path.split("."):
		if cur is Dictionary and (cur as Dictionary).has(k):
			cur = (cur as Dictionary)[k]
		else:
			return fallback
	return cur


static func num(v: Variant, fallback := 0.0) -> float:
	if v is float or v is int:
		return float(v)
	if v is Array and not (v as Array).is_empty() and ((v as Array)[0] is float or (v as Array)[0] is int):
		return float((v as Array)[0])
	return fallback


## The design file's number at `path` (raw, unwrapped by CreatureDef).
static func f(a: Creature, path: String, fallback := 0.0) -> float:
	return num(dig(a.def.get("raw", {}), path, fallback), fallback)


## Its difficulty tier's own value (ai.difficulty.<tier>.<key>), else `fallback`.
static func tv(a: Creature, key: String, fallback: Variant = 0.0) -> Variant:
	var tier := String(a.memory.get("difficulty", "normal"))
	var row: Variant = dig(a.def.get("raw", {}), "ai.difficulty." + tier)
	if not row is Dictionary:
		row = dig(a.def.get("raw", {}), "ai.difficulty.normal", {})
	var v: Variant = (row as Dictionary).get(key, fallback)
	return v if v != null else fallback


static func rng(a: Creature, salt := 0) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([a.cid, a.serial, salt, int(round(a.age * 120.0))])
	return r


# ------------------------------------------------------------------------------------------------ wiring

## Gives `a` its design file, its moves at the tier's telegraphs, the track animator and `brain`.
static func wire(a: Creature, brain_script: Script, difficulty: String, chmap: Dictionary = {}) -> CreatureBrain:
	var tier := difficulty if difficulty in CreatureDef.TIERS else "normal"
	a.memory.difficulty = tier
	a.def = CreatureDef.load_def(a.cid).duplicate(true)
	a.moves = CreatureMoves.new(a, a.def, tier)
	a.anim = Animator.new(a, a.def)
	_tracks(a, chmap)
	a.reactor()
	var b: CreatureBrain = brain_script.new(a, a.def, tier)
	a.brain = b
	a.moves.phase.connect(func(id: String, ph: String): _on_phase(a, id, ph))
	return b


## Every attack's pose track, its hold stretched to the tier's telegraph; the move's telegraph set to it.
static func _tracks(a: Creature, chmap: Dictionary) -> void:
	var attacks: Dictionary = dig(a.def.raw, "attacks", {})
	var out := {}
	for id: String in attacks:
		var anim: Variant = (attacks[id] as Dictionary).get("anim")
		if not anim is Dictionary or not (anim as Dictionary).has("anticipation"):
			continue
		var tr := stretch(anim, tell_for(a, id))
		var named := {}
		for ph: String in ["anticipation", "active", "recovery"]:
			var keys := []
			var i := 0
			for k: Dictionary in tr.get(ph, []):
				var pose := {}
				var j: Dictionary = k.get("j", {})
				for ch: String in j:
					var to := String(chmap.get(ch, ch if ch.contains(".") else ch + ".h"))
					if to != "":
						pose[to] = float(pose.get(to, 0.0)) + float(j[ch])
				var name := "%s@%s%d" % [id, ph.substr(0, 3), i]
				a.anim.poses[name] = pose
				var root: Variant = k.get("root")
				var off := Vector3(num((root as Array)[0]), num((root as Array)[1]), num((root as Array)[2])) if root is Array and (root as Array).size() >= 3 else Vector3.INF
				keys.append([float(k.t), name, off])
				i += 1
			named[ph] = keys
		named.T = float(tr.T)
		out[id] = named
		if a.moves.list.has(id):
			a.moves.list[id].telegraph_s = float(tr.T)
	a.memory.tracks = out


## The tier's tell for move `id`: its track's tier_key in ai.difficulty (gulp_telegraph_s, redraw_s, spit_telegraph_s...), else the
## move's own telegraph_s.
static func tell_for(a: Creature, id: String) -> float:
	var anim: Dictionary = dig(a.def.raw, "attacks.%s.anim" % id, {})
	var base := num(dig(a.def.raw, "attacks.%s.telegraph_s" % id), 0.5)
	var key: Variant = anim.get("tier_key")
	if key is String and key != "":
		return maxf(0.3, num(tv(a, key, base), base))
	return maxf(0.3, base)


## A pose track with its hold stretched to the tell `T` (docs/bestiary/*.md "Attack pose tracks"): anticipation keys after the hold's
## start move by T - T0 (T0: its last key), active and recovery keys are relative to the tell's end and never change.
static func stretch(anim: Dictionary, T: float) -> Dictionary:
	var ant: Array = anim.get("anticipation", [])
	var T0 := float((ant.back() as Dictionary).t) if not ant.is_empty() else T
	var hold: Array = anim.get("hold", [T0, T0]) if anim.get("hold") is Array else [T0, T0]
	var h0 := float(hold[0])
	var dt := T - T0
	var out := {"T": T, "hold": [h0, float(hold[1]) + dt], "active": anim.get("active", []), "recovery": anim.get("recovery", [])}
	var keys := []
	for k: Dictionary in ant:
		var kk := k.duplicate()
		var t := float(k.t)
		kk.t = t if t <= h0 + 0.0001 else maxf(h0, t + dt)
		keys.append(kk)
	out.anticipation = keys
	return out


static func _on_phase(a: Creature, id: String, ph: String) -> void:
	var tr: Dictionary = (a.memory.get("tracks", {}) as Dictionary).get(id, {})
	if tr.is_empty() or not (a.anim is Animator):
		return
	match ph:
		"tell":
			(a.anim as Animator).track(tr.anticipation, float(tr.T))
		"active":
			var act: Array = tr.active
			(a.anim as Animator).track(act, maxf(float(a.moves.list[id].active_s), float((act.back() as Array)[0]) if not act.is_empty() else 0.1))
		"recover":
			var rec: Array = tr.recovery
			(a.anim as Animator).track(rec, maxf(float(a.moves.list[id].recover_s), float((rec.back() as Array)[0]) if not rec.is_empty() else 0.1))
		"interrupted":
			(a.anim as Animator).track([], 0.0)


# ------------------------------------------------------------------------------------------------ the wizard

static func director_of(a: Creature) -> Variant:
	return a.director if a.director != null and is_instance_valid(a.director) else null


## In the late Master pairs, a player gets one warning at a time.
## Reserve the floor until a physical wave has passed or a pull ends.
static func paired_busy(a: Creature) -> bool:
	var challenge = a.director.challenge
	if challenge!=null and (challenge.lane_due() or challenge.phase=="fade"):
		return true
	for other: Creature in a.director.active:
		if other==a or other.cid!=a.cid:
			continue
		if other.telegraph>0.0 or other.age<float(other.memory.get("chain_until",0.0)) \
				or (other.moves.busy() and other.moves.active()):
			return true
	return false


static func wiz(a: Creature) -> Fighter:
	var d = director_of(a)
	return d.wizard.f if d != null and d.wizard != null else null


static func drawing(a: Creature) -> bool:
	var d = director_of(a)
	return d != null and d.drawing()


static func stroke_age(a: Creature) -> float:
	var d = director_of(a)
	return d.yard.caster.stroke_time() if d != null and d.drawing() else 0.0


## The stroke ends here as if released (a moth's bite): the recognizer judges what was drawn so far.
static func release_stroke(a: Creature) -> void:
	var d = director_of(a)
	if d != null and d.drawing():
		d.yard.caster.release()


## The stroke is erased (a bell's ring): no spell, the focus spent is lost.
static func erase_stroke(a: Creature) -> void:
	var d = director_of(a)
	if d != null and d.drawing():
		d.yard.caster.cancel("creature")


static func warded(a: Creature) -> bool:
	var d = director_of(a)
	return d != null and d.warded()


static func wand_side(a: Creature) -> String:
	var d = director_of(a)
	return d.wizard.wand_side() if d != null else "R"


static func tip(a: Creature) -> Vector3:
	var d = director_of(a)
	return d.hand() if d != null else a.pos()


## A charged orb waiting at the wand tip (draw-then-aim): {school, charge, pos} or {} when none. The hold is not on this branch
## (task: draw-then-aim); the director may carry one as meta "held_orb" (its executor or a test), so the moves are wired to it.
static func held_orb(a: Creature) -> Dictionary:
	var d = director_of(a)
	if d == null:
		return {}
	var orb: Variant = d.get_meta("held_orb", {})
	return orb if orb is Dictionary else {}


static func drop_orb(a: Creature) -> Dictionary:
	var d = director_of(a)
	var orb := held_orb(a)
	if d != null and not orb.is_empty():
		d.set_meta("held_orb", {})
	return orb


## A point blow of `J` N s on `part` of the wizard, through HitQueue (pushed by Knockback, voxels where it landed, clothes first).
static func blow(a: Creature, part: VoxelPart, J: float, kind: String, at: Vector3, dir: Vector3, school := "beasts", can_sever := false) -> void:
	if not is_instance_valid(part) or not is_instance_valid(part.fighter) or part.severed or part.missing:
		return
	var ev := HitEvent.new()
	ev.set_meta(&"attacking_creature", a.get_instance_id())
	ev.school = school
	ev.kind = kind if kind in ["cut", "stab", "blunt", "burn", "push"] else "blunt"
	var way := dir.normalized() if dir.length() > 0.001 else Vector3.FORWARD
	ev.point = CreatureMoves.surface_point(part, at, way)
	ev.part = String(part.part_name)
	ev.normal = -way
	ev.velocity = way * 6.0
	ev.mass_kg = J / 6.0
	ev.can_sever = can_sever
	ev.time = a.age
	if HitQueue.current != null and is_instance_valid(HitQueue.current):
		HitQueue.current.push(ev, part.fighter, part, J)
	else:
		SpellHits.apply(ev, part.fighter, part, J)


## A blast of `J` N s and radius `r` centred at `at` on fighter `f` (Knockback.on_blast throws him away from the centre, every part it
## reaches takes its share of voxels).
static func blast(a: Creature, f: Fighter, at: Vector3, J: float, r: float, kind := "blunt", school := "beasts") -> void:
	if f == null or not is_instance_valid(f) or not f.alive:
		return
	var ev := HitEvent.new()
	ev.set_meta(&"attacking_creature", a.get_instance_id())
	ev.school = school
	ev.kind = kind if kind in ["cut", "stab", "blunt", "burn", "push"] else "blunt"
	ev.point = at
	ev.radius_m = r
	var way := f.torso.global_position - at
	way = way.normalized() if way.length() > 0.01 else Vector3.UP
	ev.normal = -way
	ev.velocity = way * 10.0
	ev.mass_kg = J / 10.0
	ev.time = a.age
	if HitQueue.current != null and is_instance_valid(HitQueue.current):
		HitQueue.current.push_area(ev, f)
	else:
		Knockback.on_blast(ev, f)


## J of a heavy body's blow by the shared effective-mass rule (docs/bestiary conventions): (1 + e) mu v, mu = M m / (M + m).
static func effective_J(M: float, v: float, e: float, m := 59.3) -> float:
	return (1.0 + e) * (M * m / (M + m)) * v


# ------------------------------------------------------------------------------------------------ fx (the 12 m read)

static func _fx_parent(a: Creature) -> Node3D:
	var d = director_of(a)
	if d == null or d.yard == null or d.yard.headless:
		return null
	return d as Node3D


static func _mat(color: Color, glow := 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = glow
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _fade(n: Node3D, life: float, grow := 1.0) -> void:
	var tw := n.create_tween()
	tw.set_parallel(true)
	if grow != 1.0:
		tw.tween_property(n, "scale", n.scale * grow, life)
	var mi := n as MeshInstance3D
	if mi != null and mi.material_override is StandardMaterial3D:
		var m := mi.material_override as StandardMaterial3D
		var c := m.albedo_color
		c.a = 0.0
		tw.tween_property(m, "albedo_color", c, life)
	tw.chain().tween_callback(n.queue_free)


## A floor mark (a ring of `r` m, or a filled disc) at `at`, fading over `life` s: the telegraph's world cue in the victim's view.
static func mark(a: Creature, at: Vector3, color: Color, r: float, life: float, ring := true, grow := 1.0) -> Node3D:
	var p := _fx_parent(a)
	if p == null:
		return null
	var mi := MeshInstance3D.new()
	if ring:
		var tm := TorusMesh.new()
		tm.inner_radius = maxf(0.01, r - maxf(0.03, r * 0.08))
		tm.outer_radius = r
		tm.rings = 48
		mi.mesh = tm
	else:
		var cm := CylinderMesh.new()
		cm.top_radius = r
		cm.bottom_radius = r
		cm.height = 0.01
		mi.mesh = cm
	mi.material_override = _mat(color)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(mi)
	mi.global_position = at + Vector3.UP * 0.02
	_fade(mi, life, grow)
	return mi


## A thin glowing line from `p0` to `p1` (a drain stream, a tongue, a lash), fading over `life` s.
static func streak(a: Creature, p0: Vector3, p1: Vector3, color: Color, width: float, life: float) -> Node3D:
	var p := _fx_parent(a)
	if p == null or p0.distance_to(p1) < 0.01:
		return null
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width, width, p0.distance_to(p1))
	mi.mesh = bm
	mi.material_override = _mat(color, 3.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(mi)
	mi.global_position = p0.lerp(p1, 0.5)
	mi.look_at(p1, Vector3.UP if absf(p0.direction_to(p1).y) < 0.98 else Vector3.RIGHT)
	_fade(mi, life)
	return mi


## A small glowing mote (a drip, a flake, a spark) that falls or drifts with `v` for `life` s.
static func mote(a: Creature, at: Vector3, color: Color, size: float, v: Vector3, life: float) -> Node3D:
	var p := _fx_parent(a)
	if p == null:
		return null
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * size
	mi.mesh = bm
	mi.material_override = _mat(color, 2.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(mi)
	mi.global_position = at
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "global_position", at + v * life, life)
	var m := mi.material_override as StandardMaterial3D
	var c := m.albedo_color
	c.a = 0.0
	tw.tween_property(m, "albedo_color", c, life)
	tw.chain().tween_callback(mi.queue_free)
	return mi


## A persistent glowing node owned by the creature (accents that live with it: sacs, hour marks, the throat dot): made once by
## key, then its colour and visibility are set each step.
static func glow_node(a: Creature, key: String, parent: Node3D, size: Vector3, color: Color, offset := Vector3.ZERO, sphere := false) -> MeshInstance3D:
	var nodes: Dictionary = a.memory.get("_glow", {})
	var n: Variant = nodes.get(key)
	if n is MeshInstance3D and is_instance_valid(n):
		return n
	if parent == null or not is_instance_valid(parent) or _fx_parent(a) == null:
		return null
	var mi := MeshInstance3D.new()
	if sphere:
		var sm := SphereMesh.new()
		sm.radius = size.x
		sm.height = size.x * 2.0
		sm.radial_segments = 12
		sm.rings = 6
		mi.mesh = sm
	else:
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
	mi.material_override = _mat(color, 2.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.position = offset
	nodes[key] = mi
	a.memory._glow = nodes
	return mi


static func set_glow(n: MeshInstance3D, color: Color, energy: float, on := true) -> void:
	if n == null or not is_instance_valid(n):
		return
	n.visible = on
	var m := n.material_override as StandardMaterial3D
	if m != null:
		m.albedo_color = color
		m.emission = color
		m.emission_energy_multiplier = energy


## The mesh drawing a model section (CreatureVisual._parts by name), or null.
static func part_mesh(a: Creature, section: String) -> MeshInstance3D:
	if a.visual == null or not is_instance_valid(a.visual):
		return null
	var i: int = a.visual._names.find(section)
	return a.visual._parts[i] if i >= 0 else null


## The trial's cue (TrialAudio): `<cid>_<key>` with its fallback.
static func cue(a: Creature, key: String) -> void:
	var d = director_of(a)
	if d != null:
		d.cue(a, key)
	var heard: Array = a.memory.get("cues", [])
	heard.append(key)
	if heard.size() > 32:
		heard.pop_front()
	a.memory.cues = heard


# ------------------------------------------------------------------------------------------------ spells a creature gives back

## A copy of a cast (an echo's re-cast): the same SpellSpec fields (school, form, size, mix, charge), power x `power_k`.
static func copy_cast(ev: CastEvent, power_k: float) -> CastEvent:
	if ev == null or ev.spec == null:
		return null
	var s := SpellSpec.new()
	for p: Dictionary in ev.spec.get_property_list():
		if int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var v: Variant = ev.spec.get(p.name)
			s.set(p.name, v.duplicate() if v is Array or v is Dictionary else v)
	s.power = ev.spec.power * power_k
	var out := CastEvent.new()
	out.spec = s
	out.caster = ev.caster
	out.result = ev.result
	out.stroke = ev.stroke
	out.lock_point = ev.lock_point
	out.lock_normal = ev.lock_normal
	out.tip = ev.tip
	out.aim_dir = ev.aim_dir
	out.time = ev.time
	return out


## The drawn glyph of `st` as up to `n` points in a plane facing `facing` round `center`, `size` m across (screen y up): the line an
## echo re-draws for the 12 m read.
static func glyph_points(st: Stroke, center: Vector3, facing: Vector3, size: float, n := 32) -> PackedVector3Array:
	var out := PackedVector3Array()
	if st == null or st.points.size() < 2:
		return out
	var lo := st.points[0]
	var hi := st.points[0]
	for p in st.points:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	var span := maxf(maxf(hi.x - lo.x, hi.y - lo.y), 1.0)
	var mid := (lo + hi) * 0.5
	var f := Vector3(facing.x, 0.0, facing.z).normalized() if Vector3(facing.x, 0.0, facing.z).length() > 0.01 else Vector3.FORWARD
	var right := Vector3.UP.cross(f).normalized()
	var step := maxf(1.0, float(st.points.size() - 1) / float(n - 1))
	var i := 0.0
	while int(i) < st.points.size():
		var q := (st.points[int(i)] - mid) / span
		out.append(center + right * q.x * size - Vector3.UP * q.y * size)
		i += step
	return out


## The far end of attack `id`'s range_m [lo, hi] in its design file (m).
static func reach(a: Creature, id: String, fallback := 2.0) -> float:
	var r: Variant = dig(a.def.get("raw", {}), "attacks.%s.range_m" % id)
	return num((r as Array)[1], fallback) if r is Array and (r as Array).size() >= 2 else num(r, fallback)
