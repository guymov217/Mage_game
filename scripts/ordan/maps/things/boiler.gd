extends "res://scripts/ordan/maps/map_thing.gd"
## The great copper boiler of the alchemy hall. Whoever is thrown into it leaves a dent of his own outline in the copper and
## peels off it; the needle climbs into the red, rivets ping out, each hole whistles; it goes up through the roof on a column of
## steam. Silence. A shadow grows on the floor, and it comes back: crooked, in cracked stone, for the rest of the round. Last of
## all comes its lid, chimney and all, and fits somebody's head. Look: boiler_view.gd. Page: docs/tech/map_things.md.
##   answers   water or ice on it before it goes: it only hops. Jump or a direction key: off the copper at once. The chalk ring:
##             out of it, or a raised Ward.
const View := preload("res://scripts/ordan/maps/things/boiler_view.gd")
const WAYS := 64                                   # `extra` carries: the side he hit (0..63)
const ROLLS := [-12, 0, 12, 168, 180, 192]         #   + 64 x how he was turned (degrees from upright), or ROUND
const ROUND := 7                                   #     (nobody's outline: a spell's round dent)
const LID := 512                                   #   + 512 x (who wears the lid + 1), 0: nobody
const COLD := 8192                                 #   + this: it was cooled, it only hops
const APART := 16384                               #   + this: beaten to pieces after all
const PEEL_MPS := 0.7                               # so fast he slides off it
const BELLY := 1.10                                # the middle of his outline, up the copper
## Where the parts of a man go who is flat against the copper: across, up from his belly (left hand's side positive).
const SPLAYED := {"head": [0.0, 0.57], "torso": [0.0, 0.12], "upperArmL": [0.36, 0.28], "forearmL": [0.62, 0.40], "upperArmR": [-0.36, 0.28],
	"forearmR": [-0.62, 0.40], "thighL": [0.17, -0.38], "shinL": [0.31, -0.77], "thighR": [-0.17, -0.38], "shinR": [-0.31, -0.77]}
const LIMBS := {"upperArmL": [-0.91, -0.42], "forearmL": [-0.91, -0.42], "upperArmR": [0.91, -0.42], "forearmR": [0.91, -0.42],      # (which way each one's near end lies)
	"thighL": [-0.34, 0.94], "shinL": [-0.34, 0.94], "thighR": [0.34, 0.94], "shinR": [0.34, 0.94]}

var view: Node3D
var _thrower := -1
var _asked := false
var _beaten := 0.0
var _read := 0.0
var _last := -1.0                                  # (host) the age of the step before
var _looking := {}                                 # (host) whose head is turned to it
var _under: Array = []                             # (host) who is being pushed out from under it


static func num(key: String) -> float:
	return float(Tuning.value("party.boiler")[key])


## How far out the copper goes at the height `y`.
static func girth(y: float) -> float:
	return 0.93 * pow(maxf(0.0, 1.0 - pow((y - 1.22) / 1.02, 2.0)), 0.375)


func build() -> void:
	extra_most = 32767.0
	room = Vector3(2.0, 2.6, 2.0)
	tail_s = 9.0
	var hull := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for ring: Vector2 in [Vector2(0.0, 0.62), Vector2(0.45, 0.74), Vector2(0.8, 0.88), Vector2(1.22, 0.95), Vector2(1.65, 0.88), Vector2(1.95, 0.74), Vector2(2.14, 0.46)]:
		for k in 16:
			points.append(Vector3(sin(TAU * k / 16.0) * ring.y, ring.x, cos(TAU * k / 16.0) * ring.y))
	hull.points = points
	add_shell(hull, Transform3D.IDENTITY, "bronze")
	add_shell(drum(0.17, 0.62), Transform3D(Basis.IDENTITY, Vector3(0, 2.48, 0)), "bronze")
	if drawn:
		view = View.new()
		add_child(view)
		view.setup(self)


## A guest hears of what changed in the row between two states (who wears the lid, that it is beaten apart) as it comes.
func _process(_dt: float) -> void:
	if extra != _read:
		_read = extra
		pose(board.age_of(self))


# ----------------------------------------------------------------------------------------------------- its row, read

