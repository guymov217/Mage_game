extends RefCounted
## Students outside the Tower of the Arcane reconstruct the Living Bell.
## The 8 s demonstration and 10 s partner practice fit the existing class.
## Local coordinates of the existing Earth table. No timers or world bodies.
const STATION := 9
const LECTURE := 1 << 7
const STILL := 5.06
const RING := 1.22
const ICE := 3.55
const BREAK := 5.48
const PIVOT := Vector3(0,2.44,0.19)
const U := Vector3.UP
const R := Vector3.RIGHT
const F := Vector3.BACK
const GOLD := Color("ffce64")
const BELL := Color("ca6326")
const DARK := Color("622e37")
const BAND := Color("15546b")
const STONE := Color("97533b")
const SEAM := Color("ffad38")
const BLUE := Color("349df2")
const SNOW := Color("d7ffff")
const WIDTHS := [0.26,0.43,0.48,0.51,0.58,0.75]
const FINISH := [GOLD,BELL,BAND,BELL,BELL,GOLD]


static func beat(lesson: float) -> float:
	return lesson if lesson < 8.0 else (lesson-8.0)*0.8


static func _pulse(t: float, a: float, b: float, c: float, end: float) -> float:
	return smoothstep(a,b,t)*(1.0-smoothstep(c,end,t))


static func hand(lesson: float, right: bool) -> float:
	var t := beat(lesson)
	var earth := right == (lesson < 8.0)
	if earth:
		return maxf(_pulse(t,0.14,0.60,1.01,1.52),_pulse(t,4.37,4.84,5.23,5.85))
	return maxf(_pulse(t,2.5,2.91,3.32,3.95),0.60*_pulse(t,5.51,5.86,6.48,7.03))


static func recoil(lesson: float) -> float:
	var t := beat(lesson)
	# Both lean away from the unexpected note, then look down at the chips.
	return -0.16*_pulse(t,1.48,1.67,1.81,2.25)+0.11*_pulse(t,5.62,5.95,6.40,6.93)


static func swing(t: float) -> float:
	var u := maxf(0.0,t-RING)
	return sin(PI*u)*exp(-0.60*u)*(1.0-smoothstep(ICE-0.42,ICE,t))


static func striker(t: float, side: float) -> Vector3:
	return PIVOT-Basis(F,-0.48*side*swing(t)).y*0.92


static func paint(life, lesson: float, detail: bool, still: bool) -> void:
	var t := STILL if still else beat(lesson)
	var side := 1.0 if still or lesson<8.0 else -1.0
	var ball := striker(t,side)
	var broken := t >= BREAK and t < 7.44
	var cold := smoothstep(ICE,ICE+0.31,t) if t < BREAK else 0.0
	var ring := _pulse(t,RING+0.16,RING+0.31,1.87,2.50)
	_shell(life,Basis(F,-0.21*side*swing(t)),ring,cold,detail)
	var neck := PIVOT.lerp(ball,0.86)
	if broken:
		neck += R*side*0.085*sin((t-BREAK)*9.4)*exp(-2.0*(t-BREAK))
	life._bar(PIVOT,neck,0.072,DARK,0.42)
	if broken:
		_chips(life,ball,t-BREAK,side,detail)
	else:
		# Keep the bright exposed striker below the much darker shell.
		life._box(ball+U*0.13,Vector3(0.12,0.12,0.12),BELL,0.62)
		life._box(ball,Vector3.ONE*0.208,GOLD,1.58,Basis(F,PI/4.0))
		if cold > 0.01:
			_frost(life,ball,cold,detail)
	if ring>0.01:
		_notes(life,ring,t,detail)
	if t < RING:
		_shot(life,t,RING,side,false,detail,still)
	elif t < ICE:
		_shot(life,t,ICE,-side,true,detail,still)
	elif t < BREAK:
		_shot(life,t,BREAK,side,false,detail,still)


static func _shell(life, turn: Basis, ring: float, cold: float, detail: bool) -> void:
	# Crown and flared lip. Four crossing slats per course form an octagon.
	life._box(PIVOT+U*0.11,Vector3(0.45,0.084,0.10),DARK,0.46)
	life._box(PIVOT,Vector3(0.13,0.23,0.13),GOLD,1.24,turn)
	for j in 6:
		var width: float = WIDTHS[j]
		var color: Color = FINISH[j]
		var energy := 0.65 if j<5 else 1.26+ring
		var p := PIVOT-turn.y*(0.115+j*0.095)
		for n in (4 if detail else 2):
			var rot := turn*Basis(U,n*(PI/4.0 if detail else PI/2.0))
			life._box(p,Vector3(width,0.103,width*(0.414 if detail else 0.62)),color,energy,rot)
	life._box(PIVOT-turn.y*0.65,Vector3(0.49,0.045,0.49),DARK,0.35,turn)
	if detail:
		for j in 12:
			var angle := turn*Basis(U,TAU*j/12.0)
			var tint := SNOW if cold>0.0 else GOLD
			life._box(PIVOT-turn.y*0.31+angle.z*0.247,Vector3(0.039,0.075,0.037),tint,1.1+ring,angle)


