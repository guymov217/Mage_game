extends RefCounted
## The Open Tome's fight has four parts (docs/tech/boss_fights.md; numbers in living_bosses.json open_tome.acts). Its binding
## takes one blow in each, two in the last.
##   READ   it turns the half of the hall he stands on. The turning flings its ribbon out: burnt, the book jams.
##   PAGES  what it turns now tears: leaves lie where they fell, their ink strikes whoever steps on them, and the room grows
##          small. They burn, and light one another; when enough of it has burnt, its boards hang loose.
##   CLAP   its boards open over him and clap shut. A stone between them holds them open.
##   LAST   it turns both sides in turn and reads on, its ribbon flying; and when that is burnt too, it claps once more.
const Ground := preload("res://scripts/creatures/boss_ground.gd")
const Life := preload("res://scripts/creatures/boss_life.gd")
enum {READ,PAGES,CLAP,LAST,CLOSING,JAMMED}
const UP := Vector3.UP
const Page := preload("res://scripts/creatures/tome_page.gd")
const PAPER := Color("eadcb4")
const INK := Color("2c2140")


static func cfg() -> Dictionary:
	return Ground.cfg("open_tome").acts


## (Tests of its body hold its will, or set memory.plain: then the parts are off and the plain rules hold.)
static func on(a: Creature) -> bool:
	return is_finite(a.next_attack) and not a.memory.hard and not a.memory.get("plain",false)


static func act(a: Creature) -> int:
	return clampi(int(a.memory.hits),READ,CLOSING)


static func goal(a: Creature) -> int:
	return int(cfg().goal) if on(a) else int(a.memory.goal)


## Whether the ribbon flies out after a turn in this part.
static func ribbon(a: Creature) -> bool:
	# (In the last part it hides the ribbon among its torn leaves: first those have to go.)
	return not on(a) or act(a) == READ or act(a) == LAST and a.memory.leaves.size() <= int(cfg().bare)


# ------------------------------------------------------------------------------------------------------- the torn pages

## A half was turned over: some of its leaves tear and stay there. The fold itself always stays free.
static func turned(a: Creature, h: Dictionary) -> void:
	var n := int((cfg().leaves as Array)[act(a)])
	var m := a.memory
	if act(a) == LAST:
		# Its last pages run out. After that nothing hides the ribbon any more, however little mana he has left.
		n = mini(n,int(cfg().last_leaves)-int(m.get("last_torn",0)))
		m.last_torn = int(m.get("last_torn",0))+maxi(0,n)
	var him: Vector3 = Ground._flat(a.director.player())
	var side := signf((h.at as Vector3).z-a.home.z)
	for i in n:
		if m.leaves.size() >= int(cfg().most):
			return
		m.torn = int(m.torn)+1
		var best := Vector3.INF
		var room := -INF
		for j in 14:
			var at := Vector3(clampf(him.x,-5.5,3.0)+sin((m.torn*5+j)*2.4)*4.2,0.0,a.home.z+side*(2.3+3.6*fposmod((m.torn*5+j)*0.382,1.0)))
			var k := minf(3.0,at.distance_to(him))
			for leaf: Dictionary in m.leaves:
				k = minf(k,at.distance_to(leaf.at)-0.6)
			if not a.director.projectiles._ray(at+UP*1.6,at+UP*0.25).is_empty():
				k -= 10.0
			if k > room:
				room = k
				best = at
		_lay(a,best)


static func _lay(a: Creature, at: Vector3) -> void:
	var m := a.memory
	var node := Area3D.new()
	node.name = "TornLeaf"
	node.collision_layer = SpellLayers.LAYER_SPELL
	node.collision_mask = 0
	node.monitoring = false
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	(box.shape as BoxShape3D).size = Vector3(1.7,0.4,1.4)
	node.add_child(box)
	box.position = UP*0.15
	a.director.add_child(node)
	node.global_position = at
	node.rotation.y = fposmod(float(m.torn)*1.9,TAU)
	var leaf := {"node":node,"at":at,"h":Ground.of(a).open(cfg().leaf,{"at":at}),"lit":-1.0,"born":a.age}
	node.set_meta("spell_mark",func(spec: SpellSpec, p: Vector3) -> void: _touched(a,leaf,spec,p))
	m.leaves.append(leaf)
	if not a.director.yard.headless:
		leaf.art = VoxelShape.new()
		node.add_child(leaf.art)


