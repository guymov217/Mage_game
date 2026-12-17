extends Node
## (Clothes, docs/tech/clothes.md 2.4, 7.5) The cloth takes nothing off a blow: what each blow of the matrix does to him
## (removed voxels, damage, bleeding, severed, his parts' hp) is what it does with the cloth layer off. Two checks: the
## cloth's own step (ClothLayer.on_hit, the one hook in Fighter.apply_hit) leaves the blow's result and his body exactly
## as they were (checked around the hook, every blow); and the same matrix on a wizard with the layer off and on agrees
## (two scenes: the standing poses differ by a hair between scenes, so within a small margin; severing exactly).

var t
const Kit := preload("res://tests/cloth_kit.gd")


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## A blow's result in plain numbers (its parts by name, its removed voxels by index): what can be compared.
func _plain(v: Variant, depth := 0) -> Variant:
	if depth > 4:
		return "..."
	match typeof(v):
		TYPE_OBJECT:
			return String(v.part_name) if v is VoxelPart else ("<%s>" % v.get_class() if v != null else "null")
		TYPE_DICTIONARY:
			var d := {}
			var ks: Array = (v as Dictionary).keys()
			ks.sort()
			for k in ks:
				d[str(k)] = _plain(v[k], depth + 1)
			return str(d)
		TYPE_ARRAY:
			var a := []
			for x in v:
				a.append(_plain(x, depth + 1))
			return str(a)
	return str(v)


func _snap(f: Fighter, res: Dictionary) -> Array:
	var r := {}
	for k in res:
		if k != "cloth":
			r[k] = res[k]
	return [_plain(r), Kit.body_state(f)]


func _run(on: bool) -> Array:
	ClothLayer.enabled = on
	var c := Courtyard.open(self, true)
	await _steps(90)
	var f: Fighter = (c.wizards[1] as Wizard).f
	var src: Vector3 = (c.wizards[0] as Wizard).f.torso.global_position
	var out := []
	for b in Kit.matrix(f):
		var res := Kit.strike(f, b[1], src, b[2], b[3], b[4], b[5])
		out.append([b[0], Kit.removed_n(res), float(res.dmg), (res.get("severed", []) as Array).size()])
		await _steps(4)
	out.append(Kit.body_state(f))
	c.queue_free()
	await _steps(2)
	ClothLayer.enabled = true
	return out


func test_the_cloth_step_changes_nothing_of_the_blow() -> void:
	var c := Courtyard.open(self, true)
	await _steps(90)
	var f: Fighter = (c.wizards[1] as Wizard).f
	var src: Vector3 = (c.wizards[0] as Wizard).f.torso.global_position
	var real: Callable = Fighter.cloth_hook
	var diffs := []
	var calls := [0]
	Fighter.cloth_hook = func(ff: Fighter, part: VoxelPart, hit: Dictionary, res: Dictionary, ctx: Dictionary) -> void:
		var before := _snap(ff, res)
		real.call(ff, part, hit, res, ctx)
		calls[0] += 1
		var after := _snap(ff, res)
		if before != after:
			diffs.append(String(part.part_name))
	for b in Kit.matrix(f):
		Kit.strike(f, b[1], src, b[2], b[3], b[4], b[5])
		await _steps(2)
	Fighter.cloth_hook = real
	t.check(calls[0] >= Kit.matrix(f).size(), "the cloth saw every blow (%d)" % calls[0])
	t.check(diffs.is_empty(), "and changed nothing of any blow's result or his body (%s)" % [diffs])
	c.queue_free()


func test_the_same_blows_with_and_without_cloth() -> void:
	var off := await _run(false)
	var on := await _run(true)
	for i in off.size() - 1:
		print("     %s: off removed %d dmg %.2f severed %d | on removed %d dmg %.2f severed %d" % [off[i][0], off[i][1], off[i][2], off[i][3], on[i][1], on[i][2], on[i][3]])
		t.check(off[i][3] == on[i][3], "%s: severed the same" % off[i][0])
		t.check(absi(int(off[i][1]) - int(on[i][1])) <= maxi(3, int(0.15 * float(off[i][1]))), "%s: removed the same, within a hair (%d / %d)" % [off[i][0], off[i][1], on[i][1]])
		t.check(absf(float(off[i][2]) - float(on[i][2])) <= maxf(0.05, 0.1 * float(off[i][2])), "%s: damage the same, within a hair (%.2f / %.2f)" % [off[i][0], off[i][2], on[i][2]])