func side() -> Vector3:
	var a := TAU * (int(extra) % WAYS) / WAYS
	return Vector3(sin(a), 0.0, cos(a))


## How he was turned against it, degrees; NAN: it was no man.
func roll() -> float:
	var r := int(extra) / WAYS % 8
	return NAN if r >= ROLLS.size() else float(ROLLS[r])


func wearer() -> int:
	return int(extra) / LID % 16 - 1


func cold() -> bool:
	return int(extra) & COLD != 0


func apart() -> bool:
	return int(extra) & APART != 0


func play_s() -> float:
	return num("launch_s") + num("hop_s") + 1.2 if cold() else num("lid_s") + 0.3


## Where it goes through the roof: over the middle of the hall, or as near to it as its place allows. In its own frame.
func hole() -> Vector3:
	return position * -float(Tuning.value("party.boiler").lean_k) + Vector3.UP * num("roof_m")


## Where it comes down: a step back along the way he flew.
func landing() -> Vector3:
	return Vector3.ZERO if cold() else -way() * num("back_m")


func in_air(age: float) -> bool:
	var from := num("launch_s")
	return age >= from and age < (from + num("hop_s") if cold() else num("land_s"))


## The pot at `age`, in this thing's frame.
func pot(age: float) -> Transform3D:
	if state == LOOSE:
		return Transform3D(Basis(Vector3.FORWARD, 0.055), Vector3(0, 0.02, 0))
	if state == READY:
		return Transform3D.IDENTITY
	var launch := num("launch_s")
	if age < launch:
		# The blow rocks it on its feet; then it trembles, more and more, and at the end it ducks.
		var rock := 0.13 * exp(-3.2 * age) * sin(11.0 * age)
		var p := clampf((age - 0.7) / (launch - 0.7), 0.0, 1.0)
		var shiver := 0.028 * p * p
		var duck := smoothstep(launch - 0.24, launch - 0.04, age)
		return Transform3D(Basis(Vector3.UP.cross(-side()), rock) * Basis(Vector3.RIGHT, shiver * sin(age * 71.0)) * Basis(Vector3.BACK, shiver * sin(age * 83.0 + 1.0)),
			Vector3(sin(age * 97.0) * shiver * 0.6, absf(sin(age * 34.0)) * shiver * 1.4 - 0.07 * duck, cos(age * 89.0) * shiver * 0.6))
	if cold():
		return _hop(age - launch)
	var up := age - launch
	var left := num("land_s") - age
	if left <= 0.0:
		return _ruin(-left)
	var roof := num("roof_m")
	var roof_s := num("roof_s")
	var high := roof * pow(up / roof_s, 2.1)
	if up > roof_s:
		high = roof + (up - roof_s) * (2.1 * roof / roof_s) - 5.0 * pow(up - roof_s, 2.0)
	var low := num("land_mps") * left - 4.9 * left * left
	if high <= low:
		var k := clampf(high / roof, 0.0, 1.0)
		var to := Vector3(hole().x, 0, hole().z)
		var lean := Basis(Vector3.UP.cross(to).normalized(), 0.12 * sin(minf(k, 1.0) * PI)) if to.length() > 0.1 else Basis.IDENTITY
		return Transform3D(lean * Basis(Vector3.UP, 1.5 * up * up) * Basis(Vector3.RIGHT, 0.05 * sin(up * 19.0)), to * k + Vector3.UP * high)
	var there := landing().lerp(Vector3(hole().x, 0, hole().z), clampf(low / roof, 0.0, 1.0))
	var end := _ruin(0.0)
	return Transform3D(Basis(Vector3(0.6, 0.3, 0.7).normalized(), left * 2.6) * end.basis, Vector3(there.x, low + end.origin.y * clampf(1.0 - low, 0.0, 1.0), there.z))


## `s` seconds after it is down: sunk in the floor and crooked, still rocking. It leans the way that sets the man in the copper
## upright, or else one cannot read him in the ruin.
func _ruin(s: float) -> Transform3D:
	var axis := side().cross(Vector3.UP).rotated(Vector3.UP, -0.8 if fposmod(roll(), 180.0) > 90.0 else 0.8)
	return Transform3D(Basis(axis, 0.2 + 0.15 * exp(-4.5 * s) * sin(15.0 * s)), landing() + Vector3.DOWN * (0.42 - 0.12 * exp(-6.0 * s) * absf(sin(13.0 * s))))


