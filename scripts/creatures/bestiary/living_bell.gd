extends CreatureBrain
## The Living Bell (docs/bestiary/living_bell.md, data/creatures/bestiary/living_bell.json) on the shared framework: 542 kg of bell
## bronze hung from a yoke. It never travels; it swings, rings, strikes whoever stands in its arc and, when its mount breaks, falls.
## Spells are physical first (a great earth bolt swings it; Knockback, HitChips, CreatureReact: the framework, its row "huge, hung");
## then its rules:
##   wind     its natural period is 2.0 s (a half-swing 1.0 s): over the tier's interval (half_swings x 1.0 s) the swing builds from
##            6 to 22 degrees, a drawn layer on the shell hinge; the swing plane turns toward the nearest wizard; the twelve hour
##            marks round its waist light one by one over the interval (the countdown band, recomputed from the swing every tick)
##   A1 ring  the last telegraph_s (tier) of the final half-swing is the strong tell (every mark lit, the clapper drawn back and
##            glowing, the pose track); at the forward apex the wave leaves at 16 m/s to the tier's radius (x0.6 beside the swing
##            plane): as it passes a wizard his stroke is erased (CasterInput.cancel "creature"), a waiting orb's aim shakes 0.02 rad
##            for 0.3 s; within 3 m the 8 N s blast pushes him
##   A2 slam  physics, not a choice: the lip passes through head height at the bottom of every swing; a wizard in the band (1.5 m
##            along the plane, 0.5 m across) is struck by the effective-mass blow of its amplitude (6 deg: 33.6 N s, 22 deg: 122.9)
##   A3 toll  (tier) at 25% of the shell lost or the clapper frozen once: a 1.2 s tell, three rings 1.0 s apart to 10 m
##   A4 fall  the yoke or the corbel at 50% lost: a 0.5 s creak, then gravity: the lip lands (120 N s capped crush on what is under
##            it); a wizard inside the lip circle is trapped; fallen, it rings muffled at 4 m every 3 s and rolls round its crown (A5)
##   clapper  ice on it: frozen 5 s (no ring); a hit on the frozen clapper shatters it (dead); telekinesis holds it 3 s; two cuts on
##            the strap drop it (dead). A hit of 40 N s or more, lightning or sound makes it ring itself (a 0.3 s hum first)
##   wear     the clapper gone, 45% of the shell lost

const Kit := preload("res://scripts/creatures/bestiary/beast_kit_b.gd")
const CHMAP := {"yoke": "shell.h", "yoke_yaw": "", "clapper": "clapper.h", "pennant": "pennant.h"}
const BRONZE_GLOW := Color("ffe09d")
const HALF_S := 1.0                  # (its natural period 2.0 s: locomotion.hung.cycle_s / 2)

var w := 0.0                         # time into the current wind (the countdown)
var swing := 0.0                     # the drawn swing angle (rad)
var amp := 0.0
var waves: Array = []                # [{t0, r, R, hit: {}}] rings on their way out
var hum_left := -1.0
var toll_left := 0
var toll_t := 0.0
var slam_ready := 0.0
var lip_len := 1.2
var fallen := false
var fall_t := -1.0
var muffled_t := 0.0
var crown := Vector3.ZERO
var _ball_cell := Vector3i(-1,0,0)
var master := false
var pulse: VoxelShape
var last_frame := -1
const STORY_BEAT := 31
const GRIP_S := 3.0
const STRAP_DROP_M := 0.63
const GRIP := Color("bf9dff")


static func wire(a: Creature, difficulty := "trials") -> CreatureBrain:
	var b := Kit.wire(a, load("res://scripts/creatures/bestiary/living_bell.gd"), difficulty, CHMAP)
	a.memory.state = "hang"
	a.memory.rings = []
	a.memory.erased = 0
	a.memory.clapper_cuts = 0
	if not bool(Kit.tv(a, "toll", false)):
		a.moves.list.erase("great_toll")
	a.moves.volume = func(_c: Creature, _m: Dictionary): return [Vector3(0, -1000, 0), 0.01]
	a.moves.phase.connect(func(id: String, ph: String): (a.brain as CreatureBrain).call("on_phase", id, ph))
	a.anim.add_layer(func(key: String, _axis: Vector3, _t: float): return (a.brain as CreatureBrain).call("swing_layer", key))
	return b


