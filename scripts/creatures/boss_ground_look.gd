extends RefCounted
## How a boss's ground looks: three layers of voxels on the exact shape that hurts (boss_ground.gd). The CRACK is the floor
## itself: it opens along the edge first and fills in as the strike comes. The MATTER is what comes up (roots, ink, chalk...),
## coiled under the tiles during the tell and standing at the strike. The SPRAY is thrown by the strike and falls.
const STYLE := {
	"root":   {"crack": "2a1930", "body": ["502930","723b2b","8a5236"], "tip": "b0f000", "high": 1.25, "lean": 0.5, "size": 0.21, "spray": "84726a"},
	"thorn":  {"crack": "243f38", "body": ["285741","437340","6e9737"], "tip": "b0f000", "high": 0.55, "lean": 0.8, "size": 0.16, "spray": "9fb837"},
	"bolt":   {"crack": "232838", "body": ["58627a","8fb7e8","dff2ff"], "tip": "f4fbff", "high": 1.7, "lean": 1.3, "size": 0.15, "spray": "9fd4ff"},
	"hail":   {"crack": "2f4258", "body": ["6f94b4","a8cde2","d8f0fa"], "tip": "d2f4ff", "high": 0.7, "lean": 0.3, "size": 0.20, "spray": "c8e8f6"},
	"fire":   {"crack": "3a1710", "body": ["7a2a14","d2531c","ff9a2c"], "tip": "ffd05a", "high": 1.0, "lean": 0.2, "size": 0.19, "spray": "ff8a30"},
	"stone":  {"crack": "2c2a30", "body": ["5f5a58","84726a","a5968a"], "tip": "e8c98a", "high": 1.1, "lean": 0.35, "size": 0.25, "spray": "84726a"},
	"flood":  {"crack": "153246", "body": ["1f5a7c","3d93b8","8fdcea"], "tip": "c9f6ff", "high": 0.6, "lean": 0.2, "size": 0.22, "spray": "7fd0e4"},
	"ink":    {"crack": "14122a", "body": ["1d1a3c","2d2a66","3535a7"], "tip": "7f78ff", "high": 0.9, "lean": 0.4, "size": 0.23, "spray": "3535a7"},
	"leaf":   {"crack": "2c2140", "body": ["2c2140","3a2c55","4a3a70"], "tip": "8f88ff", "high": 0.35, "lean": 0.5, "size": 0.12, "spray": "3535a7"},
	"dust":   {"crack": "4a3a58", "body": ["7a6488","b29ab8","e6d6c0"], "tip": "ffe29a", "high": 0.8, "lean": 0.7, "size": 0.15, "spray": "ffe8b8"},
	"glass":  {"crack": "2b3f55", "body": ["5d87a8","9cc6dc","e2f6ff"], "tip": "ffffff", "high": 1.35, "lean": 0.6, "size": 0.19, "spray": "cfefff"},
	"chalk":  {"crack": "e8e4d4", "body": ["b9b4a4","dcd8c8","fbf8ee"], "tip": "ffffff", "high": 0.9, "lean": 0.25, "size": 0.16, "spray": "f4f0e2"},
	"shade":  {"crack": "0c0a16", "body": ["1a1630","2b2448","43386a"], "tip": "b48cff", "high": 0.6, "lean": 0.2, "size": 0.22, "spray": "5a4a86"},
}
const MOST := 150      # cubes of one danger at the most
const GRAIN := 0.52    # metres between the standing pieces
const DRUNK := Color("ff2f4a")   # the points of roots that have drunk from him (`fed`, boss_ground.gd)
static var _tone := {}


static func glow(style: String, fed := 0.0) -> Color:
	return _drunk(_style(style).tip,fed)


## Red from the first blow it drank (halfway to red would be gold, the colour of what he should strike).
static func _drunk(tip: Color, fed: float) -> Color:
	return tip.lerp(DRUNK,0.75+0.25*fed) if fed > 0.0 else tip


static func _style(style: String) -> Dictionary:
	if not _tone.has(style):
		var s: Dictionary = (STYLE.get(style,STYLE.root) as Dictionary).duplicate()
		s.crack = Color(s.crack)
		s.tip = Color(s.tip)
		s.spray = Color(s.spray)
		var body := []
		for hex: String in s.body:
			body.append(Color(hex))
		s.body = body
		_tone[style] = s
	return _tone[style]


static func make(host: Node3D, h: Dictionary) -> VoxelShape:
	var v := VoxelShape.new()
	v.name = "Ground_"+String(h.look)
	host.add_child(v)
	v.top_level = true
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([h.id,h.look])
	h.grains = _rays(host,h,rng) if float(h.cover) > 0.0 else _scatter(h,rng)
	h.art = v
	paint(h)
	return v


