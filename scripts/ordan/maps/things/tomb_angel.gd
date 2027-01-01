extends "res://scripts/ordan/maps/map_thing.gd"
## The stone angel on its chest-high tomb. Who is thrown into the tomb goes in through its side; above him the angel cracks,
## turns on its foot and comes down towards him who threw: about two seconds and its shadow on the floor to step aside. It
## bursts, one wing stays planted in the ground, its head rolls back to the hole. Silence. A hand comes out of the hole, finds a
## stone nose and feels it over; then he climbs out with whatever lay in there (grave_goods.gd). Page: docs/tech/map_things.md.
##   answers   out of the shadow, a dash, or a raised Ward; jump or a direction key gets him out of the hold; a strong spell
##             at the angel before it leaves its foot breaks it up there, and only rubble falls.
const Art := preload("res://scripts/ordan/maps/things/grave_art.gd")
const Goods := preload("res://scripts/ordan/maps/things/grave_goods.gd")
const H := 1.36                        # the top of the lid
const FACE := 1.07                     # a side's middle is so far from the middle
const LOW := 8                         # `extra`: the side that burst (0-7), + LOW: the side was struck, not the statue
const MAN := 16                        #          + MAN: somebody came in
const UP_THERE := 32                   #          + UP_THERE x (1 + thirtieths of a second): it was broken up there
const OTHER := 1024                    #          + OTHER: the wing that stays comes down on the other side (somebody lies on this one)
const USED := 2048                     #          + USED x (0 never opened before, 1 and 2 by turns): GraveGoods.inside
const ARMS_ONLY := 1 << 28             # the layer of the stone head while he feels it: his forearms meet it, the rest of him does not
const PALM := 0.045                    # the middle of his hand lies so far off what it lies on
const ELBOW := &"elbow"
const HAND := &"hand"
static var RIM := _rim()               # points on a part's skin, in halves of its box: a limb is a rod along its own y
const WING_M := 1.9                    # nearer than this to the middle of the wing that stays nobody shall come to lie
const SOLIDS := 15                     # tomb, statue, two wings, eight sides, what lies, the planted wing, the head


## Its stone: whole, or in cells once something bit it.
class Block extends Node3D:
	var id := ""
	var plain: MeshInstance3D
	var cells: Node3D

	func _init(id_: String) -> void:
		id = id_
		plain = Art.shown(id)
		add_child(plain)

	func carve(at: Vector3, r: float) -> void:
		if cells == null:
			cells = Art.bitten(id)
			add_child(cells)
			plain.visible = false
		cells.carve(at, r)

	func mend() -> void:
		if cells != null:
			cells.queue_free()
			cells = null
		plain.visible = true

	func far(at: Vector3) -> float:
		var box := plain.mesh.get_aabb()
		var p := global_transform.affine_inverse() * at
		return p.distance_to(p.clamp(box.position, box.end))


var goods: Node3D
var stones: Array = []                 # Block
var figure: Node3D
var pieces := {}                       # id -> Block, of the figure and the tomb
var shade: MeshInstance3D
var _over := {}                        # what this fall has already done on this machine
var _sum := 0.0                        # (host) what the spells took from it on its foot
var _last := -1.0                      # (host) the age of the step before
var _cheek: StaticBody3D               # (host) the stone head for his forearms
var _hand := "L"                       # (host) the hand that will come out of the hole
var _deep := 0.0                       # (host) how deep anything of him but his forearms was in the stone head a step ago, m
var _feel := 0.0                       # (tests, films) how near his hand came to the stone face, m


static func num(key: String) -> float:
	return float(Tuning.value("party.tomb_angel")[key])


func build() -> void:
	marks = false      # (Guy, 1 Jan 2027: no line on the floor) the shadow of the falling figure says where
	extra_most = float(USED * 3 - 1)
	room = Vector3(3.0, 4.6, 3.0)
	tail_s = 6.0
	var home: Vector3 = (board.court.to_global(Vector3.ZERO) - global_position).slide(Vector3.UP)
	rotation.y = atan2(home.x, home.z) if home.length() > 1.0 else 0.0
	add_shell(drum(1.10, H), Transform3D(Basis.IDENTITY, Vector3(0, H * 0.5, 0)))
	add_shell(drum(0.40, 3.0), Transform3D(Basis.IDENTITY, Vector3(0, H + 1.5, 0)))
	for sg: float in [-1.0, 1.0]:
		add_shell(box(Vector3(1.75, 1.9, 0.24)), Transform3D(Basis.IDENTITY, Vector3(sg * 1.2, H + 2.25, -0.36)))
	for i in 8:
		add_shell(box(Vector3(0.93, 1.2, 0.14)), _side(i) * Transform3D(Basis.IDENTITY, Vector3(0, 0.62, FACE - 0.03)))
	add_shell(box(Vector3(0.86, 0.72, 1.7)), Transform3D.IDENTITY)
	add_shell(box(Vector3(1.7, 2.1, 0.2)), Transform3D.IDENTITY)
	add_shell(box(Vector3(0.44, 0.44, 0.44)), Transform3D.IDENTITY)
	if drawn:
		_draw_all()
	Art.depth("head", Vector3.ZERO)      # (read now, not in the fight)
	_cheek = StaticBody3D.new()
	_cheek.collision_layer = 0
	_cheek.collision_mask = 0
	var skin := CollisionShape3D.new()
	skin.shape = Art.husk("head")
	_cheek.add_child(skin)
	add_child(_cheek)
	stand(true)


static func _side(i: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, TAU * i / 8.0), Vector3.ZERO)


