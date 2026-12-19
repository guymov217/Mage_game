extends Node3D
## The page owns damage by paper coordinates. The four resting meshes and the
## temporary moving cells are different views of that same sheet and rune.
const FoldMap := preload("res://scripts/creatures/fold_map.gd")
const MISSING := Vector3i(-1,-1,-1)
const KNOT_WIDTH := 6
const KNOT_COUNT := KNOT_WIDTH*KNOT_WIDTH*KNOT_WIDTH
# One gold line on black ink, a hooked turn (art/creatures/source/chapter.py RUNE): thin and
# asymmetric, so the knot never reads as a checkerboard, a code or a face.
const RUNE := ["......",".####.",".#..#.",".#.##.",".#....","......"]
const SEAL := Color("ead9a0")
const ASH := Color("6d6658")  # what burnt paper crumbles to (DESIGN palette: אפר)
const BLACK := Color("1a1d33")
# Damage codes on the R8 map. A fully white pixel is reserved for a hole.
# Mark strengths (a mark only ever deepens) and the colours the folding surface draws them in;
# the static surface reads the same strengths (creature_visual.gd shader bands).
const MARKS := {"tear": 0.15, "crease": 0.3, "scorch": 0.42, "ember": 0.55, "burn": 0.75}
const INKS := {"tear": Color("efe8d6"), "crease": Color("9d927a"), "scorch": Color("6b4a2c"), "ember": Color("ff9a2e"), "burn": Color("2a2420")}
const MOVING_SURFACE := """
shader_type spatial;
uniform float glow;
varying float hot;
void vertex() { hot = INSTANCE_CUSTOM.x; }
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.76;
	EMISSION = ALBEDO * hot * glow;
}
"""
static var _shader: Shader
static var _palettes: Dictionary = {}
static var _ball := PackedVector3Array()
var _crush := -1
var ids := PackedInt32Array()
var keys: Array[Vector3i] = []
var damage: Dictionary[int,String] = {}
var _knot_losses: Dictionary[int,bool] = {}
var _faded := false
var _model: String
var _unit: float
var _rune: MultiMeshInstance3D
var _moving: MultiMeshInstance3D
var _rest_center: Vector3
var _target := ""
var _step := -1
var _dirty := true
var _restore: Array[bool] = []
var positions := PackedVector3Array()


func bind_form(key: String, unit: float) -> void:
	_model = key
	_unit = unit
	ids = FoldMap.ids(key)
	keys.resize(ids.size())
	keys.fill(MISSING)
	_rest_center = FoldMap.rune_center(key)
	_target = ""
	_step = -1
	_crush = -1
	_restore.clear()
	positions = PackedVector3Array()
	_dirty = true
	if not _moving:
		_moving = _batch("FoldingPaper", ids.size())
		_rune = _batch("Knot", KNOT_COUNT)
		_rebuild_rune()
	_moving.hide()
	_rune.transform = Transform3D(Basis.IDENTITY, _rest_center)
	_set_glow(_rune, 0.3)


func _batch(label: String, count: int) -> MultiMeshInstance3D:
	if not _shader:
		_shader = Shader.new()
		_shader.code = MOVING_SURFACE
	var material := ShaderMaterial.new()
	material.shader = _shader
	var box := BoxMesh.new()
	box.size = Vector3.ONE * (_unit * 0.994 if label=="Knot" else _unit)
	box.material = material
	var node := MultiMeshInstance3D.new()
	node.name = label
	# A crease is a discrete pose. Interpolating the first visible frame
	# would blend its paper with an empty or unrelated previous batch.
	if label=="FoldingPaper":
		node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = true
	batch.mesh = box
	batch.instance_count = count
	node.multimesh = batch
	add_child(node)
	return node


func _set_glow(node: MultiMeshInstance3D, amount: float) -> void:
	var material := (node.multimesh.mesh as BoxMesh).material as ShaderMaterial
	material.set_shader_parameter("glow",0.0 if _faded else roundf(amount*10.0)/10.0)


func _draw(batch: MultiMesh, slot: int, point: Vector3, color: Color, light: float) -> void:
	batch.set_instance_transform(slot,Transform3D(Basis.IDENTITY,point))
	batch.set_instance_color(slot,color.srgb_to_linear())
	batch.set_instance_custom_data(slot,Color(light,0,0,0))


