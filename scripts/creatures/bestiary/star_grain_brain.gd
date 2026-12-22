class_name StarGrainBrain
extends SmallABrain
## Star grain (docs/bestiary/star_grain.md): a 2 kg sun with three moons on rotary orbits, hovering at 1.65 m (bob 0.05 m at
## 0.4 Hz), drifting round its target at 4-6 m (2.1 m/s); it strafes square to a charged spell aimed at it (3 m/s).
##   bend        always: every spell in flight within 3 m is pulled toward the sun (a = 64 / d^2, at most 60 m/s^2): a slingshot
##   moon_sling  a moon swings out to the far point of its orbit (0.45 s) and is slung (0.2 kg star-iron at 14 m/s, J 2.8, solid:
##               it lodges or bounces), the sun recoils 2 m/s; the orbit is empty until it comes back (1.2 s)
##   tug         when its target starts a glyph within 6 m: the moons line up toward the wand (0.6 s), then pull the wand hand
##               (15 N for 1.2 s, J 18) and bend the stroke (disrupt "gravity")
##   collapse    under 50% of its sun (normal, hard) it drifts to the nearest wizard and implodes (0.8 s lock, a 12 N s blast of
##               2.5 m); thrown by telekinesis at 6.5 m/s+ it collapses where it lands; trials and easy just go out
##   reactions   stagger+ cancels (never the collapse); the sun jolts and its moons swing wide and lag back (the orbit layer)
const DEF_ID := "star_grain"

var moon_gone := -1               # the orbit whose moon is out (sling)
var moon_back_at := -INF
var lag := 0.0                    # the moons' lag after a jolt (rad), springs back
var lag_v := 0.0
var dying := false
var master := false
var orbit_id := ""
var aim_at := Vector3.INF
var pulling := false


func setup() -> void:
	master = d is CreatureDirector and d.activity=="expert" and d.yard.name=="AtlasHall"
	for id in ["moon_sling", "tug", "collapse"]:
		refine(id)
		c.moves.list[id].range_m = [0.0, specf("attacks.%s.range_m" % id, 6.0)]
	c.moves.list.erase("bend")   # (a field, always on: run every step, never started)
	c.moves.volume = func(_c, _m): return [c.pos() + Vector3.DOWN * 50.0, 0.01]   # (no contact moves: its blows fly or blast)
	c.anim = CreatureAnimator.new(c, {"states": def_states()})
	c.anim.add_layer(_orbits)
	c.torso.gravity_scale = 0.0


func words() -> Dictionary:
	return {"bend": "bend", "sling": "moon_sling", "tug": "tug", "collapse": "collapse"}


## The moons ride their rotary hinges at their own rates, swing out on a sling's tell, line up on a tug and lag after a jolt.
func _orbits(key: String, _axis: Vector3, t: float) -> float:
	if not key.begins_with("orbit_"):
		return 0.0
	var i := int(key.substr(6))
	var rate: float = [1.3, -0.9, 0.7][i % 3]
	var a: float = t * rate + lag * (1.0 + 0.3 * i)
	if c.moves.busy() and String(c.moves.cur.id) == "tug" and String(c.moves.cur.phase) != "recover":
		a = lerpf(fposmod(a, TAU), 0.0, minf(1.0, since * 2.0))   # (lined up toward the wand)
	return fposmod(a + PI, TAU) - PI


func pick_move() -> String:
	if not acquired():
		return ""
	if target == null:
		return ""
	if master and (c.age<0.65 or d.challenge.lane_due() or d.challenge.phase=="fade"):
		return ""
	var dist := flat_to(target.torso.global_position)
	var ok := allowed()
	if ok.has("tug") and c.moves.ready("tug") and drawing() and dist <= float(c.moves.list.tug.range_m[1]) and (not master or _tug_open()):
		return "tug"
	if ok.has("moon_sling") and c.moves.ready("moon_sling") and moon_gone < 0 and dist <= float(c.moves.list.moon_sling.range_m[1]):
		if master and _next_orbit()=="":
			return ""
		return "moon_sling"
	return ""


