extends "res://scripts/creatures/puzzles/puzzle.gd"
## The dry canal. Kind: a cause traced upstream. Clean water leaves the spring, a side runner turns it violet, and the wheel that
## would lift it to the seedling is stuck in dried ink. Stop the ink where it comes from, then let the wheel water the plant.
const SPRING := Vector3(0.3, 0.45, -4.1)
const MEET := Vector3(0.3, 0.16, -1.55)
const GRATE := Vector3(3.9, 0.45, -1.55)
const WHEEL := Vector3(0.3, 1.18, 2.1)
const SEED := Vector3(-1.5, 0.92, 0.4)
const RIM := 0.98
const VIOLET := Color("8d3fe0")
const STONE := Color("7b7f8f")
var blocked := false
var plug := ""            # what dams the runner: the school that did it, or "wall"
var plug_at := GRATE
var spin_t := -1e6        # the wheel was pushed
var foul_t := -1e6        # ink reached the seedling
var perk_t := -1e6        # water was poured on it
var dry_t := -1e6         # a wall stands in the clean canal
var _block_t := 0.0
var _rotor: Node3D
var _plant: Node3D
var _joints: Array[Node3D] = []
var _crust: VoxelShape
var _leaves: Array[MeshInstance3D] = []
var _clear: Array[MeshInstance3D] = []
var _foul: Array[MeshInstance3D] = []
var _runner: MeshInstance3D
var _angle := 0.0
var _last := 0.0


func _build() -> void:
	targets.assign([SEED, WHEEL, GRATE, Vector3(2.0, 0.14, -1.55)])
	overview = Vector3(0.6, 0.9, 0.0)
	_area(0, SEED + Y * 0.15, Vector3(0.62, 1.1, 0.62))
	_area(1, WHEEL, Vector3(0.8, 2.1, 2.1))
	_area(2, GRATE, Vector3(0.9, 1.1, 0.9))
	_area(3, targets[3], Vector3(2.6, 0.28, 0.75))


func clues() -> Array[String]:
	if not blocked:
		return [Loc.t("Follow the water back to where it turns violet."), Loc.t("Ink cannot pass something solid.")]
	return [Loc.t("Watch the wheel. The canal is clean now."), Loc.t("One good push will free it.")]


func answer() -> Dictionary:
	if completed >= 0.0:
		return {}
	if not blocked:
		return {"school": "earth", "form": "wall", "at": Vector3(2.3, 0.05, -1.55), "goal": Loc.t("Block the ink at the gold grate with an Earth Wall.")}
	return {"school": "air", "form": "bolt", "at": WHEEL, "goal": Loc.t("Spin the wheel with an Air Bolt.")}


func _strike(slot: int, spec: SpellSpec, p: Vector3, _v: Vector3) -> void:
	match slot:
		0:
			if has(spec, WET + GROWTH):
				perk_t = d.clock
			miss()
		1:
			if not has(spec, PUSH + HEAVY):
				miss()
			elif dry():
				spin_t = d.clock
				miss()
			elif blocked:
				spin_t = d.clock
				finish()
				sfx("scrape", WHEEL)
			else:
				spin_t = d.clock
				foul_t = d.clock + 1.0
				sfx("scrape", WHEEL)
				miss()
		_:
			if not blocked and has(spec, ["earth", "metal", "ice", "nature"]):
				_stop(spec.subject, Vector3(clampf(p.x, 0.9, GRATE.x - 0.3), 0.3, MEET.z))
			elif not blocked:
				miss()


func dry() -> bool:
	return d.clock - dry_t < num("dry_s")


func _stop(what: String, at: Vector3) -> void:
	blocked = true
	plug = what
	plug_at = at
	_block_t = d.clock
	sfx("thud", at)
	progress()


func _barrier(live: Dictionary) -> void:
	if not blocked and crosses(live, Vector3(0.75, 0, MEET.z), Vector3(4.2, 0, MEET.z)):
		_stop("wall", Vector3(clampf(live.center.x, 0.9, 3.7), 0.3, MEET.z))
	if crosses(live, SPRING, WHEEL):
		dry_t = d.clock
		miss()


## A stone pillar pushed up through the runner dams it as well as a wall does.
func _field(live: Dictionary, _dt: float) -> void:
	var top := pillar(live)
	if not blocked and top.is_finite() and top.x > 0.8 and top.x < 4.2 and absf(top.z - MEET.z) < live.spec.radius_m + 0.25:
		_stop("wall", Vector3(top.x, 0.3, MEET.z))


