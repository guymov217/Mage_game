extends CreatureBrain
## The Wandering Echo (docs/bestiary/wandering_echo.md, data/creatures/bestiary/wandering_echo.json) on the shared framework: a 3 kg
## floating ribbon of trace-glass that hears a release and casts it back. Spells are physical first (a stone bolt chips it and throws
## it, dv = 2 J / 3; Knockback, HitChips, CreatureReact); then its rules:
##   A1 echo   a release by a wizard within 10 m (not on cooldown; never sound, time, an Echo-channel cast, a summon or another
##             echo's copy): listen (delay_s - redraw_s), then the re-draw (the tier's redraw_s: the heard glyph drawn again inside
##             its spiral in the school's colour, the pose track's hold stretched), then the copy: the same CastEvent (school, form,
##             size, mix, charge) at power x power_k, from the echo at its caster; a Rune copy goes to the spot the caster stood on
##             when the re-draw began (shown on the floor through it)
##   A2 lash   unravel_lash: a wizard within 2 m and the curl intact: a glass edge of 0.5 kg x 8 m/s (4 N s, a cut that stings)
##   A3        resonance: the spell that strikes it acts on it first (chips, push), then the copy comes back at full power (x1.0)
##   counters  a deliberate cancel within 7 m unravels it (dead); sound silences 6 s (a sound Nova shatters it); arcane silences 3 s
##             and loses the copy; time erases the pending copy; ice freezes it 4 s; shadow blinds it 4 s; fire delays the next echo
##             0.5 s; lightning comes back at the minimum 0.3 s tell; gravity drops its copies to floor height 4 s
##   wear      the arc (root: arc, undertow, spell_line) at 60% lost: shattered
##   AI        drift: orbit at 3.8 m, 1.62 m high, a 0.36 m bob, gravity off (it floats) -> listen -> echo -> cooldown

const Kit := preload("res://scripts/creatures/bestiary/beast_kit_b.gd")
const NEVER := ["sound", "time"]
const CORE := Color("cfe6ff")

var pending: CastEvent = null     # the heard cast
var pending_k := 0.8
var listen_left := -1.0
var rune_spot := Vector3.INF
var master := false
var in_hall := false
var falling := false
var rise_until := -1.0
var aim_spot := Vector3.INF
var drawn := 0                    # re-drawn glyph segments shown so far
var glyph := PackedVector3Array()
var last_cancel: Dictionary = {}
var orbit := 0.0


static func wire(a: Creature, difficulty := "trials") -> CreatureBrain:
	var b := Kit.wire(a, load("res://scripts/creatures/bestiary/wandering_echo.gd"), difficulty, {})
	a.memory.state = "drift"
	a.memory.echoes = []
	var mv: Dictionary = a.moves.list
	if mv.has("unravel_lash"):
		mv.unravel_lash.hit.J_Ns = float(mv.unravel_lash.hit.mass_kg) * float(mv.unravel_lash.hit.speed_mps)
	a.moves.list.erase("resonance")   # (resonance is the echo at x1.0: the same move, its power raised by the hit)
	a.moves.volume = func(c: Creature, m: Dictionary): return (c.brain as CreatureBrain).call("volume", m)
	a.moves.phase.connect(func(id: String, ph: String): (a.brain as CreatureBrain).call("on_phase", id, ph))
	var d = Kit.director_of(a)
	if d != null and d.caster != null:
		(b as Object).set("last_cancel", d.caster.last_cancel)
	return b


func _init(owner: Creature, def: Dictionary, difficulty_ := "normal") -> void:
	super(owner, def, difficulty_)
	master = owner.director is CreatureDirector and owner.director.activity=="expert" and owner.director.yard.name=="MirrorHall" \
			and owner.director.room==CreatureDirector.index_of("wandering_echo")
	in_hall = owner.director is CreatureDirector and owner.director.activity=="" and owner.director.yard.name=="MirrorHall" \
			and owner.director.room==CreatureDirector.index_of("wandering_echo")
	speed = Kit.f(owner, "locomotion.drift.speed_mps", 1.2)
	orbit = float(owner.serial) * PI


