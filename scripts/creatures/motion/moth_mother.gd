extends CreatureMotion
## The Mother of Moths. The lantern hangs from its handle and swings with a lag at its foot; its glass swells as it breathes and
## draws in before a blow. Round it every moth beats its own two wings, tips and banks, and at a blow they all burst open.
func pose(dt: float) -> void:
	var rear := wind*(1.0-fire)
	var breath := sin(t*1.5)
	_bend("handle",Vector3(0.07*sin(t*1.15+0.7)-0.10*rear+0.12*fire,0,0.10*sin(t*0.93+0.7)))
	_bend("lantern",Vector3(0.17*sin(t*1.15)-0.12*rear+0.26*fire,0.20*sin(t*0.6),0.22*sin(t*0.93)+0.05*rear*sin(t*26.0)))
	_bend("foot",Vector3(0.24*sin(t*1.15-1.1)+0.16*rear-0.24*fire,0.24*sin(t*0.6-0.8),0.28*sin(t*0.93-1.1)))
	var girth := 1.0+0.07*breath-0.15*rear+0.17*fire
	grow("lantern",Vector3(girth,girth,1.0-0.05*sin(t*1.5-0.5)+0.09*rear-0.07*fire))
	# The glare: she draws herself up and in, her moths with her; then all of it goes out of her at once, and she hangs spent.
	var glare := maxf(build("lamp_glare",dt),build("long_glare",dt))
	var out := maxf(after("lamp_glare",0.0,0.9),after("long_glare",0.0,0.9))
	var spent := after("lamp_glare",0.45,2.0)
	_bend("handle",Vector3(-0.16*glare+0.10*out,0,0.03*glare*sin(t*31.0)))
	_bend("lantern",Vector3(-0.20*glare+0.30*out+0.10*spent*sin(t*4.0),0.25*glare,0.04*glare*sin(t*27.0)+0.14*spent*sin(t*3.1)))
	_bend("foot",Vector3(0.24*glare-0.34*out+0.16*spent*sin(t*4.0-1.0),0,0.16*spent*sin(t*3.1-1.0)))
	grow("lantern",Vector3(1.0-0.13*glare+0.20*out-0.06*spent,1.0-0.13*glare+0.20*out-0.06*spent,1.0+0.08*glare-0.07*out))
	for i in 8:
		var home := b.at[_i("moth_%02d" % i)]-b.at[_i("lantern")]
		b.shift[_i("moth_%02d" % i)] += Vector3(home.x,home.y*0.4,home.z)*(-0.20*glare+0.34*out)
	for i in 8:
		var n := "moth_%02d" % i
		var flap := sin(t*(17.0+i*0.8)*(1.0+0.5*wind)+i*1.9)
		roll(n+"_l",-(0.62*flap+0.30-0.5*fire))
		roll(n+"_r",0.62*flap+0.30-0.5*fire)
		_bend(n,Vector3(0.25*sin(t*2.3+i),0.35*sin(t*1.7+i*2.1),0.30*sin(t*2.0+i*1.3)))
		b.shift[_i(n)] += Vector3(sin(t*2.9+i*1.1),sin(t*3.7+i*2.7),cos(t*2.6+i*1.9))*a.extent.y*0.022-Vector3.UP*flap*a.extent.y*0.005


func limp() -> void:
	for i in 8:
		var n := "moth_%02d" % i
		roll(n+"_l",-1.1)
		roll(n+"_r",1.1)
