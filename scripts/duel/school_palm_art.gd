extends "res://scripts/duel/school_trawl_art.gd"
## Use the same violet enamel and brass as the rolling hand. This
## print points down and stays fixed. It has no swirl or incoming wind.
const LENGTHS := [0.78,1.0,0.90,0.67]
var _height := 0.0


func setup(axis: Vector3,reach: float,height: float,reduced: bool) -> void:
	build(axis,reach,reduced)
	_height = height


func _shadow(ready: float) -> void:
	var base := U * 0.019 + _z * 0.13
	var ink := INK.lerp(NIGHT,ready)
	_block(base,0.59,0.012,0.44,ink)
	_block(base+_z*0.50,0.41,0.009,0.14,ink)
	_block(base+_z*0.54+U*0.016,0.43,0.007,0.042,GOLD)
	_block(base+_x*0.71,0.14,0.01,0.21,ink)
	_block(base+_x*0.91-_z*0.09,0.11,0.01,0.13,LILAC)
	for i in 4:
		var finger := base+_x*((1.5-i)*0.293)-_z*0.44
		var n := 0.83 * float(LENGTHS[i])
		_block(finger-_z*n*0.5,0.121,0.012,n*0.5,ink)
		_block(finger-_z*n*0.92+U*0.018,0.096,0.009,n*0.078,GOLD if ready>=0.98 else LILAC)
	# The golden X remains visible between the cuff and the four fingers.
	for k: float in [-1.0,1.0]:
		var a := (_x+_z*k)*0.211
		var b := (_x-_z*k)*0.04
		var c := base+U*(0.035+0.002*k)
		_quad(c-a-b,c-a+b,c+a-b,c+a+b,GOLD)
	for i in N:
		var d := _ray(i)
		var side := d.cross(U)
		var tip := d*(_radius-0.02) + U*0.055
		var near := tip-d*0.18
		_tri(tip,near-side*0.14,near+side*0.14,PEARL if ready>0.65 else LILAC)


func _descending(c: Vector3, size: float, closed: bool) -> void:
	# Four distinct fingers, a curved thumb, stepped plates and a cuff.
	# Finger tips hang lower than the palm on contact with the arm.
	var offset := 0.25 if closed else 0.08
	var hand := c + _z*size*0.13
	_block(hand,size*0.54,size*0.105,size*0.43,IRIS)
	_block(hand+U*size*0.092,size*0.45,size*0.064,size*0.36,LILAC)
	_block(hand+_z*size*0.50,size*0.38,size*0.134,size*0.136,INDIGO)
	_block(hand+_z*size*0.53,size*0.412,size*0.155,size*0.06,GOLD)
	_block(hand+_z*size*0.604,size*0.36,size*0.131,size*0.033,OCHRE)
	for i in 4:
		var k := 1.5 - float(i)
		var p := hand + (_x*(k*0.265) - _z*0.35)*size
		var q := p + (_x*(k*0.041) - _z*float(LENGTHS[i])*0.44 + U*0.015)*size
		var r := q - (_z*float(LENGTHS[i])*0.22 + U*offset)*size
		_link(p,q,0.106*size,IRIS if i%2==0 else INDIGO)
		_link(q,r,0.09*size,LILAC)
		_block(q,0.115*size,0.112*size,0.043*size,GOLD if i == 2 else IRIS)
		_block(r,0.082*size,0.068*size,0.06*size,PEARL)
	var root := hand+_x*size*0.42+_z*size*0.17
	var joint := root+(_x*0.31-_z*0.165)*size
	var end := joint+(_x*0.078-_z*0.245-U*offset)*size
	_link(root,joint,0.128*size,INDIGO)
	_link(joint,end,0.112*size,IRIS)
	_block(end,0.105*size,0.075*size,0.067*size,GOLD)
	var crest := hand+U*size*0.161
	for k: float in [-1.0,1.0]:
		var a := (_x+_z*k)*size*0.24
		var b := (_x-_z*k)*size*0.055
		var p := crest+U*k*0.002
		_quad(p-a-b,p-a+b,p+a-b,p+a+b,NIGHT)


func _arrows(t: float, closed: bool) -> void:
	var width := 0.15 if closed else 0.18
	for sign_k: float in [-1.0,1.0]:
		var pivot := _x*sign_k*(_radius-0.24)
		var y := 0.24 if closed else lerpf(1.10,0.40,t)
		var tip := pivot + U*y
		var dye := GOLD if closed else LILAC
		for way: float in [1.0,-1.0]:
			var a := tip+_x*way*width+U*width
			_quad(tip,tip+U*0.121,a,a+U*0.098,dye)


func pose(anchor: Vector3, point: Vector3, stage: String, progress: float) -> void:
	global_position = anchor
	var phase := 1 if stage=="pressed" else (0 if stage=="warning" else 2)
	var frame := floori(progress * (7.0 if _reduced else 24.0))
	if phase == _phase and frame == _frame:
		return
	_phase = phase
	_frame = frame
	var t := 1.0 if phase != 0 else progress
	_alpha = 1.0-progress if phase==2 else 1.0
	pen.clear_surfaces()
	pen.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_shadow(t)
	if phase == 0:
		_arrows(0.6 if _reduced else t,false)
		# Only the last part of the warning descends. No homing.
		var k := smoothstep(0.53,1.0,t) if not _reduced else 0.0
		var h := lerpf(_height-0.34,0.78,k*k)
		_descending(U*h,0.92,false)
	elif phase == 1:
		_arrows(1.0,true)
		_descending(point-anchor+U*0.11,0.355,true)
	pen.surface_end()