static func _touched(a: Creature, leaf: Dictionary, spec: SpellSpec, p: Vector3) -> void:
	if not is_instance_valid(a):
		return
	if [spec.subject,spec.payload].any(func(s: String) -> bool: return s in cfg().burn_with):
		light(a,leaf)
	elif leaf.get("half",false):
		# Two of any other spell tear it to shreds.
		_gone(a,leaf)
		_burnt(a,leaf)
		a.director.flash(p,PAPER,0.9)
	else:
		leaf.half = true
		a.director.flash(p,PAPER,0.5)
		a.director.cue(a,"hit")


static func light(a: Creature, leaf: Dictionary) -> void:
	if float(leaf.lit) >= 0.0:
		return
	leaf.lit = a.age
	leaf.h.phase = "gone"   # (its ink boils away at once: burning, it strikes nobody)
	leaf.h.age = 0.0
	a.director.flash(leaf.at+UP*0.3,Color("ff9a4a"),0.9)
	if SoundDirector.current != null:
		SoundDirector.current.play("world.wood_burn",leaf.at)


## Whether a torn page lies at `p`: nothing of his may fall there.
static func taken(a: Creature, p: Vector3) -> bool:
	return a.memory.leaves.any(func(leaf: Dictionary) -> bool: return leaf.at.distance_to(Ground._flat(p)) < 1.3)


static func step(a: Creature) -> void:
	var m := a.memory
	var c := cfg()
	for leaf: Dictionary in m.leaves.duplicate():
		var burning: float = a.age-float(leaf.lit)
		if float(leaf.lit) >= 0.0:
			if burning >= float(c.catch_s):
				for other: Dictionary in m.leaves:
					if float(other.lit) < 0.0 and other.at.distance_to(leaf.at) <= float(c.catch_m):
						light(a,other)
			if burning >= float(c.burn_s):
				_gone(a,leaf)
				_burnt(a,leaf)
				continue
		if leaf.has("art") and a.age >= float(leaf.get("next",0.0)):
			leaf.next = a.age+(0.05 if float(leaf.lit) >= 0.0 or a.age-float(leaf.born) < 1.2 else 0.4)
			_paint(a,leaf)
	# A jam he let go by costs him only a little of the way there.
	if int(m.stage) == 1:
		if int(m.jammed_at) < 0:
			m.jammed_at = int(m.hits)
	elif int(m.jammed_at) >= 0:
		if int(m.jammed_at) == int(m.hits):
			m.burnt = maxi(0,int(c.burn)-2)
			m.wedges = maxi(0,int((c.wedges as Array)[act(a)])-1)
		else:
			m.burnt = 0
			m.wedges = 0
		m.jammed_at = -1


static func _gone(a: Creature, leaf: Dictionary) -> void:
	a.memory.leaves.erase(leaf)
	if is_instance_valid(leaf.node):
		leaf.node.queue_free()
	if String(leaf.h.phase) in ["tell","live"]:
		leaf.h.phase = "gone"
		leaf.h.age = 0.0


## Every page of it that burns, it feels.
static func _burnt(a: Creature, leaf: Dictionary) -> void:
	var m := a.memory
	if act(a) != PAGES or int(m.stage) != 0 or not on(a):
		return
	m.burnt = int(m.burnt)+1
	a.director.flash(a.pos(),Color("ff9a4a"),0.6)
	a.director.cue(a,"hit")
	Life.of(a).lash(a.pos()-leaf.at,0.7)
	if int(m.burnt) >= int(cfg().burn):
		for other: Dictionary in m.leaves:
			light(a,other)
		a.director.Boss.Atlas._jam(a)


# ----------------------------------------------------------------------------------------------------------- the boards

static func clap(a: Creature, h: Dictionary) -> void:
	var m := a.memory
	m.clap = h
	Life.of(a).now("board_clap",float(h.tell))
	a.director.warn(a,float(h.tell))
	a.telegraph = 0.0
	a.next_attack = maxf(a.next_attack,a.age+float(h.tell)+float(h.active)+0.6)
	h.when = func(_h: Dictionary) -> void:
		if is_instance_valid(a) and a.alive:
			m.shut_at = a.age


static func clapping(a: Creature) -> bool:
	var h: Dictionary = a.memory.get("clap",{})
	return not h.is_empty() and h.phase == "tell"