static func recast(host: Node3D, h: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([h.id,h.look])
	h.grains = _rays(host,h,rng) if float(h.cover) > 0.0 else _scatter(h,rng)


## A glare lies on the floor in rays from its lamp, and every ray ends at the first thing that stands in it: the dark behind
## a screen is the safe place, and is seen as it is.
static func _rays(host: Node3D, h: Dictionary, rng: RandomNumberGenerator) -> Array:
	var out := []
	for i in 60:
		var ang := TAU*i/60.0
		var way := Vector3(sin(ang),0.0,-cos(ang))
		for j in 7:
			var r := lerpf(1.6,float(h.r1),(j+rng.randf_range(0.2,0.8))/7.0)
			if host.sheltered(h,(h.at as Vector3)+way*r):
				break
			out.append([ang,r,1.0 if j%3 == 2 else 0.0,rng.randf(),rng.randf()])
	h.dir = Vector3.FORWARD
	return out


## Places in the shape's own frame: [across, along, edge 0..1, random, random]. A strip's rim comes first so that it reads.
static func _scatter(h: Dictionary, rng: RandomNumberGenerator) -> Array:
	var out := []
	var r0 := float(h.r0)
	var r1 := float(h.r1)
	match String(h.shape):
		"lane","arm":
			var half := float(h.half)
			if half > 1.6:
				# A field, not a strip: its whole rim, and its middle thinly.
				for i in 40:
					for side: float in [-1.0,1.0]:
						out.append([side*half+rng.randf_range(-0.08,0.08),lerpf(r0,r1,(i+0.5)/40.0),1.0,rng.randf(),rng.randf()])
				var gap := sqrt((r1-r0)*half*2.0/110.0)
				var nx := maxi(1,roundi(half*2.0/gap))
				var ny := maxi(1,roundi((r1-r0)/gap))
				for i in ny:
					for j in nx:
						out.append([lerpf(-half,half,(j+rng.randf_range(0.2,0.8))/nx),lerpf(r0,r1,(i+rng.randf_range(0.2,0.8))/ny),0.0,rng.randf(),rng.randf()])
				return out
			var rows := clampi(ceili((r1-r0)/GRAIN),2,34)
			var cols := clampi(ceili(half*2.0/GRAIN),2,4)
			for i in rows:
				for j in cols:
					var x := lerpf(-half,half,(j+0.5)/cols)
					out.append([x+rng.randf_range(-0.09,0.09),lerpf(r0,r1,(i+0.5)/rows)+rng.randf_range(-0.12,0.12),
						1.0 if j in [0,cols-1] else 0.0,rng.randf(),rng.randf()])
		_:
			var turn := TAU if String(h.shape) != "wedge" else float(h.half)*2.0
			var step := GRAIN
			var area := turn*0.5*(r1*r1-r0*r0)
			step = maxf(step,sqrt(area/(MOST*0.62)))
			var r := r0+step*0.5
			while r < r1:
				var n := maxi(3,ceili(turn*r/step))
				for j in n:
					var ang := turn*((j+rng.randf_range(0.3,0.7))/n)-turn*0.5
					var edge := r+step >= r1 or (r0 > 0.1 and r-step < r0)
					out.append([ang,r+rng.randf_range(-0.12,0.12),1.0 if edge else 0.0,rng.randf(),rng.randf()])
				r += step
	return out


## The camera and the wizard, on the floor in the shape's own frame: [from, to]. [] where nobody looks.
static func _sight(v: VoxelShape) -> Array:
	var d = v.get_parent().get("d")
	if not is_instance_valid(d) or not is_instance_valid(d.yard.magister):
		return []
	var to_own := v.global_transform.affine_inverse()
	var own := func(p: Vector3) -> Vector2:
		var q := to_own*p
		return Vector2(q.x,q.z)
	return [own.call(d.yard.magister.global_position),own.call(d.player())]


## What would rise between the camera and the wizard stays low there (0.2 of its height, whole a step beside that line): the
## danger is seen, and so is he.
static func _low(sight: Array, at: Vector3) -> float:
	if sight.is_empty():
		return 1.0
	var p := Vector2(at.x,at.z)
	var to: Vector2 = sight[1]
	var back: Vector2 = sight[0]+(sight[0]-to).normalized()*0.6
	to += (back-to).limit_length(0.45)
	return lerpf(0.2,1.0,smoothstep(0.45,1.0,p.distance_to(Geometry2D.get_closest_point_to_segment(p,back,to))))


static func paint(h: Dictionary) -> void:
	var v: VoxelShape = h.art
	if not is_instance_valid(v):
		return
	var s := _style(h.look)
	var fed := float(h.get("fed",0.0))
	var tip := _drunk(s.tip,fed)
	var strip := String(h.shape) in ["lane","arm"]
	var dir: Vector3 = h.dir
	v.global_transform = Transform3D(Basis(dir.cross(Vector3.UP),Vector3.UP,-dir),h.at)
	var tell := float(h.tell)
	var p := 1.0      # how near the strike is
	var up := 0.0     # how far the matter stands
	var sink := 0.0
	var age := float(h.age)
	var spray := -1.0
	match String(h.phase):
		"tell":
			p = clampf(age/tell,0.0,1.0)
			up = 0.10*p*p
		"live":
			var act := maxf(float(h.active),0.05)
			up = minf(1.0,age/0.07) if age < act else lerpf(1.0,0.34,clampf((age-act)/0.3,0.0,1.0))
			spray = age
		"gone":
			sink = clampf(age/0.4,0.0,1.0)
			up = 0.34*(1.0-sink)
	var out := []
	var beat := 0.5+0.5*sin(age*(10.0+16.0*p))
	var warn: float = (0.5+1.6*p*p+0.6*beat*p) if h.phase == "tell" else (1.6 if h.phase == "live" else 0.7*(1.0-sink))
	var size := float(s.size)
	# Dull while there is time, bright only when it is about to strike: of several dangers the next one stands out, and the
	# bare floor between them stays the calmest thing in the hall.
	var hot := 0.18+0.67*p*p if h.phase == "tell" else 0.5*(1.0-sink)
	var sight := _sight(v)
	for i in h.grains.size():
		var g: Array = h.grains[i]
		var at := Vector3(g[0],0.0,-float(g[1])) if strip else Vector3(sin(float(g[0]))*float(g[1]),0.0,-cos(float(g[0]))*float(g[1]))
		var rim: bool = float(g[2]) > 0.5
		# The rim of the danger is whole at once; its middle fills in from the boss outward until the strike.
		var far: float = (float(g[1])-float(h.r0))/maxf(0.1,float(h.r1)-float(h.r0))
		var open := 1.0 if rim else clampf((p*1.35-far)*4.0,0.0,1.0)
		if open <= 0.02:
			continue
		var c: Color = s.body[i%3]
		var grow := 1.0-0.65*sink
		out.append([at+Vector3.UP*(0.035-0.08*sink),size*(1.15+0.5*float(g[3]))*open*grow,(s.crack as Color).lerp(tip,hot if rim else 0.1*p),
			warn if rim else 0.0,0.0 if rim else 1.0])
		var tall := float(s.high)*(0.55+0.75*float(g[3]))*(1.0+0.45*fed)*_low(sight,at)
		var shake := 0.05*p*sin(age*34.0+i*2.1) if h.phase == "tell" else 0.0
		var y := tall*up
		if y > 0.04 and i%2 == 0 or rim and y > 0.1:
			var lean := Vector3(cos(i*2.4),0.0,sin(i*2.4))*float(s.lean)*0.3*y
			var n := clampi(ceili(y/(size*1.15)),1,4)
			for k in n:
				var f := float(k+1)/n
				var top := k == n-1
				out.append([at+lean*f+Vector3(shake,y*f-size*0.4,0.0),size*(1.12-0.42*f),tip if top else c,1.5 if top else 0.0,0.0 if top else 1.0])
		elif h.phase == "tell" and rim and i%2 == 0:
			# The points of what is coming already stand out of the floor along the whole rim, higher and higher: he sees them
			# past his own feet while he looks up at the boss.
			var peak := (0.10+0.42*p)*(0.7+0.6*float(g[3]))*(1.0+0.9*fed)
			out.append([at+Vector3(shake,peak*0.4,0.0),size*0.62,c,0.0,1.0])
			out.append([at+Vector3(shake*1.6,peak,0.0),size*0.46,(c as Color).lerp(tip,0.35+0.65*p*p),0.5+2.4*p*p,0.0])
		if spray >= 0.0 and spray < 0.75 and i%2 == 1 and _low(sight,at) > 0.9:
			var fly := Vector3(cos(i*1.7)*1.3,3.0+2.4*float(g[4]),sin(i*1.7)*1.3)*spray+Vector3.DOWN*4.9*spray*spray
			if fly.y > -0.05:
				out.append([at+fly,size*0.62*(1.0-spray*0.8),s.spray,0.5,0.0 if i%4 == 1 else 1.0])
	v.set_cubes(out)
