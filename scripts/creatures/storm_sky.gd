extends RefCounted
## All added weather is drawn in two multimeshes per cell. Coordinates
## are relative to the live vortex: a moving eye never moves the locked
## warning on the floor. No timers or random numbers affect the fight.
const MOON := Color("c8e0f0")
const RIME := Color("547cac")
const GOLD := Color("ffce65")
const GLACIER := Color("85deff")
const MIST := Color("b4b8bc")
const VIOLET := Color("9671e0")
const LILAC := Color("e6d8ff")
const IRON := Color("4f4082")
const SQUALL := Color("ff995d")


static func enter(a: Creature) -> void:
	var sky := VoxelShape.new()
	sky.name = "EyeOfTheStorm"
	a.add_child(sky)
	sky.top_level = true
	a.memory.sky = sky
	a.memory.next_sky = 0.0


static func cleanup(a: Creature) -> void:
	if is_instance_valid(a.memory.get("sky")):
		a.memory.sky.queue_free()
	a.memory.erase("sky")


static func draw(a: Creature) -> void:
	var m := a.memory
	if a.age < float(m.next_sky):
		return
	m.next_sky = a.age + 1.0 / 30.0
	var sky: VoxelShape = m.sky
	sky.global_position = a.pos()
	sky.set_cubes(cells(a))