func _silenced() -> bool:
	return c.age < float(c.memory.get("silenced_until", -1.0)) or c.age < float(c.memory.get("frozen_until", -1.0)) \
		or c.age < float(c.memory.get("blind_until", -1.0))


## Each release gets at most one answer. While one ribbon listens or
## strikes, its partner keeps moving and can still be silenced or broken.
func _partner_busy() -> bool:
	for o: Creature in c.director.active:
		if o==c or o.cid!=c.cid:
			continue
		if o.brain.get("pending")!=null or (o.moves.busy() and o.moves.cur.phase!="recover") \
				or o.age<float(o.memory.get("chain_until",0.0)):
			return true
	return false


# ------------------------------------------------------------------------------------------------ the trial's spells

## A release heard: the CastEvent is the director's last_cast (set just before this call).
func cast(_a: Creature, school: String, _form: String, _power: float, _aim: Vector3, payload: String) -> void:
	if not c.alive or school in NEVER or payload in NEVER:
		return
	var d = Kit.director_of(c)
	if d == null or d.last_cast == null:
		return
	var ev: CastEvent = d.last_cast
	if ev.results.size() > 1 or ev.spec.form == "summon":
		return   # (an Echo-channel cast or a summon: no loops)
	var w := Kit.wiz(c)
	if w == null or w.torso.global_position.distance_to(c.pos()) > Kit.reach(c, "echo", 10.0):
		return
	if _silenced() or pending != null or c.moves.busy() or not c.moves.ready("echo") or (master and _partner_busy()):
		return
	if "illusion" in [school, payload]:
		# an illusory cast fools it: it echoes nothing and wastes illusion_waste_s re-drawing a glyph that is not there
		c.moves.ready_at["echo"] = c.moves.clock + Kit.f(c, "schools.illusion.waste_s", 2.8)
		c.memory.fooled_at = c.age
		c.memory.state = "fooled"
		Kit.cue(c, "listen")
		return
	pending = ev
	pending_k = float(Kit.tv(c, "power_k", Kit.f(c, "attacks.echo.power_k", 0.8)))
	var delay := float(Kit.tv(c, "delay_s", Kit.f(c, "attacks.echo.delay_s", 1.0)))
	if c.age < float(c.memory.get("soft_until", -1.0)):
		delay += 0.5   # (fire softened it: its next echo comes 0.5 s later)
	listen_left = maxf(0.0, delay - Kit.tell_for(c, "echo"))
	if school == "lightning":
		listen_left = maxf(0.0, delay - 0.3)
		c.memory.quick = true   # (lightning runs along the ribbon and straight back: the minimum tell)
	c.memory.state = "listen"
	c.memory.heard = {"school": school, "form": ev.spec.form, "at": c.age, "power": ev.spec.power}
	Kit.cue(c, "listen")


func hit(_a: Creature, school: String, form: String, _power: float, _at: Vector3, _dir: Vector3, payload: String) -> void:
	if not c.alive:
		return
	var pair := [school, payload]
	if "sound" in pair:
		if form == "nova":
			_die("shattered")
			return
		c.memory.silenced_until = c.age + 6.0
		_lose_copy("sound")
	if "arcane" in pair:
		c.memory.silenced_until = c.age + 3.0
		_lose_copy("arcane")
	if "time" in pair:
		_lose_copy("time")
	if "shadow" in pair:
		c.memory.blind_until = c.age + 4.0
		if in_hall and pending != null:
			# A hit during listening or the visible redraw closes the eye.
			# A copy already in the air has no pending cast to cancel.
			_lose_copy("shadow")
			_reset_copy()
			_answer_mark(true)
	if "ice" in pair:
		c.memory.frozen_until = c.age + 4.0
		_lose_copy("ice")
	elif c.age < float(c.memory.get("frozen_until", -1.0)) and school in ["earth", "metal", "water"]:
		_die("shattered")   # (a blunt hit on the frozen loops)
		return
	if "fire" in pair:
		c.memory.soft_until = c.age + 6.0
	if "gravity" in pair:
		if in_hall and c.age >= float(c.memory.get("low_until", -1.0)):
			_answer_mark(false)
		c.memory.low_until = c.age + 4.0
	if "psychic" in pair:
		c.memory.confused_until = c.age + Kit.f(c, "schools.psychic.confused_s", 6.0)   # (it echoes at a seeded random wizard)
	# resonance: the spell that struck it is the one it heard: it comes back at full power
	if pending != null and not school in NEVER and not _silenced():
		var heard: Dictionary = c.memory.get("heard", {})
		if String(heard.get("school", "")) == school:
			pending_k = Kit.f(c, "attacks.resonance.power_k", 1.0)
			c.memory.resonance = true
			Kit.cue(c, "resonance")
	_wear()


