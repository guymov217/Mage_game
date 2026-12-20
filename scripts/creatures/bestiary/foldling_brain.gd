class_name FoldlingBrain
extends SmallABrain
## Foldling (docs/bestiary/foldling.md): the kept trial loop (Chapter._paper: reading the drawn school and folding to answer it,
## burning, soaking, gripping, crumpling, falling, the sheet and the box holds, the frog's hops and the crane's circling) runs
## under this brain, which owns its attacks, form by form, as CreatureMoves (a tell of 0.3 s+ on every tier):
##   crane_dive    neck pulled back, wings up (crane_dive_v), then a straight dive at the wand hand at 7 m/s: the wing edge cuts
##                 (J 12.6, a paper cut), the stroke trembles; two dives and it folds to a frog
##   crane_slice   it banks on edge (body roll 1.3 rad) and passes the wizard at 1.95 m, the wing's edge drawn across him (J 1.62 cut)
##   frog_pounce   crouch (frog_crouch), extend (frog_extend) into a 5 m/s pounce (J 9 and a tremor); after it, it folds to a box
##   frog_kick     a wizard behind it: both hind legs kick back (J 7.2) and the frog springs 1.5 m away
##   box_snap      the box's lid snaps open (J 4 blast of 1.2 m) and it unfolds to a frog at once
##   box_ram       the box rolls at him end over end and rams (J 7.2)
##   lift          a crane flies on its wing paper: under 90% of its wing cells it cannot hold the air and falls (Chapter: m.fallen)
const DEF_ID := "foldling"
const FORMS := {"foldling_crane": "crane_", "foldling_frog": "frog_", "foldling_box": "box_", "foldling_sheet": "sheet_"}
const PHASE_POSES := {
	"crane_dive_tell": "crane_dive_v", "crane_dive_strike": "crane_dive_v", "crane_dive_recover": "crane_glide",
	"crane_slice_tell": "crane_up", "crane_slice_strike": "crane_bank_edge", "crane_slice_recover": "crane_glide",
	"frog_pounce_tell": "frog_crouch", "frog_pounce_strike": "frog_extend", "frog_pounce_recover": "frog_sit",
	"frog_kick_tell": "frog_crouch", "frog_kick_strike": "frog_kick", "frog_kick_recover": "frog_sit",
}

var aim := Vector3.ZERO           # the attack's line (flat)
var aim_at := Vector3.ZERO
var pass_side := 1.0


func setup() -> void:
	for id in ["crane_dive", "crane_slice", "frog_pounce", "frog_kick", "box_snap", "box_ram"]:
		refine(id, 0, {"can_sever": id.begins_with("crane")})
		var r := specf("attacks.%s.range_m" % id, 1.0)
		c.moves.list[id].range_m = [0.0, r]
	c.moves.list.crane_dive.hit.kind = "cut"
	c.moves.list.crane_slice.hit.kind = "cut"
	c.moves.volume = _volume
	c.moves.landed.connect(_landed)
	var poses := alias_poses(spec("anim.poses", {}), {"neck": [["neck_head", "x", 1.0]], "body": []})
	make_anim(poses, PHASE_POSES)
	c.anim.add_layer(_flap)


func words() -> Dictionary:
	return {"dive": "crane_dive", "slice": "crane_slice", "pounce": "frog_pounce", "kick": "frog_kick", "snap": "box_snap", "ram": "box_ram"}


func form() -> String:
	return String(FORMS.get(c.model_id, ""))


## The crane's wingbeat on its wing hinges (crane_up / crane_down at crane_beat_hz) while it flies and no move poses it.
func _flap(key: String, _axis: Vector3, t: float) -> float:
	if c.model_id != Chapter.CRANE or c.moves.busy() or bool(c.memory.get("fallen", false)):
		return 0.0
	var hz := float((c.memory.get("spec", {}) as Dictionary).get("motion", {}).get("crane_beat_hz", 2.0))
	var w := sin(TAU * hz * t)
	if key == "wing_l":
		return lerpf(-0.7, 0.9, 0.5 + 0.5 * w)
	if key == "wing_r":
		return -lerpf(-0.7, 0.9, 0.5 + 0.5 * w)
	return 0.0


