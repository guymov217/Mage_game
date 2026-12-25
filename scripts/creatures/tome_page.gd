extends RefCounted
## What the Open Tome's paper looks like: the half of the floor it turns, written over in the tone and grain of its own pages,
## and the leaves torn out of it. The sheet is laid once and bent by its shader (art/shaders/vfx/tome_page.gdshader).
const PAPER := Color("eadcb4")
const INK := Color("6f4a35")
const RED := Color("a8323a")
const GRAIN := 0.2
const THICK := 0.12
const WIDE := 97
const DEEP := 41


## One written page, as the book writes them: lines of words of uneven length, in paragraphs, a red letter at the head of each.
## Returns for the cell `along` a line and `row` of lines: 0 paper, 1 ink, 2 red.
static func letter(along: int, row: int, length: int) -> int:
	var head := posmod(row,16)
	if along < 3 or along > length-3:
		return 0
	if head < 4 and along < 7:
		return 2 if head in [0,3] or along in [3,6] else 0
	if head > 12 or row%2 == 1:
		return 0
	var end := length-4-int(9.0*fposmod(row*0.618,1.0))-(int(length*0.4) if head == 12 else 0)
	if along > end or head < 4 and along < 8:
		return 0
	# Words: a gap after every few cells, never in the same place twice running.
	var at := 0
	var k := row*7
	while at <= along:
		var word := 3+int(6.0*fposmod(k*0.382+row*0.17,1.0))
		if along == at+word:
			return 0
		at += word+1
		k += 1
	return 1


static func tone(kind: int, seed_: int) -> Color:
	var base: Color = [PAPER,INK,RED][kind]
	return base.darkened(0.09*fposmod(seed_*0.7548,1.0)) if kind == 0 else base.lightened(0.10*fposmod(seed_*0.5698,1.0))


static func build(host: Node) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var box := BoxMesh.new()
	box.size = Vector3(GRAIN,THICK,GRAIN)
	mm.mesh = box
	mm.instance_count = WIDE*DEEP
	var rng := RandomNumberGenerator.new()
	rng.seed = 15
	for i in WIDE:
		for j in DEEP:
			var k := i*DEEP+j
			var x := (i-(WIDE-1)*0.5)*GRAIN
			var r := 0.5+j*GRAIN
			mm.set_instance_transform(k,Transform3D(Basis.IDENTITY,Vector3(x,THICK*0.5,r)))
			mm.set_instance_color(k,tone(letter(j,i,DEEP),k))
			mm.set_instance_custom_data(k,Color(x,r,rng.randf(),float(j)/DEEP))
	var node := MultiMeshInstance3D.new()
	node.name = "TurningPage"
	node.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/shaders/vfx/tome_page.gdshader")
	node.material_override = mat
	node.custom_aabb = AABB(Vector3(-12,-2,-11),Vector3(24,14,22))
	host.add_child(node)
	node.top_level = true
	node.global_transform = Transform3D.IDENTITY
	return node


## A torn leaf in cubes for a VoxelShape. fall and burn go from 0 to 1.
static func leaf(age: float, fall: float, burn: float) -> Array:
	var out := []
	var lift := pow(1.0-fall,2.0)*4.0
	for i in 13:
		for j in 10:
			var x := -0.78+0.13*i
			var z := -0.585+0.13*j
			var edge: float = minf(minf(i,12-i),minf(j,9-j))/4.4+0.2*sin(i*1.9+j*2.9)
			if burn > 0.0 and burn*1.5 > edge+0.45:
				continue
			if i == 0 and posmod(j*7,5) < 2 or i == 12 and posmod(j*3,4) == 0:
				continue   # (torn out, not cut)
			var hot: bool = burn > 0.0 and burn*1.5 > edge+0.1
			var curl := 0.16*pow(maxf(0.0,(i+j-14.0)/7.0),2.0)+0.07*lift*sin(age*5.0+x*3.0)
			var kind := 1 if j in [2,4,6,7] and i > 1 and i < 11-(j*5)%4 and (i*3+j*2)%6 != 0 else (2 if j < 3 and i in [1,2] else 0)
			out.append([Vector3(x,0.14+lift+curl,z),0.138,Color("ff7a2a") if hot else tone(kind,i*10+j),1.8 if hot else 0.0,0.0 if hot else 0.5])
	if burn > 0.0:
		for i in 14:
			var u := fposmod(age*1.3+i*0.271,1.0)
			var at := Vector3(sin(i*2.4)*0.7,0.1+u*0.9,cos(i*3.1)*0.5)*Vector3(1.0-burn*0.4,1.0,1.0-burn*0.4)
			out.append([at,0.13*(1.0-u),Color("ffd27a") if u < 0.4 else Color("ff6a2a"),1.9,0.0])
	return out