func _init(owner: Creature, def: Dictionary, difficulty_ := "normal") -> void:
	super(owner, def, difficulty_)
	master = owner.director is CreatureDirector and owner.director.activity=="expert" and owner.director.yard.name=="LectureHall"
	if master and not owner.director.yard.headless:
		pulse = VoxelShape.new()
		owner.add_child(pulse)
		pulse.top_level = true
		pulse.global_transform = Transform3D.IDENTITY
		pulse.hide()
	speed = 0.0
	lip_len = owner.extent.y * 0.75


func interval() -> float:
	return float(Kit.tv(c, "half_swings", 4)) * HALF_S


func ring_radius() -> float:
	return float(Kit.tv(c, "radius_m", Kit.reach(c, "ring", 8.0)))


func _exposed() -> bool:
	var d = Kit.director_of(c)
	return master or (d is CreatureDirector and d.activity=="" and d.get_meta(&"story_beat",-1)==STORY_BEAT)


func _gripped() -> bool:
	return c.age<float(c.memory.get("strap_until",-1.0))


## Capture the swing at any point on the bronze. The first pull strains
## the strap, never the mount. A second pull renews the three seconds,
## but cannot replace the physical cut required to sever the iron.
func _grip() -> void:
	var m := c.memory
	if master:
		m.chain_until = c.age+1.16
	m.strap_until = c.age+GRIP_S
	m.clapper_held_until = m.strap_until
	m.clapper_cuts = maxi(1,int(m.clapper_cuts))
	m.bronze_until = -1.0
	if c.moves.busy() and String(c.moves.cur.id) in ["ring","great_toll"]:
		c.moves.interrupt("grip")
		toll_left = 0
	hum_left = -1.0
	w = 0.0
	c.director.flash(striker(),GRIP,0.54)


## The swing as a drawn layer on the shell's hinge (the keyed tracks take over during a move: their yoke channel is the swing).
func swing_layer(key: String) -> float:
	if _gripped():
		# Tilt the mouth back but steady the clapper under the yoke.
		var pull := smoothstep(0.0,0.24,c.age+GRIP_S-float(c.memory.strap_until))
		return 0.20*pull if key=="shell" else (-0.20*pull if key=="clapper" else 0.0)
	if c.anim != null and c.anim.has_method("tracking") and c.anim.call("tracking"):
		return 0.0
	match key:
		"shell":
			return swing
		"clapper":
			return -swing * 0.5
		"pennant":
			return swing * 0.8
	return 0.0


func _frozen() -> bool:
	return c.age < float(c.memory.get("clapper_frozen_until", -1.0)) or c.age < float(c.memory.get("clapper_held_until", -1.0))


# ------------------------------------------------------------------------------------------------ the trial's spells

## A cast it only hears when it lands (docs/bestiary/living_bell.md 7: the bell answers hits, not glyphs; its ring erases strokes).
func cast(_a: Creature, _school: String, _form: String, _power: float, _aim: Vector3, _payload: String) -> void:
	pass


func hit(_a: Creature, school: String, _form: String, _power: float, _at: Vector3, _dir: Vector3, payload: String) -> void:
	if not c.alive:
		return
	var pair := [school, payload]
	var part := c.last_part
	# (the clapper ball hangs inside the mouth: only a spell that reaches it is on the clapper, never one on the shell around it)
	# (the blow has already taken the bronze it struck: what is nearest now may be the clapper far behind it, so it has to touch)
	var on_clapper := part == "clapper"
	if not on_clapper and c.part_at(_at) == "clapper":
		var gap := c.torso.to_global(c.visual.posed_point(c._nearest(_at,"clapper"))).distance_to(_at)
		on_clapper = gap < 0.07
	if on_clapper and c.age < float(c.memory.get("clapper_frozen_until", -1.0)) and not "ice" in pair:
		_die("clapper_shattered")
		return
	if _exposed() and _form=="bolt" and "telekinesis" in pair and (part=="shell" or on_clapper) and not fallen and fall_t<0.0:
		_grip()
	elif _exposed() and not on_clapper and part=="shell":
		c.memory.bronze_until = c.age+1.25
	elif on_clapper and "ice" in pair:
		if master:
			c.memory.chain_until = c.age+1.16
		c.memory.clapper_frozen_until = c.age + 5.0
		c.memory.frozen_once = true
		Kit.cue(c, "clapper_frozen")
		if c.moves.busy() and String(c.moves.cur.id) in ["ring", "great_toll"]:
			c.moves.interrupt("ice")
			toll_left = 0
	elif on_clapper and "telekinesis" in pair:
		c.memory.clapper_held_until = c.age + 3.0
	elif on_clapper and school == "blades":
		c.memory.clapper_cuts = int(c.memory.clapper_cuts) + 1
		if int(c.memory.clapper_cuts) >= 2:
			c.sever_piece("clapper")
	# a ring the players cause: 40 N s or more, lightning, sound: a 0.3 s hum, then the wave
	var k: Dictionary = c.last_knock
	var J := float(k.get("P", 0.0)) / maxf(float(k.get("take", 1.0)), 0.01) / maxf(KnockbackModel.hit_P(1.0, 1.0), 0.01)
	if ("lightning" in pair or "sound" in pair or J >= 40.0) and not _frozen() and hum_left < 0.0:
		hum_left = Kit.f(c, "attacks.ring.self_ring.hum_s", 0.3)
		Kit.cue(c, "hum")
	# a stagger or more in the countdown delays the ring by a half-swing (the swing was changed)
	if int(k.get("tier", 0)) >= 1 and not c.moves.busy():
		w = maxf(0.0, w - HALF_S)
	_wear()


