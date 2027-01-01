extends "res://scripts/ordan/maps/map_thing.gd"
## The bare block of the shared base's suites (test_map_things, map_things_throws): no look, no joke, every hook of a special
## thing used once in the plainest way. Not a suite.
static var solids := [["box", Vector3(1.4, 1.6, 1.4), Vector3(0, 0.8, 0)]]   # [box, size, middle] or [drum, Vector3(r, h, 0), middle, matter]
static var lasts := 2.0
static var rides := false          # it takes him along: up and across in `lasts`
static var back := false           # half way it throws him back along the way he came
static var ring := 0.0             # its danger, a disc of this radius
var seen := []                     # what look() was told
var free_ones := 0
var cells: Node3D


func build() -> void:
	for s: Array in solids:
		add_shell(box(s[1]) if s[0] == "box" else drum(s[1].x, s[1].y), Transform3D(Basis.IDENTITY, s[2]), s[3] if s.size() > 3 else "stone")
	cells = Cells.new()
	add_child(cells)
	var list := []
	for x in range(-7, 7):
		for y in 16:
			for z in range(-7, 7):
				list.append([Vector3(x + 0.5, y + 0.5, z + 0.5) * 0.1, Vector3.ONE * 0.1, Color(0.6, 0.6, 0.65)])
	cells.set_cells(list)
	room = Vector3(1.6, 2.0, 1.6)


func play_s() -> float:
	return lasts


func armed(hit: Dictionary) -> void:
	extra = clampf((hit.at as Vector3).y, 0.0, 10.0)


func took(f: Fighter, _hit: Dictionary) -> void:
	if rides:
		board.hold(self, f)


func carrier(age: float) -> Transform3D:
	var k := smoothstep(0.0, lasts * 0.5, age)
	return Transform3D(Basis(Vector3.UP, k), global_position + (Vector3.UP * 1.4 + way() * 0.8) * k)


func step(age: float, _dt: float) -> void:
	if back and age > lasts * 0.5:
		for h: Dictionary in board.holds.values():
			if h.thing == self:
				board.release(h.f, -way() * strength() * 0.8 + Vector3.UP * 1.2, true)


func look(state: int, old: int) -> void:
	seen.append([state, old])
	if state == SPENT:
		stand(false)


func danger(_age: float) -> Array:
	return [{"at": global_position, "r": ring}] if ring > 0.0 else []


func freed(_f: Fighter, _dir: Vector3) -> void:
	free_ones += 1
