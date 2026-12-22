class_name RootLurkerBrain
extends SmallABrain
## Root lurker (docs/bestiary/root_lurker.md): a rooted stalk that hunts underground. States (ai.states): fight (emerged, rooted),
## hunt (burrowed: hidden under the floor, a ridge of dust runs to the emerge spot 3-4.5 m from the target, 2.5 m/s), emerge (0.6 s,
## a crater), retreat (submerge 0.8 s: 30% of its cells lost in 3 s, fire within 2 m, staggered twice in 4 s), burning (thrash, no
## attacks, cannot burrow), uprooted (telekinesis: helpless 3 s, re-roots, dies after 8 s). Moves (all tells 0.5-0.8 s):
##   ankle_snare   the talon stabs the floor (0.7 s), the ridge runs to the nearer shin; a foot 0.85 m+ off at the burst is missed;
##                 snared: thorn stabs (J 2 every 0.5 s), dragged toward the stalk, then the jerk (J 45, stagger); fire, a cut, the Ward
##                 or levitation frees him (Ordinary's vine: _ankle / _drag / _release)
##   thorn_cradle  the dragged wizard at the base: the claws open (0.5 s) and close, stabs, then the fling (J 110, knockdown)
##   thorn_lash    coil back (0.5 s), the stalk whips (J 33; x1.25 on a snared wizard)
##   burr_volley   leans back, the pod swells (0.6 s): three thorn burrs (0.02 kg at 14 m/s, 12 degree fan) that lodge (SolidPieces)
##   erupt         (hard) the ridge stops under him, a 0.8 m ring heaves (0.8 s), the stalk bursts up through him (J 80, knockdown)
const DEF_ID := "root_lurker"
const Lesson := preload("res://scripts/creatures/lurker_lesson.gd")
var lesson: Lesson
const PHASE_POSES := {
	"ankle_snare_tell": "snare_stab", "ankle_snare_strike": "snare_haul", "ankle_snare_recover": "idle_up",
	"thorn_cradle_tell": "claws_open", "thorn_cradle_strike": "claws_closed", "thorn_cradle_recover": "idle_up",
	"thorn_lash_tell": "lash_coil", "thorn_lash_strike": "lash_end", "thorn_lash_recover": "idle_up",
	"burr_volley_tell": "burr_aim", "burr_volley_strike": "lash_lean", "burr_volley_recover": "idle_up",
	"erupt_tell": "flat", "erupt_strike": "alert", "erupt_recover": "idle_up",
}

var mode := "fight"               # fight, hunt, emerge, retreat, burning, uprooted
var mode_t := 0.0
var goal := Vector3.ZERO          # where it emerges
var far_t := 0.0
var staggers: Array = []          # clock of each stagger+ (retreat: two in 4 s)
var cells_log: Array = []         # [clock, lost fraction]
var stab_t := 0.0
var snare_at := Vector3.ZERO      # where the ridge bursts
var fling_dir := Vector3.ZERO


func setup() -> void:
	for id in ["ankle_snare", "thorn_cradle", "thorn_lash", "burr_volley", "erupt"]:
		refine(id)
		var r: Variant = spec("attacks.%s.range_m" % id)
		if not r is Array:
			c.moves.list[id].range_m = [0.0, maxf(0.0, float(r if r != null else 1.0))]
	c.moves.list.thorn_lash.range_m = [0.0, num("lurker.lash_m", 2.6)]
	c.moves.list.erupt.range_m = [0.0, 99.0]
	c.moves.volume = _volume
	c.moves.landed.connect(_landed)
	# The design's four stalk segments and talon all bend the rig's one snare hinge (the model has one stalk body).
	var k := num("lurker.stalk_gain", 0.25)
	var poses := alias_poses(spec("anim.poses", {}), {"stalk_0": [["snare", "x", k]], "stalk_1": [["snare", "x", k]],
		"stalk_2": [["snare", "x", k]], "stalk_3": [["snare", "x", k]], "talon": [["snare", "x", k * 0.5]], "claw": [["snare", "x", k * 0.5]]})
	make_anim(poses, PHASE_POSES)
	c.anim.add_layer(_sway)
	c.memory.mode = mode


func words() -> Dictionary:
	return {"snare": "ankle_snare", "lash": "thorn_lash", "volley": "burr_volley", "cradle": "thorn_cradle", "erupt": "erupt"}


## The idle sway (0.08 rad at 0.35 Hz) toward the target.
func _sway(key: String, _axis: Vector3, t: float) -> float:
	if key != "snare" or c.moves.busy() or mode != "fight":
		return 0.0
	return specf("motion.sway_rad", 0.08) * sin(TAU * specf("motion.sway_hz", 0.35) * t)