func tick(dt: float) -> void:
	if not head(dt):
		return
	if legacy(dt, Ordinary):   # (a tell its trial puzzle set: counted down, the puzzle's own fire)
		go("attack")
		return
	var m := c.memory
	_bend(dt)
	lag_v += (-lag * 40.0 - lag_v * 6.0) * dt
	lag += lag_v * dt
	if moon_gone >= 0 and clock >= moon_back_at:
		moon_gone = -1
		note("moon_back")
	if bool(m.get("thrown", false)):
		# Thrown by telekinesis: at 6.5 m/s+ it collapses where it lands (its own blast), else it goes out (the trial's rule).
		if c.torso.linear_velocity.length() >= num("grain.thrown_collapse_mps", 6.5) or float(m.get("thrown_v", 0.0)) >= num("grain.thrown_collapse_mps", 6.5):
			blast(c.pos(), specf("attacks.collapse.push.J_Ns", 12.0), specf("attacks.collapse.range_m", 2.5), "gravity")
			note("collapse")
		if d != null and is_instance_valid(d):
			d.defeat(c)
		return
	if c.moves.busy():
		go("attack")
		move_step(String(c.moves.cur.id), String(c.moves.cur.phase), dt)
		return
	if c.rx != null and c.rx.busy():
		go("hurt")
		return
	target = wiz()
	if target == null:
		go("idle")
		_hover(c.pos(), dt)
		return
	if part_share("sun") < num("grain.dying_share", 0.5) or c.lost_fraction() >= num("grain.dying_share", 0.5):
		_dying(dt)
		return
	# A room can offer a physical waypoint between moves. Never
	# override a throw, a reaction, a committed attack or a collapse.
	if m.has("orbit_path"):
		var goal: Vector3 = m.orbit_path.call(c,dt)
		if goal.is_finite():
			go("drift")
			c.seek(goal,specf("motion.drift_mps",2.1),dt)
			_face(dt)
			return
	var id := pick_move()
	if id != "" and start(id):
		go("attack")
		return
	_drift(dt)


func _hover(at: Vector3, dt: float, mps := -1.0) -> void:
	var goal := at
	goal.y = specf("motion.hover_m", 1.65) + specf("motion.bob_m", 0.05) * sin(TAU * specf("motion.bob_hz", 0.4) * clock)
	c.seek(goal, specf("motion.drift_mps", 2.1) if mps < 0.0 else mps, dt)


## Orbit the target at 4-6 m; strafe square to a charged spell aimed at it.
func _drift(dt: float) -> void:
	var w := target.torso.global_position
	var away := c.pos() - w
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else Vector3.BACK
	if drawing() and d != null and is_instance_valid(d):
		var aim: Vector3 = d.aim()
		if aim.dot((c.pos() - hand()).normalized()) > cos(deg_to_rad(num("grain.aimed_deg", 15.0))):
			go("strafe")
			var side := aim.cross(Vector3.UP).normalized() * (1.0 if c.serial % 2 == 0 else -1.0)
			_hover(c.pos() + side * 2.0, dt, specf("motion.strafe_mps", 3.0))
			return
	go("drift")
	var ring: Array = spec("motion.orbit_target_m", [4.0, 6.0])
	var r := clampf(flat_to(w), float(ring[0]), float(ring[1]))
	var goal := w + away.rotated(Vector3.UP, 0.6 * dt * 4.0) * r
	_hover(goal, dt)
	_face(dt)


func _dying(dt: float) -> void:
	go("dying")
	if difficulty in ["trials", "easy"] or not c.moves.list.has("collapse"):
		note("went_out")
		if d != null and is_instance_valid(d):
			d.defeat(c)
		return
	dying = true
	if flat_to(target.torso.global_position) <= num("grain.collapse_at_m", 1.0) and c.moves.ready("collapse"):
		if master and d.challenge.phase in ["tell","fire"]:
			return
		start("collapse")
		return
	_hover(target.torso.global_position, dt)


## The bend: every trial spell in flight within 3 m is pulled toward the sun (64 / d^2, at most 60 m/s^2).
func _bend(dt: float) -> void:
	if d == null or not is_instance_valid(d) or d.projectiles == null:
		return
	var r := specf("attacks.bend.range_m", 3.0)
	for s: Dictionary in d.projectiles._shots:
		var to: Vector3 = c.pos() - (s.pos as Vector3)
		var dd := to.length()
		if dd > r or dd < 0.05:
			continue
		var acc := minf(num("grain.bend_k", 64.0) / (dd * dd), num("grain.bend_max", 60.0))
		s.v = (s.v as Vector3) + to.normalized() * acc * dt
		s.bent = true


func _next_orbit() -> String:
	for i in 3:
		var id := "orbit_%d" % ((int(clock*7.0)+i)%3)
		if c.active_part(id):
			return id
	return ""


