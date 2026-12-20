class_name InkDropsBrain
extends SmallABrain
## Ink drops (docs/bestiary/ink_drops.md): the kept trial loop (Chapter._ink: seek and hop, merge, regather, dried, frozen, held,
## the leap's wand splash) runs under this brain, which owns WHEN it attacks and adds what the trial lacked:
##   leap_splash   the coil is a CreatureMoves tell (0.45 s small / 0.7 s great, tier-scaled, never under 0.3), the leap is
##                 Chapter.fire's arc; the drop's body is the hit volume (J 7.2 a unit, the splash on the wand hand)
##   ink_wave      a great drop (4+ units) at a still wizard in view within 3 m flattens (0.6 s), then slides along the floor at
##                 4 m/s: J 7.68 on the shins, boots slick (walk -15% for 2 s), stains the hem
##   ceiling_drip  a drop beside a ledge of 1.5 m+ climbs (0.4 m/s), perches as a hanging bead and drops on a wizard passing under:
##                 a teardrop tell (0.4 s), J 6.48 on the hand or hat, accuracy -0.1 for 5 s; a perch that breaks drops it harmlessly
##   hop squash    each hop's drawing keys 0.75 (crouch) -> 1.15 (take-off) -> 0.7 (land) -> 1.0 (CreatureVisual memory.shape_k)
##   reactions     a cut splits it in two (one stage); stagger+ cancels a coil; any hit in a merge breaks it and stuns both; a
##                 knockdown smears it flat and it regathers (1.2 / 1.5 s); thrown into a wall at 5.5 m/s it splats (Chapter._wall)
const DEF_ID := "ink_drops"
const KEPT := ["held", "pooled", "dried", "frozen", "regather", "gather", "merge"]

var perch := Vector3.INF          # the ledge top it climbs to (ceiling_drip)
var perch_body: Object = null
var hop_t := -1.0                 # the hop squash's clock (s since take-off; < 0 none)
var wave_dir := Vector3.ZERO
var last_hop := 0.0


func setup() -> void:
	var big := 1 if great() else 0
	refine("leap_splash", big)
	refine("ink_wave")
	refine("ceiling_drip", big)
	c.moves.list.leap_splash.range_m = [0.0, specf("attacks.leap_splash.range_m", 3.5, big)]
	c.moves.list.ink_wave.range_m = [0.0, specf("attacks.ink_wave.range_m", 3.0)]
	c.moves.list.ceiling_drip.range_m = [0.0, num("ink.drip_under_m", 1.0)]
	c.moves.volume = _volume
	c.anim = CreatureAnimator.new(c, {"states": def_states()})


func words() -> Dictionary:
	return {"leap": "leap_splash", "drip": "ceiling_drip", "wave": "ink_wave"}


func great() -> bool:
	return int(c.memory.get("units", 1)) > 1


func units() -> int:
	return int(c.memory.get("units", 1))


func pick_move() -> String:
	if not acquired():
		return ""
	var m := c.memory
	if target == null or String(m.get("state", "seek")) != "seek":
		return ""
	var h := hand()
	var ok := allowed()
	if ok.has("ink_wave") and c.moves.ready("ink_wave") and units() >= int(num("ink.wave_units", 4)) and target_still() \
			and flat_to(target.torso.global_position) <= float(c.moves.list.ink_wave.range_m[1]) and in_view():
		return "ink_wave"
	if ok.has("leap_splash") and c.moves.ready("leap_splash"):
		var big := 1 if great() else 0
		refine("leap_splash", big)   # (the form's own tell: 0.45 s small, 0.7 s great)
		c.moves.list.leap_splash.range_m = [0.0, specf("attacks.leap_splash.range_m", 3.5, big)]
		if c.pos().distance_to(h) <= float(c.moves.list.leap_splash.range_m[1]):
			return "leap_splash"
	return ""


func tick(dt: float) -> void:
	if not head(dt):
		return
	var m := c.memory
	if c.rx != null and c.rx.lying():
		go("down")
		shape(Vector3(1.35, 0.45, 1.35))   # (smeared flat while down)
		m.smeared = true
		return
	if bool(m.get("smeared", false)):
		m.erase("smeared")
		unshape()
		Chapter._regather(c)
		m.resume = c.age + specf("attacks.leap_splash.recover_s", 1.2, 1 if great() else 0)
		note("regather")
	if c.moves.busy():
		go("attack")
		move_step(String(c.moves.cur.id), String(c.moves.cur.phase), dt)
		return
	if perch != Vector3.INF:
		_perched(dt)
		return
	var st := String(m.get("state", "seek"))
	if st in KEPT:
		go({"pooled": "idle", "held": "hurt", "dried": "hurt", "frozen": "hurt"}.get(st, st))
		Chapter._ink(c, dt)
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
	if allowed().has("ceiling_drip") and c.moves.ready("ceiling_drip") and _find_perch():
		go("climb")
		return
	go("approach")
	var hop_before := float(m.get("hop", 0.0))
	Chapter._ink(c, dt)
	if float(m.get("hop", 0.0)) != hop_before:
		hop_t = 0.0
	_hop_shape(dt)