## Two crossing strokes close over the eye. A downward chevron points
## to the ground instead when the ribbon still has its return shot.
func _answer_mark(blind: bool) -> void:
	var face := c.pos().direction_to(c.director.player()).slide(Vector3.UP).normalized()
	var edge := face.cross(Vector3.UP) * 0.31
	var middle := c.pos() + face * 0.67
	for s: float in [-1.0, 1.0]:
		var begin := middle + edge*s + Vector3.UP*0.22
		var end := middle + Vector3.DOWN*0.22
		if blind:
			end -= edge*s
		Kit.streak(c, begin, end, Color("dd9dff") if blind else Color("94eaff"), 0.068, 0.36)


func _lose_copy(why: String) -> void:
	if pending == null:
		return
	pending = null
	listen_left = -1.0
	if master:
		_reset_copy()
	if c.moves.busy():
		c.moves.interrupt(why)
	c.memory.lost_copy = why
	c.memory.state = "silenced"


func _reset_copy() -> void:
	c.memory.quick = false
	c.memory.resonance = false
	aim_spot = Vector3.INF


func _arc_lost() -> float:
	var stock := 0
	var left := 0
	for s: String in ["arc", "undertow", "spell_line"]:
		stock += int(c._stock.get(s, 0))
		left += int(c._remaining.get(s, 0))
	return 1.0 - float(left) / maxf(1.0, float(stock))


func _wear() -> void:
	if c.alive and _arc_lost() >= Kit.f(c, "body.wear.arc_lost_dead", 0.6):
		_die("shattered")


func _die(why: String) -> void:
	if not c.alive:
		return
	c.memory.died = why
	Kit.cue(c, "death_" + why)
	var d = Kit.director_of(c)
	if d != null and d.active.has(c):
		d.defeat(c)
	else:
		c.collapse()
		c.alive = false


# ------------------------------------------------------------------------------------------------ the brain

func tick(dt: float) -> void:
	clock += dt
	since += dt
	if not c.alive:
		go("dead")
		return
	_wear()
	if not c.alive or _unravel():
		return
	var w := Kit.wiz(c)
	target = w if w != null and w.alive else null
	var rx := c.rx
	if c.age < float(c.memory.get("frozen_until", -1.0)):
		go("hurt")
		c.memory.state = "frozen"
		c.torso.gravity_scale = 1.0
		return
	c.torso.gravity_scale = 0.0
	if rx != null and rx.lying():
		go("down")
		return
	# Drop the entire jointed body, including during the tell. The floor
	# (or a desk) actually catches it. The ordinary drift lifts it again.
	if in_hall and (rx == null or not rx.busy()):
		var pull := c.age < float(c.memory.get("low_until", -1.0))
		if pull or falling:
			for part: VoxelPart in c.parts:
				if not part.severed:
					part.gravity_scale = 1.0 if pull else 0.0
			if not pull:
				rise_until = c.age + 1.25
			falling = pull
	# (a push never cancels the re-draw: it continues from wherever it is thrown)
	if c.moves.busy():
		go("attack")
		if master and c.moves.cur.phase!="recover":
			c.memory.chain_until = c.age+0.23
		_redraw()
		if String(c.moves.cur.id) == "echo" and target != null:
			c.face(aim_spot if aim_spot.is_finite() else target.torso.global_position, dt)
		return
	if master and (c.director.challenge.lane_due() or c.director.challenge.phase=="fade" or _partner_busy()) and target!=null:
		# Keep the heard spell. Its full redraw follows the arena warning.
		_drift(dt,target.torso.global_position)
		return
	if listen_left >= 0.0 and pending != null:
		go("attack")
		listen_left -= dt
		c.memory.state = "listen"
		if target != null:
			c.face(target.torso.global_position, dt)
		if listen_left <= 0.0:
			_begin_echo()
		return
	if target == null:
		go("idle")
		c.memory.state = "drift"
		return
	var tpos := target.torso.global_position
	# the lash: a wizard within 2 m and the curl intact
	if c.active_part("curl") and c.moves.list.has("unravel_lash") and c.moves.ready("unravel_lash") and c.pos().distance_to(tpos) <= Kit.reach(c, "unravel_lash", 2.0):
		if c.moves.start("unravel_lash", target):
			c.memory.state = "lash"
			go("attack")
			return
	_drift(dt, tpos)