## The striker: the amber ball at the clapper rod's free end (its lowest live cell, posed), where a spell in through the mouth meets it.
func striker() -> Vector3:
	if _exposed() and c.active_part("clapper"):
		# Centre of the gold sphere in the exported clapper mesh. Use
		# a surviving nearby voxel, not the off-centre rivet below it.
		if not c.visual.cells.has(_ball_cell):
			var mesh := Kit.part_mesh(c,"clapper")
			if mesh!=null:
				_ball_cell = c._nearest(mesh.to_global(Vector3(0.2365,-0.430,0.4085)),"clapper")
		if c.visual.cells.has(_ball_cell):
			return c.torso.to_global(c.visual.posed_point(_ball_cell))
	var best := INF
	var at := c.part_target("clapper")
	for k: Vector3i in c.visual.cells:
		if c._section(k) != "clapper":
			continue
		var p := c.torso.to_global(c.visual.posed_point(k))
		if p.y < best:
			best = p.y
			at = p
	return at


func _shell_lost() -> float:
	return 1.0 - float(c.part_left("shell")) / maxf(1.0, float(c._stock.get("shell", 0)))


func _mount_lost() -> float:
	var lost := 0.0
	for s: String in ["yoke", "corbel"]:
		if int(c._stock.get(s, 0)) > 0:
			lost = maxf(lost, 1.0 - float(c.part_left(s)) / float(c._stock.get(s, 1)))
	return lost


func _wear() -> void:
	if not c.alive:
		return
	if not c.active_part("clapper"):
		_die("clapper")
	elif _shell_lost() >= Kit.f(c, "body.wear.shell_lost_dead", 0.45):
		_die("cracked")


func _die(why: String) -> void:
	if not c.alive:
		return
	if pulse:
		pulse.hide()
	c.memory.died = why
	Kit.cue(c, "death_" + why)
	var d = Kit.director_of(c)
	if d != null and d.active.has(c):
		d.defeat(c)
	else:
		c.collapse()
		c.alive = false


# ------------------------------------------------------------------------------------------------ the brain

## The yoke turns across the target (see tick). The forward stroke
## of its swing points along local X, a quarter turn from the yoke.
func gaze_axis() -> Vector3:
	return Vector3.UP.cross(super.gaze_axis())