static func cells(a: Creature) -> Array:
	var cubes := []
	var m := a.memory
	var axis := a.pos().direction_to(a.director.player())
	var side := axis.cross(Vector3.UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var up := side.cross(axis)
	var size := float(m.storm_scale)
	var face := axis * (2.44 * size)
	if a.age < m.recover_until:
		# Strands peel away and rain out before the new body condenses.
		var phase := 1.0 - (float(m.recover_until) - a.age) / float(m.phase_s)
		for i in 72:
			var theta := i * 2.4 + phase * 2.1
			var r := 1.1 + sin(phase * PI) * (1.7 + 0.3 * (i % 7))
			var drift := Vector3(cos(theta) * r, sin(i * 1.7) * 1.25 + 1.0 - phase * 2.8, sin(theta) * r)
			cubes.append(VoxelShape.cube(drift, 0.08 + 0.15 * sin(phase * PI), MIST, 0.6))
		return cubes
	if m.hungry:
		# Open almond-shaped eye with a cut-crystal pupil, two detached
		# crescents and frost motes. Keep its centre on the physical target.
		var aperture := size * (1.0 + 0.04 * sin(a.age * 4.6))
		for i in 25:
			var x := (float(i) - 12.0) / 12.0
			var y := 0.46 * (1.0 - x * x)
			for sign_y in [-1.0, 1.0]:
				var p := face + (side * x + up * y * float(sign_y)) * aperture
				cubes.append(VoxelShape.cube(p, 0.115 * aperture, MOON, 1.6, 0))
		for i in 5:
			for j in 5:
				var x := i - 2
				var y := j - 2
				if absi(x) + absi(y) > 2:
					continue
				var p := face + (side * x + up * y) * 0.127 * aperture
				cubes.append(VoxelShape.cube(p, 0.132 * aperture, GOLD if x == 0 else GLACIER, 1.8, 0))
		for i in 16:
			var theta := i * 2.4 + a.age * 0.88
			var p := face + (side * cos(theta) * 1.55 + up * sin(theta) * 0.84) * aperture
			cubes.append(VoxelShape.cube(p, 0.08 * size, GLACIER, 0.8))
	else:
		# Each eaten charge has its own school colour. They slide down
		# to the release point as the lightning ladder takes shape.
		var wind := 1.0 - a.telegraph / maxf(0.01, float(m.wind)) if m.storm_move == "storm_bolt" else 0.0
		for i in m.sparks.size():
			var hue := Wizard.school_color(m.sparks[i])
			var x := float(i) - float(m.sparks.size() - 1) * 0.5
			var p := face + (side * x * 0.8 + up * (0.4 + sin(a.age * 3.0 + i) * 0.16 - wind)) * size
			cubes.append(VoxelShape.cube(p, 0.3, hue, 2.0))
			for n in 8:
				var theta := a.age * 3.0 + n * PI * 0.25
				var q := p + 0.22 * (side * cos(theta) + up * sin(theta))
				cubes.append(VoxelShape.cube(q, 0.08, hue.lightened(0.35), 1.1, 0))
	if not m.hail.is_empty():
		var theta := a.age * 3.0
		var p := face + (side * cos(theta) + up * 0.56 * sin(theta)) * size
		if m.storm_move == "hail_return":
			p = face - up * 1.0
		cubes.append(VoxelShape.cube(p, 0.35, Wizard.school_color(m.hail[0].school), 0.6))
		for i in 9:
			var q := p + 0.23 * (side * cos(i * 0.7) + up * sin(i * 0.7))
			cubes.append(VoxelShape.cube(q, 0.14, MOON, 1.1))
	cubes.append_array(preload("res://scripts/creatures/storm_acts.gd").cells(a,side,face,size))
	if a.age<m.altitude_until:
		_altitude(a,cubes,axis,side,size)
	if m.storm_move == "chain_storm" or m.chain_left>0:
		_forks(a,cubes)
	elif m.storm_move == "inhale" or (not m.hungry and a.age < m.inhale_until):
		_spiral(a, cubes)
	elif m.storm_move != "":
		_tell(a, cubes, side)
	return cubes


## Paired iron weights on chains, or two upturned pinions lifting the
## vapour. Neither crosses the exposed eye. Use the existing sky batch.
static func _altitude(a: Creature, cubes: Array, axis: Vector3, side: Vector3, size: float) -> void:
	var t := a.age
	var heavy: bool = a.memory.altitude=="gravity"
	var k := 0.50+0.50*smoothstep(0.0,0.43,float(a.memory.altitude_until)-t)
	var front := axis.slide(Vector3.UP).normalized()
	if front.is_zero_approx():
		front = Vector3.FORWARD
	for flank: float in [-1.0,1.0]:
		var out := side*flank
		var root := (front*1.44+out*1.74)*size
		if heavy:
			var sag := minf(maxf(0.24,a.pos().y-0.58),1.51+0.13*sin(5.2*t+flank))
			var toe := root+out*(0.12*sin(t*4.7))+Vector3.DOWN*sag
			for i in 8:
				var p := root.lerp(toe,i/8.0)
				cubes.append(VoxelShape.cube(p,0.123 if i%2==0 else 0.095,VIOLET if i%2==0 else MOON,k))
			cubes.append(VoxelShape.cube(toe,0.68*k,IRON,0.54))
			# The X is legible even when both flanks are in shadow.
			for x in range(-2,3):
				for y: float in [-1.0,1.0]:
					if x==0 and y<0:
						continue
					var p := toe+(front*0.49+out*(x*0.11)+Vector3.UP*(x*0.11*y))*k
					cubes.append(VoxelShape.cube(p,0.116*k,LILAC,1.65*k,0.0))
			for i in 9:
				var f := fposmod(t*1.62+i*0.31,1.0)
				var p := root+out*(0.084*(i-4))-Vector3.UP*(f*maxf(0.0,a.pos().y-0.12))
				cubes.append(VoxelShape.cube(p,0.081,GLACIER,k,0.0))
		else:
			for i in 6:
				var u := i/5.0
				var base := root+Vector3.UP*(u*0.83-0.53)+out*u*u*0.6
				var tip := base+(out*(0.67-u*0.2)+Vector3.UP*(0.34+u*0.31+0.11*sin(t*4.6)))*k
				for j in 5:
					cubes.append(VoxelShape.cube(base.lerp(tip,j*0.25),(0.18-0.021*j)*k,LILAC if j>0 else VIOLET,1.12*k))
			for i in 8:
				var f := fposmod(t*0.63+i/8.0,1.0)
				var p := root+out*(0.82+0.12*sin(f*8.0))+Vector3.UP*(f*2.9-1.76)
				cubes.append(VoxelShape.cube(p,0.105*k,LILAC,k,0.0))


## Three jagged forks converge on the committed spot. At ankle level
## rising sparks stay in view when the cloud is outside the frame.
## Each discharge removes a fork, leaving a count of incoming bolts.
static func _forks(a: Creature, cubes: Array) -> void:
	var m := a.memory
	var at: Vector3 = m.target - a.pos()
	var foot := Vector3(at.x,0.08-a.pos().y,at.z)
	var side := at.cross(Vector3.UP).normalized()
	var n := 3 if m.storm_move=="chain_storm" else int(m.chain_left)
	var t := 1.0 - a.telegraph/maxf(0.01,float(m.wind))
	for i in n:
		var wing := side*(i-1)
		var src := Vector3.DOWN*float(m.storm_scale) + wing*0.75
		for j in 20:
			var s := (j+1)/20.0
			var arc := wing*1.15 + Vector3.UP*0.48
			var p := src.lerp(at,s)+(arc+side*0.17*sin(4.3*j+i*3.0))*sin(PI*s)
			cubes.append(VoxelShape.cube(p,0.097 if s<t else 0.068,MOON if j%3==0 else GOLD,1.36,0))
		for j in 10:
			var height := fposmod(j*0.16+a.age*1.9+i*0.3,1.6)
			var p := foot+wing*0.42+Vector3.UP*height+side*sin(5.0*j)*0.064
			cubes.append(VoxelShape.cube(p,0.105-height*0.031,GOLD,1.24,0))


# Four broken ribbons of cold mist spiral out of the dust at floor level
# and tighten into the eye. The waiting orb grows a short comet tail
# along the line a released missile would take, without moving the reticle.
static func _spiral(a: Creature, cubes: Array) -> void:
	var m := a.memory
	var active := a.age < float(m.inhale_until)
	var gain := 1.0 if active else 1.0 - a.telegraph / maxf(0.01, float(m.wind))
	var t := a.age
	var floor_y := -a.pos().y + 0.16
	for arm in 4:
		for i in 21:
			var u := fposmod(i / 21.0 + t * (0.48 if active else 0.25), 1.0)
			var theta := arm * PI * 0.5 + u * 3.6 + t * 1.25
			var reach := (7.0 - 6.3 * u) * (0.64 + 0.36 * gain)
			var p := Vector3(cos(theta)*reach, lerpf(floor_y, -0.1, u*u), sin(theta)*reach)
			var bright := i % 5 == 0
			cubes.append(VoxelShape.cube(p,0.086 + u * 0.06, MOON if bright else RIME,1.5 if bright else 0.7,0.0))
	var aim: Vector3 = m.bent
	if active and not aim.is_zero_approx():
		var tip: Vector3 = a.director.hand() - a.pos()
		for i in 14:
			var u := float(i + 1) / 14.0
			cubes.append(VoxelShape.cube(tip + aim * u * 1.6, 0.067 - u * 0.038, GLACIER,1.4,0.0))


static func _tell(a: Creature, cubes: Array, side: Vector3) -> void:
	var m := a.memory
	var target: Vector3 = m.target
	var base := Vector3(target.x, 0.09, target.z) - a.pos()
	var t := a.age
	var progress := 1.0 - a.telegraph / maxf(0.01, float(m.wind))
	if m.storm_move == "downdraft":
		# A falling rain curtain with splashes, rather than a flat decal.
		if m.heavy_rain:
			# Falling arrowheads follow the strike, not the caster.
			# Every tip stops just above the actual three-metre footprint.
			for i in 8:
				var angle := i*PI*0.25
				var edge := Vector3(cos(angle),0,sin(angle))
				var across := edge.cross(Vector3.UP)
				var point := base+edge*2.70+Vector3.UP*(0.16+1.76*(1.0-progress))
				for j in range(-2,3):
					var p := point+across*(j*0.14)+Vector3.UP*(absi(j)*0.13)
					cubes.append(VoxelShape.cube(p,0.14,SQUALL,1.7,0.0))
				for j in 4:
					cubes.append(VoxelShape.cube(point+Vector3.UP*((j+1)*0.15),0.12,GOLD,1.35,0.0))
		for i in 58:
			var angle := i * 2.4
			var edge := Vector3(cos(angle),0,sin(angle))
			var radius := 3.0 if i % 3 != 0 else 1.2 + 0.24 * (i % 6)
			var ground := base + radius * edge
			var y := fposmod(i * 0.54 - t * 5.8, 4.0)
			for j in 3:
				cubes.append(VoxelShape.cube(ground + Vector3.UP * (y + j * 0.11), 0.085, GLACIER, 0.8, 0))
			if y < 0.65:
				cubes.append(VoxelShape.cube(ground + edge * 0.13,0.14,MOON,0.8))
		return
	var hail: bool = m.storm_move == "hail_return"
	var tone := GLACIER if hail else GOLD
	var from := Vector3.DOWN * float(m.storm_scale)
	var end := target - a.pos()
	var axis := (end - from).normalized()
	var count := 24 if hail else 42
	for i in count:
		var u := float(i) / count
		var p := from.lerp(end, u)
		if not hail:
			p += side * sin(u * 26.0 + floorf(t * 9.0)) * 0.22 * sin(u * PI)
		if i % 4 != 0:
			cubes.append(VoxelShape.cube(p, 0.065 if u > progress else 0.106, tone, 1.2, 0))
	# Inward chevrons on the floor show the announced impact.
	var toward := axis.slide(Vector3.UP).normalized()
	for s in [-1.0,1.0]:
		for i in 14:
			var u := i / 13.0
			var p := base + (side * float(s) * (1.34 - progress * 0.54) - toward * (u - 0.5) * 1.8)
			p += side * float(s) * absf(u - 0.5)
			cubes.append(VoxelShape.cube(p, 0.115, tone, 1.5, 0))


static func burst(a: Creature) -> void:
	var puff := VoxelShape.new()
	a.director.add_child(puff)
	puff.global_position = a.pos()
	var cubes := []
	for i in 64:
		var angle := i * 2.4
		var p := Vector3(cos(angle),sin(i * 0.43) * 0.65,sin(angle)) * (0.65 + 0.1 * (i % 5))
		cubes.append(VoxelShape.cube(p, 0.09 if i % 3 else 0.15, MOON, 0.6))
	puff.set_cubes(cubes)
	var tween := puff.create_tween()
	tween.tween_property(puff,"scale",Vector3.ONE * 4.0,0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_method(puff.set_fade,1.0,0.0,0.75)
	tween.tween_callback(puff.queue_free)
