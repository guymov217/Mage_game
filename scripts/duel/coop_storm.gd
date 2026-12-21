extends RefCounted
## The lake's final wave. Only the co-op referee can spend or feed the
## storm. Replicas reconstruct its visible charge from validated pose data.
const ID := "devouring_cloud"
const TINT := Color("ac9cff")
const EDGE := Color("594ec8")
const WHITE := Color("effcff")
# The bestiary's compact form fits above the beacons and under the ward
# even in the 20 x 18 m one- and two-wizard room. Scale each occupied
# collider with the same rig method as the Observatory, before the first hit.
const SCALE := 0.75
const RADIUS := 3.0
const CAP := 3
const FLIGHT := 0.54


static func title() -> String:
	# Same localized bestiary title as the Observatory, including CJK.
	var name := CreatureDirector.creature_name(ID)
	var words: Dictionary = load("res://scripts/creatures/trial_view.gd").strings()
	return str(words.get(name, name))


## Ground the bolt with Ice, or risk a stronger attack by feeding it heat.
## Once the sparks leave the cloud, the shot is committed. Damage to the
## physical cloud always counts, even if the shot has already launched.
static func contact(state: Dictionary, hit: HitEvent) -> bool:
	if hit.school not in ["ice", "lightning", "fire"]:
		return false
	# All shards of a bolt share the original cast record. A stray
	# fragment cannot drain another node after the strike has gone out.
	var cast := SpellHits.spell_state(hit)
	if cast.get("storm_contact", false) or hit.has_meta(&"storm_contact"):
		return false
	cast.storm_contact = true
	hit.set_meta(&"storm_contact", true)
	if state.warn_until > 0.0 and state.launched:
		return false
	var old := int(state.charge)
	if hit.school == "ice":
		state.charge = maxi(0, old - 1)
	else:
		state.charge = mini(CAP, old + 1)
	return state.charge != old


static func power(nodes: int) -> float:
	# Even an empty cloud can push. Repeated Ice cannot lock down the fight.
	return [0.54, 0.76, 1.0, 1.12][clampi(nodes, 0, CAP)]


static func release(state: Dictionary) -> float:
	var strength := power(state.charge)
	# Lightning expends the gathered static. One node reforms for next time.
	state.charge = 1
	return strength


## A dark-backed fork descends in steps. After the change of phase the
## fork becomes a curtain of rain that collapses onto the committed point.
static func weather(cells: Array, a: Creature, clock: float) -> void:
	var s := a.memory
	var origin := a.pos() + Vector3.DOWN * 1.55
	for i in int(s.charge):
		var theta := TAU * i / CAP + clock * 1.3
		var point := origin + Vector3(1.86 * cos(theta), -0.28, 1.86 * sin(theta))
		cells.append(VoxelShape.cube(point, 0.38, EDGE, 0.68))
		cells.append(VoxelShape.cube(point - Vector3.UP * 0.16, 0.29, WHITE, 1.65))
	var left := float(s.warn_until) - clock
	if left <= 0.0:
		return
	var t := 1.0 - clampf(left / FLIGHT, 0.0, 1.0)
	var at: Vector3 = s.aim
	at.y = 0.09
	if s.phase == 1:
		var axis := (at - origin).cross(Vector3.UP).normalized()
		for i in 51:
			var u := i / 50.0
			if u > 0.64 + 0.36 * t:
				break
			if t <= 0.0 and i % 3 == 2:
				continue
			var bend := (sin(u * 37.0) + 0.5 * sin(u * 19.0)) * sin(PI * u)
			var arc := origin.lerp(at, u) + axis * (0.34 * bend)
			cells.append(VoxelShape.cube(arc, 0.18 + 0.14 * t, EDGE, 0.57))
			cells.append(VoxelShape.cube(arc + Vector3.UP * 0.10, 0.10 + 0.10 * t, WHITE, 1.63))
	else:
		for j in 11:
			var angle := TAU * j / 11.0
			var r := 0.74 * RADIUS * (1.0 - 0.73 * t)
			var lane := at + Vector3(cos(angle), 0.0, sin(angle)) * r
			for i in 4:
				var u := fposmod(clock * 0.96 + j * 0.659 + i * 0.25, 1.0)
				var q := origin.lerp(lane, u)
				cells.append(VoxelShape.cube(q, 0.145, TINT, 1.21))
				cells.append(VoxelShape.cube(q + Vector3.UP * 0.135, 0.096, WHITE, 1.4))