## Cooled: a belch, a hop, and it stands a little crooked where it stood.
func _hop(s: float) -> Transform3D:
	var k := clampf(s / num("hop_s"), 0.0, 1.0)
	var after := maxf(0.0, s - num("hop_s"))
	return Transform3D(Basis(side().cross(Vector3.UP), 0.09 * k + 0.12 * exp(-5.0 * after) * sin(16.0 * after)), Vector3.UP * num("hop_m") * 4.0 * k * (1.0 - k))


func pose(age: float) -> void:
	var at := global_transform * pot(age)
	var on := not (state in [ACTIVE, SPENT] and (in_air(age) or apart()))
	for i in shells.size():
		var b: Breakable = shells[i]
		if not is_instance_valid(b):
			continue
		b.global_transform = at * (b.get_meta(&"home") as Transform3D)
		var here := on and (i == 0 or age < num("launch_s") or cold())       # (the chimney does not come back with it)
		if b.standing() != here:
			b.stand(here)


func carrier(age: float) -> Transform3D:
	# In the copper, then slowly down and off it.
	var k := clampf((age - num("stick_s")) / (num("peel_s") - num("stick_s")), 0.0, 1.0)
	return global_transform * pot(age).translated(side() * 0.3 * k * k + Vector3.DOWN * 0.45 * k * k)


func danger(age: float) -> Array:
	if age < num("launch_s"):
		return [{"at": global_position, "r": num("hop_blast_m" if cold() else "blast_m")}]
	if cold() or age >= num("land_s"):
		return []
	return [{"at": to_global(landing()), "r": num("fell_m") + 0.3}]      # (marked wider than it strikes)


# ------------------------------------------------------------------------------------------------------- the host's

func armed(hit: Dictionary) -> void:
	_thrower = int(hit.get("thrower", -1))
	_asked = false
	_beaten = 0.0
	_last = -1.0
	_under.clear()
	var f: Fighter = hit.f if hit.has("f") else null
	var out := ((Knockback.com(f) if f != null else hit.at as Vector3) - global_position).slide(Vector3.UP)
	if out.length() < 0.05:
		out = -(hit.incoming as Vector3).slide(Vector3.UP)
	var turn := ROUND
	if hit.by != "spell":
		turn = 1
		if f != null:
			var up := f.torso.global_basis.orthonormalized().y
			var deg := rad_to_deg(atan2(up.dot(_aside(out.normalized())), up.y))
			# (Whoever does not come right down on his head is spread upright: a man's outline is read best so.)
			var tries := [0, 1, 2] if up.y > -0.6 else [3, 4, 5]
			turn = tries[1]
			for i: int in tries:
				if absf(angle_difference(deg_to_rad(deg), deg_to_rad(ROLLS[i]))) < absf(angle_difference(deg_to_rad(deg), deg_to_rad(ROLLS[turn]))):
					turn = i
	extra = float(posmod(roundi(atan2(out.x, out.z) / TAU * WAYS), WAYS) + WAYS * turn)


## An arm that lies across his chest when he meets the copper first swings out round its shoulder, in the plane of the outline, as one
## piece: pulled straight at its place from there it was only pressed into the shoulder, and stayed folded over him.
func _swing(h: Dictionary, frame: Transform3D, dt: float) -> void:
	var f: Fighter = h.f
	var c: Array = Tuning.value("party.boiler").swing
	var out := side()
	var ways: Dictionary = h.get_or_add("ways", {})     # part -> +1 or -1, the way round it began to go
	var led := {}
	for side_: String in ["L", "R"]:
		var up: VoxelPart = f.by_name["upperArm" + side_]
		if not is_instance_valid(up) or up.severed or not h.rel.has(up):
			continue
		var now := up.global_basis.y.normalized()
		var line := (frame.basis * (h.rel[up] as Transform3D).basis.y).normalized()
		if now.angle_to(line) < deg_to_rad(float(c[0])):
			ways.erase(up)
			continue
		if not ways.has(up):
			ways[up] = 1.0 if now.slide(out).signed_angle_to(line, out) >= 0.0 else -1.0
		var spin: Vector3 = out * float(ways[up]) * float(c[1])
		var hub: Vector3 = f.torso.global_transform * up.pa
		for q: VoxelPart in [up, f.by_name["forearm" + side_]]:
			if is_instance_valid(q) and not q.severed and h.rel.has(q):
				led[q] = true
				q.angular_velocity = q.angular_velocity.lerp(spin, minf(1.0, dt * 60.0))
				q.linear_velocity = q.linear_velocity.lerp(f.torso.velocity_at(hub) + spin.cross(q.global_position - hub), minf(1.0, dt * 60.0))
	h.led = led