## The hop's squash keys (design: 0.75 crouch -> 1.15 take-off -> 0.7 land -> 1.0).
func _hop_shape(dt: float) -> void:
	if hop_t < 0.0:
		return
	hop_t += dt
	var keys: Array = list("ink.hop_keys")
	if keys.is_empty():
		keys = [[0.0, 0.75], [0.08, 1.15], [0.3, 0.7], [0.42, 1.0]]
	var k := 1.0
	for i in range(keys.size() - 1):
		if hop_t >= float(keys[i][0]) and hop_t < float(keys[i + 1][0]):
			var u := (hop_t - float(keys[i][0])) / maxf(0.001, float(keys[i + 1][0]) - float(keys[i][0]))
			k = lerpf(float(keys[i][1]), float(keys[i + 1][1]), u)
	if hop_t >= float(keys[-1][0]):
		hop_t = -1.0
		unshape()
		return
	shape(Vector3(1.0 / sqrt(k), k, 1.0 / sqrt(k)))


func begin(id: String) -> void:
	var m := c.memory
	match id:
		"leap_splash":
			m.state = "coil"
			m.target = hand()
			cue("coil")
			shape(Vector3(1.15, 0.7, 1.15))
		"ink_wave":
			m.state = "wave"
			var to := target.torso.global_position - c.pos()
			to.y = 0.0
			wave_dir = to.normalized() if to.length() > 0.01 else Vector3.FORWARD
			cue("coil")
			shape(Vector3(1.4, 0.55, 1.4))
		"ceiling_drip":
			m.state = "drip"
			shape(Vector3(0.8, 1.45, 0.8), Vector3.ZERO, -0.08)   # (the teardrop forming)


func move_step(id: String, ph: String, dt: float) -> void:
	var m := c.memory
	match id:
		"leap_splash":
			if ph == "tell":
				m.target = hand()
				c.face(m.target, dt)
			else:
				Chapter._ink(c, dt)   # (the leap's own flight and wand splash)
		"ink_wave":
			if ph == "active":
				var v := wave_dir * specf("attacks.ink_wave.push.speed_mps", 4.0)
				var dv := Vector3(v.x, 0.0, v.z) - Vector3(c.torso.linear_velocity.x, 0.0, c.torso.linear_velocity.z)
				c.kick(dv * c.total_mass())
				if int(clock * 10.0) != int((clock - dt) * 10.0):
					c.visual.stain(Vector3(c.pos().x, 0.0, c.pos().z), Vector3.UP, num("ink.wave_stain_m", 0.35))
		"ceiling_drip":
			if ph == "active":
				c.torso.freeze = false
				c.torso.gravity_scale = 1.0


func _on_phase(id: String, ph: String) -> void:
	var m := c.memory
	match [id, ph]:
		["leap_splash", "active"]:
			unshape()
			m.target = hand()
			Chapter.fire(c)
			c.next_attack = INF
			cue("leap")
		["leap_splash", "interrupted"], ["ink_wave", "interrupted"], ["ceiling_drip", "interrupted"]:
			unshape()
			if String(m.get("state", "")) in ["coil", "wave", "drip"]:
				m.state = "seek"
			c.next_attack = INF
			_leave_perch()
		["ink_wave", "active"]:
			shape(Vector3(1.6, 0.4, 1.6))
			cue("splash_other")
		["ink_wave", "recover"], ["ceiling_drip", "recover"]:
			unshape()
		["ink_wave", "done"], ["ceiling_drip", "done"]:
			m.state = "seek"
			c.next_attack = INF
		["ceiling_drip", "active"]:
			unshape()
			_leave_perch()
			cue("leap")


## The move's volume: the drop's own body (it is the blow), a little wider for the wave's front.
func _volume(_c: Creature, mv: Dictionary) -> Array:
	var r := maxf(0.12, c.torso.half_ext.x * 1.1)
	if String(c.moves.cur.get("id", "")) == "ink_wave":
		return [c.pos() + wave_dir * r * 0.5 + Vector3.DOWN * 0.05, r * 1.3]
	if String(c.moves.cur.get("id", "")) == "leap_splash":
		r += specf("attacks.leap_splash.splash_radius_m", 0.4, 1 if great() else 0) * 0.5
	return [c.pos(), r]