func set_mode(to: String) -> void:
	if to == mode:
		return
	note("mode:" + to)
	mode = to
	mode_t = 0.0
	c.memory.mode = to


func snared() -> bool:
	return c.age < float(c.memory.get("snared_until", -1.0))


func pick_move() -> String:
	if not acquired():
		return ""
	if target == null or mode != "fight":
		return ""
	if lesson and d.challenge and (lesson.glowing() or d.challenge.lane_due()):
		return ""
	var dist := flat_to(target.torso.global_position)
	var ok := allowed()
	var order := ["thorn_cradle", "ankle_snare", "thorn_lash", "burr_volley"]
	for id: String in order:
		if not ok.has(id) or not c.moves.ready(id):
			continue
		match id:
			"thorn_cradle":
				if snared() and dist <= float(c.moves.list.thorn_cradle.range_m[1]) + num("lurker.cradle_slack_m", 0.5):
					return id
			"ankle_snare":
				if lesson and c.age < lesson.safe_until:
					continue
				if not snared() and dist <= float(c.moves.list.ankle_snare.range_m[1]) and d != null and is_instance_valid(d):
					return id
			"thorn_lash":
				if dist <= float(c.moves.list.thorn_lash.range_m[1]):
					return id
			"burr_volley":
				var r: Array = c.moves.list.burr_volley.range_m
				if dist >= float(r[0]) and dist <= float(r[1]):
					return id
	return ""


func tick(dt: float) -> void:
	if not head(dt):
		return
	# AcademyCourse installs the story beat after wiring the creature.
	if lesson == null and d is CreatureDirector and d.activity == "" and d.get_meta("story_beat",-1) == Lesson.STORY:
		lesson = Lesson.new()
		lesson.begin(c)
	if lesson and lesson.tick(dt):
		return
	if legacy(dt, Ordinary):   # (a tell its trial puzzle set: counted down, the puzzle's own fire)
		go("attack")
		return
	mode_t += dt
	_log_cells()
	if d != null and is_instance_valid(d) and d.wizard != null and snared():
		Ordinary._drag(c, dt)
		_stabs(dt)
	elif c.memory.has("mount") and not snared() and d != null and is_instance_valid(d):
		Ordinary._release(c)
	match mode:
		"uprooted":
			go("down")
			if mode_t >= num("lurker.uproot_die_s", 8.0):
				if d != null and is_instance_valid(d):
					d.defeat(c)
				return
			if mode_t >= num("lurker.uproot_helpless_s", 3.0) and c.pos().y < c.extent.y + 0.3:
				c.right_itself(0.0, true)
				set_mode("fight")
			return
		"burning":
			go("hurt")
			if not until("burning"):
				set_mode("fight")
			return
		"hunt", "retreat":
			_burrow(dt)
			return
		"emerge":
			go("emerge")
			if mode_t >= specf("motion.emerge_s", 0.6):
				set_mode("fight")
			return
	if c.moves.busy():
		go("attack")
		move_step(String(c.moves.cur.id), String(c.moves.cur.phase), dt)
		return
	if c.rx != null and c.rx.lying():
		go("down")
		return
	if c.rx != null and c.rx.busy():
		go("hurt")
		return
	target = wiz()
	if target == null:
		go("idle")
		return
	_face(dt)
	if not lesson and _should_retreat():
		set_mode("retreat")
		_submerge()
		return
	var dist := flat_to(target.torso.global_position)
	if lesson and dist > float(c.cfg.reach) and lesson.pursue(dt):
		return
	far_t = far_t + dt if dist > num("lurker.rehunt_m", 9.0) else 0.0
	if not lesson and far_t >= num("lurker.rehunt_s", 2.0) and d != null:
		set_mode("hunt")
		_submerge()
		return
	var id := pick_move()
	if id != "" and start(id):
		go("attack")
		return
	go("idle")


func _log_cells() -> void:
	cells_log.append([clock, c.lost_fraction()])
	while cells_log.size() > 1 and clock - float(cells_log[0][0]) > 3.0:
		cells_log.pop_front()


func _should_retreat() -> bool:
	if c.lost_fraction() - float(cells_log[0][1]) >= num("lurker.retreat_lost", 0.3):
		return true
	var n := 0
	for t: float in staggers:
		if clock - t <= 4.0:
			n += 1
	return n >= 2


# -------------------------------------------------------------------------------------------------------------------- burrow

func _submerge() -> void:
	c.moves.interrupt("submerge")
	if d != null and is_instance_valid(d) and c.memory.has("mount"):
		Ordinary._release(c)
	cue("submerge")
	flash(c.pos(), Color("8a6a3a"), 0.6)