## The orbit (creature_ai.json circling): 3.8 m round its target at 1.62 m with a 0.36 m bob; it drifts back at 1.2 m/s when thrown.
func _drift(dt: float, tpos: Vector3) -> void:
	go("strafe")
	c.memory.state = "drift" if not _silenced() else "silenced"
	orbit += dt * Kit.f(c, "locomotion.drift.speed_mps", 1.2) / 3.8
	var h := 1.62 + 0.36 * sin(clock * TAU / 3.5 + float(c.serial))
	if falling:
		h = 0.0  # Creature.seek steers horizontally and leaves gravity to physics.
	var g := Vector3(tpos.x, h, tpos.z) + Vector3(cos(orbit), 0.0, sin(orbit)) * 3.8
	if not falling and c.age < rise_until:
		# Clear a low wall before resuming the orbit. Steering towards a
		# distant point across the wall wastes the lift pushing sideways.
		if c.pos().y < 1.30:
			g = Vector3(c.pos().x, 1.62, c.pos().z)
		else:
			rise_until = -1.0
	c.seek(g, speed, dt)
	c.face(tpos, dt)


func _begin_echo() -> void:
	listen_left = -1.0
	if pending == null or target == null:
		pending = null
		if master:
			_reset_copy()
		return
	var normal_tell: float = c.moves.list.echo.telegraph_s
	if bool(c.memory.get("quick", false)):
		c.moves.list.echo.telegraph_s = 0.3
	if not c.moves.start("echo", target):
		pending = null
		if master:
			c.moves.list.echo.telegraph_s = normal_tell
			_reset_copy()
		return
	if bool(c.memory.get("quick", false)):
		c.telegraph = 0.3
		c.moves.list.echo.telegraph_s = Kit.tell_for(c, "echo")
		c.memory.quick = false
	c.memory.state = "echo"
	drawn = 0
	var arc := c.part_target("arc")
	var face := target.torso.global_position - arc
	glyph = Kit.glyph_points(pending.stroke, arc + face.normalized() * 0.15, face, 0.7)
	# a Rune copy: the spot is locked now, where the caster stands, shown on the floor through the re-draw
	rune_spot = Vector3.INF
	if pending.spec.form == "rune":
		rune_spot = Vector3(target.torso.global_position.x, 0.0, target.torso.global_position.z)
		Kit.mark(c, rune_spot, Caster.school_color(pending.spec.subject), 0.6, c.telegraph + 0.2)
	elif master and pending.spec.form in ["bolt","burst","beam"] and c.age>=float(c.memory.get("confused_until",-1.0)):
		aim_spot = target.torso.global_position
		var col := Caster.school_color(pending.spec.subject)
		# Gaps in the path leave the re-drawn glyph and reticle readable.
		for i in 6:
			var u := 0.14+i*0.13
			Kit.streak(c,arc.lerp(aim_spot,u),arc.lerp(aim_spot,u+0.061),col,0.043,c.telegraph)
	c.memory.redraw_started = c.age
	Kit.cue(c, "redraw")


## The re-draw: the heard glyph traced again inside the spiral in its school's colour, revealed over the tell (12 m read).
func _redraw() -> void:
	if String(c.moves.cur.get("id", "")) != "echo" or String(c.moves.cur.phase) != "tell" or pending == null or glyph.size() < 2:
		return
	var T := maxf(float(c.moves.list.echo.telegraph_s), 0.3)
	var frac := clampf(1.0 - c.telegraph / T, 0.0, 1.0)
	var want := int(frac * float(glyph.size() - 1))
	var col := Caster.school_color(pending.spec.subject)
	while drawn < want:
		Kit.streak(c, glyph[drawn], glyph[drawn + 1], col, 0.035, c.telegraph + 0.35)
		drawn += 1