func _knot_grid(i: int) -> Vector3i:
	return Vector3i(i%KNOT_WIDTH, (i/KNOT_WIDTH)%KNOT_WIDTH, i/(KNOT_WIDTH*KNOT_WIDTH))


func _knot_point(i: int) -> Vector3:
	return (Vector3(_knot_grid(i))-Vector3.ONE*((KNOT_WIDTH-1)*0.5))*_unit


func _rebuild_rune() -> void:
	var n := 0
	for i in KNOT_COUNT:
		if _knot_losses.has(i):
			continue
		var p := _knot_grid(i)
		var light: bool = (p.z in [0,5] and RUNE[p.y][p.x] == "#") or \
			(p.x in [0,5] and RUNE[p.y][p.z] == "#") or \
			(p.y in [0,5] and RUNE[p.z][p.x] == "#")
		var color := SEAL if light else BLACK
		if _faded:
			color = Color("706a67") if light else Color("302d30")
		_draw(_rune.multimesh,n,_knot_point(i),color,1.0 if light and not _faded else 0.0)
		n += 1
	_rune.multimesh.visible_instance_count = n


func fade() -> void:
	_faded = true
	_set_glow(_rune,0.0)
	_set_glow(_moving,0.0)
	_rebuild_rune()


func center() -> Vector3:
	return _rune.position


func remaining() -> int:
	return KNOT_COUNT-_knot_losses.size()


func damage_knot(at: Vector3, radius: float) -> int:
	if radius <= 0.0 or remaining()==0:
		return 0
	# A second bolt continues into the nearest intact layer of the same
	# wound. The volumetric budget is a sphere measured in 4 cm cells.
	var count := clampi(roundi(4.0*PI*pow(radius/_unit,3.0)/3.0),1,remaining())
	var impacts: Array[int] = []
	var distances := PackedFloat32Array()
	distances.resize(KNOT_COUNT)
	for i in KNOT_COUNT:
		if not _knot_losses.has(i):
			impacts.append(i)
			distances[i] = at.distance_squared_to(_rune.transform * _knot_point(i))
	impacts.sort_custom(func(i:int,j:int) -> bool:
		return i<j if distances[i]==distances[j] else distances[i]<distances[j])
	for i in count:
		_knot_losses[impacts[i]] = true
	_rebuild_rune()
	return count


func mark(points, kind: String) -> void:
	if not MARKS.has(kind) and kind!="clear":
		return
	for id: int in points:
		if id<0 or id>=ids.size():
			continue
		var old: String = damage.get(id,"")
		if kind=="clear":
			damage.erase(id)
		elif MARKS[kind] >= float(MARKS.get(old,0.0)):
			damage[id] = kind
	_dirty = true


func tear(id: int) -> void:
	# The four neighbors on the sheet need not be neighbors in world space.
	if id%40>0:
		mark([id-1],"tear")
	if id%40<39:
		mark([id+1],"tear")
	mark([id+40,id-40],"tear")


func clear_embers() -> void:
	for id: int in damage.keys():
		if damage[id]=="ember":
			damage[id] = "burn"
	_dirty = true


static func _colors(key: String) -> PackedColorArray:
	if not _palettes.has(key):
		var order := FoldMap.ids(key)
		var raw := FileAccess.get_file_as_bytes("res://art/creatures/voxels/"+key+".vox")
		var palette := 72 + order.size()*4
		var result := PackedColorArray()
		result.resize(order.size())
		for i in order.size():
			var b := palette + (raw[63+4*i]-1)*4
			result[order[i]] = Color8(raw[b],raw[b+1],raw[b+2])
		_palettes[key] = result
	return _palettes[key]


func _draw_fold(visual) -> void:
	# The inner plies expose the actual printed page as the fold turns.
	var surface := _model if _step < 2 else "foldling_sheet" if _step==2 else _target
	var palette := _colors(surface)
	var n := 0
	for id in ids.size():
		var grid := keys[id]
		if not visual.cells.has(grid):
			continue
		var base := palette[id]
		var kind: String = damage.get(id,"")
		var col: Color = INKS.get(kind,base)
		# Illuminate the active lines of the paper before the first crease.
		var column := id%40
		var row := id/40
		var line: bool = column%10==0 or row%10==0
		if line and kind=="" and _crush<0 and _step<4 and (_step==0 or (column/10+row/10)%4 == _step-1):
			col = SEAL
		_draw(_moving.multimesh,n,positions[id],col,1.0 if col in [SEAL,INKS.ember] else 0.0)
		n += 1
	_moving.multimesh.visible_instance_count = n
	_dirty = false