## Underground (hidden, kinematic): the ridge runs toward the emerge spot; it breaks the floor there (a crater) and emerges.
func _burrow(dt: float) -> void:
	go("burrow")
	if mode_t < specf("motion.submerge_s", 0.8):
		c.torso.freeze = false
		return
	var w := wiz()
	if w == null:
		return
	if c.visual.visible:
		c.visual.visible = false
		c.torso.freeze = true
		var away := c.pos() - w.torso.global_position
		away.y = 0.0
		away = away.normalized() if away.length() > 0.01 else Vector3.BACK
		var r := lerpf(3.0, 4.5, rng.randf())
		if difficulty == "hard":
			away = -w.torso.global_basis.z.slide(Vector3.UP).normalized()   # (behind him on hard)
		goal = w.torso.global_position + away.rotated(Vector3.UP, rng.randf_range(-0.6, 0.6)) * r
		if mode == "retreat":
			goal = c.pos() + away * num("lurker.retreat_m", 6.0)
		goal.y = c.pos().y
	var erupting := difficulty == "hard" and allowed().has("erupt") and c.moves.ready("erupt") and mode == "hunt"
	if erupting:
		goal = w.torso.global_position
		goal.y = c.pos().y
	var to := goal - c.pos()
	to.y = 0.0
	var stepm := specf("motion.burrow_mps", 2.5) * dt
	if mode == "retreat" and mode_t < specf("motion.submerge_s", 0.8) + num("lurker.under_s", 2.0):
		stepm *= 0.5
	if to.length() > 0.05:
		var p := c.pos() + to.normalized() * minf(stepm, to.length())
		c.set_pose(Transform3D(c.torso.global_basis, p))
		if int(clock / 0.25) != int((clock - dt) / 0.25):
			flash(Vector3(p.x, 0.02, p.z), Color("8a6a3a"), 0.18)   # (the ridge of dust running under the floor)
		return
	if mode == "retreat":
		set_mode("hunt")
		c.visual.visible = true   # (re-hunt shows it; the next frame hides it again and picks a spot)
		return
	if erupting and start("erupt"):
		set_mode("fight")
		c.visual.visible = true
		c.torso.freeze = false
		return
	c.visual.visible = true
	c.torso.freeze = false
	flash(c.pos(), Color("8a6a3a"), specf("motion.emerge_crater_m", 0.6))
	cue("emerge")
	set_mode("emerge")


# --------------------------------------------------------------------------------------------------------------------- moves

func begin(id: String) -> void:
	match id:
		"ankle_snare":
			var limb: VoxelPart = Ordinary._ankle(c)
			c.memory.ankle = limb
			snare_at = limb.global_position if limb != null else target.torso.global_position
			c.memory.target = snare_at
			flash(Vector3(snare_at.x, 0.02, snare_at.z), Color("8ed73d"), 0.4)
		"thorn_cradle":
			flash(c.pos(), Color("8ed73d"), 0.6)
		"erupt":
			snare_at = target.torso.global_position
			flash(Vector3(snare_at.x, 0.02, snare_at.z), Color("8a6a3a"), specf("attacks.erupt.radius_m", 0.8))
	cue({"ankle_snare": "snare", "thorn_lash": "lash", "burr_volley": "burr", "erupt": "rumble"}.get(id, "creak"))


func move_step(id: String, ph: String, dt: float) -> void:
	_face(dt)
	# In the Master encounter the first green flash fixes the end of
	# the ridge. Running out of that patch buys a shot at the stalk.
	if id == "ankle_snare" and ph == "tell" and not (lesson and d.challenge):
		var limb: VoxelPart = c.memory.get("ankle")
		if limb != null and is_instance_valid(limb) and c.telegraph > num("lurker.snare_track_s", 0.2):
			snare_at = limb.global_position   # (the ridge follows the foot until its last 0.2 s)