# ------------------------------------------------------------------------------------------------------------- ceiling drip

## A ledge 1.5 m+ up within reach (a ray down onto a top beside it) that the wizard's path runs under.
func _find_perch() -> bool:
	if not is_instance_valid(c.torso) or not c.torso.is_inside_tree():
		return false
	var space := c.get_world_3d().direct_space_state
	var reach := num("ink.perch_seek_m", 2.0)
	var lo := specf("attacks.ceiling_drip.perch_min_m", num("ink.perch_min_m", 1.5))
	for i in 8:
		var off := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8.0) * reach
		var top := c.pos() + off + Vector3.UP * num("ink.perch_probe_m", 3.5)
		var q := PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 3.4, VoxelPart.LAYER_WORLD)
		var hit := space.intersect_ray(q)
		if hit.is_empty() or (hit.position as Vector3).y < lo or (hit.normal as Vector3).y < 0.7:
			continue
		perch = hit.position
		perch_body = hit.get("collider")
		c.memory.state = "climb"
		note("climb")
		return true
	return false


func _perched(dt: float) -> void:
	var m := c.memory
	if perch_body == null or not is_instance_valid(perch_body) or (perch_body is Node and not (perch_body as Node).is_inside_tree()) \
			or (perch_body is RigidBody3D and not (perch_body as RigidBody3D).freeze and (perch_body as RigidBody3D).linear_velocity.length() > 0.3):
		note("perch_broke")
		_leave_perch()
		return
	if String(m.get("state", "")) == "climb":
		go("climb")
		var to := perch + Vector3.UP * c.torso.half_ext.y - c.pos()
		if to.length() < 0.08:
			m.state = "perch"
			c.torso.linear_velocity = Vector3.ZERO
			c.torso.freeze = true
			shape(Vector3(0.9, 1.2, 0.9), Vector3.ZERO, -0.05)
			note("perch")
			return
		c.torso.gravity_scale = 0.0
		var v := to.normalized() * num("ink.climb_mps", 0.4)
		c.kick((v - c.torso.linear_velocity) * c.total_mass())
		return
	go("perch")
	target = wiz()
	if target == null:
		return
	var below := hand()
	if Vector2(below.x - c.pos().x, below.z - c.pos().z).length() <= float(c.moves.list.ceiling_drip.range_m[1]) and c.moves.ready("ceiling_drip"):
		start("ceiling_drip")


func _leave_perch() -> void:
	if perch == Vector3.INF:
		return
	perch = Vector3.INF
	perch_body = null
	c.torso.freeze = false
	c.torso.gravity_scale = 1.0


# ---------------------------------------------------------------------------------------------------------------- reactions

func on_knock(info: Dictionary) -> void:
	var m := c.memory
	var t := int(info.get("tier", 0))
	var st := String(m.get("state", ""))
	if st in ["gather", "merge"]:
		# Any hit in a merge breaks it and stuns both (REACTIONS.md: ink drops).
		var mate: Creature = Chapter._near(c, false)
		Chapter._regather(c)
		if mate != null and String(mate.memory.get("state", "")) in ["gather", "merge"]:
			Chapter._regather(mate)
		note("merge_broken")
	if t >= KnockbackModel.STAGGER and c.moves.busy() and String(c.moves.cur.id) == "leap_splash" and String(c.moves.cur.phase) == "tell":
		c.moves.interrupt("stagger")
		note("coil_cancelled")
	if bool(info.get("cut", false)) or String(info.get("school", "")) == "blades":
		# A cut splits it in two (one stage): a great drop parts along the blade; one unit is cut in half and dies as a stain.
		note("cut_split")
		if units() >= 2 and d != null and is_instance_valid(d):
			var n := units()
			var b: Creature = d.spawn(Chapter.INK, c.pos() + Vector3.RIGHT * c.extent.x, "ink_drop")
			if b != null:
				var kg := (c.torso as Creature.Core).material_kg
				Chapter._ink_size(b, n / 2, kg * float(n / 2) / float(n))
				Chapter._ink_size(c, n - n / 2, kg * float(n - n / 2) / float(n))
				Chapter._regather(b)
				Chapter._regather(c)
				var way: Vector3 = info.get("dir", Vector3.RIGHT)
				var side := way.cross(Vector3.UP).normalized() if way.cross(Vector3.UP).length() > 0.01 else Vector3.RIGHT
				b.kick(side * b.total_mass() * num("ink.cut_part_mps", 1.5))
				c.kick(-side * c.total_mass() * num("ink.cut_part_mps", 1.5))
		elif d != null and is_instance_valid(d):
			c.visual.stain(Vector3(c.pos().x, 0.0, c.pos().z), Vector3.UP, 0.3)
			d.defeat(c)