func tick(dt: float) -> void:
	clock += dt
	since += dt
	if not c.alive:
		go("dead")
		return
	_wear()
	if not c.alive:
		return
	var wz := Kit.wiz(c)
	target = wz if wz != null and wz.alive else null
	_waves(dt)
	if _exposed():
		var m := c.memory
		if not m.has("bell_left"):
			# The original ball centre hangs 0.49 m inside the lip.
			# The trial calls for a visible ball just below it.
			c.rig.fit_clapper(STRAP_DROP_M)
		m.bell_left = maxf(0.0,interval()-w)
		if hum_left>=0.0:
			m.bell_left = minf(m.bell_left,hum_left)
		m.bell_wave = waves.any(func(wave: Dictionary): return not wave.done)
	_band()
	if fallen or fall_t >= 0.0:
		_fallen(dt)
		return
	if _mount_lost() >= 0.5 and not (c.moves.busy() and String(c.moves.cur.id) == "fall"):
		c.moves.interrupt("mount")
		if c.moves.start("fall", target):
			c.memory.state = "creak"
			Kit.cue(c, "creak")
		return
	c.seek(c.home, 0.0, dt)   # (hung: held at its yoke, gravity off)
	if _gripped():
		c.memory.state = "grip"
		amp = 0.0
		swing = 0.0
		return
	if master and not c.moves.busy() and Kit.paired_busy(c):
		# Hold the count, including a player-triggered hum. Never drop
		# a second erasure on the only drawing window between waves.
		return
	if hum_left >= 0.0 and (not master or not c.moves.busy()):
		hum_left -= dt
		if hum_left < 0.0:
			_ring(ring_radius(), "self")
	if target != null:
		var d := target.torso.global_position - c.pos()
		d.y = 0.0
		if d.length() > 0.1:
			d = d.normalized()
			c.face(c.pos() + Vector3(-d.z, 0.0, d.x), dt * Kit.f(c, "locomotion.hung.yaw_rps", 0.5))
	if c.moves.busy():
		go("attack")
		if String(c.moves.cur.id) == "ring" or (String(c.moves.cur.id) != "great_toll" and target != null):
			w += dt   # (the countdown runs from the end of the last ring: through the ring's own active and recovery frames)
		if String(c.moves.cur.id) == "great_toll" and String(c.moves.cur.phase) == "active":
			_toll(dt)
		swing = amp * cos(PI * (interval() - w) / HALF_S)
		_slam()
		return
	# the toll (tier): 25% of the shell lost or the clapper frozen once, toll ready
	if c.moves.list.has("great_toll") and c.moves.ready("great_toll") and not _frozen() \
			and (_shell_lost() >= Kit.f(c, "body.wear.toll_shell_lost", 0.25) or bool(c.memory.get("frozen_once", false))):
		if c.moves.start("great_toll", target):
			c.memory.state = "toll"
			Kit.cue(c, "toll")
			return
	# the wind: the countdown, the swing building toward the ring
	if target == null or target.torso.global_position.distance_to(c.pos()) > 10.0:
		go("idle")
		c.memory.state = "hang"
		amp = move_toward(amp, 0.0, dt * 0.1)
		swing = amp * sin(PI * clock / HALF_S)
		return
	go("attack")
	c.memory.state = "frozen_clapper" if _frozen() else "wind"
	w += dt
	var a0 := deg_to_rad(Kit.f(c, "attacks.swing_slam.by_amplitude.build_deg", 6.0))
	var a1 := deg_to_rad(Kit.f(c, "attacks.swing_slam.by_amplitude.ring_deg", 22.0))
	amp = lerpf(a0, a1, clampf(w / interval(), 0.0, 1.0))
	swing = amp * cos(PI * (interval() - w) / HALF_S)
	_slam()
	var tell := Kit.tell_for(c, "ring")
	if w >= interval() - tell - 0.0001 and not _frozen() and c.moves.list.has("ring"):
		c.moves.ready_at.erase("ring")
		if c.moves.start("ring", target):
			c.memory.state = "ring_tell"


func on_phase(id: String, ph: String) -> void:
	if master and ph=="tell" and id in ["ring","great_toll"]:
		c.director.note(Loc.t("Release before the bell rings!"))
	match [id, ph]:
		["ring", "active"]:
			if not _frozen():
				_ring(ring_radius(), "ring")
			c.memory.ring_w = w
			w = 0.0
		["ring", "interrupted"]:
			w = 0.0
		["great_toll", "active"]:
			toll_left = int(Kit.f(c, "attacks.great_toll.rings", 3))
			toll_t = 0.0
		["fall", "active"]:
			fall_t = 0.0
			c.torso.gravity_scale = 1.0
			for p: VoxelPart in c.parts:
				if is_instance_valid(p):
					p.gravity_scale = 1.0
			Kit.cue(c, "fall")
		["roll_over", "active"]:
			_roll()
		[_, "done"]:
			if not fallen:
				c.memory.state = "wind"


func _toll(dt: float) -> void:
	if toll_left <= 0 or _frozen():
		return
	toll_t -= dt
	if toll_t <= 0.0:
		toll_t = Kit.f(c, "attacks.great_toll.gap_s", 1.0)
		toll_left -= 1
		_ring(Kit.reach(c, "great_toll", 10.0), "toll")