func _on_phase(id: String, ph: String) -> void:
	match [id, ph]:
		["ankle_snare", "active"]:
			if lesson and c.age < lesson.safe_until:
				return
			var limb: VoxelPart = c.memory.get("ankle")
			var w := wiz()
			if limb == null or not is_instance_valid(limb) or w == null:
				return
			var foot := limb.global_position
			var off := Vector2(foot.x - snare_at.x, foot.z - snare_at.z).length()
			var airborne := d != null and is_instance_valid(d) and CastBody.stance(d.wizard) == CastContext.AIRBORNE
			if off >= num("lurker.dodge_m", 0.85) or airborne:
				note("snare_missed")
				if lesson and d.challenge:
					lesson.released()
				return
			c.memory.snared_until = c.age + float(c.moves.list.ankle_snare.active_s)
			c.memory.mount = c.torso.to_local(c.part_target("root_fan"))
			stab_t = 0.0
			note("snared")
			if d != null and is_instance_valid(d):
				Ordinary._drag(c, 0.0)
		["ankle_snare", "recover"]:
			if snared():
				var limb: VoxelPart = c.memory.get("ankle")
				blow(wiz(), limb, specf("attacks.ankle_snare.push.J_Ns", 45.0), "blunt", "nature", c.pos())
				note("jerk")
		["thorn_cradle", "recover"]:
			var w := wiz()
			if w != null and flat_to(w.torso.global_position) <= float(c.moves.list.thorn_cradle.range_m[1]) + num("lurker.cradle_slack_m", 0.5):
				var torso: VoxelPart = w.torso as VoxelPart
				blow(w, torso, specf("attacks.thorn_cradle.push.J_Ns", 110.0), "blunt", "nature", c.pos() + Vector3.DOWN * 0.5)
				note("fling")
			if d != null and is_instance_valid(d) and c.memory.has("mount"):
				Ordinary._release(c)
		["burr_volley", "active"]:
			var w := wiz()
			if w != null:
				var pod := c.part_target("shoots") if c.active_part("shoots") else c.part_target("snare")
				missiles(pod, w.torso.global_position, "thorn", int(num("lurker.burrs", 3)), num("lurker.burr_fan_deg", 12.0),
					num("lurker.burr_mps", 14.0), num("lurker.burr_kg", 0.02), num("lurker.burr_size_m", 0.05))
		["erupt", "active"]:
			blast(snare_at, specf("attacks.erupt.push.J_Ns", 80.0), specf("attacks.erupt.radius_m", 0.8), "nature", "stab")
		[_, "interrupted"]:
			if d != null and is_instance_valid(d) and c.memory.has("mount") and id == "thorn_cradle":
				Ordinary._release(c)


## Thorn stabs while snared: J 2 every 0.5 s on the held shin.
func _stabs(dt: float) -> void:
	stab_t += dt
	if stab_t < num("lurker.stab_every_s", 0.5):
		return
	stab_t = 0.0
	var limb: VoxelPart = c.memory.get("ankle")
	if limb != null and is_instance_valid(limb):
		blow(wiz(), limb, num("lurker.stab_J", 2.0), "stab", "nature", c.pos())


## Only the lash and the cradle are contact (the snare, volley and erupt land through their own path).
func _volume(_c: Creature, mv: Dictionary) -> Array:
	var id := String(c.moves.cur.get("id", ""))
	if id == "thorn_lash":
		var tip := c.part_target("snare") if c.active_part("snare") else c.pos()
		var fwd := c.torso.global_basis.z.slide(Vector3.UP).normalized()
		return [c.pos() + fwd * (float(c.moves.list.thorn_lash.range_m[1]) - 0.4) + Vector3.UP * (tip.y - c.pos().y) * 0.5, 0.45]
	return [c.pos() + Vector3.DOWN * 50.0, 0.01]


func _landed(id: String, _f: Fighter, _part: VoxelPart, J: float) -> void:
	note("landed:%s:%.1f" % [id, J])
	if id == "thorn_lash" and snared():
		blow(wiz(), _part, J * (num("lurker.lash_snared_k", 1.25) - 1.0), "blunt", "nature")


func on_knock(info: Dictionary) -> void:
	var t := int(info.get("tier", 0))
	var school := String(info.get("school", ""))
	if t >= KnockbackModel.STAGGER:
		staggers.append(clock)
		if c.moves.busy() and String(c.moves.cur.id) in ["thorn_cradle", "thorn_lash", "burr_volley", "ankle_snare"]:
			c.moves.interrupt("stagger")
			note("cancelled")
	if (school == "fire" or bool(info.get("cut", false)) or school == "blades") and c.memory.has("mount") and d != null and is_instance_valid(d):
		Ordinary._release(c)
		note("snare_freed")
	if school == "fire":
		hold("burning", num("lurker.burn_s", 2.0))
		c.moves.interrupt("burning")
		set_mode("burning")
	if school == "telekinesis" and t >= KnockbackModel.STAGGER and mode == "fight":
		c.moves.interrupt("uprooted")
		if d != null and is_instance_valid(d) and c.memory.has("mount"):
			Ordinary._release(c)
		set_mode("uprooted")
		c.kick(Vector3.UP * c.total_mass() * num("lurker.uproot_mps", 1.5))