func _paint_room() -> void:
	# The spring.
	box(Vector3(SPRING.x, 0.5, SPRING.z - 0.35), Vector3(1.3, 1.0, 0.6), STONE)
	box(Vector3(SPRING.x, 1.04, SPRING.z - 0.35), Vector3(1.45, 0.14, 0.72), GOLD)
	box(Vector3(SPRING.x, 0.55, SPRING.z - 0.02), Vector3(0.5, 0.42, 0.14), Color("5fc4ff"), null, 0.8)
	# The canal bed, and the runner that joins it.
	for side: float in [-0.42, 0.42]:
		for z in 26:
			var at := Vector3(0.3 + side, 0.12, -4.0 + z * 0.27)
			if side > 0.0 and absf(at.z - MEET.z) < 0.36:
				continue
			box(at, Vector3(0.17, 0.25, 0.25), STONE.darkened(0.12 * (z % 3)))
		for x in 12:
			box(Vector3(0.86 + x * 0.27, 0.12, MEET.z + side * 0.86), Vector3(0.25, 0.25, 0.15), STONE.darkened(0.12 * (x % 3)))
	_clear.append(box(Vector3(0.3, 0.13, -2.85), Vector3(0.7, 0.06, 2.4), WATER, null, 0.5))
	_clear.append(box(Vector3(0.3, 0.13, 0.60), Vector3(0.7, 0.06, 4.5), WATER, null, 0.5))
	_foul.append(box(Vector3(0.3, 0.13, 0.60), Vector3(0.7, 0.06, 4.5), VIOLET, null, 0.6))
	_runner = box(Vector3(2.2, 0.13, MEET.z), Vector3(3.2, 0.06, 0.55), VIOLET, null, 0.8)
	# The ink cask behind its gold grate.
	pedestal(Vector3(GRATE.x + 0.35, 0.24, GRATE.z), 1.2)
	box(GRATE + Vector3(0.4, 0.22, 0), Vector3(0.9, 0.85, 0.95), Color("703c34"))
	box(GRATE + Vector3(0.4, 0.69, 0), Vector3(1.0, 0.12, 1.05), GOLD)
	box(GRATE + Vector3(-0.06, 0.08, 0), Vector3(0.06, 0.5, 0.6), VIOLET, null, 1.2)
	for i in 5:
		box(GRATE + Vector3(-0.12, 0.08, -0.28 + i * 0.14), Vector3(0.05, 0.56, 0.045), GOLD, null, 0.3)
	# The wheel, its frame and the gutter to the seedling.
	for x: float in [-0.52, 0.52]:
		box(Vector3(WHEEL.x + x, 0.6, WHEEL.z), Vector3(0.14, 1.2, 0.24), Color("703c34"))
		box(Vector3(WHEEL.x + x, 1.18, WHEEL.z), Vector3(0.18, 0.2, 0.34), GOLD)
	_rotor = pivot(WHEEL)
	for i in 8:
		var arm := pivot(Vector3.ZERO, _rotor)
		arm.rotation.x = i * PI / 4
		box(Y * RIM * 0.5, Vector3(0.09, RIM, 0.07), Color("703c34"), arm)
		box(Y * RIM, Vector3(0.62, 0.28, 0.08), Color("30a9a6") if i % 2 else Color("efe0b0"), arm)
	box(Vector3.ZERO, Vector3(0.8, 0.22, 0.22), GOLD, _rotor)
	var hoop := []
	for x: float in [-0.27, 0.27]:
		rim(hoop, X * x, RIM * 0.86, 0.11, BRASS, 0.0, X)
	part(hoop, Vector3.ZERO, _rotor)
	var crust := []
	for i in 46:
		var a := i * 2.4
		v(crust, Vector3(-0.28 + 0.14 * (i % 5), sin(a) * RIM * (0.35 + 0.6 * fposmod(i * 0.618, 1.0)), cos(a) * RIM * (0.35 + 0.6 * fposmod(i * 0.618, 1.0))), 0.15, Color("3b1c63") if i % 3 else VIOLET, 0.0)
	_crust = part(crust, Vector3.ZERO, _rotor)
	var top := WHEEL + Vector3(-0.42, 1.02, -0.1)
	var end := SEED + Vector3(0.1, 0.72, 0.12)
	var lip := []
	for w: float in [-0.13, 0.13]:
		line(lip, top + X * w + Y * 0.06, end + X * w + Y * 0.06, 0.09, GOLD)
	line(lip, top + X * -0.02, end, 0.13, BRASS)
	line(lip, top + X * 0.05, end + X * 0.05, 0.13, BRASS)
	line(lip, Vector3(-0.8, 0.0, 0.95), top.lerp(end, 0.5), 0.1, Color("703c34"))
	part(lip)
	var clay := Color("b9603f")
	box(Vector3(SEED.x, 0.22, SEED.z), Vector3(0.62, 0.44, 0.62), Color("55618f"))
	box(Vector3(SEED.x, 0.56, SEED.z), Vector3(0.62, 0.30, 0.62), clay)
	box(Vector3(SEED.x, 0.72, SEED.z), Vector3(0.80, 0.14, 0.80), clay.lightened(0.15))
	box(Vector3(SEED.x, 0.80, SEED.z), Vector3(0.62, 0.04, 0.62), Color("2c1c1c"))
	_plant = pivot(Vector3(SEED.x, 0.80, SEED.z))
	# Three joints, so that it wilts in a curve and stands up straight.
	var at := _plant
	for i in 3:
		box(Y * 0.12, Vector3(0.075, 0.26, 0.075), Color("4e8a4a"), at)
		for k in 2:
			var spoke := pivot(Y * 0.16, at)
			spoke.rotation.y = i * 1.3 + k * PI
			_leaves.append(box(Vector3(0, 0.02, 0.17), Vector3(0.19, 0.05, 0.36), Color("83c550"), spoke, 0.0, Vector3(-0.35, 0, 0)))
		at = pivot(Y * 0.24, at)
		_joints.append(at)
	box(Vector3.ZERO, Vector3(0.20, 0.22, 0.20), Color("d9748c"), at, 0.25)