static func _aside(out: Vector3) -> Vector3:
	return Vector3.UP.cross(out)


func took(f: Fighter, _hit: Dictionary) -> void:
	if not board.hold(self, f, 0.8):
		return
	# Every part of him to its place in the outline, half sunk in the copper; the way round he came (never crossing his arms).
	var rel: Dictionary = board.holds[f.get_instance_id()].rel
	var out := side()
	var across := _aside(out)
	var turn := deg_to_rad(roll())
	var u := across * cos(turn) - Vector3.UP * sin(turn)
	var v := across * sin(turn) + Vector3.UP * cos(turn)
	var face := 1.0 if (rel[f.torso] as Transform3D).basis.z.dot(out) >= 0.0 else -1.0
	# (Which side his left is on goes by his trunk, as it will lie: limbs that swing across it in a hard throw gave a place on the
	# wrong side, and an arm stayed there folded behind him.)
	var hand := 1.0
	for q: VoxelPart in rel:
		if q.part_name == &"upperArmL" or q.part_name == &"upperArmR":
			hand = face * signf(q.pa.x) * (1.0 if q.part_name == &"upperArmL" else -1.0)
	for q: VoxelPart in rel:
		var spot: Variant = SPLAYED.get(String(q.part_name))
		if spot == null:
			continue
		var at: Vector3 = Vector3.UP * BELLY + u * float(spot[0]) * hand + v * float(spot[1])
		var x := at.dot(across)
		# His chest or his back to the copper, whichever was nearer; every limb along its own line.
		var up := v
		if LIMBS.has(String(q.part_name)):
			var near: Array = LIMBS[String(q.part_name)]
			up = (u * float(near[0]) * hand + v * float(near[1])).normalized()
		rel[q] = Transform3D(Basis(up.cross(out * face), up, out * face).orthonormalized(), Vector3.UP * at.y + across * x + out * (sqrt(maxf(0.12, pow(girth(clampf(at.y, 0.35, 2.05)), 2.0) - x * x)) - 0.04))


func step(age: float, dt: float) -> void:
	for h: Dictionary in board.holds.values():
		if h.thing != self:
			continue
		if age >= num("peel_s"):
			board.release(h.f, side() * PEEL_MPS)
			continue
		_swing(h, carrier(age), dt)
		for q: Variant in h.rel:                       # (the board brings every part to its place; this turns it there)
			if is_instance_valid(q) and not q.severed and not h.led.has(q):
				# (A forearm and a shin straighten on the limb they hang from, and the limb turns as one: each turned to its own place by
				# the shorter way, the two went opposite ways round and the joint between them held both.)
				var lie: Basis = carrier(age).basis * (h.rel[q] as Transform3D).basis
				var on: VoxelPart = q.parent_part
				if on != null and on != (h.f as Fighter).torso and h.rel.has(on) and not on.severed:
					lie = on.global_basis.orthonormalized() * ((h.rel[on] as Transform3D).basis.inverse() * (h.rel[q] as Transform3D).basis)
				var to := Quaternion((lie * (q as VoxelPart).global_basis.inverse()).orthonormalized())
				if to.w < 0.0:
					to = -to
				if to.get_angle() > 0.02:
					q.angular_velocity = q.angular_velocity.lerp((to.get_axis() * to.get_angle() * 14.0).limit_length(16.0), minf(1.0, dt * 24.0))
				# (Slammed flat within a moment, wherever his head and his arms were; the board's own pull is a gentle one.)
				var off: Vector3 = carrier(age) * (h.rel[q] as Transform3D).origin - (q as VoxelPart).global_position
				q.linear_velocity = q.linear_velocity.lerp((off * 20.0).limit_length(num("slam_mps")), minf(1.0, dt * 60.0))
	if _past(num("launch_s"), age):
		_blast(global_position, num("hop_blast_m" if cold() else "blast_m"), Tuning.value("party.boiler").blast_mps)
	if not cold() and _past(num("land_s"), age):
		_land()
	_clear_under(dt)
	_eyes(age)
	if not cold() and not _asked and age >= num("lid_pick_s"):
		_asked = true
		extra += LID * (_who_gets_it() + 1)
	_last = age


