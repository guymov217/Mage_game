class_name MirrorShardBrain
extends SmallABrain
## Mirror shard (docs/bestiary/mirror_shard.md): a heavy glass body (138 kg) that moves only by pivot steps (gather 0.15 s, a 1 m
## hop at 2.4 m/s up, a quarter turn, the catch), keeps its face facet (rig "blue") to the target and circles him at 3-6 m.
##   reflect        its puzzle (Ordinary._mirror_hit): a light spell on a facet is stored and the shard aligns (the trial's tell),
##                  then sends it back along the mirror law (Ordinary.fire) - counted down here (legacy)
##   glint_flash    a light within 6 m: it dishes its facets (0.4 s) and throws a 4 degree glint at his head: dazzled 1 s
##                  (disrupt "dazzle"), then 3 s immune
##   splinter_spray rears back, splinters lift (0.45 s): 3 glass splinters (0.21 kg at 16 m/s, 8 degree fan) that lodge; 6 in all
##   edge_rake      edges out (0.35 s), a spinning lunge (1.5 m, 0.6 m of edges): J 18.66 cut; on the wand forearm a 0.3 s tremor
##   flee           under 50% of its cells it hops away to 8 m and aligns there
##   reactions      stagger+ cancels; frost slows its pivots (frosted 3 s); sound sets it ringing (resonating, then its puzzle)
const DEF_ID := "mirror_shard"
const GLINT_DEG := 4.0  # Full cone, docs/bestiary/mirror_shard.md §4.
const PHASE_POSES := {
	"glint_flash_tell": "dish", "glint_flash_strike": "dish", "glint_flash_recover": "rest",
	"splinter_spray_tell": "gather", "splinter_spray_strike": "splay", "splinter_spray_recover": "rest",
	"edge_rake_tell": "edge_out", "edge_rake_strike": "edge_out", "edge_rake_recover": "rest",
}

var step_t := 0.0                 # the pivot step's clock (< 0: resting)
var step_dir := Vector3.ZERO
var ammo := 6
var dazzle_ok_at := -INF
var spin := 0.0
var paired := false  # Master Observatory only.
var mark := Vector3.INF


func setup() -> void:
	for id in ["glint_flash", "splinter_spray", "edge_rake"]:
		refine(id)
		var r: Variant = spec("attacks.%s.range_m" % id)
		if not r is Array:
			c.moves.list[id].range_m = [0.0, float(r)]
	c.moves.list.erase("reflect")   # (its puzzle's reflection runs through the trial's tell: never started by the brain)
	c.moves.list.edge_rake.hit.kind = "cut"
	c.moves.list.edge_rake.hit.radius_m = num("shard.rake_r_m", 0.6)
	c.moves.landed.connect(_landed)
	c.moves.volume = _volume
	ammo = int(num("shard.splinters", 6))
	var poses := alias_poses(spec("anim.poses", {}), {"face": [["blue", "y", 1.0]], "core": [["violet", "y", 1.0]]})
	make_anim(poses, PHASE_POSES)
	step_t = -1.0


func words() -> Dictionary:
	return {"reflect": "reflect", "spray": "splinter_spray", "rake": "edge_rake", "glint": "glint_flash"}


func pick_move() -> String:
	if not acquired():
		return ""
	if target == null or step_t >= 0.0:
		return ""
	if paired:
		if d.challenge.lane_due() or d.has_effect("dazzle"):
			return ""
		for other: Creature in d.active:
			if other != c and (other.moves.busy() or other.telegraph > 0.0):
				return ""
	var dist := flat_to(target.torso.global_position)
	var ok := allowed()
	if ok.has("edge_rake") and c.moves.ready("edge_rake") and dist <= float(c.moves.list.edge_rake.range_m[1]):
		return "edge_rake"
	if ok.has("glint_flash") and c.moves.ready("glint_flash") and _glint_ready() and _light_near() != null \
			and dist <= float(c.moves.list.glint_flash.range_m[1]):
		return "glint_flash"
	var r: Array = c.moves.list.splinter_spray.range_m
	if ok.has("splinter_spray") and c.moves.ready("splinter_spray") and ammo > 0 and dist >= float(r[0]) and dist <= float(r[1]):
		return "splinter_spray"
	return ""


func _glint_ready() -> bool:
	return d.clock >= d.challenge.glint_after if paired else clock >= dazzle_ok_at


func _can_flash(at: Vector3) -> bool:
	if not mark.is_finite() or not _glint_ready() or d.warded() or not in_view():
		return false
	var src := c.part_target("blue")
	if src.direction_to(at).dot(src.direction_to(mark)) < cos(deg_to_rad(GLINT_DEG*0.5)):
		return false
	var q := PhysicsRayQueryParameters3D.create(src,at,VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | SpellLayers.LAYER_SPELL)
	q.collide_with_areas = true
	q.hit_from_inside = true
	return c.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _light_near() -> Light3D:
	var tree := c.get_tree()
	if tree == null:
		return null
	var best: Light3D = null
	for n in tree.get_nodes_in_group("lights") + (c.get_viewport().find_children("*", "OmniLight3D", true, false) if c.get_viewport() != null else []):
		if n is Light3D and (n as Light3D).visible and (n as Node3D).global_position.distance_to(c.pos()) <= num("shard.glint_light_m", 6.0):
			best = n
			break
	return best


func tick(dt: float) -> void:
	if not head(dt):
		return
	if legacy(dt, Ordinary):
		go("align")
		_face(dt)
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
	var id := pick_move()
	if id != "" and start(id):
		go("attack")
		return
	_pivot(dt)