func pick_move() -> String:
	if not acquired():
		return ""
	if target == null:
		return ""
	var f := form()
	var to := target.torso.global_position - c.pos()
	to.y = 0.0
	var fwd := c.torso.global_basis.z
	fwd.y = 0.0
	var behind := fwd.length() > 0.01 and to.length() > 0.01 and fwd.normalized().dot(to.normalized()) < -0.5
	for id: String in allowed():
		if not id.begins_with(f) or not c.moves.ready(id):
			continue
		var at := hand() if id.begins_with("crane") else target.torso.global_position
		if not c.moves.in_range(id, at):
			continue
		if id == "frog_kick" and not behind:
			continue
		if id == "frog_pounce" and (behind or int(c.memory.get("hops", 0)) < int(num("foldling.pounce_after_hops", 3))):
			continue
		if id == "crane_slice" and flat_to(target.torso.global_position) < num("foldling.slice_min_m", 2.5):
			continue
		if rng.randf() <= float(tier.get("aggression", 0.75)):
			return id
	return ""


func tick(dt: float) -> void:
	if not head(dt):
		return
	var m := c.memory
	_lift()
	var kept := String(m.get("fold_target", "")) != "" or Chapter.gripping(c) or not Chapter._free_to_move(c) \
		or bool(m.get("fallen", false)) or float(m.get("flying_until", 0.0)) > 0.0 or float(m.get("crumpled", 0.0)) > 0.0
	if kept and c.moves.busy():
		c.moves.interrupt("fold")   # (its form's answer to a spell comes first: a fold, a grip, a fall, a lock)
	if c.moves.busy():
		go("attack")
		Chapter._burn(c)
		if Chapter._paper_dead(c):
			return
		move_step(String(c.moves.cur.id), String(c.moves.cur.phase), dt)
		return
	if c.rx != null and c.rx.lying():
		go("down")
		Chapter._paper(c, dt)
		return
	if c.rx != null and c.rx.busy():
		go("hurt")
		if kept:
			Chapter._paper(c, dt)   # (a fold, a grip or a fall goes on through a flinch)
		return
	target = wiz()
	if not kept and target != null:
		var id := pick_move()
		if id != "" and start(id):
			go("attack")
			return
	go({"foldling_crane": "approach", "foldling_frog": "approach", "foldling_box": "strafe", "foldling_sheet": "idle"}.get(c.model_id, "idle") if not kept else "fold")
	c.next_attack = INF
	Chapter._paper(c, dt)


## Wing paper is lift: under foldling.lift_min of its wing cells a crane cannot fly (it falls and folds to a frog on landing).
func _lift() -> void:
	if c.model_id != Chapter.CRANE:
		return
	var have := 0.0
	var had := 0.0
	for k: String in c._stock:
		if "wing" in k:
			had += float(c._stock[k])
			have += float(c._remaining.get(k, 0))
	if had > 0.0 and have / had < num("foldling.lift_min", 0.9) and not bool(c.memory.get("fallen", false)):
		c.memory.fallen = true
		c.moves.interrupt("lift")
		note("lift_lost")


func begin(id: String) -> void:
	aim_at = hand() if id.begins_with("crane") else target.torso.global_position
	aim = aim_at - c.pos()
	aim.y = 0.0
	aim = aim.normalized() if aim.length() > 0.01 else Vector3.FORWARD
	pass_side = 1.0 if rng.randf() < 0.5 else -1.0
	cue({"crane_dive": "dive", "frog_pounce": "hop", "box_snap": "snap", "box_ram": "tumble"}.get(id, "wing"))