## The round ended while it was up there: it comes down all the same, and shoves whoever is in the ring out of it.
func aftermath(age: float, last: float, dt: float) -> void:
	if not cold() and last < num("land_s") and age >= num("land_s"):
		var at := to_global(landing())
		for w: Wizard in board.court.wizards:
			var f := w.f
			if f.torso == null or f.untouchable:
				continue
			var away := (f.torso.global_position - at).slide(Vector3.UP)
			if away.length() > num("fell_m"):
				continue
			var out := away.normalized() if away.length() > 0.05 else -way()
			board.shove(f, out * num("shake_mps"))
			if away.length() < 1.9:
				_let_through(f, out)
	_clear_under(dt)
	_eyes(age)


func _let_through(f: Fighter, out: Vector3) -> void:
	_under.append([f, out])
	for b: Breakable in shells:
		board._through(f, b, true)
		board._apart.append([f, b])


## The round ended with him in the copper: he slides off it as he would have, and is pushed clear of it.
func let_go(f: Fighter) -> void:
	board.release(f, side() * PEEL_MPS)
	_under.append([f, side()])


func ended() -> void:
	_under.clear()
	_eyes(INF)


## Everybody on his feet turns his head to it: the dial, the hole in the roof, whatever comes out of that. His view stays his.
func _eyes(age: float) -> void:
	var at: Variant = null
	if age > 0.8 and age < num("launch_s") + (num("hop_s") if cold() else 0.0):
		at = global_transform * pot(age) * Vector3(0, 2.0, 0)
	elif not cold() and age < num("lid_s") and not (age > num("land_s") - 0.1 and age < num("land_s") + 0.45):
		at = to_global(hole())
	for w: Wizard in board.court.wizards:
		if not w.f.alive or w.f.has_meta(&"ord_hat_hand"):
			continue
		if at != null and w.f.state == "stand" and w.f.torso.global_position.distance_to(global_position) < num("eyes_m"):
			w.f.gaze = at
			_looking[w] = true
		elif _looking.has(w):
			w.f.gaze = null
			_looking.erase(w)


func _past(at: float, age: float) -> bool:
	return age >= at and _last < at


func _blast(from: Vector3, r: float, mps: Array) -> void:
	for w: Wizard in board.court.wizards:
		var away := (w.f.torso.global_position - from).slide(Vector3.UP)
		if away.length() < r + 0.25:
			board.push(w.f, away.normalized() * float(mps[0]) + Vector3.UP * float(mps[1]), from + Vector3.UP)


## It is down: who stands in the ring is thrown out of it, who stands under it is struck besides (blunt, no harder than a
## falling column, never a limb), and whoever is still where it lies is let through its side.
func _land() -> void:
	var at := to_global(landing())
	var fell := num("fell_m")
	var mps: Array = Tuning.value("party.boiler").fell_mps
	for w: Wizard in board.court.wizards:
		var f := w.f
		if not f.alive or f.torso == null:
			continue
		var away := (f.torso.global_position - at).slide(Vector3.UP)
		var d := away.length()
		if d > num("shake_m"):
			continue
		var out := away / d if d > 0.05 else -way()
		if d > fell:
			board.push(f, out * num("shake_mps"), at + Vector3.UP)
			continue
		var near := clampf(1.0 - d / fell, 0.0, 1.0)
		var how: String = board.push(f, out * lerpf(float(mps[0]), float(mps[1]), near) + Vector3.UP * float(mps[2]), at + Vector3.UP, true)
		if how == "fell":
			# (Off his feet, not along on them: they go first.)
			var turn := out.cross(Vector3.UP) * num("fell_turn")
			var mid := Knockback.com(f)
			for q: VoxelPart in f.parts:
				if is_instance_valid(q) and not q.severed:
					q.apply_central_impulse(turn.cross(q.global_position - mid) * q.mass)
		if d < 1.9:                                    # (it leans: its shoulder reaches so far)
			_let_through(f, out)
			if d < 1.25 and how == "fell" and HitQueue.current != null and is_instance_valid(HitQueue.current):
				_strike(f, at + Vector3.UP * 1.2)