## Pivot steps: gather (0.15 s), a 1 m hop at 2.4 m/s up with a quarter turn, the catch; circle at 3-6 m, flee to 8 m when broken.
func _pivot(dt: float) -> void:
	var period := specf("motion.hop_period_s", 1.0) * (num("shard.frost_slow", 2.0) if until("frosted") else 1.0)
	var to := target.torso.global_position - c.pos()
	to.y = 0.0
	var dist := to.length()
	var ring: Array = spec("motion.circle_m", [3.0, 6.0])
	var fleeing := c.lost_fraction() >= num("shard.flee_lost", 0.5)
	go("flee" if fleeing else "pivot_step")
	if step_t < 0.0:
		step_t = 0.0
		var away := -to.normalized() if dist > 0.01 else Vector3.BACK
		var tangent := away.cross(Vector3.UP).normalized() * (1.0 if c.serial % 2 == 0 else -1.0)
		if fleeing and dist < num("shard.flee_m", 8.0):
			step_dir = away
		elif dist < float(ring[0]):
			step_dir = (away + tangent * 0.5).normalized()
		elif dist > float(ring[1]):
			step_dir = (-away + tangent * 0.3).normalized()
		else:
			step_dir = tangent
		c.anim.play_state("pivot_step")
	step_t += dt
	var gather := specf("motion.gather_s", 0.15)
	if step_t < gather:
		_face(dt)
		return
	if step_t - dt < gather:
		var v := step_dir * specf("motion.hop_m", 1.0) / maxf(0.2, period * 0.5) + Vector3.UP * specf("motion.hop_up_mps", 2.4)
		c.kick((v - c.torso.linear_velocity) * c.total_mass())
		cue("hop")
	if step_t >= period:
		step_t = -1.0
		_face(dt)


func begin(id: String) -> void:
	if paired:
		mark = Vector3.INF
		if id == "glint_flash":
			var face := part_of(target,["head"],target.torso.global_position)
			mark = face.global_position if face != null else target.torso.global_position
		elif id == "splinter_spray":
			mark = target.torso.global_position
	cue({"glint_flash": "glint", "splinter_spray": "splinter", "edge_rake": "rake"}.get(id, "glint"))
	if id == "glint_flash":
		flash(c.part_target("blue"), Color("fff6d8"), 0.2)


func move_step(id: String, ph: String, dt: float) -> void:
	if id == "edge_rake" and ph == "active":
		spin += dt * num("shard.rake_spin_rps", 3.0) * TAU
		shape(Vector3.ONE, Vector3(0, spin, 0))
		var to := target.torso.global_position - c.pos()
		to.y = 0.0
		c.seek(c.pos() + to.normalized() * 1.0, specf("attacks.edge_rake.range_m", 1.5) / maxf(0.1, float(c.moves.list.edge_rake.active_s)), dt)
	else:
		_face(dt)


func _on_phase(id: String, ph: String) -> void:
	match [id, ph]:
		["glint_flash", "active"]:
			var w := wiz()
			var lamp := _light_near()
			if w != null and lamp != null:
				var head: VoxelPart = part_of(w, ["head"], w.torso.global_position)
				var at := head.global_position if head != null else w.torso.global_position
				if paired and not _can_flash(at):
					return
				flash(at, Color("fff6d8"), 0.5)
				disrupt("dazzle", num("shard.dazzle_s", 1.0), 1.0)
				var gap := num("shard.dazzle_s", 1.0) + num("shard.dazzle_immune_s", 3.0)
				dazzle_ok_at = clock + gap
				if paired:
					# Count the protection once on the victim's clock, even
					# when a partner is staggered or the flashing shard breaks.
					d.challenge.glint_after = d.clock + gap
		["splinter_spray", "active"]:
			var w := wiz()
			if w != null and ammo > 0:
				var n := mini(int(num("shard.spray_count", 3)), ammo)
				ammo -= n
				var at := mark if paired and mark.is_finite() else w.torso.global_position
				missiles(c.part_target("blue"), at, "glass_shard", n, num("shard.spray_fan_deg", 8.0),
					specf("attacks.splinter_spray.push.speed_mps", 16.0), specf("attacks.splinter_spray.push.mass_kg", 0.21),
					num("shard.splinter_size_m", 0.06))
		["edge_rake", "recover"], ["edge_rake", "interrupted"]:
			unshape()
			spin = 0.0


## The rake's spinning edges: a 0.6 m ring of facets carried along its lunge toward him.
func _volume(_c: Creature, mv: Dictionary) -> Array:
	if paired and c.moves.cur.get("id","") != "edge_rake":
		return [Vector3.ZERO,0.0]  # Glint and glass have their own contact.
	var w := wiz()
	var to := (w.torso.global_position - c.pos()) if w != null else Vector3.ZERO
	to.y = 0.0
	var reach := minf(to.length(), float(c.moves.list.edge_rake.range_m[1]) - float(mv.hit.radius_m) * 0.5)
	var at := c.pos() + to.normalized() * maxf(0.0, reach)
	if w != null:
		at.y = lerpf(c.pos().y, w.torso.global_position.y, 0.7)   # (the face facet's edge sweeps at his chest)
	return [at, float(mv.hit.radius_m)]


func _landed(id: String, f: Fighter, part: VoxelPart, J: float) -> void:
	note("landed:%s:%.2f" % [id, J])
	if id == "edge_rake" and part == wand_fore(f) and drawing():
		disrupt("tremor", num("shard.rake_tremor_s", 0.3), num("shard.rake_tremor", 0.02))


func on_knock(info: Dictionary) -> void:
	var school := String(info.get("school", ""))
	if int(info.get("tier", 0)) >= KnockbackModel.STAGGER and c.moves.busy():
		c.moves.interrupt("stagger")
		note("cancelled")
	match school:
		"ice":
			hold("frosted", num("shard.frost_s", 3.0))
		"sound":
			hold("resonating", num("shard.resonate_s", 1.5))