static func _shot(life, t: float, hit: float, side: float, frost: bool, detail: bool, still: bool) -> void:
	var u := (t-hit+0.64)/0.64
	if u<0.0:
		return
	# Start at the casting pupil's own book, including a close-up greeting.
	var start := Vector3(side*0.55,1.14,0.26)
	if not still:
		var book: Node3D = life._books[life._desk_start + STATION*2 + int(side>0)]
		var delta: Vector3 = book.position-life._class_feet[STATION]
		if book.visible and delta.distance_squared_to(start)<0.56:
			start = delta+U*0.14
	var target := striker(hit,side)
	var q := start.lerp(target,u)+U*0.18*sin(PI*u)
	var spin := Basis(F,side*(0.34+u*2.1))
	if frost:
		life._box(q,Vector3(0.22,0.105,0.105),BLUE,1.35,Basis(R,PI/4))
		for j: float in [-1.0,1.0]:
			life._bar(q-R*side*0.13,q+R*side*0.095+U*j*0.105,0.046,SNOW,1.91)
	else:
		life._box(q,Vector3.ONE*0.205,STONE,0.68,spin)
		life._box(q,Vector3(0.222,0.057,0.221),SEAM,1.92,spin)
	if detail:
		for j in 4:
			var v := u-(j+1)*0.073
			if v>0.0:
				var p := start.lerp(target,v)+U*0.18*sin(PI*v)
				life._box(p,Vector3.ONE*(0.056-j*0.008),BLUE if frost else GOLD,1.55,spin)


static func _notes(life, size: float, t: float, detail: bool) -> void:
	var u := clampf((t-RING-0.16)/1.15,0.0,1.0)
	for side: float in [-1.0,1.0]:
		var at := PIVOT+R*side*(0.39+u*0.59)+U*(0.52*sin(PI*u)-0.16)
		var pose := Basis(F,side*(0.28-0.67*u))
		var top := at+pose.y*0.23*size
		life._box(at,Vector3(0.155,0.109,0.116)*size,GOLD,1.81,pose)
		life._bar(at,top,0.048*size,GOLD,1.61)
		life._box(top+pose.x*0.051*size,Vector3(0.139,0.078,0.077)*size,GOLD,1.82,pose)
		if detail:
			life._box(at+U*0.13+R*side*0.19,Vector3.ONE*0.065*size,SNOW,1.62,pose)


static func _frost(life, ball: Vector3, amount: float, detail: bool) -> void:
	# Snowflake arms lock the weight to the rim before the separate rock.
	life._box(ball,Vector3.ONE*(0.32*amount),BLUE,1.22,Basis(U,0.39)*Basis(F,0.31))
	for i in 6:
		var axis := Basis(F,TAU*i/6.0)
		life._box(ball+axis.y*0.212*amount,Vector3(0.050,0.23,0.068)*amount,SNOW,1.94,axis)
		if detail:
			for signum: float in [-1.0,1.0]:
				var fork := axis*Basis(F,signum*0.78)
				var p := ball+(axis.y*0.209+fork.y*0.063)*amount
				life._box(p,Vector3(0.042,0.135,0.048)*amount,BLUE,1.84,fork)


static func _chips(life, ball: Vector3, age: float, side: float, detail: bool) -> void:
	# A short ballistic fall, one bounce, then a rewind for the next pair.
	var rewind := smoothstep(1.16,1.96,age)
	var time := minf(age,1.1)
	for j in (12 if detail else 6):
		var dir := R.rotated(U,j*2.4)
		var v := dir*(0.51+0.041*(j%4))-R*side*0.24
		var vy := 0.85+0.32*(j%5)
		var hit := (vy+sqrt(vy*vy+19.62*(ball.y-0.105)))/9.81
		var fall := minf(time,hit)
		var bounce := maxf(0.0,time-hit)
		var height := ball.y+vy*fall-4.905*fall*fall+maxf(0.0,1.33*bounce-4.905*bounce*bounce)
		var p := Vector3(ball.x,height,ball.z)+v*(fall+bounce*0.24)
		p = p.lerp(ball,rewind)+U*0.20*sin(PI*rewind)
		var color := GOLD if j%3==0 else (BLUE if j%2==0 else SNOW)
		var tilt := Basis(dir,time*(3.1+j)*0.93)
		life._box(p,Vector3(0.074,0.125,0.082),color,1.62,tilt)