## A ring: a wave from the shell at 16 m/s to `R` (x side_k beside the swing plane).
func _ring(R: float, why: String) -> void:
	var at := c.part_target("shell")
	var wave := {"t0": c.age, "at": at, "R": R, "done": false, "why": why}
	if master:
		# A swing after emission cannot sweep the sound into a side aisle.
		wave.plane = c.torso.global_basis.x.slide(Vector3.UP).normalized()
		wave.side = Kit.f(c,"attacks.ring.side_k",0.6)
		c.memory.chain_until = c.age+R/Kit.f(c,"attacks.ring.wave_mps",16.0)+0.58
	waves.append(wave)
	var rings: Array = c.memory.rings
	rings.append({"at": c.age, "why": why, "R": R})
	Kit.cue(c, "ring" if why != "muffled" else "ring_muffled")
	if not master:
		Kit.mark(c, Vector3(at.x, 0.0, at.z), BRONZE_GLOW, 1.0, R / Kit.f(c, "attacks.ring.wave_mps", 16.0), true, R)


static func _reach(wave: Dictionary, ray: Vector3) -> float:
	var plane: Vector3 = wave.plane
	var k := absf(ray.normalized().dot(plane)) if ray.length()>0.01 and plane.length()>0.01 else 1.0
	return float(wave.R)*lerpf(float(wave.side),1.0,k)


## A Sound Bolt must actually cross this front. Spending its remaining
## range here also prevents the same shot from striking the bronze.
func _silence(wave: Dictionary, r: float, dt: float) -> bool:
	var d = c.director
	for shot: Dictionary in d.projectiles._shots:
		if shot.enemy or shot.left<=0.0 or "sound" not in [shot.school,shot.payload]:
			continue
		var line: Vector3 = shot.pos-wave.at
		var width := float(shot.radius)+0.11+(shot.v as Vector3).length()*dt
		if absf(line.length()-r)>width or line.length()>_reach(wave,line.slide(Vector3.UP)):
			continue
		if not d.projectiles._ray(wave.at,shot.pos).is_empty():
			continue
		shot.left = 0.0
		d.flash(shot.pos,Color("97efe4"),0.71)
		return true
	return false


## Bell-shaped ripples of brass scales at the wizard's chest height.
## Each strip ends at its own reach across the swing plane.
func _scales(wave: Dictionary, r: float, out: Array) -> void:
	var at: Vector3 = wave.at
	var height := target.torso.global_position.y
	var radius := sqrt(maxf(0.0,r*r-pow(at.y-height,2.0)))
	if radius<=0.07:
		return
	for i in 60:
		var ray := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/60.0)
		if r>_reach(wave,ray):
			continue
		var p := at.slide(Vector3.UP)+Vector3.UP*height+ray*radius
		for k in 3:
			var lift := 0.15*k*sin(i*0.63+c.age*9.0)
			var point := p+Vector3.UP*lift-ray*float(k)*0.097
			out.append(VoxelShape.cube(point,0.089 if k==0 else 0.056,BRONZE_GLOW if k==0 else Color("df805c"),1.16,0))