func _draw_all() -> void:
	_stone("base", self, Transform3D.IDENTITY)
	for i in 8:
		pieces["side%d" % i] = _stone("slab", self, _side(i))
		_stone("post", self, _side(i) * Transform3D(Basis(Vector3.UP, PI / 8.0), Vector3.ZERO))
	pieces.lid = _stone("lid", self, Transform3D(Basis.IDENTITY, Vector3(0, H - 0.06, 0)))
	figure = Node3D.new()
	add_child(figure)
	for id: String in ["gown", "chest", "wingl", "wingr"]:
		pieces[id] = _stone(id, figure, Transform3D.IDENTITY)
	pieces.head = _stone("head", figure, Transform3D(Basis.IDENTITY, Vector3(0, 2.94, 0.06)))
	for id: String in ["slab", "lid", "chest", "wingl", "wingr", "gown"]:
		for n in Art.part(id).lumps.size():
			Art.mesh(id, n)
	# Its shadow where it will lie: the outline of the figure itself.
	var row := Art.part("_shade")
	var px := Marshalls.base64_to_raw(row.px)
	var img := Image.create_from_data(int(row.w), int(row.h), false, Image.FORMAT_L8, px)
	img.resize(int(row.w) * 4, int(row.h) * 4, Image.INTERPOLATE_CUBIC)
	var soft := Image.create_empty(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			soft.set_pixel(x, y, Color(0.01, 0.012, 0.03, smoothstep(0.25, 0.75, img.get_pixel(x, y).r)))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = ImageTexture.create_from_image(soft)
	var plane := PlaneMesh.new()
	plane.size = Vector2(4.6, 3.8)
	plane.material = mat
	shade = MeshInstance3D.new()
	shade.mesh = plane
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade.visible = false
	add_child(shade)


func _stone(id: String, under: Node3D, at: Transform3D) -> Block:
	var s := Block.new(id)
	s.transform = at
	under.add_child(s)
	stones.append(s)
	return s


# --------------------------------------------------------------------------------------------- its row and its clock

func hole() -> int:
	return int(extra) & 7


func low() -> bool:
	return int(extra) & LOW != 0


## Whether side `i` still stands at `age`: not the one he went in by, nor that across from it; and the fall shakes out the two
## beside the hole.
func stands(i: int, age: float) -> bool:
	if not low():
		return true
	var from := posmod(i - hole(), 8)
	return not from in [0, 4] and not (from in [1, 7] and age >= land_s() and broken() == INF)


func by_man() -> bool:
	return int(extra) & MAN != 0


## When it was broken on its foot, seconds; INF: it was not.
func broken() -> float:
	var n := int(extra) % OTHER / UP_THERE
	return INF if n == 0 else (n - 1) / 30.0


func play_s() -> float:
	return num("play_s")


func land_s() -> float:
	return num("land_s")


## Out of the hole, the thing's own frame.
func out() -> Vector3:
	return _side(hole()).basis.z


## The way it falls, the thing's own frame: towards him who threw; the way he flies on where he struck the statue itself.
func fall() -> Vector3:
	var w := global_basis.inverse() * way()
	return (-w if low() else w).slide(Vector3.UP).normalized()


## How far it turns on its foot so that its face, or its back, is the way it falls.
func _turn() -> float:
	var d := fall()
	var a := atan2(d.x, d.z)
	return a if absf(a) <= PI * 0.55 else wrapf(a + PI, -PI, PI)


static func _bend(p0: float, v0: float, p1: float, w: float) -> float:
	return p0 + v0 * w + (p1 - p0 - v0) * w * w


## The figure at `age`, the thing's frame (its foot's middle is its origin).
func figure_at(age: float) -> Transform3D:
	var up := Transform3D(Basis.IDENTITY, Vector3(0, H, 0))
	if state == LOOSE:
		return up * Transform3D(Basis(Vector3(0.6, 0, 0.8), 0.05), Vector3.ZERO)
	if state == READY:
		return up
	var t0 := num("crack_s")
	var u := clampf((age - t0) / (land_s() - t0), 0.0, 1.0)
	var shake := 0.012 * exp(-7.0 * age) * sin(age * 60.0)
	var yaw := Basis(Vector3.UP, _turn() * smoothstep(0.0, 0.62, u) + shake)
	var d := fall()
	var axis := Vector3.UP.cross(d).normalized()
	const TIP := 0.66
	const LEAN := 1.12
	var edge := 0.46
	var lean := LEAN * pow(minf(u / TIP, 1.0), 2.3) + shake
	if u <= TIP:
		var b := Basis(axis, lean)
		return Transform3D(b * yaw, Vector3(0, H, 0) + d * edge - b * (d * edge))
	# Off its foot: on from the speed it has, down on its back or its face.
	var w := (u - TIP) / (1.0 - TIP)
	var rate := LEAN * 2.3 / TIP * (1.0 - TIP)
	lean = _bend(LEAN, rate, 1.60, w)
	var tip := Basis(axis, LEAN)
	var from := Vector3(0, H, 0) + d * edge - tip * (d * edge)
	var after := maxf(0.0, age - land_s())
	var y := _bend(from.y, 0.25, 0.50, w) + 0.10 * exp(-9.0 * after) * absf(sin(after * 16.0))
	lean += 0.05 * exp(-8.0 * after) * sin(after * 22.0) * signf(after)
	return Transform3D(Basis(axis, lean) * yaw, d * _bend(from.dot(d), 0.35, num("foot_m"), w) + Vector3.UP * y)


## The wing that stays: thrown up by the fall, it comes down on its tip and stands in the ground.
func wing_at(age: float) -> Transform3D:
	var from := figure_at(land_s())
	var k := clampf((age - land_s()) / 0.42, 0.0, 1.0)
	var d := fall()
	var k_ := -1.0 if int(extra) & OTHER else 1.0
	var aside := d.cross(Vector3.UP) * k_
	var stand_ := Transform3D(Basis(d, -0.16 * k_) * Basis(Vector3.UP, atan2(d.x, d.z) + (PI - 0.5 if k_ > 0.0 else 0.5)), d * 3.9 + aside * 0.9 + Vector3.DOWN * 0.75)
	var at := from.interpolate_with(stand_, smoothstep(0.0, 1.0, k))
	at.origin.y += 1.1 * 4.0 * k * (1.0 - k) * 0.5
	var after := maxf(0.0, age - land_s() - 0.42)
	return at * Transform3D(Basis(Vector3.BACK, 0.06 * exp(-6.0 * after) * sin(after * 24.0) * signf(after)), Vector3.ZERO)


## Where its head comes to rest: on its back hair on the step before the hole, its face up and in over the edge, where a hand out of
## the hole finds it and he himself has room behind it.
func head_rest() -> Transform3D:
	var o := out()
	var side := Vector3.UP.cross(o)
	var face := (Vector3.UP * 0.86 - o * 0.44 + side * 0.24).normalized()
	return Transform3D(Basis.looking_at(-face, Vector3.UP * 0.4 - side).orthonormalized(), o * num("head_m") + Vector3.UP * 0.47)


func head_at(age: float) -> Transform3D:
	var from := figure_at(land_s()) * Transform3D(Basis.IDENTITY, Vector3(0, 2.94, 0.06))
	var to := head_rest()
	var roll_s := num("roll_s")
	var k := clampf((age - land_s()) / roll_s, 0.0, 1.0)
	var ease_ := 1.0 - pow(1.0 - k, 1.9)
	var path := to.origin - from.origin
	var flat := path.slide(Vector3.UP)
	var side := Vector3.UP.cross(flat.normalized())
	# Round the trunk that lies in its way, hopping twice, turning as it rolls.
	var at := from.origin.lerp(to.origin, ease_) + side * 1.05 * sin(ease_ * PI) + Vector3.UP * 0.42 * absf(sin(ease_ * TAU)) * (1.0 - ease_)
	return Transform3D(Basis(side, -(1.0 - ease_) * flat.length() / 0.29) * to.basis, at)


func nose() -> Vector3:
	return global_transform * head_rest() * Vector3(0, -0.02, 0.29)


# -------------------------------------------------------------------------------------------------- where it all is

func stand(_on: bool) -> void:
	_solids(board.age_of(self) if is_instance_valid(board) and board._match != null else 0.0)


func _solids(age: float) -> void:
	if shells.size() < SOLIDS:
		return
	var on := []
	if state in [READY, LOOSE]:
		on = [0, 1, 2, 3]
	else:
		var up := age < minf(num("reach_s"), broken())
		on = [1, 2, 3] if up else []
		for i in 8:
			if stands(i, age):
				on.append(4 + i)
		if age >= land_s() and broken() == INF:
			on.append(12)
			if age >= land_s() + 0.42:
				on.append(13)
	for i in SOLIDS:
		var b: Breakable = shells[i]
		if not is_instance_valid(b) or b.standing() == (i in on):
			continue
		if i in on and i >= 4:
			_let_out(b)
		b.stand(i in on)


## The host: who is where a solid comes to stand is let through it till he is clear of it.
func _let_out(b: Breakable) -> void:
	if board._replica:
		return
	for w: Wizard in board.court.wizards:
		if is_instance_valid(w.f):
			board._through(w.f, b, true)
			board._apart.append([w.f, b])


func pose(age: float) -> void:
	if shells.size() < SOLIDS:
		return
	if state in [ACTIVE, SPENT] and broken() == INF:
		var f := global_transform * figure_at(maxf(age, land_s()))
		shells[12].global_transform = f * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0.80, 0))
		shells[13].global_transform = global_transform * wing_at(land_s() + 1.0) * Transform3D(Basis.IDENTITY, Vector3(1.1, 2.0, -0.36))
	_solids(age)
	if state in [ACTIVE, SPENT]:
		_events(age)