## Recheck the same reach and unobstructed path at the strike and
## during the pull. Once broken, the tether cannot reacquire a new glyph.
func _tug_open() -> bool:
	if d.warded() or not drawing() or until("lofted") or flat_to(d.player())>float(c.moves.list.tug.range_m[1]):
		return false
	var q := PhysicsRayQueryParameters3D.create(c.pos(),hand(),VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | SpellLayers.LAYER_SPELL)
	q.collide_with_areas = true
	q.hit_from_inside = true
	return c.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _drop_tug() -> void:
	if pulling:
		pulling = false
		d.disrupt("gravity",0.0)


func begin(id: String) -> void:
	match id:
		"moon_sling":
			if master:
				orbit_id = _next_orbit()
				aim_at = target.torso.global_position
			lag = 1.2
			cue("sling")
		"tug":
			flash(hand(), Color("c098ff"), 0.25)
			cue("tug")
		"collapse":
			c.torso.linear_velocity = Vector3.ZERO   # (the position locks when the windup starts)
			flash(c.pos(), Color("c098ff"), specf("attacks.collapse.range_m", 2.5))
			cue("collapse")


func move_step(id: String, ph: String, dt: float) -> void:
	if id == "collapse":
		c.torso.linear_velocity = Vector3.ZERO
		shape(Vector3.ONE * maxf(0.4, 1.0 - since * 0.6))
		return
	_hover(c.pos(), dt, 0.5)
	_face(dt)
	if master and id=="tug" and ph in ["tell","active"] and not _tug_open():
		c.moves.interrupt("tether_broken")
		return
	if id == "tug" and ph == "active":
		if master and not pulling:
			return
		var w := wiz()
		var hand_part := part_of(w, ["handR", "handL", "foreR", "foreL"], hand()) if w != null else null
		if hand_part != null:
			var pull := (c.pos() - hand_part.global_position).normalized() * specf("attacks.tug.push.force_N", 15.0) * dt
			hand_part.apply_central_impulse(pull)


func _on_phase(id: String, ph: String) -> void:
	match [id, ph]:
		["moon_sling", "active"]:
			var w := wiz()
			if w != null:
				var orbit := "orbit_%d" % (int(clock * 7.0) % 3)
				var at := w.torso.global_position
				if master:
					if not c.active_part(orbit_id):
						return
					orbit = orbit_id
					at = aim_at
				var from := c.part_target(orbit) if c.active_part(orbit) else c.pos()
				missiles(from, at, "stone_pebble", 1, 0.0, specf("attacks.moon_sling.push.speed_mps", 14.0),
					specf("attacks.moon_sling.push.mass_kg", 0.2), num("grain.moon_size_m", 0.07), "blunt")
				moon_gone = int(orbit.substr(6))
				moon_back_at = clock + float(c.moves.list.moon_sling.recover_s)
				var back := (c.pos() - at).normalized()
				c.kick(back * c.total_mass() * num("grain.sling_recoil_mps", 2.0))
		["tug", "active"]:
			if master:
				pulling = _tug_open()
				if not pulling:
					return
			disrupt("gravity", float(c.moves.list.tug.active_s), num("grain.tug_bend", 1.0))
		["tug", "recover"]:
			_drop_tug()
		["collapse", "active"]:
			blast(c.pos(), specf("attacks.collapse.push.J_Ns", 12.0), specf("attacks.collapse.range_m", 2.5), "gravity")
			note("collapse")
		["collapse", "done"]:
			if d != null and is_instance_valid(d):
				d.defeat(c)
		[_, "interrupted"]:
			_drop_tug()
			unshape()


func on_knock(info: Dictionary) -> void:
	lag_v += float(info.get("dv", 0.0)) * num("grain.jolt_lag_k", 4.0)
	if master and String(info.get("school","")) == "levitation":
		hold("lofted",float(c.moves.list.tug.active_s))
		if c.moves.cur.get("id","")=="tug":
			c.moves.interrupt("lifted")
	if String(info.get("school", "")) == "telekinesis":
		c.memory.thrown_v = (info.get("v", Vector3.ZERO) as Vector3).length() if info.get("v") is Vector3 else float(info.get("dv", 0.0))
	if int(info.get("tier", 0)) >= KnockbackModel.STAGGER and c.moves.busy() and String(c.moves.cur.id) != "collapse":
		c.moves.interrupt("stagger")
		note("cancelled")