func _waves(_dt: float) -> void:
	if waves.is_empty() or target == null:
		if pulse:
			pulse.hide()
		return
	var v := Kit.f(c, "attacks.ring.wave_mps", 16.0)
	var keep: Array = []
	var cells := []
	var draw := pulse!=null and last_frame!=floori(c.age*45.0)
	for wv: Dictionary in waves:
		var r := (c.age - float(wv.t0)) * v
		var at: Vector3 = wv.at
		var to := target.torso.global_position - at
		var flat := Vector3(to.x, 0.0, to.z)
		# beside the swing plane the wave is weaker: x side_k at 90 degrees to the plane
		var plane := c.torso.global_basis.x
		plane.y = 0.0
		var along := absf(flat.normalized().dot(plane.normalized())) if flat.length() > 0.01 and plane.length() > 0.01 else 1.0
		var reach := float(wv.R) * lerpf(Kit.f(c, "attacks.ring.side_k", 0.6), 1.0, along)
		if master:
			if not wv.done and _silence(wv,r,_dt):
				continue
			reach = _reach(wv,flat)
			if draw:
				_scales(wv,r,cells)
		if not bool(wv.done) and to.length() <= r:
			wv.done = true
			if to.length() <= reach:
				if Kit.drawing(c):
					Kit.erase_stroke(c)
					c.memory.erased = int(c.memory.erased) + 1
					c.memory.erased_at = c.age
					if master:
						c.director.note(Loc.t("The ring erased your stroke. Draw again now."))
				var d = Kit.director_of(c)
				var orb := Kit.held_orb(c)
				if d != null and not orb.is_empty():
					orb.aim_shake = Kit.f(c, "attacks.ring.aim_jitter_rad", 0.02)
					orb.shake_until = c.age + Kit.f(c, "attacks.ring.aim_jitter_s", 0.3)
					d.set_meta("held_orb", orb)
				var J := Kit.f(c, "attacks.ring.hit.J_Ns", 8.0) * (0.5 if String(wv.why) == "muffled" else 1.0)
				var rb := Kit.f(c, "attacks.ring.hit.radius_m", 3.0)
				if to.length() <= rb:
					Kit.blast(c, target, at, J, rb, "push", "sound")
		if r < float(wv.R) + 0.5:
			keep.append(wv)
	waves = keep
	if draw:
		last_frame = floori(c.age*45.0)
		pulse.visible = not cells.is_empty()
		if pulse.visible:
			pulse.set_cubes(cells)


## The countdown band: the twelve hour marks light one by one over the interval (all lit in the strong tell, flickering in a hum).
func _band() -> void:
	var shell: VoxelPart = c.body_for("shell")
	if shell == null or not is_instance_valid(shell):
		return
	var lit := int(floor(clampf(w / maxf(interval(), 0.01), 0.0, 1.0) * 12.0))
	if c.moves.busy() and String(c.moves.cur.id) in ["ring", "great_toll"]:
		lit = 12
	var r := c.extent.z * 0.5 + 0.02
	for i in 12:
		var ang := TAU * float(i) / 12.0
		var n := Kit.glow_node(c, "hour_%d" % i, shell, Vector3(0.09, 0.14, 0.04), BRONZE_GLOW, Vector3(sin(ang) * r, 0.0, cos(ang) * r))
		if n != null:
			n.rotation.y = ang
			var on := i < lit and not fallen
			if hum_left >= 0.0:
				on = int(c.age * 30.0) % 2 == 0
			Kit.set_glow(n, BRONZE_GLOW if on else Color(0.25, 0.2, 0.12), 3.5 if on else 0.2)
	var clap: VoxelPart = c.body_for("clapper")
	if clap != null and is_instance_valid(clap):
		var g := Kit.glow_node(c, "clapper_glow", clap, Vector3.ONE * 0.12, BRONZE_GLOW, Vector3.ZERO, true)
		var tell := c.moves.busy() and String(c.moves.cur.id) == "ring" and String(c.moves.cur.phase) == "tell"
		if _exposed() and g!=null:
			g.global_position = striker()
			# Two jaws close on the real ball. Each side is a separate
			# chevron, leaving the middle clear for the follow-up Bolt.
			var hand := c.torso.global_basis.z
			for side: float in [-1.0,1.0]:
				for tilt: float in [-1.0,1.0]:
					var key := "grip_%d_%d"%[side,tilt]
					var bar := Kit.glow_node(c,key,clap,Vector3(0.042,0.19,0.042),GRIP,Vector3.ZERO)
					if bar!=null:
						Kit.set_glow(bar,GRIP,2.1,_gripped())
						if _gripped():
							var x := 0.30+0.036*sin(c.age*8.0)
							bar.global_position = g.global_position+hand*x*side+Vector3.UP*tilt*0.076
							bar.global_basis = c.torso.global_basis*Basis(Vector3.RIGHT,side*tilt*0.51)
		var color := GRIP if _gripped() else (Color("bfe8ff") if _frozen() else BRONZE_GLOW)
		Kit.set_glow(g,color,3.0,tell or _frozen())


