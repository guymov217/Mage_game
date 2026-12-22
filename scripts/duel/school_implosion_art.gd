extends "res://scripts/duel/school_resonance_art.gd"
## One depth-tested surface. The opening is a double row of stepped
## turquoise teeth. The reverse order sets a target under the upper iris.
const DEEP := Color("101e51")
const RIM := Color("1dc5c4")
const GEM := Color("8291ff")
var quiet := false


func paint(down: bool, entry: Vector3, mouth: Vector3, anchor: Vector3, side: Vector3,
		age: float, warning: float, projectile: Vector3, stage: String) -> void:
	if not _begin(stage,floori(age * (90.0 if stage == "flight" else 36.0))):
		return
	var u := clampf(age / warning,0.0,1.0)
	var back := side.cross(U).normalized()
	var spin := 0.0 if quiet else 0.82 * u
	var shut := clampf((age - warning) / 0.13,0.0,1.0)
	var radius := 0.66 * (1.0 - shut * 0.90)
	if stage == "warning":
		if down:
			_iris(entry,side,U,0.32,-spin,0.7)
			var vanish := 1.0 - minf(1.0,u * 2.0)
			if vanish > 0.0:
				_pearl(entry - back * 0.25 * vanish,0.132 * vanish)
		else:
			_iris(entry,side,U,0.16,-spin,0.7)
	if stage != "flight":
		_iris(mouth,X if down else back,Z if down else U,radius,spin,1.0)
		if down:
			_pearl(mouth + U * 0.07,0.05 + u * 0.145)
			_target(anchor + U * 0.05,u,spin)
		else:
			for i in 8:
				var d := X.rotated(U,i * TAU / 8.0)
				var tip := mouth + d * (0.80 - 0.48 * u) - U * 0.31
				var across := d.cross(U)
				_spar(tip,tip + d * 0.42,0.028,MINT)
				for sign_x: float in [-1.0,1.0]:
					_spar(tip,tip + d * 0.16 + across * sign_x * 0.13,0.026,FOAM)
	else:
		_pearl(projectile,0.17)
		var dir := mouth.direction_to(projectile)
		if not dir.is_zero_approx():
			var backstep := minf(0.44,mouth.distance_to(projectile))
			_spar(projectile,projectile - dir * backstep,0.061,GEM)
			_spar(projectile,projectile - dir * backstep * 0.83,0.083,FOAM)
		if not down:
			_iris(mouth,back,U,0.26+0.58*clampf((age-warning-0.13)/0.12,0.0,1.0),0.0,0.7)
	pen.surface_end()


func _iris(c: Vector3,a: Vector3,b: Vector3,r: float,angle: float,k: float) -> void:
	for i in 16:
		var t := TAU * i / 16.0 + angle
		var d := a * cos(t) + b * sin(t)
		var e := a * cos(t + TAU / 16.0) + b * sin(t + TAU / 16.0)
		var p := c + d*r
		var q := c + e*r
		_spar(p,q,0.052*r*k,RIM if i % 2 else MINT)
		_strip(p,q,p-d*r*0.24,q-e*r*0.13,Color(DEEP,0.8))
		if i % 2 == 0:
			_spar(p,p-d*r*0.22,0.039*r*k,FOAM)
			_grain(p+d*r*0.11,0.064*r*k,GEM)


func _pearl(c: Vector3,r: float) -> void:
	_grain(c,r*0.61,FOAM)
	for i in 6:
		var d := X.rotated(U,TAU*i/6.0)
		_grain(c + d * r * 0.68,0.32*r,MINT if i % 2 else GEM)
	for sign_y: float in [-1.0,1.0]:
		_grain(c + U * sign_y * r * 0.75,r*0.24,FOAM)


func _target(c: Vector3,u: float,spin: float) -> void:
	_iris(c,X,Z,0.44 + 0.14 * (1.0 - u),-spin,0.95)
	for i in 4:
		var axis := X.rotated(U,i * PI * 0.5)
		var crossbar := axis.cross(U) * 0.085
		_spar(c+axis*0.08,c+axis*0.25,0.020,FOAM)
		var v := c + axis*0.43 + U*(0.14+0.43*(1.0-u))
		_spar(v,v+U*0.27,0.018,RIM)
		for sign_x: float in [-1.0,1.0]:
			_spar(v,v+U*0.12+crossbar*sign_x,0.019,FOAM)
