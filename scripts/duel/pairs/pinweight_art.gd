extends RefCounted
## A cold rivet with a black waist and two stepped flanges. The orange
## measuring jaws travel inwards, the turquoise ones outwards.
const STEEL := Color("9fb3c8")
const BLUE := Color("475c78")
const EDGE := Color("d7ecfa")
const INK := Color("23354e")
const HOT := Color("ff8a30")
const COOL := Color("35ebd6")


static func spool(form: String, k: float, tint: Color) -> Array:
	var out := []
	var sides := {"bolt":8, "beam":5, "wall":4, "burst":6, "nova":10, "raise":12, "rune":4, "imbue":6}
	var n: int = sides[form]
	for layer in 5:
		var z := (layer - 2) * 0.19 * k
		var rim := layer in [0, 4]
		var radius := k * (0.37 if rim else 0.21)
		if form == "raise":
			radius = k * (0.32 if rim else 0.42)
		if form == "rune":
			radius *= (0.46 + layer * 0.18)
		out.append(VoxelShape.cube(Vector3.BACK*z,k*0.27,STEEL if layer != 4 else tint,0.35))
		for i in n:
			var a := TAU*i/n + (PI/4 if form=="wall" else 0.0)
			var reach := radius
			if form == "imbue" and i%2 == 1:
				reach *= 0.48
			if form == "nova" and i%2 == 0 and not rim:
				reach *= 1.9
			var color := (EDGE if i%3==0 else STEEL) if rim else (tint if layer==2 else BLUE)
			var at := Vector3(cos(a),sin(a),0)*reach + Vector3.BACK*z
			out.append(VoxelShape.cube(at,k*(0.32 if n<=6 else 0.25),color,0.67 if layer==2 else 0.18))
	return out


static func rail(out: Array, at: Vector3, side: Vector3, tint: Color, armed: bool) -> void:
	for i in range(-3,4):
		out.append(VoxelShape.cube(at + side*i*0.112,0.115,BLUE if i%2 else STEEL,0.22))
	for sign_ in [-1,1]:
		for j in 3:
			out.append(VoxelShape.cube(at + side*sign_*0.22 + Vector3.DOWN*(j+1)*0.086,0.092,
				tint if armed and j==2 else INK,0.5))


static func jaws(out: Array, body: Vector3, u: float, grow: bool, quiet: bool) -> void:
	var r := lerpf(0.27,0.71,u if grow else 1.0-u)
	var tint := COOL if grow else HOT
	for i in 4:
		var axis := Vector3.RIGHT.rotated(Vector3.UP,PI*i*0.5)
		var base := body + axis*r
		for j in range(-3,4):
			var pos := base + Vector3.UP*j*0.088 + axis*(1 if not grow else -1)*absf(j)*0.053
			out.append(VoxelShape.cube(pos,0.071 if j else 0.096,tint if abs(j)<3 else EDGE,0.47 if quiet else 0.91))