## The lip at the bottom of every swing: a wizard in its band is struck by the blow of its amplitude (6 deg 33.6, 22 deg 122.9 N s).
func _slam() -> void:
	if target == null or c.age < slam_ready:
		return
	var pivot := c.home + Vector3.UP * c.extent.y * 0.3
	var plane := c.torso.global_basis.x
	plane.y = 0.0
	plane = plane.normalized()
	var lip := pivot + (Vector3.DOWN * lip_len).rotated(plane.cross(Vector3.UP).normalized(), -swing)
	var head := target.torso.global_position + Vector3.UP * 0.45
	if target.by_name.has("head"):
		head = (target.by_name["head"] as VoxelPart).global_position
	var off := head - lip
	var across := absf(off.dot(plane.cross(Vector3.UP).normalized()))
	if across > 0.5 or absf(off.dot(plane)) > 0.35 or absf(off.y) > 0.45:
		return
	var a0 := deg_to_rad(Kit.f(c, "attacks.swing_slam.by_amplitude.build_deg", 6.0))
	var a1 := deg_to_rad(Kit.f(c, "attacks.swing_slam.by_amplitude.ring_deg", 22.0))
	var J := lerpf(Kit.f(c, "attacks.swing_slam.by_amplitude.build_6deg_J", 33.6), Kit.f(c, "attacks.swing_slam.by_amplitude.ring_22deg_J", 122.9), clampf((amp - a0) / maxf(a1 - a0, 0.001), 0.0, 1.0))
	var part: VoxelPart = target.by_name.get("head", target.torso)
	# (thrown away from the bell along the way the lip moves: d(swing)/dt has the sign of sin of the swing's phase)
	var way := Vector3(off.x, 0.0, off.z) + plane * signf(sin(PI * (interval() - w) / HALF_S)) * 0.5
	Kit.blow(c, part, J, "blunt", head, way if way.length() > 0.05 else plane, "beasts")
	c.memory.slam = {"J": J, "amp_deg": rad_to_deg(amp), "at": c.age}
	slam_ready = c.age + Kit.f(c, "attacks.swing_slam.cooldown_s", 1.0)
	Kit.cue(c, "slam")


# ------------------------------------------------------------------------------------------------ fallen

func _fallen(dt: float) -> void:
	go("down")
	if not fallen:
		fall_t += dt
		if fall_t > 0.15 and absf(c.torso.linear_velocity.y) < 0.3:
			fallen = true
			crown = c.pos()
			c.memory.state = "fallen"
			_land()
		return
	muffled_t += dt
	if muffled_t >= Kit.f(c, "attacks.roll_over.muffled_interval_s", 3.0):
		muffled_t = 0.0
		_ring(Kit.f(c, "attacks.roll_over.muffled_radius_m", 4.0), "muffled")
	if not c.moves.busy() and c.moves.list.has("roll_over") and c.moves.ready("roll_over"):
		c.moves.start("roll_over", target)


## The lip lands: a capped crush on the foot or shin under the lip line; inside the circle he is trapped.
func _land() -> void:
	Kit.cue(c, "land")
	Kit.mark(c, Vector3(c.pos().x, 0.0, c.pos().z), Color("c9b98a"), 1.0, 0.6, true, 2.0)
	if target == null:
		return
	var flat := target.torso.global_position - c.pos()
	flat.y = 0.0
	var lip_r := Kit.f(c, "attacks.fall.trap.lip_r_m", 0.9)
	if flat.length() < lip_r - 0.2:
		c.memory.trapped = true
		var head: VoxelPart = target.by_name.get("head", target.torso)
		Kit.blow(c, head, Kit.f(c, "attacks.roll_over.hit.J_Ns", 34.83), "blunt", head.global_position, Vector3.DOWN, "beasts")
		var d = Kit.director_of(c)
		if d != null:
			d.disrupt("root", 30.0)
	elif flat.length() < lip_r + 0.4:
		var shin: VoxelPart = target.by_name.get("shinR", target.torso)
		Kit.blow(c, shin, Kit.f(c, "attacks.fall.push.J_Ns", 120.0), "blunt", shin.global_position, flat.normalized(), "beasts")


func _roll() -> void:
	var t := clock
	var tang := Vector3(-sin(t), 0.0, cos(t))
	c.kick(tang * c.total_mass() * Kit.f(c, "locomotion.rock_roll.speed_mps", 0.6))
	if target != null and target.torso.global_position.distance_to(c.pos()) < Kit.reach(c, "roll_over", 1.2):
		var shin: VoxelPart = target.by_name.get("shinL", target.torso)
		Kit.blow(c, shin, Kit.f(c, "attacks.roll_over.push.J_Ns", 34.83), "blunt", shin.global_position, tang, "beasts")