func move_step(id: String, ph: String, dt: float) -> void:
	var s: Dictionary = c.memory.get("spec", {})
	match ph:
		"tell":
			c.face(aim_at, dt)
			if id.begins_with("crane"):
				c.seek(Vector3(c.pos().x, float(s.get("motion", {}).get("crane_alt_m", [1.6, 2.2])[1]), c.pos().z), 1.0, dt)
				c.torso.gravity_scale = 0.0
			if id == "crane_slice":
				shape(Vector3.ONE, Vector3(0, 0, pass_side * specf("anim.poses.crane_bank_edge.body.roll", 1.3) * minf(1.0, since * 3.0)))
		"active":
			match id:
				"crane_dive":
					var to := hand() - c.pos()
					_drive(to.normalized() * specf("attacks.crane_dive.dive_mps", 7.0))
				"crane_slice":
					var side := aim.cross(Vector3.UP).normalized() * pass_side
					var goal := aim_at + side * specf("attacks.crane_slice.pass_m", 1.95) + aim * 2.0
					_drive((goal - c.pos()).normalized() * specf("attacks.crane_slice.speed_mps", 6.0))
				"frog_pounce", "box_ram":
					if since < dt * 1.5:
						var v := aim * specf("attacks.%s.push.speed_mps" % id, 5.0) + Vector3.UP * num("foldling.pounce_up_mps", 2.0)
						_drive(v if id == "frog_pounce" else aim * specf("attacks.box_ram.push.speed_mps", 3.0))
				"frog_kick":
					if since < dt * 1.5:
						_drive(-aim * num("foldling.kick_spring_mps", 3.5) + Vector3.UP * num("foldling.pounce_up_mps", 2.0))
		"recover":
			if id.begins_with("crane"):
				c.torso.gravity_scale = 0.0
				c.seek(c.pos() + aim * 0.5 + Vector3.UP * 0.4, 1.5, dt)


func _drive(v: Vector3) -> void:
	c.kick((v - c.torso.linear_velocity) * c.total_mass())


func _on_phase(id: String, ph: String) -> void:
	var m := c.memory
	match ph:
		"active":
			since = 0.0
			if id == "box_snap":
				blast(c.pos(), specf("attacks.box_snap.push.J_Ns", 4.0), specf("attacks.box_snap.range_m", 1.2), "beasts", "push")
				cue("snap")
		"recover":
			if id == "crane_slice":
				unshape()
		"done", "interrupted":
			unshape()
			c.telegraph = 0.0
			c.next_attack = INF
			if ph == "interrupted":
				return
			match id:
				"crane_dive":
					m.dives = int(m.get("dives", 0)) + 1
					if int(m.dives) >= int(num("foldling.dives_to_frog", 2)):
						Chapter._fold(c, Chapter.FROG)
				"frog_pounce":
					m.hops = 0
					Chapter._fold(c, Chapter.BOX)
				"box_snap":
					Chapter._fold(c, Chapter.FROG, true)


## The move's volume: the crane's wing edge or the frog's feet, at the body (its paper is the blow).
func _volume(_c: Creature, mv: Dictionary) -> Array:
	var id := String(c.moves.cur.get("id", ""))
	var r := maxf(0.18, c.extent.length() * 0.45)
	match id:
		"crane_slice":
			var side := aim.cross(Vector3.UP).normalized() * -pass_side
			return [c.pos() + side * c.extent.x * 1.2, maxf(0.25, c.extent.x)]
		"frog_kick":
			return [c.pos() - aim * c.extent.z, r]
	return [c.pos() + aim * r * 0.5, r]


func _landed(id: String, _f: Fighter, _part: VoxelPart, J: float) -> void:
	note("landed:%s:%.2f" % [id, J])
	var s: Dictionary = (c.memory.get("spec", {}) as Dictionary).get("attacks", {}).get("crane_dive", {})
	if id in ["crane_dive", "frog_pounce"] and drawing():
		disrupt("tremor", float(s.get("flinch_s", 0.4)), float(s.get("flinch_tremor", 0.5)))


func on_knock(info: Dictionary) -> void:
	# Stagger+ cancels its attack (REACTIONS.md: foldling); fire, water, air, ice and telekinesis change its form (Chapter's hit).
	if int(info.get("tier", 0)) >= KnockbackModel.STAGGER and c.moves.busy():
		c.moves.interrupt("stagger")
		note("cancelled")