## Something solid flew between the open boards. Returns true when it was that.
static func wedge(a: Creature, elements: Array, at: Vector3) -> bool:
	var m := a.memory
	if not on(a) or not clapping(a) or float(m.clap.age) < float(cfg().open_s):
		return false
	if not elements.any(func(s: String) -> bool: return s in cfg().wedge_with) and not m.get("half",false):
		m.half = true   # (nothing that stays between them, but it has bent them: the next one does)
		a.director.flash(at,Color("ffce70"),0.6)
		a.director.cue(a,"hit")
		return true
	m.half = false
	Ground.of(a).cancel("board_clap")
	m.clap = {}
	m.wedges = int(m.wedges)+1
	a.director.flash(at,Color("ffce70"),1.0)
	a.director.cue(a,"hit")
	Life.of(a).act_until = a.age
	if SoundDirector.current != null:
		SoundDirector.current.play("world.column_crack",at)
	if int(m.wedges) >= int((cfg().wedges as Array)[act(a)]):
		m.wedged = true
		a.director.Boss.Atlas._jam(a)
	else:
		# A stone they still grind to sand, and one board splits.
		m.shut_at = a.age+0.15
		m.split = true
		m.beat_at = maxf(float(m.beat_at),a.age+float(cfg().spit_s))
		a.next_attack = maxf(a.next_attack,m.beat_at)
		Life.of(a).lash(a.pos()-a.director.player(),1.2)
	return true


## Where it flies while its boards are open over him (INF: it stays at its desk).
static func place(a: Creature) -> Vector3:
	var h: Dictionary = a.memory.get("clap",{})
	if h.is_empty() or not h.phase in ["tell","live"]:
		return Vector3.INF
	var back := Ground._flat(a.home-h.at)
	var at: Vector3 = h.at+back.limit_length(float(cfg().behind_m))
	at.y = a.home.y-(float(cfg().sink_m) if h.phase == "live" else 0.0)
	return at


## How far the boards are swung: under 0 open past flat, over 0 closing on each other (CreatureVisual reads memory.clap_k).
static func swing(a: Creature, dt: float) -> void:
	var m := a.memory
	var want := 0.0
	var speed := 2.4
	if clapping(a):
		want = -0.5-0.08*sin(a.age*21.0)*clampf(float(m.clap.age)/float(m.clap.tell),0.0,1.0)
	elif a.age-float(m.shut_at) >= 0.0 and a.age-float(m.shut_at) < 0.5:
		want = 1.2
		speed = 16.0
	elif bool(m.wedged) and int(m.stage) == 1:
		want = 0.5+0.05*sin(a.age*27.0)   # (they strain against the stone)
		speed = 9.0
	if int(m.stage) == 0:
		m.wedged = false
	m.clap_k = move_toward(float(m.clap_k),want,speed*dt)


static func cleanup(a: Creature) -> void:
	for leaf: Dictionary in a.memory.get("leaves",[]):
		if is_instance_valid(leaf.node):
			leaf.node.queue_free()
	for key in ["page_art","stone_art"]:
		if is_instance_valid(a.memory.get(key)):
			a.memory[key].queue_free()


# ---------------------------------------------------------------------------------------------------------- the next step

## The book's next step, from its own state (boss_clue.gd).
static func next(a: Creature) -> Dictionary:
	var d = a.director
	var Clue = d.Clue
	var Atlas = d.Boss.Atlas
	var m := a.memory
	var c := cfg()
	var part := act(a) if on(a) else READ
	var out := {}
	var lying: Array = (m.leaves as Array).filter(func(leaf: Dictionary) -> bool: return float(leaf.lit) < 0.0)
	if Atlas.folded(a):
		out = Clue.row("fold","Step to either side or freeze the page with an Ice Bolt.","ice",m.fold.seam(),{"wide":0.8})
	elif int(m.stage) == 1:
		var gone: bool = a.age >= float(m.jam_until) and not m.wear
		out = Clue.row("cover","Strike the gold cover with an Earth Bolt.","earth",Atlas.cover(a),{"any":true,"shut":gone,"open":true,
			"until":float(m.jam_until) if not m.wear else INF,"span":float(Atlas._cfg.mechanic.jam_s),"wide":0.75,"out":0.7})
	elif float(m.burn_until) > 0.0:
		out = Clue.row("burning","Its ribbon burns. Be ready to strike the cover.","",Atlas.cover(a),{"shut":true})
	elif part in [PAGES,LAST] and not ribbon(a) and not lying.is_empty():
		var best: Dictionary = lying[0]
		for leaf: Dictionary in lying:
			if leaf.at.distance_to(Ground._flat(d.player())) < best.at.distance_to(Ground._flat(d.player())):
				best = leaf
		out = Clue.row("pages","Burn its torn pages with Fire.","fire",(best.at as Vector3)+UP*0.2,{"any":true,"wide":0.75,"out":0.3})
	elif part in [CLAP,CLOSING]:
		var wide: bool = clapping(a) and float(m.clap.age) >= float(c.open_s)
		out = Clue.row("boards","Throw a stone between its open boards!","earth",a.pos(),{"any":true,"open":true,"wide":1.0,"out":1.0,
			"until":a.age+float(m.clap.tell)-float(m.clap.age),"span":float(m.clap.tell)}) if wide \
			else Clue.row("boards_shut","Dodge until it opens its boards over you.","",a.pos(),{"shut":true})
	elif Atlas.ribbon_out(a) and not m.shut and a.age >= float(m.guard_until):
		out = Clue.row("ribbon","Burn the red bookmark with a Fire Bolt.","fire",Atlas.ribbon(a),{"any":true,"open":true,"wide":0.5,"out":0.3,
			"until":float(m.ribbon_until) if float(m.ribbon_until) > a.age else INF,"span":float(Ground.cfg("open_tome").ribbon_s)})
	else:
		out = Clue.row("reads","Cross to the other page: turning it, the book flings its ribbon out." if part in [READ,LAST] else "Dodge until the next pages tear loose.","",Atlas.ribbon(a),{"shut":true})
	out.done = [int(m.hits),int(m.stage),int(float(m.burn_until) > 0.0),int(m.burnt),int(m.wedges),int(m.get("half",false)),int(not Atlas.folded(a)),
		-lying.size(),(m.leaves as Array).filter(func(leaf: Dictionary) -> bool: return leaf.get("half",false)).size()]
	out.parts = [int(m.burnt),int(c.burn)] if part == PAGES else [int(m.wedges),int((c.wedges as Array)[part])] if part in [CLAP,CLOSING] else [0,0]
	return out


