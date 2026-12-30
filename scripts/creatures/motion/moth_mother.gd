extends CreatureMotion
## The Mother of Moths. The lantern hangs from its handle and swings with a lag at its foot; its glass swells as it breathes and
## draws in before a blow. Round it every moth beats its own two wings, tips and banks, and at a blow they all burst open.
func pose(dt: float) -> void:
	var yard: Courtyard = a.director.get("yard") as Courtyard if is_instance_valid(a.director) else null
	var reduced := is_instance_valid(yard) and is_instance_valid(yard.hud) and yard.hud.reduce_motion
	var k := soft("motion",0.32 if reduced else 1.0,9.0,dt)
	var m := a.memory
	var move := String(m.get("move",""))
	var orbit: Dictionary = m.get("orbit",{})
	var glare_phase: Dictionary = orbit.get("h",{})
	var shining: bool = glare_phase.get("phase","") == "live"
	# In a long glare the windup ends when the light comes on, not when
	# the entire flight ends. Bank with the actual speed through each turn.
	var live := soft("light",1.0 if shining else 0.0,13.0,dt)
	var bank := soft("bank",clampf(float(orbit.get("spin",0.0)),-1.0,1.0),8.0,dt)*k
	var gutter := soft("spent",1.0 if a.age < float(m.get("gutter_until",-INF)) else 0.0,6.0,dt)
	var gust := soft("gale",wind if move == "wing_gale" else 0.0,12.0,dt)
	var blow := soft("blow",1.0 if a.age < float(m.get("gale_until",-INF)) else 0.0,16.0,dt)
	var rain := soft("rain",wind if move == "ember_rain" else 0.0,11.0,dt)
	var drop := fire if a.age < float(m.get("burn_until",-INF)) else 0.0
	var rear := wind*(1.0-fire)
	var breath := sin(t*1.5)
	_bend("handle",Vector3(0.07*sin(t*1.15+0.7)-0.10*rear+0.12*fire,0,0.10*sin(t*0.93+0.7)))
	_bend("lantern",Vector3(0.17*sin(t*1.15)-0.12*rear+0.26*fire,0.20*sin(t*0.6),0.22*sin(t*0.93)+0.05*k*rear*sin(t*26.0)))
	_bend("foot",Vector3(0.24*sin(t*1.15-1.1)+0.16*rear-0.24*fire,0.24*sin(t*0.6-0.8),0.28*sin(t*0.93-1.1)))
	var girth := 1.0+0.07*breath-0.15*rear+0.17*fire
	grow("lantern",Vector3(girth,girth,1.0-0.05*sin(t*1.5-0.5)+0.09*rear-0.07*fire))
	# The glare: she draws herself up and in, her moths with her; then all of it goes out of her at once, and she hangs spent.
	var draw_in := 0.0
	if glare_phase.get("phase","") == "tell":
		draw_in = smoothstep(0.0,0.75,float(glare_phase.age)/maxf(0.05,float(glare_phase.tell)))
	var glare := maxf(build("lamp_glare",dt),soft("gather",draw_in,15.0,dt))
	var flash := beat(float(glare_phase.get("age",0.0)),0.65) if shining else 0.0
	var out := maxf(after("lamp_glare",0.0,0.9),flash)
	var spent := maxf(gutter,after("lamp_glare",0.45,2.0))*k
	# The lower cap curls up before embers spill. A gale folds the wings
	# back instead. During the exposed interval the lamp hangs below its grip.
	_bend("handle",Vector3(0.06*k*(rain-drop),0,0.13*bank))
	_bend("lantern",Vector3(0.07*k*(gust-blow),0,-0.07*bank))
	_bend("foot",Vector3(k*(0.35*rain-0.30*drop-0.12*gutter),0,0.18*bank))
	b.shift[_i("handle")].y += a.extent.y*k*(0.019*rain-0.021*gutter)
	_bend("handle",Vector3(-0.16*glare+0.10*out,0,0.03*glare*k*sin(t*31.0)))
	_bend("lantern",Vector3(-0.20*glare+0.30*out+0.10*spent*sin(t*4.0),0.25*glare,0.04*glare*k*sin(t*27.0)+0.14*spent*sin(t*3.1)))
	_bend("foot",Vector3(0.24*glare-0.34*out+0.16*spent*sin(t*4.0-1.0),0,0.16*spent*sin(t*3.1-1.0)))
	grow("lantern",Vector3(1.0-0.13*glare+0.20*out-0.06*spent,1.0-0.13*glare+0.20*out-0.06*spent,1.0+0.08*glare-0.07*out))
	for i in 8:
		var home := b.at[_i("moth_%02d" % i)]-b.at[_i("lantern")]
		b.shift[_i("moth_%02d" % i)] += Vector3(home.x,home.y*0.4,home.z)*k*(-0.20*glare+0.34*out+0.10*live)
		var n := "moth_%02d" % i
		var flap := sin(t*(17.0+i*0.8)*(1.0+0.5*wind)+i*1.9)
		# One hunter tucks its wings. The others keep beating independently.
		var diving: bool = n == m.get("diver","") and a.age < float(m.get("dive_until",-INF))
		var tuck := soft(n,1.0 if diving else 0.0,18.0,dt)
		var wing := 0.30+k*(0.62*flap*(1.0-0.64*gutter)*(1.0-tuck)-0.5*fire+0.44*gust-0.30*blow+0.70*tuck)
		roll(n+"_l",-wing)
		roll(n+"_r",wing)
		b.shift[_i(n)].z += k*(0.17*blow-0.12*gust)
		_bend(n,Vector3(0.18*k*live,0,-0.15*bank))
		_bend(n,Vector3(0.25*sin(t*2.3+i),0.35*sin(t*1.7+i*2.1),0.30*sin(t*2.0+i*1.3)))
		b.shift[_i(n)] += Vector3(sin(t*2.9+i*1.1),sin(t*3.7+i*2.7),cos(t*2.6+i*1.9))*a.extent.y*0.022-Vector3.UP*flap*a.extent.y*0.005*k


func limp() -> void:
	for i in 8:
		var n := "moth_%02d" % i
		roll(n+"_l",-1.1)
		roll(n+"_r",1.1)