func _show(out: Array, time: float) -> void:
	var dt := clampf(time - _last, 0.0, 0.1)
	_last = time
	var done := completed >= 0.0
	var spilling := not blocked and time - spin_t < num("spill_s") and not dry()
	var turning := done or spilling or time - spin_t < 0.8
	if turning:
		_angle -= dt * (2.4 if done else 1.6)
	# Stuck, it still strains against every wave of the current.
	var strain := 0.0 if turning or dry() else 0.045 * sin(time * 3.4)
	strain += 0.10 * sin(time * 45.0) * maxf(0.0, 0.4 - since(1))
	_rotor.rotation.x = _angle + strain
	_crust.visible = not turning or time - spin_t < 0.3
	burst(out, WHEEL + X * -0.5, time - spin_t, 1.0, 26, VIOLET if not done else Color("5b3b86"), 1.4, 0.2)

	var fouled := not blocked or time - _block_t < 1.2
	_clear[0].visible = true
	_clear[1].visible = not fouled and not dry()
	_foul[0].visible = fouled and not dry()
	_runner.visible = not blocked
	if not dry():
		stream(out, SPRING + Vector3(0, -0.28, 0.1), Vector3(0.3, 0.19, MEET.z), 14, time * 0.16, 0.09, Color("9fe0ff"), 0.7)
		stream(out, Vector3(0.18, 0.19, MEET.z), Vector3(0.18, 0.19, 3.0), 20, time * 0.13, 0.09, Color("c58bff") if fouled else Color("9fe0ff"), 0.8)
	else:
		stream(out, SPRING + Vector3(0, -0.28, 0.1), Vector3(0.3, 0.19, MEET.z - 1.0), 14, time * 0.05, 0.10, Color("9fe0ff"), 0.7)
	var from := GRATE + Vector3(-0.12, 0.0, 0)
	if blocked:
		for i in 22:        # the dam, and the ink crusting behind it
			var ink := {"ice": FROST, "metal": Color("9fb3c8"), "nature": Color("6d8f3a")}.get(plug, STONE) as Color
			v(out, plug_at + Vector3(-0.12 + 0.12 * (i % 3), -0.18 + 0.12 * (i / 9), -0.26 + 0.17 * ((i * 5) % 4)), 0.16, ink.darkened(0.1 * (i % 3)))
		stream(out, plug_at + Vector3(0.3, -0.12, 0), from + Y * -0.2, 9, 0.02 * sin(time), 0.17, Color("4a2380"))
	else:
		stream(out, from, from + Vector3(-0.18, -0.24, 0), 5, time * 0.9, 0.12, Color("c58bff"), 1.0)
		stream(out, from + Vector3(-0.2, -0.26, 0.05), Vector3(0.5, 0.19, MEET.z), 22, time * 0.12, 0.10, Color("c58bff"), 1.0)
	if spilling or done:
		var water := Color("9fe0ff") if done else VIOLET
		var top := WHEEL + Vector3(-0.42, 1.14, -0.1)
		stream(out, top, SEED + Vector3(0.1, 0.84, 0.12), 20, time * 0.45, 0.10, water, 0.8)
		stream(out, SEED + Vector3(0.1, 0.8, 0.1), SEED + Y * 0.1, 6, time * 1.2, 0.09, water, 0.8)

	var perk := smoothstep(0.0, 0.5, time - perk_t) * (1.0 - smoothstep(num("perk_s") - 2.0, num("perk_s"), time - perk_t))
	var bloom := smoothstep(1.0, 3.0, time - completed) if done else 0.0
	var foul := 0.0 if done else smoothstep(0.0, 1.0, time - foul_t) * (1.0 - smoothstep(7.0, 10.0, time - foul_t))
	for i in 3:
		_joints[i].rotation.x = lerpf(-0.95, 0.05 * sin(time * 2.2 + i), maxf(perk, bloom))
	_plant.scale = Vector3.ONE * (1.25 + 0.6 * bloom)
	var tint := Color("b7a24c").lerp(Color("79cf5a"), maxf(bloom, perk * 0.7)).lerp(Color("241436"), foul)
	for leaf in _leaves:
		(leaf.mesh as BoxMesh).material.albedo_color = tint
	if bloom > 0.0:
		for i in 6:
			v(out, SEED + Vector3(cos(i * PI / 3 + time * 0.3) * 0.3, 1.25 + 0.08 * sin(time * 2 + i), sin(i * PI / 3 + time * 0.3) * 0.3), 0.18 * bloom, Color("ff8fa0"), 0.6)
		puff(out, SEED + Y * 1.2, fposmod(time - completed, 1.8), 1.8, 12, GOLD, 1.0, 0.9)