func _crumple_positions(amount: float, opening: bool) -> PackedVector3Array:
	# Pack every canonical sheet ID once into the rough sphere, including
	# absent cells. Releasing never silently patches a hole or heals a crease.
	if _ball.is_empty():
		var weighted: Array[Vector4] = []
		for y in range(-7,7):
			for x in range(-7,7):
				for z in range(-7,7):
					var p := Vector3(x+0.5,y+0.5,z+0.5)
					var rough := sin(p.x*2.1+p.y)*cos(p.z*2.5-p.y)
					var weight := p.length_squared()+4.0*rough
					weighted.append(Vector4(p.x,p.y,p.z,weight))
		weighted.sort_custom(func(a: Vector4,b: Vector4) -> bool:
			return a < b if a.w == b.w else a.w < b.w)
		var box := FoldMap.positions("foldling_box")
		_ball.resize(box.size())
		var order: Array = range(box.size())
		order.sort_custom(func(a:int,b:int) -> bool: return box[a].length_squared()<box[b].length_squared())
		for slot in box.size():
			var pt := weighted[slot]
			_ball[order[slot]] = Vector3(pt.x,pt.y,pt.z)*_unit
	if amount>=1.0:
		return _ball
	var src := FoldMap.positions("foldling_sheet" if opening else _model)
	if amount<=0.0:
		return src
	var result := PackedVector3Array()
	result.resize(src.size())
	for id in src.size():
		result[id] = src[id].lerp(_ball[id],amount)
	return result


func step(visual, mem: Dictionary, age: float) -> void:
	var target: String = mem.get("fold_target","")
	var opening := float(mem.get("open_until",0.0))>age
	var crush := -1
	if opening:
		target = "foldling_sheet"
		crush = roundi(16.0 * clampf((float(mem.open_until)-age)/2.0,0.0,1.0))
	elif float(mem.get("crumpled",0.0)) > age:
		target = "foldling_box"
		var start := float(mem.get("grip_start",0.0))
		var duration := maxf(0.01,float(mem.get("grip_end",0.0))-start)
		crush = roundi(16.0*smoothstep(0.0,duration,age-start))
	if target == "":
		if _target != "":
			for i in visual._parts.size():
				visual._parts[i].visible = _restore[i]
			_moving.hide()
			_restore.clear()
			positions = PackedVector3Array()
			_step = -1
			_crush = -1
			_target = ""
			_set_glow(_rune,0.3)
		var anchor := "body"
		if _model=="foldling_box":
			anchor = "block"
		# The open page bends around a stationary center, shared by all panels.
		var slot: int = visual._names.find(anchor)
		if slot<0:
			_rune.transform = Transform3D(Basis.IDENTITY,_rest_center)
		else:
			_rune.transform = visual._parts[slot].transform.translated_local(_rest_center-visual._rest[slot])
		return
	var stage := clampi(int(mem.get("fold_steps",0)),0,4)
	if _target=="":
		for mesh: MeshInstance3D in visual._parts:
			_restore.append(mesh.visible)
			mesh.hide()
		_moving.show()
	if _target!=target or _step!=stage or _crush!=crush:
		_target=target
		_step=stage
		_crush=crush
		if crush >= 0:
			positions = _crumple_positions(crush/16.0,opening)
		else:
			positions = FoldMap.step_positions(_model,target,stage)
		var core := Vector3.ZERO
		for id in positions.size():
			if FoldMap.is_rune(id):
				core += positions[id]
		_rune.transform = Transform3D(Basis.IDENTITY,core/36.0)
		_dirty = true
	if _dirty:
		_draw_fold(visual)
	var until_start := maxf(0.0,float(mem.get("fold_start",age))-age)
	var glow := 1.0-0.7*clampf(until_start/0.15,0.0,1.0)
	_set_glow(_rune,glow)
	_set_glow(_moving,glow)