func _strike(f: Fighter, from: Vector3) -> void:
	var best: VoxelPart = f.torso
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed and String(q.part_name) in ["torso", "upperArmL", "upperArmR"] \
				and q.global_position.distance_to(from) < best.global_position.distance_to(from):
			best = q
	var J := num("land_J")
	var ev := HitEvent.new()
	ev.kind = "blunt"
	ev.part = String(best.part_name)
	ev.can_sever = false
	ev.point = best.global_position + (from - best.global_position).limit_length(best.half_ext.length() * 0.6)
	ev.velocity = (best.global_position - from).normalized() * num("land_mps")
	ev.mass_kg = J / ev.velocity.length()
	ev.normal = -ev.velocity.normalized()
	ev.set_meta(&"wreck", true)                            # (from behind it may cut into his spine: a wound, never his legs for good)
	HitQueue.current.push(ev, f, best, J, ev.point)


func _clear_under(dt: float) -> void:
	var ask := Engine.get_physics_frames() % 4 == 0
	for i in range(_under.size() - 1, -1, -1):
		var f: Variant = _under[i][0]
		if not is_instance_valid(f) or (f as Fighter).torso == null or (ask and not board._inside(f, shells[0])):
			_under.remove_at(i)
			continue
		for q: VoxelPart in (f as Fighter).parts:
			if is_instance_valid(q) and not q.severed:
				q.apply_central_impulse((_under[i][1] as Vector3) * maxf(0.0, 2.5 - q.linear_velocity.dot(_under[i][1])) * minf(1.0, dt * 14.0) * q.mass)


## The lid: his who threw him, if he is anywhere near and on his feet; or else the nearest one's.
func _who_gets_it() -> int:
	var at := to_global(landing())
	var best := -1
	var least := num("lid_m")
	for w: Wizard in board.court.wizards:
		var f := w.f
		if not f.alive or f.state != "stand" or board._match.is_out(w.slot) or f.by_name.head.severed or w.slot > 13:
			continue
		var d := f.torso.global_position.slide(Vector3.UP).distance_to(at)
		if w.slot == _thrower:
			d *= 0.25
		if d < least:
			least = d
			best = w.slot
	return best


## Water or ice: cold copper does not burst. Before it goes, that takes the fire out of it and it only hops.
func spelled(school: String, _slot: int, _at: Vector3, _heat: float) -> bool:
	if not school in ["water", "ice"] or not state in [READY, LOOSE, ACTIVE]:
		return false
	if state == ACTIVE and not cold() and board.age_of(self) < num("launch_s") - 0.2:
		var from: float = board.started(self)
		extra += COLD
		due = from + play_s()
	return true


func bite(at: Vector3, J: float, _dir: Vector3) -> void:
	# (His own blow is the dent, not a crater beside it: it is told before the row or after it.)
	var his: bool = state == ACTIVE and not is_nan(roll()) and board.age_of(self) < 0.4
	if view != null and not his:
		view.carve(at, bite_m(J))
	if state == SPENT and not board._replica and not apart():
		_beaten += J
		if _beaten >= num("apart_J"):
			extra += APART
			pose(board.age_of(self))


func look(state_: int, old: int) -> void:
	if state_ == READY and not board._replica:
		_under.clear()
	if view != null:
		view.look(state_, old)


func draw(age: float) -> void:
	if view != null:
		view.draw(age)


func mend() -> void:
	if view != null:
		view.mend()