func on_phase(id: String, ph: String) -> void:
	match [id, ph]:
		["echo", "active"]:
			_fire()
		["echo", "interrupted"]:
			pending = null
			if master:
				_reset_copy()
		[_, "done"]:
			c.memory.state = "drift"
			c.memory.resonance = false
			aim_spot = Vector3.INF


func _fire() -> void:
	var d = Kit.director_of(c)
	if pending == null or d == null:
		return
	var copy := Kit.copy_cast(pending, pending_k)
	pending = null
	if copy == null:
		return
	var w := Kit.wiz(c)
	var confused := c.age < float(c.memory.get("confused_until", -1.0))
	if confused and d.yard != null and not (d.yard.wizards as Array).is_empty():
		# confused (psychic): a seeded random wizard instead of the caster
		var all: Array = d.yard.wizards
		w = all[Kit.rng(c, 41).randi_range(0, all.size() - 1)].f
	var at: Vector3 = w.torso.global_position if w != null else c.pos() + c.torso.global_basis.z * 5.0
	if rune_spot.is_finite():
		at = rune_spot
	elif aim_spot.is_finite() and not confused:
		at = aim_spot
	if c.rx != null and c.rx.gripped():
		# gripped by telekinesis it cannot turn: the copy goes the way it faces (a telekinetic can aim it at another wizard)
		var ahead := c.torso.global_basis.z
		ahead.y = 0.0
		at = c.part_target("arc") + (ahead.normalized() if ahead.length() > 0.01 else Vector3.BACK) * Kit.reach(c, "echo", 10.0)
	var origin := c.part_target("arc")
	if c.age < float(c.memory.get("low_until", -1.0)):
		if in_hall:
			# A low cast leaves above the first solid surface. Never start
			# under a workbench if it caught the falling ribbon.
			var q := PhysicsRayQueryParameters3D.create(origin, origin + Vector3.DOWN*3.0, VoxelPart.LAYER_WORLD)
			var floor_hit := c.get_world_3d().direct_space_state.intersect_ray(q)
			if not floor_hit.is_empty():
				origin.y = minf(origin.y, (floor_hit.position as Vector3).y + 0.30)
		else:
			origin.y = 0.3
	var sent: Array = c.memory.echoes
	sent.append({"school": copy.spec.subject, "form": copy.spec.form, "power": copy.spec.power, "payload": copy.spec.payload,
		"at": c.age, "to": at, "k": pending_k, "copies": copy.spec.copies, "radius": copy.spec.radius_m})
	d.projectiles.replay(c, copy, at, origin)
	Kit.cue(c, "echo")


## Its hit volume: the lash's glass edge sweeping toward the nearest wizard; nothing for the echo (the copy is a real spell).
func volume(m: Dictionary) -> Array:
	if String(m.id) == "unravel_lash" and target != null:
		var from := c.part_target("curl")
		var to := target.torso.global_position
		var reach := minf(from.distance_to(to), Kit.reach(c, "unravel_lash", 2.0))
		var tip := from + from.direction_to(to) * reach
		Kit.streak(c, from, tip, CORE, 0.03, 0.06)
		return [tip, 0.2]
	return [Vector3(0, -1000, 0), 0.01]


## A deliberate cancel (the button or Esc, never a forced one) within 7 m: it unravels (dead).
func _unravel() -> bool:
	var d = Kit.director_of(c)
	if d == null or d.caster == null:
		return false
	var lc: Dictionary = d.caster.last_cancel
	if is_same(lc, last_cancel):
		return false
	last_cancel = lc
	var w := Kit.wiz(c)
	if String(lc.get("reason", "")) in ["button", "esc"] and w != null and w.torso.global_position.distance_to(c.pos()) <= Kit.f(c, "schools_rules.unravel_m", 7.0):
		_die("unravelled")
		return true
	return false