func draw(age: float) -> void:
	if figure == null or not state in [ACTIVE, SPENT]:
		return
	var whole := age < broken()
	figure.transform = figure_at(age)
	var down := age >= land_s()
	pieces.lid.visible = age < num("lid_s")
	for i in 8:
		pieces["side%d" % i].visible = stands(i, age)
	for id: String in ["chest", "wingl"]:
		pieces[id].visible = whole and not down
	pieces.gown.visible = whole
	pieces.wingr.visible = whole
	pieces.head.visible = whole and not (state == SPENT)
	pieces.wingr.transform = figure.transform.affine_inverse() * wing_at(age) if down else Transform3D.IDENTITY
	pieces.head.transform = figure.transform.affine_inverse() * head_at(age) if down else Transform3D(Basis.IDENTITY, Vector3(0, 2.94, 0.06))
	var u := clampf((age - 0.12) / (land_s() - 0.12), 0.0, 1.0)
	shade.visible = whole and not down and age > 0.12
	if shade.visible:
		var d := fall()
		shade.transform = Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)).scaled_local(Vector3.ONE * lerpf(1.18, 1.0, u)), d * (num("foot_m") + 1.9) + Vector3.UP * 0.022)
		(shade.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color.a = lerpf(0.45, 0.95, sqrt(u))


func danger(age: float) -> Array:
	if age >= minf(land_s(), broken()):
		return []
	var d := (global_basis * fall()).normalized()
	var aside := d.cross(Vector3.UP)
	var foot := global_position + d * num("foot_m")
	return [{"from": foot - d * 0.2, "to": foot + d * 3.1, "r": 0.72},
		{"from": foot + d * 2.3 - aside * 1.9, "to": foot + d * 2.3 + aside * 1.9, "r": 0.95}]


# ----------------------------------------------------------------------------------------- what happens, once, everywhere

func look(to: int, old: int) -> void:
	match to:
		READY:
			_over.clear()
		LOOSE:
			_noise("world.column_groan", 2.2)
			if drawn:
				figure.transform = figure_at(0.0)
				DustFx.specks(to_global(Vector3(0, H, 0.5)), Vector3.UP, 5.0, Color("b3b9c7"), 25.0)
		ACTIVE, SPENT:
			if old in [READY, LOOSE]:
				_events(board.age_of(self))      # (pose() may have been here first: each only once)
			if to == SPENT:
				_head_rolls_free()


func _once(what: String, at: float, age: float) -> bool:
	if age < at or _over.has(what):
		return false
	_over[what] = true
	return true


func _events(age: float) -> void:
	if _once("burst", 0.0, age):
		_burst_side(age > 0.5)
	if _once("groan", num("crack_s"), age) and age < land_s():
		_noise("world.column_groan", 3.0)
	if _once("lid", num("lid_s"), age):
		_burst_lid(age > num("lid_s") + 0.5)
		if not low():
			goods.open(self, Vector3.UP * 0.5, null, age > num("lid_s") + 0.5)
	if broken() < INF:
		if _once("broken", broken(), age):
			var quiet := age > broken() + 0.5
			for id: String in ["gown", "chest", "wingl", "wingr"]:
				_shatter(id, figure_at(broken()), global_basis * fall() * 1.2 + Vector3.UP * 0.6, quiet, 1.6)
			_boom(to_global(Vector3(0, H + 1.8, 0)), 1.0, quiet)
	elif _once("land", land_s(), age):
		var quiet := age > land_s() + 0.5
		var at := figure_at(land_s())
		var on := global_basis * fall()
		_shatter("chest", at, on * 1.4 + Vector3.UP * 1.5, quiet, 2.4)
		_shatter("wingl", at, on * 1.0 + Vector3.UP * 1.9, quiet, 2.8)
		_boom(global_position + on * (num("foot_m") + 1.6), 1.5, quiet)
		if low():
			for i: int in [(hole() + 1) % 8, (hole() + 7) % 8]:
				_shatter("slab", _side(i), global_basis * _side(i).basis.z * 2.2 + Vector3.UP * 0.5, quiet, 0.7, [10, 11])
				if drawn:
					for n: int in [10, 11]:
						_corner(i, n)


## The side he goes in by, and the one across from it; what lies inside comes to light.
func _burst_side(quiet: bool) -> void:
	var man: Fighter = board._match.wizard(seat).f if by_man() and seat >= 0 and is_instance_valid(board._match) else null
	var at := global_transform * Vector3(out().x * FACE, 0.7, out().z * FACE)
	if low():
		_shatter("slab", _side(hole()), way() * -2.0 + Vector3.UP * 1.3, quiet, 1.8, [10, 11])
		_shatter("slab", _side((hole() + 4) % 8), way() * (1.2 + strength() * 0.25) + Vector3.UP * 0.6, quiet, 1.2, [10, 11])
		if drawn:
			for i: int in [hole(), (hole() + 4) % 8]:
				for n: int in [10, 11]:
					_corner(i, n)
		goods.open(self, way() * strength() * 0.22, man, quiet)
	_boom(at if low() else to_global(Vector3(0, H + 1.0, 0)), 0.8, quiet)


## The lid goes to pieces under the angel's foot, every one of them outwards: nothing of it comes down on him who is in there.
func _burst_lid(quiet: bool) -> void:
	var rows: Array = Art.part("lid").lumps
	for i in rows.size():
		var c: Vector3 = rows[i].c
		var away := Vector3(c.x, 0, c.z)
		away = away.normalized() if away.length() > 0.15 else -fall()
		if low():      # (and nothing of it onto the step before the hole, where the stone head comes to lie)
			away = (away - fall() * (maxf(0.0, away.dot(fall())) + 0.35)).normalized()
		var push := global_basis * (away * (3.1 + 0.3 * sin(i * 5.0)) + fall() * (0.0 if low() else 0.8)) + Vector3.UP * (2.3 + 0.4 * sin(i * 3.0))
		var b := Art.fling(board.court, "lid", [i], global_transform * Transform3D(Basis.IDENTITY, Vector3(0, H - 0.06, 0)), Vector3.ZERO if quiet else push,
			(global_basis * Vector3.UP.cross(away)) * 2.6, clampf(float(rows[i].v) * float(Tuning.value("party.graves").kg_per_l), 1.0, float(Tuning.value("party.graves").kg_most)))
		goods.spare(b, self)


## The two lower corners of a burst side stay, jagged.
func _corner(i: int, n: int) -> void:
	var rows: Array = Art.part("slab").lumps
	for k in rows.size():
		if int(rows[k].n) == n:
			var m := Art.shown("slab", k)
			m.transform = _side(i) * Transform3D(Basis.IDENTITY, rows[k].c)
			m.set_meta("corner", true)
			add_child(m)


func _shatter(id: String, at: Transform3D, v: Vector3, quiet: bool, wild: float, less := []) -> void:
	var rows: Array = Art.part(id).lumps
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s %d %s" % [id, board.court.build_seed, at.origin.round()])
	var mid := Vector3.ZERO
	for r: Dictionary in rows:
		mid += r.c / rows.size()
	for i in rows.size():
		if int(rows[i].n) in less:
			continue
		var away: Vector3 = global_basis * at.basis * ((rows[i].c as Vector3) - mid)
		var push := Vector3.ZERO if quiet else v * rng.randf_range(0.6, 1.2) + away * wild + Vector3(rng.randf_range(-1, 1), rng.randf_range(0, 1), rng.randf_range(-1, 1)) * wild * 0.35
		var b := Art.fling(board.court, id, [i], global_transform * at, push, Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * wild * 2.0,
			clampf(float(rows[i].v) * float(Tuning.value("party.graves").kg_per_l), 1.0, float(Tuning.value("party.graves").kg_most)))
		if by_man() and low():
			goods.spare(b, self)


func _boom(at: Vector3, big: float, quiet: bool) -> void:
	if quiet:
		return
	_noise("world.column_crash" if big > 0.9 else "world.column_crack", 1.0)
	_noise("world.rubble", 0.3)
	var fx := Fx.current
	if not is_instance_valid(fx) or fx.headless:
		return
	Sfx.play("thud", at, 1.0)
	fx.burst("dust", at, int(16 * big), Vector3.UP, big, Color("9ea3b3"))
	fx.burst("debris", at, int(20 * big), Vector3.UP, 1.1 * big, Color("8d94a5"))
	if big > 1.2:
		var on := global_basis * fall()
		var aside := on.cross(Vector3.UP)
		for k: float in [-1.7, -0.9, 0.9, 1.7]:
			fx.burst("dust", at + aside * k + on * 0.8, 9, aside * signf(k) + Vector3.UP * 0.3, 1.2, Color("8f94a6"))
		for k: float in [-1.4, 0.0, 1.4]:
			fx.burst("debris", at + on * k, 10, Vector3.UP, 1.4, Color("b3b9c7"))


func _noise(id: String, up: float) -> void:
	if SoundDirector.current != null:
		SoundDirector.current.play(id, global_position + Vector3.UP * up, String(name))


## Over: the head is a stone like any other now, and he who steps out kicks it away.
func _head_rolls_free() -> void:
	if broken() < INF or not _once("head", 0.0, 0.0):
		return
	Art.fling(board.court, "head", range(Art.part("head").lumps.size()), global_transform * head_rest(), Vector3.ZERO, Vector3.ZERO, 14.0)


# ------------------------------------------------------------------------------------------------------ the host's

func armed(hit: Dictionary) -> void:
	_sum = 0.0
	_last = -1.0
	_deep = 0.0
	_feel = INF
	var from := global_basis.inverse() * ((hit.at as Vector3) - global_position).slide(Vector3.UP)
	var back := global_basis.inverse() * -way()
	# The side he came to, not the one a hand of his grazed.
	var a := (from.normalized() + back * 1.5).normalized() if from.length() > 0.05 else back
	extra = float(posmod(roundi(atan2(a.x, a.z) / TAU * 8.0), 8))
	if (hit.at as Vector3).y - global_position.y < H + 0.02:
		extra += LOW
	if hit.has("f"):
		extra += MAN
	extra += USED * Goods.used(self)


func took(f: Fighter, _hit: Dictionary) -> void:
	if not low() or not board.hold(self, f, 0.7):
		return
	# In through the hole, and curled up on his side in there, his head to the hole.
	var rel: Dictionary = board.holds[f.get_instance_id()].rel
	board.holds[f.get_instance_id()]["lies_s"] = num("lies_s")
	var o := out()
	var side := Vector3.UP.cross(o)
	var com := global_transform.affine_inverse() * Knockback.com(f)
	set_meta(&"in", com)
	const LIES := {"head": [0.80, 0.0, 0.34], "torso": [0.42, 0.0, 0.30], "upperArmL": [0.52, 0.27, 0.36], "upperArmR": [0.52, -0.27, 0.36], "forearmL": [0.74, 0.30, 0.44],
		"forearmR": [0.74, -0.30, 0.44], "thighL": [-0.05, 0.15, 0.40], "thighR": [-0.05, -0.15, 0.30], "shinL": [-0.40, 0.16, 0.36], "shinR": [-0.40, -0.12, 0.24]}
	# He mostly comes in head first. So he is turned about in there as one: from the way he lies in the air to the way he is to
	# lie, on his face or on his back, whichever is nearer (carrier()).
	var where := func(n: String) -> Vector3: return global_transform.affine_inverse() * f.by_name[n].global_position
	var up_ := (where.call("head") - (where.call("thighL") + where.call("thighR")) * 0.5) as Vector3
	var left := (where.call("upperArmL") - where.call("upperArmR")) as Vector3
	up_ = up_.normalized() if up_.length() > 0.05 else -o
	left = left - up_ * left.dot(up_)
	left = left.normalized() if left.length() > 0.02 else up_.cross(Vector3.UP if absf(up_.y) < 0.9 else side).normalized()
	var turn := 1.0
	var about := Quaternion.IDENTITY
	var least := INF
	# (The hand on the side where the stone head comes to lie is the one that finds it, hurt or not.)
	var able := [1.0, -1.0].filter(func(k: float) -> bool:
		return CastBody.hand_there(board._match.wizard(f.slot), "L" if k > 0.0 else "R"))
	for k: float in (able if not able.is_empty() else [1.0, -1.0]):
		var q_ := (Basis(left, up_, left.cross(up_)) * Basis(side * k, o, (side * k).cross(o)).inverse()).orthonormalized().get_rotation_quaternion()
		var a := absf(wrapf(q_.get_angle(), -PI, PI))
		if a < least:
			least = a
			turn = k
			about = q_
	set_meta(&"about", about)
	_hand = "L" if turn > 0.0 else "R"
	for q: VoxelPart in rel:
		var spot: Variant = LIES.get(String(q.part_name))
		if spot != null:
			var at: Vector3 = o * float(spot[0]) + side * float(spot[1]) * turn + Vector3.UP * float(spot[2])
			# (carrier() starts where he is and ends at nothing: so what is written here is where he lies in the end.)
			rel[q] = Transform3D((rel[q] as Transform3D).basis, at)


## From where he touched it to the inside.
func carrier(age: float) -> Transform3D:
	var from: Vector3 = get_meta(&"in", Vector3.ZERO)
	var k := smoothstep(0.0, num("in_s"), age + 0.04)
	var about: Quaternion = get_meta(&"about", Quaternion.IDENTITY)
	var mid := out() * 0.35 + Vector3.UP * 0.33
	var b := Basis(about.slerp(Quaternion.IDENTITY, smoothstep(0.0, num("turn_s"), age)))
	return global_transform * Transform3D(b, mid - b * mid + (from - mid) * (1.0 - k))


## Out of its hold while he was being turned about in there: he does not go on spinning.
func freed(f: Fighter, _way: Vector3) -> void:
	for q: VoxelPart in f.parts:
		if is_instance_valid(q):
			q.angular_velocity *= 0.15


func step(age: float, dt: float) -> void:
	for h: Dictionary in board.holds.values():
		if h.thing == self and age >= num("hold_s"):
			board.release(h.f)
	if _last < land_s() and age >= land_s() and broken() == INF:
		_strike()
	if age < minf(num("reach_s"), broken()) and _sum >= float(board.cfg().strong_J) and broken() == INF:
		extra += UP_THERE * (1 + ceili(age * 30.0))
	_grope(age, dt)
	_off_the_stone(age)
	_last = age


## It is down. Who stands where it strikes is felled and hurt; who is near is shaken; what stands there breaks.
func _strike() -> void:
	var on := (global_basis * fall()).normalized()
	var mps: Array = Tuning.value("party.tomb_angel").fell_mps
	var flat := (global_position * Vector3(1, 0, 1)).dot(on)
	var lie := []      # where those are about to lie, or stand, over whom the wing could come down
	for w: Wizard in board.court.wizards:
		var f := w.f
		if not f.alive or f.torso == null or board.held(f) or (by_man() and w.slot == seat):
			continue
		var worst := Vector3.ZERO
		var at := f.torso.global_position
		for a: Dictionary in danger(0.0):
			var way_: Vector3 = board._leave(a, at, 0.0)
			if way_.length() > worst.length():
				worst = way_
		if worst == Vector3.ZERO:
			var d := (at - global_position).slide(Vector3.UP)
			lie.append(at)
			if d.length() < num("shake_m") and f.state == "stand":
				board.push(f, d.normalized() * num("shake_mps"), global_position + Vector3.UP)
			continue
		# Aside, out from under the trunk; he who stands by its head straight on, before it. Never back under it, as the nearest way
		# out of the marked ground may be.
		var beyond := smoothstep(num("foot_m") + 1.65, num("foot_m") + 2.15, at.dot(on) - flat)
		var aside := on.cross(Vector3.UP)
		var off := (aside * (1.0 if (at - global_position).dot(aside) >= 0.0 else -1.0) * (1.0 - beyond) + on * beyond).normalized()
		var how: String = board.push(f, off * float(mps[0]) + on * 0.6 + Vector3.UP * float(mps[1]), at - on * 1.5 + Vector3.UP * 1.5, true)
		lie.append(at + off * (1.7 if how == "fell" else 0.0))
		if how == "fell":
			goods.unburden(f, 4.0)
			if HitQueue.current != null and is_instance_valid(HitQueue.current):
				_crush(f)
	var gap := [INF, INF]
	for k in 2:
		var wing := global_position + on * 3.4 + on.cross(Vector3.UP) * (1.87 if k == 0 else -1.87)
		for at: Vector3 in lie:
			gap[k] = minf(gap[k], (at - wing).slide(Vector3.UP).length())
	if gap[0] < WING_M and gap[1] > gap[0]:
		extra += OTHER
	var space := get_world_3d().direct_space_state
	for a: Dictionary in danger(0.0):
		var q := PhysicsShapeQueryParameters3D.new()
		var run: Vector3 = a.to - a.from
		q.shape = box(Vector3(float(a.r) * 1.6, 1.0, run.length()))
		q.transform = Transform3D(Basis.looking_at(run.normalized(), Vector3.UP), (a.from + a.to) * 0.5 + Vector3.UP * 0.65)
		q.collision_mask = VoxelPart.LAYER_WORLD
		for r: Dictionary in space.intersect_shape(q, 24):
			if r.collider is Breakable and not (r.collider as Breakable).broken and not ((r.collider as Node).has_meta(&"map_thing") and r.collider.get_meta(&"map_thing") == self):
				(r.collider as Breakable).struck((r.collider as Node3D).global_position + Vector3.UP * 0.7, num("break_J"), (on + Vector3.DOWN).normalized())


func _crush(f: Fighter) -> void:
	var best: VoxelPart = f.torso
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed and String(q.part_name).begins_with("upperArm") and q.global_position.y > best.global_position.y:
			best = q
	var J := num("land_J")
	var ev := HitEvent.new()
	ev.kind = "blunt"
	ev.part = String(best.part_name)
	ev.can_sever = false       # (the map's own stone: it breaks, it never severs)
	ev.point = best.global_position + Vector3.UP * best.half_ext.y * 0.6
	ev.velocity = Vector3.DOWN * 7.0
	ev.mass_kg = J / 7.0
	ev.normal = Vector3.UP
	HitQueue.current.push(ev, f, best, J, ev.point)


## Lying in there he puts an arm out of the hole, feels about on the step, and what rolls under his hand has a nose. First in the
## tomb's hold, then as he gets up; his own arm all the while.
func _grope(age: float, dt: float) -> void:
	if not low() or not by_man() or seat < 0 or broken() < INF or age < num("grope_s") or age > num("grope_s") + num("grope_for_s"):
		return
	var w: Wizard = board._match.wizard(seat)
	var f := w.f
	if not f.alive or not f.state in ["down", "rising"] or (f.torso.global_position - global_position).slide(Vector3.UP).length() > 1.3:
		return
	if _last < num("grope_s"):
		_hand = _reaching_hand(w)
	var side := ""
	for s: String in [_hand, CastBody.other(_hand)]:
		if CastBody.hand_there(w, s):
			side = s
			break
	if side == "":
		return
	var since := age - num("grope_s")
	var face := global_transform * head_rest()
	# Up over the edge; about on the step, twice; high up, as the head rolls in where it was; then brow, nose and chin, a pat.
	var over := global_transform * (out() * 1.05 + Vector3.UP * 0.86)
	var step_ := global_transform * (out() * 1.26 + Vector3.UP.cross(out()) * (0.25 + 0.2 * sin(since * 17.0)) + Vector3.UP * (0.66 + 0.07 * cos(since * 34.0)))
	var on_it := face * _skin(Vector3(0.05 * sin(since * 19.0), 0.09 * cos(since * 14.0) - 0.02, 0.24), PALM + 0.03 * absf(sin(since * 24.0)))
	var there := land_s() + num("roll_s") - num("grope_s")
	var high := global_transform * (out() * 1.0 + Vector3.UP.cross(out()) * 0.16 + Vector3.UP * 1.05)
	var goal := over.lerp(step_, smoothstep(0.12, 0.30, since)).lerp(high, smoothstep(there - 0.24, there - 0.14, since)).lerp(on_it, smoothstep(there, there + 0.12, since))
	# (Round it, never through it: a hand that is still behind the face, or beside it, comes over the brow first.)
	var now := face.affine_inverse() * f.hand_world(side)
	var behind := maxf(smoothstep(0.24, 0.10, now.z), smoothstep(0.30, 0.44, Vector2(now.x, now.y).length())) if since > there else 0.0
	goal = goal.lerp(face * Vector3(0, 0.20, 0.46) + Vector3.UP * 0.06, behind)
	_feel = minf(_feel, f.hand_world(side).distance_to(face * Vector3(0, 0, 0.27)))
	var id := f.get_instance_id()
	var laid_there: bool = board.holds.has(id) and board.holds[id].thing == self
	if laid_there:
		var h: Dictionary = board.holds[id]
		if not h.has("lay"):
			h["lay"] = h.rel.duplicate()
			for q: VoxelPart in [f.arm[side].upper, f.arm[side].fore]:
				h.rel.erase(q)      # (this arm goes its own way now)
		# (He comes to the hole with it, and farther if his arm would be too short.)
		var up: VoxelPart = f.arm[side].upper
		if up.parent_part != null:
			var short := (up.parent_part.global_transform * up.pa).distance_to(nose()) - 0.58
			if _deep > 0.0:
				short = -_deep * 2.0
			h["far"] = clampf(float(h.get("far", 0.0)) + short * dt * 8.0, -0.14, 0.14)
		var k := smoothstep(0.0, 0.24, since)
		var more := out() * (0.13 * k + float(h.get("far", 0.0))) + Vector3.UP * 0.08 * k
		# (His own head beside that arm and no farther out than this: behind it lies the stone one.)
		var across := Vector3.UP.cross(out())
		var tuck := across * -0.14 * signf((h.lay[up].origin as Vector3).dot(across)) * k if h.lay.has(up) else Vector3.ZERO
		for q: VoxelPart in h.rel:
			var laid: Transform3D = h.lay[q]
			var spot := laid.origin + more
			if q == f.head:
				spot += tuck
				spot -= out() * maxf(0.0, spot.dot(out()) - (num("head_m") - 0.47))
			h.rel[q] = Transform3D(laid.basis, spot)
	# Firmly: his own arm is slack while he lies there, and draws in as he rises. His trunk takes the counterpart, as long as he
	# lies: he reaches, he is not dragged out by his hand.
	f.slack_arms(0.06, 0.15, 0.04)      # (a whole arm would draw back to where its own muscles want it)
	var bow := face.basis.z * 0.30 + Vector3.UP * 0.22      # (his elbow over the brow)
	var spots := _arm_to(f, side, goal, bow)
	for i in 3:      # (and so far out that no part of the forearm would lie in the stone)
		if spots.is_empty() or since < there:
			break
		var off := Vector3.ZERO
		for k in 5:
			var d := _into(face, (spots[ELBOW] as Vector3).lerp(spots[HAND], 0.2 + 0.2 * k))
			if d.length() > off.length():
				off = d
		if off == Vector3.ZERO:
			break
		bow += off * 1.2
		# (A straight arm has no elbow to give way with: then the hand goes aside.)
		if (spots[HAND] as Vector3).distance_to(goal) > 0.03:
			goal += off
		spots = _arm_to(f, side, goal, bow)
	var lines := {}      # part -> [its near end, its far end, in its own frame; the way it is to point]
	if not spots.is_empty():
		var upper: VoxelPart = f.arm[side].upper
		var fore: VoxelPart = f.arm[side].fore
		lines = {upper: [upper.ca, fore.pa, (spots[ELBOW] as Vector3) - upper.parent_part.global_transform * upper.pa], fore: [fore.ca, f.hand_point, (spots[HAND] as Vector3) - (spots[ELBOW] as Vector3)]}
	spots.erase(ELBOW)
	spots.erase(HAND)
	for q: VoxelPart in spots:
		# (Turned as well as drawn there: about its own length it is left alone.)
		var line: Vector3 = (q.global_basis * ((lines[q][1] as Vector3) - (lines[q][0] as Vector3))).normalized()
		var want: Vector3 = (lines[q][2] as Vector3).normalized()
		var axis := line.cross(want)
		var turn := axis.normalized() * minf(line.angle_to(want) * 20.0, 14.0) if axis.length() > 0.001 else Vector3.ZERO
		q.angular_velocity += (turn - q.angular_velocity.slide(line)) * minf(1.0, dt * 60.0)
		var pull := (((spots[q] as Vector3) - q.global_position) * 20.0).limit_length(5.0) - q.linear_velocity
		var push := (pull * minf(1.0, dt * 100.0) + Vector3.UP * f.gravity * dt) * q.mass
		q.apply_central_impulse(push)
		if f.state == "down":
			f.torso.apply_central_impulse(-push)


## From `p` (the stone head's frame) straight away from its middle to `off` outside of its stone.
static func _skin(p: Vector3, off: float) -> Vector3:
	return p + p.normalized() * (Art.depth("head", p) + off)


## How far a point of his arm has to go, in the world, to lie on the stone head at `face` with its skin; zero: it is clear of it.
static func _into(face: Transform3D, at: Vector3) -> Vector3:
	var p := face.affine_inverse() * at
	if p.length() > 0.55:
		return Vector3.ZERO
	return face.basis * p.normalized() * Art.depth("head", p - p.normalized() * minf(PALM, p.length() * 0.5))


## His forearms lie on the stone head, never in it, wherever he, or it, is just going. From when his hand is before its face it is a
## solid for them alone (one for all of him could hold him down in there); till then a forearm is pushed off it, and, while it rolls,
## out of the place where it will lie: a head that rolls in upon his arm has his arm in it.
func _off_the_stone(age: float) -> void:
	if not low() or not by_man() or seat < 0 or age < land_s() or broken() < INF:
		return
	var f: Fighter = board._match.wizard(seat).f
	var laid := age >= land_s() + num("roll_s") and age < play_s() - 0.05
	# (Once on it, as long as that arm is over it: also when he is on his feet already.)
	var feels := laid and (_near_it(f) if _cheek.collision_layer != 0 else f.state in ["down", "rising"] and _feels_it(f))
	if (_cheek.collision_layer != 0) != feels:
		_cheek.transform = head_rest()
		_cheek.collision_layer = ARMS_ONLY if feels else 0
	for side: String in ["L", "R"]:
		var q: VoxelPart = f.arm[side].fore
		if is_instance_valid(q) and not q.severed and (q.collision_mask & ARMS_ONLY != 0) != feels:
			q.collision_mask ^= ARMS_ONLY
	var rolls := age < land_s() + num("roll_s")
	var faces := [global_transform * head_rest(), global_transform * head_at(age)] if rolls else [global_transform * head_rest()]
	_body_off(f, faces)
	for side: String in ["L", "R"]:
		var fore: VoxelPart = f.arm[side].fore
		if not is_instance_valid(fore) or fore.severed or fore.missing or not fore.is_inside_tree() or faces.all(func(x: Transform3D) -> bool: return fore.global_position.distance_to(x.origin) > 0.9):
			continue
		var s := PhysicsServer3D.body_get_direct_state(fore.get_rid())
		var long := maxf(0.05, (f.hand_point - fore.ca).length())
		var v := s.linear_velocity
		var w := s.angular_velocity
		var mid := fore.global_position
		for k in 6:
			var at := (fore.global_transform * fore.ca).lerp(f.hand_world(side), 0.1 + 0.19 * k)
			var off := Vector3.ZERO
			for face: Transform3D in faces:
				var d := _into(face, at)
				if d.length() > off.length():
					off = d
			if off == Vector3.ZERO:
				continue
			var n := off.normalized()
			if rolls:
				n = (n + (faces[0] as Transform3D).basis.z * 0.8).normalized()      # (to where its face will look: up and aside)
			var r := at - mid
			var more := minf(off.length() * 40.0, 5.0) - (v + w.cross(r)).dot(n)
			if more > 0.0:
				# (A rod pushed at this point of it: it goes, and it turns.)
				var turn := 12.0 / (long * long)
				var push := n * more / (1.0 + turn * r.cross(n).length_squared())
				v += push
				w += r.cross(push) * turn
		s.linear_velocity = v
		s.angular_velocity = w


## His head, trunk, upper arms and legs are no solid's: he is moved off the stone. Held in there, each part back into the tomb; else
## that part and all of him with it, away from it along the floor: so it neither turns him over nor holds him down.
func _body_off(f: Fighter, faces: Array) -> void:
	_deep = 0.0
	if not f.alive:
		return
	var kept: bool = board.held(f)
	for q: VoxelPart in f.parts:
		if not is_instance_valid(q) or q.severed or q.missing or String(q.part_name).begins_with("forearm"):
			continue
		var deep := 0.0
		for face: Transform3D in faces:
			if q.global_position.distance_to(face.origin) > (0.62 if q == f.head else 1.0):
				continue
			var into := face.affine_inverse() * q.global_transform
			var points := RIM
			if q == f.head:      # (his face is the one thing everybody looks at: its own voxels, every 13th)
				points = range(0, q.alive.size(), 13).filter(func(i: int) -> bool: return q.alive[i] != 0).map(func(i: int) -> Vector3: return q.local_of(i) / q.half_ext)
			for p: Vector3 in points:
				var at := into * (p * q.half_ext)
				if at.length() < 0.55:
					deep = maxf(deep, Art.head_depth(at))
		if deep <= 0.0:
			continue
		_deep = maxf(_deep, deep)
		if kept or q == f.head or f.state != "stand":      # (a foot that swings out as he rises, too)
			var n := (global_basis * -out()).normalized() if kept else (q.global_position - (faces[0] as Transform3D).origin).slide(Vector3.UP).normalized()
			q.linear_velocity += n * maxf(0.0, minf(deep * 30.0, 3.0) - q.linear_velocity.dot(n))
	if _deep > 0.0 and not kept:
		var all := (Knockback.com(f) - (faces[0] as Transform3D).origin).slide(Vector3.UP).normalized()
		var more := maxf(0.0, minf(_deep * 15.0, 2.0) - Knockback.com_velocity(f).dot(all))
		for q: VoxelPart in f.parts:
			if is_instance_valid(q) and not q.severed:
				q.linear_velocity += all * more


## Some of either forearm still over the stone head, or beside it.
func _near_it(f: Fighter) -> bool:
	var at := global_transform * head_rest().origin
	for side: String in ["L", "R"]:
		var q: VoxelPart = f.arm[side].fore
		if is_instance_valid(q) and not q.severed and Geometry3D.get_closest_point_to_segment(at, q.global_transform * q.ca, f.hand_world(side)).distance_to(at) < 0.56:
			return true
	return false


static func _rim() -> Array:
	var all := [Vector3.ZERO]
	for h: float in [-0.9, -0.45, 0.0, 0.45, 0.9]:
		for i in 8:
			all.append(Vector3(0, h, (0.7 if absf(h) > 0.8 else 0.95)).rotated(Vector3.UP, TAU * i / 8.0))
	return all


## Whether his hand is before the stone face, or some of that forearm in the stone: but no more of it than the solid itself pushes
## out.
func _feels_it(f: Fighter) -> bool:
	var fore: VoxelPart = f.arm[_hand].fore
	if not is_instance_valid(fore) or fore.severed or fore.missing:
		return false
	var in_ := (global_transform * head_rest()).affine_inverse()
	var hand := in_ * f.hand_world(_hand)
	var deep := 0.0
	for k in 6:
		deep = maxf(deep, Art.depth("head", (in_ * (fore.global_transform * fore.ca)).lerp(hand, 0.2 * k)))
	if deep > 0.08:
		return false
	return deep > 0.0 or hand.z > 0.28 and absf(hand.x) < 0.26 and absf(hand.y) < 0.28


## The empty hand, if he has it: a wand would only poke about in that face.
func _reaching_hand(w: Wizard) -> String:
	var bare := CastBody.other(w.wand_side())
	if CastBody.hand_there(w, bare):
		return bare
	return CastBody.other(bare)


## Where the middles of his upper arm and forearm are when his hand is at `goal`, or as near as they reach (Fighter._reach_arm).
static func _arm_to(f: Fighter, side: String, goal: Vector3, bow: Vector3) -> Dictionary:
	var up: VoxelPart = f.arm[side].upper
	var fore: VoxelPart = f.arm[side].fore
	if up.parent_part == null or up.severed or fore.severed:
		return {}
	var sh: Vector3 = up.parent_part.global_transform * up.pa
	var el: Vector3 = (sh + goal) * 0.5 + bow
	var l1 := (fore.pa - up.ca).length()
	var l2 := (f.hand_point - fore.ca).length()
	for i in 8:
		el = goal + (el - goal).normalized() * l2
		el = sh + (el - sh).normalized() * l1
	var hand := el + (goal - el).normalized() * l2
	return {ELBOW: el, HAND: hand, up: sh.lerp(el, up.ca.length() / maxf(l1, 0.01)), fore: el.lerp(hand, fore.ca.length() / maxf(l2, 0.01))}


func bite(at: Vector3, J: float, dir: Vector3) -> void:
	if state == ACTIVE and not board._replica and at.y - global_position.y > H:
		_sum += J
	if not drawn:
		return
	var best: Block = null
	var least := 0.7
	for s: Block in stones:
		if s.is_visible_in_tree() and s.far(at) < least:
			least = s.far(at)
			best = s
	if best != null:
		best.carve(at, bite_m(J))
		DustFx.specks(at, -dir, 1.5, Color("8d94a5"), J)


func mend() -> void:
	_over.clear()
	_cheek.collision_layer = 0
	for c: Node in get_children():
		if c.has_meta("corner"):
			c.queue_free()
	for s: Block in stones:
		s.mend()
		s.visible = true
	if figure != null:
		figure.transform = Transform3D(Basis.IDENTITY, Vector3(0, H, 0))
		pieces.wingr.transform = Transform3D.IDENTITY
		pieces.head.transform = Transform3D(Basis.IDENTITY, Vector3(0, 2.94, 0.06))
		shade.visible = false


## Where a skeleton sits in there: against the far side, its face to the hole. And where a dead man lies: along that side.
func seat_of() -> Transform3D:
	var o := out()
	return global_transform * Transform3D(Basis(Vector3.UP, atan2(o.x, o.z)), -o * 0.45 + Vector3.UP * 0.08)


func bed() -> Transform3D:
	return global_transform * Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(0.95, 0.26, -0.30))