# ------------------------------------------------------------------------------------------------------------ how it looks

## A leaf that floats down, lies with one corner curled, and burns from the edge in.
static func _paint(a: Creature, leaf: Dictionary) -> void:
	var fall := clampf((a.age-float(leaf.born))/0.9,0.0,1.0)
	var burn := clampf((a.age-float(leaf.lit))/float(cfg().burn_s),0.0,1.0) if float(leaf.lit) >= 0.0 else 0.0
	if fall >= 1.0 and burn <= 0.0:
		if leaf.get("lies",false):
			return
		leaf.lies = true
	(leaf.art as VoxelShape).set_cubes(Page.leaf(a.age,fall,burn))


## The half of the floor that is turned is a page: it whitens under his feet from the fold outward, its far edge curls, and at
## the strike it stands up and goes over, and crumbles.
static func sheet(a: Creature) -> void:
	var m := a.memory
	if a.director.yard.headless:
		return
	var h: Dictionary = m.get("page_h",{})
	if h.is_empty() or not String(h.get("phase","over")) in ["tell","live","gone"]:
		h = Ground.of(a).find("page_turn")
		m.page_h = h
		m.page_hit = INF
	var art = m.get("page_art")
	if h.is_empty():
		if is_instance_valid(art):
			art.visible = false
		return
	if not is_instance_valid(art):
		art = Page.build(a.director)
		m.page_art = art
	if String(h.phase) != "tell" and not is_finite(float(m.page_hit)):
		m.page_hit = a.age
	var p := clampf(float(h.age)/float(h.tell),0.0,1.0) if String(h.phase) == "tell" else 1.0
	var after := maxf(0.0,a.age-float(m.page_hit)) if is_finite(float(m.page_hit)) else 0.0
	var fade := clampf((after-0.34)/0.6,0.0,1.0)
	art.visible = fade < 1.0
	var mat: ShaderMaterial = art.material_override
	mat.set_shader_parameter("fold_z",a.home.z)
	mat.set_shader_parameter("side",signf((h.at as Vector3).z-a.home.z))
	mat.set_shader_parameter("shown",minf(1.0,p*2.4))
	mat.set_shader_parameter("turn",0.12*p*p+0.008*p*sin(a.age*30.0)+smoothstep(0.0,0.46,after)*1.8)
	mat.set_shader_parameter("curl",0.16+0.5*p*p)
	mat.set_shader_parameter("fade",fade)


## The stone that holds the boards apart, seen between them.
static func stone(a: Creature) -> void:
	var m := a.memory
	if a.director.yard.headless:
		return
	var there := bool(m.wedged)
	if not is_instance_valid(m.get("stone_art")):
		if not there:
			return
		m.stone_art = VoxelShape.new()
		a.visual.carry(m.stone_art,"spine",a.visual._pivot("spine"))
		var out := []
		for i in 34:
			var at := Vector3(sin(i*2.399),2.0*fposmod(i*0.618,1.0)-1.0,cos(i*2.399))
			out.append([at*Vector3(0.62,0.85,0.55)*(0.45+0.55*fposmod(i*0.37,1.0)),0.34,Color("84726a").lerp(Color("5f5a58"),fposmod(i*0.29,1.0)),0.0,1.0])
		m.stone_art.set_cubes(out)
	m.stone_art.visible = there
