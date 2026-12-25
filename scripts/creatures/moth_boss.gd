extends RefCounted
## Chapter 6. The existing eight moths are eight independent rigid bodies,
## still seen by the actor's voxel trace. Their flight, hits and silk are
## simulated on the director's clock. No spells are fired on the player's behalf.
const Ground := preload("res://scripts/creatures/boss_ground.gd")
const Beats := preload("res://scripts/creatures/boss_beats.gd")
const Life := preload("res://scripts/creatures/boss_life.gd")
const Art := preload("res://scripts/creatures/moth_boss_art.gd")
const Acts := preload("res://scripts/creatures/moth_acts.gd")
const FRAME := ["lantern","filigree","handle","finial"]
const PHASE := ["blaze","flame","ember"]
const WATER := Color("93d9ef")
const GOLD := Color("fccaa8")
const HONEY := Color("deeb93")
const UP := Vector3.UP
# docs/bestiary/moth_mother.md section 5, Metal (also in DATA).
const MAGNET_SECONDS := 2.0
const MAGNET_MPS := 1.0
const METAL_DENT := 0.8
const CARRIER_GAIN := 2.7
const CARRIER_ACCEL := 7.1
# docs/bestiary/moth_mother.md §5. One fallen hunter leaves bones, and a
# second, aimed Necromancy Bolt can draw one living hunter off the wand.
const SHADE_S := 8.0
const BONES_M := 0.84
const DATA := "res://data/creatures/bestiary/moth_mother.json"
static var _cfg := {}


static func _values(data: Dictionary) -> Dictionary:
	var result := {}
	for k in data:
		var row: Variant = data[k]
		if row is Dictionary:
			result[k] = row.value if row.has("value") else _values(row)
	return result


static func enter(a: Creature) -> void:
	if _cfg.is_empty():
		_cfg = _values(JSON.parse_string(FileAccess.get_file_as_string(DATA)))
	var m := a.memory
	var d = a.director
	var hard: bool = d.activity=="expert"
	var tier := "hard" if hard else "trials"
	m.merge({"mother":true,"tier":tier,"hard":hard,"goal":int(_cfg.ai.difficulty[tier].douses),
		"stage":0,"pane":0,"half":false,"wear":0.0,"frost_until":0.0,"dim_until":0.0,
		"lure_until":0.0,"lure":Vector3.ZERO,"quiet_until":0.0,"shadow_until":0.0,
		"open_until":0.0,"guard_until":0.0,"last_douse":-5.0,"fed_until":0.0,
		"last_contact":-5.0,"bruise":"","bruise_until":0.0,"beam_hits":{},
		"move":"","wind":0.0,"warn_at":0.0,"ready":{},"diver":"","dive_until":0.0,
		"scorch":Vector3.ZERO,"burn_until":0.0,"next_burn":0.0,"gale_until":0.0,
		"low_until":0.0,"grounded":false,"fell":false,"drop_at":0.0,"drop_hit":false,
		"moths":{},"biter":"","bite_at":0.0,"drawing_time":0.0,"stroke":null,
		"sipper":"","sip_at":0.0,"sips":0,"charged":null,"next_dart":0.0,
		"next_draw":0.0,"vines_until":0.0,
		"magnet_until":0.0,"magnet_axis":Vector3.ZERO,"shade":{},"chaser":"",
		"rekindle_at":INF,"rekindle_stop":0.0,"kindling":0},true)
	m.merge({"screens":[],"site":0,"gutter_until":-INF,"hang_until":0.0,"act":0,"burnt":0,"orbit":{},"candles":[],"fetcher":"","blaze_at":INF})
	Beats.start(a)
	# Free the display hinges without deleting the bodies from the rig.
	# Its post-animation pass continues to pose each mesh on its rigid body.
	a.visual.get_node("mote_trail").visible = false
	for i in 8:
		var id := "moth_%02d" % i
		var body := a.body_for(id) as Creature.Core
		if body==a.torso:
			continue
		if a.rig._links.has(id):
			a.rig._release(id)
		_mass(body,float(_cfg.knock.bodies.hunter.calib_mass_kg))
		body.gravity_scale = 0.0
		# Hunters can reach a wand without pushing a fighter just by
		# hovering. The dive has its own committed swept contact below.
		body.collision_mask = VoxelPart.LAYER_WORLD
		body.collision_layer = 0
		m.moths[id] = {"id":id,"index":i,"body":body,"role":"bearer" if i<4 else "hunter",
			"socket":i%4,"until":0.0,"torn":0,"stun":0.0,"from":body.global_position,
			"waypoint":Vector3.ZERO,"start":a.age,"hit":-5.0,"last":body.global_position}
	# Start each hunter on the nearer flank. Sending them through the
	# centre together made the first on-target Bolt hit an unannounced
	# moving screen before the opening attack had even begun.
	var side: Vector3 = (a.pos() - d.player()).cross(UP).normalized()
	var hunters: Array = m.moths.values().filter(func(bug: Dictionary): return bug.role == "hunter")
	hunters.sort_custom(func(left: Dictionary, right: Dictionary):
		return side.dot(left.from) < side.dot(right.from))
	for i in hunters.size():
		hunters[i].flank = -1.0 if i < 2 else 1.0
	_mass(a.torso as Creature.Core,float(_cfg.body.lift.lantern_kg))
	a.body_mass = a.total_mass()
	if hard and d.active.size()<Tuning.i("creature.cap_arena"):
		# The fifth hunter is the chapter's familiar, a fully independent
		# glyph moth. It can be swatted away without harming the lamp.
		m.fifth = d.spawn("glyph_moth",a.home+Vector3(-1.85,-0.35,2.3))
	a.next_attack = a.age+float(_cfg.boss.intro.length_s)
	Art.enter(a)


static func _mass(body: Creature.Core, kg: float) -> void:
	body.inertia *= kg/body.mass
	body.mass = kg
	body.nominal_mass = kg
	body.material_kg = kg


static func cleanup(a: Creature) -> void:
	var m := a.memory
	if is_instance_valid(m.get("fifth")) and m.fifth.alive:
		a.director.defeat(m.fifth,false)
	for screen in m.screens:
		if is_instance_valid(screen):
			screen.queue_free()
	Acts.cleanup(a)
	if is_instance_valid(m.get("silk")):
		m.silk.queue_free()
	m.stroke = null
	m.charged = null


## She opens her shutters and the whole hall is glare: only what stands behind something is spared. The screens her moths spin
## are cover, and each one saves him once and burns. The glare empties the lamp: for a moment after it her flame is low, the
## shutter hangs open, and only then does water reach the wick.
static func _blaze(a: Creature) -> void:
	var m := a.memory
	if not is_finite(a.next_attack) or a.age < m.guard_until or m.fell:
		return
	var row: Dictionary = Ground.cfg("moth_mother")
	for screen in m.screens.duplicate():
		if not is_instance_valid(screen) or screen.broken:
			m.screens.erase(screen)
	var act := Acts.act(a)
	while act < Acts.LAST and m.screens.size() < int((row.screens as Array)[act]):
		_spin_screen(a,_free_site(a))
	Acts.step(a)
	if m.move != "" or m.diver != "" or a.age < float(m.gutter_until) or not (m.orbit as Dictionary).is_empty():
		return
	var id := ""
	if a.age >= float(m.blaze_at) and Beats.ready(a) and Ground.of(a).live() == "":
		# The candles have given her fire enough for one more glare.
		m.blaze_at = INF
		id = "glare"
		m.beat_at = a.age+Beats.strike(a,row.glare,Vector3(a.pos().x,0.0,a.pos().z))+1.0
	elif int(m.burnt) > 0 and Beats.ready(a):
		id = "glare"
		m.beat_at = a.age+Beats.strike(a,row.glare,Vector3(a.pos().x,0.0,a.pos().z))+0.6
	elif act == Acts.LAST and Beats.ready(a) and row.score[act][int(m.beat)%(row.score[act] as Array).size()] == "last":
		m.beat += 1
		Acts.burn_all(a)
		return
	else:
		id = Beats.press(a,act,false,["last"],Vector3(a.pos().x,0.0,a.pos().z))
	if id == "glare":
		_shade_for(a)


## There is always shade he can walk to in time, or her moths let a screen down beside him.
static func _shade_for(a: Creature) -> void:
	var m := a.memory
	var row: Dictionary = Ground.cfg("moth_mother")
	var h: Dictionary = Ground.of(a).find("lamp_glare")
	var away := _nearest_shade(a,h)
	if away > float(row.reach_m):
		var to: Vector3 = Ground._flat(a.pos()-a.director.player()).normalized()
		_spin_screen(a,Ground._flat(a.director.player())+to*1.6+to.cross(UP)*2.4)
		away = 3.2
	for screen in m.screens:
		if is_instance_valid(screen):
			screen.hp = maxf(screen.hp,1e6)   # (while she draws breath for the glare no stray blow takes his shade from him)
	var need: float = Ground.walk_s(a.director,away)+float(row.slack_s)
	h.tell = maxf(float(h.tell),need)
	m.beat_at = maxf(float(m.beat_at),a.age+float(h.tell)+0.5)
	m.hang_until = a.age+float(h.tell)+0.6
	a.next_attack = maxf(a.next_attack,a.age+float(h.tell)+1.2)
	Life.of(a).now("lamp_glare",float(h.tell))
	h.when = func(b: Dictionary) -> void:
		if is_instance_valid(a) and a.alive:
			_spent(a,b)


static func _spent(a: Creature, h: Dictionary) -> void:
	var m := a.memory
	var d = a.director
	var row: Dictionary = Ground.cfg("moth_mother")
	m.burnt = int(m.burnt)+1
	if h.spared and int(m.burnt) < Acts.burns(a):
		# She has more in her: the next glare follows at once, and the screen that saved him is burning.
		_burn_shade(a,h)
		m.beat_at = a.age+float(row.acts.again_s)
		m.guard_until = maxf(float(m.guard_until),a.age+0.3)
		return
	m.burnt = 0
	if Acts.act(a) == Acts.CANDLES:
		_burn_shade(a,h)
		return   # (borrowed fire: it is gone, and there is nothing in the lamp to put out)
	# The opening is earned by place: whom the glare caught in the open sees the flame dip and rise again.
	var low_s := float(row.gutter_s if h.spared else row.caught_s)
	m.gutter_until = maxf(float(m.gutter_until),a.age+low_s)
	m.open_until = maxf(float(m.open_until),float(m.gutter_until))
	Life.of(a).hang(low_s,0.24)
	d.cue(a,"weakness")
	_burn_shade(a,h)


## The screen that stood between them burns.
static func _burn_shade(a: Creature, h: Dictionary) -> void:
	var m := a.memory
	var d = a.director
	var shade: Dictionary = Ground.of(a).behind(h,d.player())
	if not shade.is_empty() and shade.collider in m.screens:
		var screen: Breakable = shade.collider
		m.screens.erase(screen)
		screen.burst_now(shade.position,a.pos().direction_to(shade.position),90.0)
		if SoundDirector.current != null:
			SoundDirector.current.play("world.wood_burn",shade.position)


static func low(a: Creature) -> bool:
	return not is_finite(a.next_attack) or a.age < float(a.memory.gutter_until)


static func shade_spot(a: Creature, h: Dictionary, screen: Node3D) -> Vector3:
	return Ground._flat(screen.global_position)+Ground._flat(screen.global_position-(h.at as Vector3)).normalized()*float(screen.get_meta("behind",1.15))


static func _nearest_shade(a: Creature, h: Dictionary) -> float:
	var best := INF
	for screen in a.memory.screens:
		if is_instance_valid(screen):
			var spot := shade_spot(a,h,screen)
			var him: Vector3 = Ground._flat(a.director.player())
			# (from the lit side the way goes round the screen)
			best = minf(best,spot.distance_to(him)+(0.0 if a.director.projectiles._ray(him+UP*0.6,spot+UP*0.6).is_empty() else 1.3))
	return best


static func _free_site(a: Creature) -> Vector3:
	var sites: Array = Ground.cfg("moth_mother").sites
	var him: Vector3 = Ground._flat(a.director.player())
	var best := Vector3.ZERO
	var score := -INF
	for row: Array in sites:
		var at := Vector3(row[0],0.0,row[1])
		var k := -absf(at.distance_to(him)-4.0)
		for screen in a.memory.screens:
			if is_instance_valid(screen):
				k -= maxf(0.0,4.5-screen.global_position.distance_to(at))*2.0
		if at.distance_to(him) < 1.8:
			k -= 20.0
		for c: Area3D in Acts.lit(a):
			if Ground._flat(c.global_position).distance_to(at) < 3.0:
				k -= 40.0   # (nothing of hers stands before a candle)
		if k > score:
			score = k
			best = at
	return best


## The great screen of the last glare: two, set crosswise, so there is shade on every side of it. Only her burning out takes it down.
static func spin_great(a: Creature, at: Vector3) -> void:
	for turn: float in [0.0,PI*0.5]:
		_spin_screen(a,at,turn)
		a.memory.screens[-1].hp = 1e9
		a.memory.screens[-1].set_meta("behind",1.75)


static func _spin_screen(a: Creature, at: Vector3, turn := 0.0) -> void:
	var m := a.memory
	var box := BoxShape3D.new()
	box.size = Vector3(2.4,1.82,0.42)
	var to: Vector3 = Ground._flat(a.pos())-at
	var screen := Breakable.make(a.director,"ac_wood_screen","wood",at,atan2(to.x,to.z)+turn,box,Vector3(0.0,0.91,0.0),[],{},not a.director.yard.headless)
	screen.solid_rubble = true
	m.screens.append(screen)
	if a.director.yard.headless:
		return
	var silk := VoxelShape.new()
	screen.add_child(silk)
	var out := []
	for i in 34:
		var x := -1.15+2.3*fmod(i*0.382,1.0)
		var y := 0.12+1.75*fmod(i*0.618,1.0)
		for k in 6:   # (threads, across and down)
			var off := (Vector3.RIGHT if i%3 else UP)*(k-2.5)*0.065
			out.append([Vector3(x,y,0.24 if i%2 else -0.24)+off,0.06,Color("e6d6c0"),0.0,0.3])
	silk.set_cubes(out)
	a.director.flash(at+UP,HONEY,0.7)


static func aim(a: Creature) -> Vector3:
	# Centre of the glazed face, slightly above the grille.
	return a.torso.to_global(Vector3(0.025,-0.26,0.54))


static func opening(a: Creature) -> bool:
	return a.memory.pane >= int(_cfg.body.wear.pane_hits) or a.age < a.memory.open_until


static func _count(a: Creature, role: String) -> int:
	var n := 0
	for bug: Dictionary in a.memory.moths.values():
		if bug.role == role:
			n += 1
	return n


static func _select(a: Creature, role: String, target: Vector3, reach: float = INF, wand := false) -> String:
	var best := ""
	for bug: Dictionary in a.memory.moths.values():
		if bug.role!=role or a.age<bug.stun or bug.body.severed or bug.body.alive_count<=0:
			continue
		if bug.id in [a.memory.diver,a.memory.sipper,a.memory.biter]:
			continue
		if wand and bug.id==a.memory.chaser:
			continue
		var at: Vector3 = bug.body.global_position
		var distance := target.distance_to(at)
		if distance>reach:
			continue
		if role=="hunter" and not a.director.projectiles._ray(at,target).is_empty():
			continue
		reach = distance
		best = bug.id
	return best


static func _stop(a: Creature) -> void:
	var m := a.memory
	if m.move=="lantern_flare":
		m.open_until = 0.0
	if m.move=="moth_dive":
		m.diver = ""
	m.move = ""
	a.telegraph = 0.0
	a.next_attack = maxf(a.next_attack,a.age+0.7)


static func _flit(a: Creature, bug: Dictionary, role: String) -> void:
	var m := a.memory
	if m.biter==bug.id:
		m.biter = ""
	if m.sipper==bug.id:
		m.sipper = ""
	if m.diver==bug.id:
		m.diver = ""
		if m.move=="moth_dive":
			_stop(a)
	bug.role = role
	bug.start = a.age
	bug.from = bug.body.global_position


static func _send_off(a: Creature, role: String) -> void:
	var pick: Dictionary = {}
	for bug: Dictionary in a.memory.moths.values():
		if bug.role==role:
			pick = bug
			break
	if pick.is_empty():
		return
	_flit(a,pick,"fled")
	var side := -1.0 if int(pick.index)%2==0 else 1.0
	pick.waypoint = Vector3(7.9-1.5*int(pick.index%4),4.25+sin(pick.index),7.3*side)


static func _douse(a: Creature, half: bool, at: Vector3) -> void:
	var m := a.memory
	if a.age<m.guard_until:
		return
	if not low(a):
		a.director.flash(at,WATER,0.7)   # (a full flame boils it off before it reaches the wick)
		a.director.cue(a,"hit")
		return
	if is_finite(a.next_attack) and Acts.act(a) in [Acts.GLASS,Acts.CANDLES]:
		a.director.flash(at,WATER,0.5)   # (the panes are still in the way; or it is the candles that keep her alight)
		return
	if is_finite(a.next_attack) and Acts.clings(a,at):
		return
	if half and not m.half:
		m.half = true
		a.director.flash(at,WATER,0.53)
		return
	m.half = false
	m.stage += 1
	m.gutter_until = -INF
	Life.of(a).slump_until = -INF
	m.last_douse = a.age
	m.wear = 0.0
	m.guard_until = a.age+float(_cfg.animations.doused.keys_s[2])
	m.rekindle_at = a.age+float(_cfg.boss.enrage.ember_rekindle_s)
	m.kindling = 0
	m.biter = ""
	m.sipper = ""
	m.open_until = 0.0
	_stop(a)
	a.director.flash(aim(a),WATER,1.15)
	if m.stage>=m.goal:
		a.director.defeat(a)
		return
	_send_off(a,"bearer")
	_send_off(a,"hunter")
	a.next_attack = m.guard_until+0.30
	Acts.doused(a)
	if m.stage==2:
		m.burn_until = 0.0
		m.ready.moth_dive = m.guard_until


static func _feed(a: Creature) -> void:
	var m := a.memory
	m.half = false
	m.stage = maxi(0,int(m.stage)-1)
	m.kindling = 0
	m.fed_until = a.age+1.6
	m.rekindle_at = a.age+float(_cfg.boss.enrage.ember_rekindle_s)
	m.fell = false
	a.director.flash(aim(a),HONEY,1.08)


static func _flee(a: Creature, duration: float) -> void:
	var m := a.memory
	m.quiet_until = a.age+duration
	m.biter = ""
	m.sipper = ""
	if m.move=="moth_dive":
		_stop(a)
	m.diver = ""


static func release(a: Creature, school: String, form: String, at: Vector3, payload: String) -> void:
	var m := a.memory
	var spells := [school,payload]
	if m.sipper!="" and m.sips>0 and m.charged!=null and a.director.last_cast==m.charged.ev:
		_kill(a,m.moths[m.sipper])
	if "shadow" in spells and form=="imbue":
		m.shadow_until = a.age+4.0
		m.biter = ""
		m.sipper = ""
	if "light" in spells or "illusion" in spells:
		m.lure = Vector3(clampf(at.x,-10,10),clampf(at.y,1,6),clampf(at.z,-8,8))
		m.lure_until = a.age+4.0
		_flee(a,4.0)
	if "psychic" in spells and form in ["burst","nova","imbue"]:
		_flee(a,3.0)
	if "air" in spells and form in ["burst","nova"]:
		_flee(a,2.0)
	if "water" in spells and form in ["burst","nova"] and a.age<m.burn_until:
		if a.director.player().distance_to(m.scorch)<3.0:
			m.burn_until = 0.0


static func _kill(a: Creature, bug: Dictionary) -> void:
	if bug.role=="dead":
		return
	_flit(a,bug,"dead")
	if not bug.body.severed and bug.body.alive_count>0:
		bug.body.gravity_scale = 1.0
		bug.body.apply_central_impulse(Vector3.DOWN*bug.body.mass)
		bug.body.angular_velocity = Vector3(1.57,0.92,2.21)
		a.director.flash(bug.body.global_position,GOLD,0.23)


static func _wing_hit(a: Creature, bug: Dictionary, elements: Array, power: float) -> void:
	if bug.role=="dead":
		return
	bug.hit = a.age
	var body: VoxelPart = bug.body
	if body.severed or body.alive_count<=0:
		_kill(a,bug)
		return
	if "water" in elements or "psychic" in elements or "life" in elements:
		bug.stun = a.age+(3.0 if "life" in elements else 2.0)
		body.gravity_scale = 1.0
		_flit(a,bug,bug.role)
		return
	var heavy := power*float(CreatureDirector._balance.spell_impulse)>=float(_cfg.body.lift.heavy_hit_J)
	bug.torn += 1
	if heavy or bug.torn>=2 or "arcane" in elements or "blades" in elements or "fire" in elements or "ice" in elements:
		_kill(a,bug)
	elif bug.role!="bearer" and ("earth" in elements or "air" in elements or power>=1.0):
		_kill(a,bug)
	else:
		bug.stun = a.age+0.32
		_flit(a,bug,bug.role)


static func _once(a: Creature, form: String) -> bool:
	var m := a.memory
	var serial := a.last_spell_id
	if serial<=0:
		return true
	if m.resolved.has(serial):
		return false
	if form=="beam":
		var row: Dictionary = m.beam_hits.get(serial,{"since":a.age,"last":a.age})
		var interval := float(a.director.projectiles._cfg.pulse_s)
		if a.age-float(row.last)>interval*1.45:
			row.since = a.age
		row.last = a.age
		m.beam_hits[serial] = row
		if m.beam_hits.size()>12:
			m.beam_hits.erase(m.beam_hits.keys()[0])
		if a.age-float(row.since)+0.0001<float(_cfg.body.flame.douse_beam_s):
			return false
		m.beam_hits.erase(serial)
	m.resolved.append(serial)
	if m.resolved.size()>32:
		m.resolved.pop_front()
	return true


## The exact player release that struck brass. A hunter, a spell fragment
## or a free secondary pulse cannot drag the lamp by proxy.
static func _metal_bolt(a: Creature) -> bool:
	var ev: CastEvent = a.director.projectiles.event_for(a.last_spell_id)
	if ev==null or ev.caster!=a.director.wizard or ev.spec==null or ev.mana_before<=ev.mana_after:
		return false
	var s := ev.spec
	return s.subject=="metal" and s.form=="bolt" and s.payload=="" and s.copies==1 \
		and not s.backfire and s.quality==RecognitionResult.Quality.CLEAN


## The hunter's body can be entirely chipped away. Its last scales fall
## straight down to the real mosaic, never through a desk, wall or roof.
static func _bones(a: Creature, id: String, at: Vector3) -> void:
	var m := a.memory
	if not m.shade.is_empty() and a.age<m.shade.until:
		return
	var ev: CastEvent = a.director.projectiles.event_for(a.last_spell_id)
	if ev==null or ev.caster!=a.director.wizard or ev.mana_before<=ev.mana_after:
		return
	var ground: Dictionary = a.director.projectiles._ray(at+UP*0.04,at.slide(UP)-UP*1.0)
	if ground.is_empty() or not _floor(a.director,ground.collider) or ground.normal.y<0.8:
		return
	var p: Vector3 = ground.position
	m.chaser = ""
	m.shade = {"id":id,"source":a.last_spell_id,"serial":0,"base":p,"point":p+UP*0.14,
		"until":a.age+SHADE_S,"start":a.age,"bump":-1.0}
	a.director.flash(p+UP*0.09,Art.MINT,0.34)


static func _floor(d, body: Object) -> bool:
	return is_instance_valid(body) and (body==d.yard.floor_body or body.get_meta("tag","")=="floor")


## Only an actual clean, single player shot into the marked patch counts.
## A missed shot cannot be reclaimed later by an echo or a secondary hit.
static func on_floor(d, body: Object, p: Vector3, serial: int) -> void:
	if not _floor(d,body):
		return
	for a: Creature in d.active:
		if a.alive and a.memory.has("mother"):
			_awaken(a,p,serial)
			return


static func _awaken(a: Creature, p: Vector3, serial: int) -> void:
	var m := a.memory
	var g: Dictionary = m.shade
	if g.is_empty() or serial<=g.source or g.serial!=0 or a.age>=g.until or a.age<m.quiet_until or p.distance_to(g.base)>BONES_M:
		return
	var ev: CastEvent = a.director.projectiles.event_for(serial)
	if ev==null or ev.caster!=a.director.wizard or ev.spec==null or ev.mana_before<=ev.mana_after:
		return
	var s := ev.spec
	if s.subject!="necromancy" or s.form!="bolt" or s.payload!="" or s.copies!=1 or s.backfire \
			or s.quality!=RecognitionResult.Quality.CLEAN or Grammar.extras(s).get("echo",false):
		return
	var contact := p+UP*0.07
	if not a.director.projectiles._ray(contact,g.point).is_empty():
		return
	var hunter := _select(a,"hunter",g.point)
	if hunter=="":
		return
	m.chaser = hunter
	g.serial = serial
	g.start = a.age
	g.until = a.age+SHADE_S
	a.director.flash(g.point,Art.MINT,0.49)


## The ghost flutters above its bones. The real rigid body pursues it.
## Never steal a committed dive, a bearer, or a second hunter on death.
static func _shade(a: Creature) -> void:
	var m := a.memory
	var g: Dictionary = m.shade
	if g.is_empty():
		return
	if a.age>=g.until:
		g.clear()
		m.chaser = ""
		return
	if m.chaser=="":
		return
	var bug: Dictionary = m.moths[m.chaser]
	var body: VoxelPart = bug.body
	var time := a.age-float(g.start)
	var rise := smoothstep(0.0,0.82,time)
	var offset := Vector3(0.82*sin(time*2.6),1.7+0.42*sin(time*4.2),0.57*sin(time*5.2))
	var next: Vector3 = g.base+UP*0.14+offset*rise
	if bug.role!="hunter" or body.severed or body.alive_count<=0 or m.diver==bug.id \
			or a.age<bug.stun or a.age<m.quiet_until \
			or not a.director.projectiles._ray(g.point,next).is_empty() \
			or not a.director.projectiles._ray(body.global_position,next).is_empty():
		g.clear()
		m.chaser = ""
		return
	g.point = next
	if time>0.65 and a.age>=g.bump and body.global_position.distance_to(next)<0.53:
		g.bump = a.age+1.4
		var away := (body.global_position-next).slide(UP).normalized()
		body.apply_central_impulse((UP*2.1+away*1.8)*body.mass)
		a.director.flash(next,Art.MINT,0.22)


static func hit(a: Creature, school: String, form: String, power: float, at: Vector3, payload: String) -> void:
	var m := a.memory
	if not _once(a,form):
		return
	var spells := [school,payload]
	if m.moths.has(a.last_part):
		var bug: Dictionary = m.moths[a.last_part]
		var hunter: bool = bug.role=="hunter"
		if bug.role=="dead" and school=="necromancy" and m.shade.get("id","")==bug.id:
			_awaken(a,at,a.last_spell_id)
		_wing_hit(a,bug,spells,power)
		if hunter and bug.role=="dead":
			_bones(a,bug.id,at)
		return
	if a.last_part not in FRAME:
		return
	m.last_contact = a.age
	m.bruise = school
	m.bruise_until = a.age+0.54
	if "shadow" in spells:
		m.dim_until = a.age+3.0
		if m.move=="lantern_flare":
			_stop(a)
	if "psychic" in spells:
		_flee(a,3.0)
	if "time" in spells:
		m.rekindle_stop = a.age+5.0
		for bug: Dictionary in m.moths.values():
			if bug.role=="return":
				_flit(a,bug,"fled")
		m.rekindle_at = maxf(a.age+5.0,m.rekindle_at)
	if "nature" in spells and (m.stage==2 or m.grounded):
		m.vines_until = a.age+4.0
	if "blades" in spells or "arcane" in spells:
		var closest := _select(a,"bearer",at)
		if closest!="":
			_flit(a,m.moths[closest],"hunter")
			a.director.flash(m.moths[closest].from,GOLD,0.35)
	if "gravity" in spells or "lightning" in spells:
		m.low_until = a.age+(3.0 if "gravity" in spells else 1.0)
	if "lightning" in spells:
		for bug: Dictionary in m.moths.values():
			if bug.role=="bearer":
				bug.stun = a.age+1.0
	if a.age<m.guard_until:
		return
	var metal := school=="metal" and form=="bolt" and payload=="" and _metal_bolt(a)
	if metal and a.age>=m.magnet_until and not m.fell and not m.grounded and a.age>=m.vines_until:
		m.magnet_until = a.age+MAGNET_SECONDS
	var pane := a.last_part in ["lantern","filigree"]
	var grate: bool = m.stage==2 and (a.torso.to_local(at).y < -1.34 or (form in ["burst","nova"] and a.director.player().distance_to(a.pos())<=2.6))
	var exposed: bool = (pane and opening(a)) or grate
	if exposed and "water" in spells:
		_douse(a,grate and m.fell,at)
		return
	if exposed and "fire" in spells and Acts.act(a) < Acts.CANDLES:
		_feed(a)
		return
	if exposed and "air" in spells:
		if m.move=="lantern_flare":
			_stop(a)
		m.dim_until = a.age+1.5
	if pane and m.pane<int(_cfg.body.wear.pane_hits) and not low(a):
		a.director.flash(at,GOLD,0.35)   # (hot glass gives; it only cracks while it cools)
		return
	if pane and m.pane<int(_cfg.body.wear.pane_hits):
		if "earth" in spells or "sound" in spells or "ice" in spells or ("water" in spells and m.stage==0):
			m.pane += 1
			if "ice" in spells:
				m.frost_until = a.age+4.0
				if m.move=="lantern_flare":
					_stop(a)
			a.director.flash(at,WATER if m.pane==1 else GOLD,0.64)
			Acts.cracked(a)
			return
	elif exposed and ("earth" in spells or "ice" in spells):
		_douse(a,true,at)
		return
	# Independently of the minimum quest material retained by Creature,
	# ordinary blows wear down the frame. One quarter costs one stage.
	var dent := METAL_DENT if metal else 1.0
	m.wear += dent*float(a.last_cells.size())/maxf(1.0,float(a._whole_cells))
	if m.wear>=float(_cfg.body.wear.frame_step_lost):
		_douse(a,false,at)


static func _tell(a: Creature, id: String) -> float:
	var m := a.memory
	var phase: String = PHASE[mini(m.stage,2)]
	return float(_cfg.ai.matrix[m.tier][phase].get(id,_cfg.attacks[id].telegraph_s))


static func _lane(a: Creature) -> bool:
	var challenge = a.director.challenge
	return challenge!=null and challenge.phase in ["tell","fire"]


static func _can(a: Creature, id: String) -> bool:
	return a.age>=float(a.memory.ready.get(id,0.0))


static func _warn(a: Creature, id: String) -> void:
	var m := a.memory
	m.move = id
	m.wind = _tell(a,id)
	m.warn_at = a.age
	m.target = a.director.player()
	if id=="lantern_flare":
		m.open_until = a.age+float(m.wind)+float(_cfg.attacks.lantern_flare.recover_s)
	elif id=="wing_gale" and m.hard:
		# The gold scales show the entire footprint from the first beat.
		# Face and hover can keep animating independently of this aim.
		var axis: Vector3 = (m.target-a.pos()).slide(UP)
		m.gale_from = a.pos().slide(UP)+UP*m.target.y
		m.gale_axis = axis.normalized() if axis.length_squared()>0.0001 else Vector3.BACK
		m.gale_half = deg_to_rad(35.0)
		m.gale_radius = float(_cfg.attacks.wing_gale.hit.radius_m)
	elif id=="ember_rain":
		m.scorch = a.pos().slide(UP)+UP*0.055
	elif id=="moth_dive":
		m.moths[m.diver].waypoint = m.moths[m.diver].body.global_position
	a.director.warn(a,m.wind)


static func _choose(a: Creature) -> void:
	var d = a.director
	var m := a.memory
	if m.move!="" or m.diver!="" or a.age<a.next_attack or a.age<m.guard_until or _lane(a):
		return
	var reach: float = (a.pos()-d.player()).slide(UP).length()
	if m.stage>=1 and reach<=2.5 and _can(a,"ember_rain"):
		_warn(a,"ember_rain")
	elif m.stage<2 and a.age>=m.dim_until and a.age>=m.frost_until and reach<=13.0 and _can(a,"lantern_flare"):
		_warn(a,"lantern_flare")
	elif m.stage<2 and a.age>=m.vines_until and reach<=6.0 and _can(a,"wing_gale") and _count(a,"bearer")>=2:
		_warn(a,"wing_gale")
	elif m.stage==2 and _can(a,"moth_dive") and m.biter=="" and m.sipper=="" and a.age>=m.quiet_until:
		m.diver = _select(a,"hunter",d.player(),6.0)
		if m.diver!="":
			_warn(a,"moth_dive")


static func in_gale(a: Creature, here: Vector3) -> bool:
	var m := a.memory
	var offset: Vector3 = (here-m.gale_from).slide(UP)
	return offset.length()<=m.gale_radius and (offset.is_zero_approx() or offset.normalized().dot(m.gale_axis)>=cos(m.gale_half)) \
		and a.director.projectiles._ray(m.gale_from,here).is_empty()


static func fire(a: Creature) -> void:
	var m := a.memory
	var d = a.director
	var id: String = m.move
	if id=="":
		return
	var spec: Dictionary = _cfg.attacks[id]
	m.move = ""
	m.ready[id] = a.age+float(spec.cooldown_s)
	a.next_attack = a.age+float(spec.recover_s)+0.46+(float(Acts.cfg().dive_rest_s) if Acts.act(a) == Acts.CANDLES and not m.hard else 0.0)
	match id:
		"lantern_flare":
			m.open_until = a.age+float(spec.recover_s)
			var start := a.torso.to_global(Vector3(0.0,-0.26,1.32))
			d.shoot_from(a,start,"fire",m.target,1.0)
			a.torso.apply_central_impulse((start-m.target).normalized()*float(spec.push.J_Ns))
			d.flash(start,GOLD,0.73)
		"wing_gale":
			m.gale_until = a.age+float(spec.active_s)
			m.burn_until = 0.0
			var here: Vector3 = d.player()
			var dir := (here-a.pos()).slide(UP)
			if m.hard:
				if in_gale(a,here) and d.strike_at(m.gale_from,"air",0.5 if d.warded() else 1.0):
					d.disrupt("tremor",float(spec.active_s),0.02)
			elif dir.length()<=float(spec.hit.radius_m) and dir.normalized().dot(a.torso.global_basis.z)>0.45 and d.projectiles._ray(aim(a),here).is_empty():
				d.strike(a,"air",0.66 if d.warded() else 1.0)
				if not d.warded():
					d.disrupt("tremor",0.3,0.02)
			a.torso.apply_central_impulse(UP*a.torso.mass*1.24)
		"ember_rain":
			m.burn_until = a.age+float(spec.burn_floor_s)
			m.next_burn = a.age
		"moth_dive":
			if m.diver=="":
				return
			var bug: Dictionary = m.moths[m.diver]
			var point: Vector3 = bug.body.global_position
			bug.waypoint = point+point.direction_to(m.target)*float(spec.range_m[1])
			bug.last = point
			m.dive_until = a.age+float(spec.active_s)
		"lantern_fall":
			m.fell = true
			m.drop_at = a.age
			m.drop_hit = false
			a.torso.gravity_scale = 1.0


static func _hazards(a: Creature) -> void:
	var m := a.memory
	var d = a.director
	var p: Vector3 = d.player()
	if a.age<m.burn_until and a.age>=m.next_burn:
		m.next_burn = a.age+0.70
		if p.distance_to(m.scorch+UP)<2.5 and not d.warded() and d.projectiles._ray(m.scorch,p).is_empty():
			d.strike_at(m.scorch,"fire",0.32)
	if m.fell and not m.drop_hit and (a.pos().y<=2.52 or a.age-m.drop_at>=0.6):
		m.drop_hit = true
		d.flash(a.pos().slide(UP)+UP*0.13,GOLD,1.16)
		if (p-a.pos()).slide(UP).length()<=1.0:
			d.strike(a,"earth",0.75 if d.warded() else 1.6)
	if m.diver=="" or m.move=="moth_dive":
		return
	var bug: Dictionary = m.moths[m.diver]
	var now: Vector3 = bug.body.global_position
	var origin: Vector3 = bug.last
	var near := now if origin.is_equal_approx(now) else Geometry3D.get_closest_point_to_segment(p,origin,now)
	if near.distance_to(p)<0.66 and d.projectiles._ray(origin,p).is_empty():
		d.strike_at(origin,"fire",0.28 if d.warded() else 0.96)
		_kill(a,bug)
	elif a.age>=m.dive_until or not d.projectiles._ray(origin,now).is_empty():
		# A sidestep or a wall makes the committed dive miss.
		bug.stun = a.age+float(_cfg.attacks.moth_dive.recover_s)
		m.diver = ""
	bug.last = now


static func _climb(a: Creature) -> void:
	var m := a.memory
	var n := _count(a,"bearer")
	var limit := int(_cfg.body.lift.grounded_below)
	m.grounded = n<limit
	if m.stage==2:
		if n==0 and not m.fell and m.move=="" and not _lane(a):
			_warn(a,"lantern_fall")
		return
	if _count(a,"climb")>0 or n>=4-int(m.stage) or a.age<m.guard_until:
		return
	var id := _select(a,"hunter",a.pos())
	if id=="":
		return
	var free := [0,1,2,3]
	for row: Dictionary in m.moths.values():
		if row.role=="bearer":
			free.erase(row.socket)
	if free.is_empty():
		return
	var bug: Dictionary = m.moths[id]
	bug.socket = free.front()
	_flit(a,bug,"climb")
	bug.until = a.age+float(_cfg.body.lift.climb_s)


static func _tip(a: Creature) -> Vector3:
	var d = a.director
	return d.hand()+d.aim()*0.23


static func _feast(a: Creature, dt: float) -> void:
	var m := a.memory
	var d = a.director
	var line: Stroke = d.yard.caster.stroke
	var paused: bool = line==null or line.times.is_empty() or d.yard.caster.stroke_time()-line.times[-1]>=Tuning.f("casting.comma_pause_s")
	var concealed: bool = a.age<m.shadow_until or a.age<m.quiet_until or d.warded() or a.age<m.guard_until
	if is_instance_valid(m.get("fifth")) and concealed:
		m.fifth.stagger = maxf(m.fifth.stagger,0.08)
	if m.stroke!=line or not d.drawing() or paused or concealed:
		m.stroke = line
		m.drawing_time = 0.0
		m.biter = ""
		return
	m.drawing_time += dt
	var cue := float(_cfg.ai.difficulty[m.tier].feast_commit_s)
	if m.drawing_time<cue or a.age<m.next_dart:
		return
	var tip := _tip(a)
	var spec: Dictionary = _cfg.attacks.line_feast
	if m.biter=="":
		m.biter = _select(a,"hunter",tip,float(spec.range_m[1]),true)
		if m.biter=="" or m.biter==m.diver:
			m.biter = ""
			return
		var chosen: Dictionary = m.moths[m.biter]
		chosen.start = a.age
		chosen.from = chosen.body.global_position
		chosen.hover = 0.0
		var distance := tip.distance_to(chosen.from)
		chosen.travel = maxf(0.04,distance/float(spec.dart_mps))
		m.bite_at = a.age+maxf(_tell(a,"line_feast"),float(chosen.travel)+float(spec.hover_min_s))
		d.flash(chosen.from,GOLD,0.27)
	var bug: Dictionary = m.moths[m.biter]
	var point: Vector3 = bug.body.global_position
	if point.distance_to(tip)>0.65 or not d.projectiles._ray(point,tip).is_empty():
		bug.hover = 0.0
		return
	bug.hover += dt
	if a.age<m.bite_at or float(bug.hover)<float(spec.hover_min_s):
		return
	d.flash(tip,HONEY,0.45)
	d.cancel()
	d.note("Moths ate the line. Cast a quick Water spell.")
	m.biter = ""
	m.next_dart = a.age+float(spec.cooldown_s)
	m.drawing_time = 0.0


static func _sip(a: Creature, _dt: float) -> void:
	var m := a.memory
	var d = a.director
	var orb: ChargedSpell = d.caster.charge
	if m.charged!=orb:
		m.charged = orb
		m.sipper = ""
		m.sips = 0
	if orb==null or d.drawing() or d.warded() or a.age<m.quiet_until or a.age<m.shadow_until or a.age<m.guard_until or (m.hard and _lane(a)):
		m.sipper = ""
		return
	var spec: Dictionary = _cfg.attacks.orb_sip
	var tip := _tip(a)
	if m.sipper=="":
		m.sipper = _select(a,"hunter",tip,float(spec.range_m[1]),true)
		if m.sipper=="" or m.sipper==m.diver:
			m.sipper = ""
			return
		m.sip_at = a.age+_tell(a,"orb_sip")+float(spec.sip_step_s)
	var bug: Dictionary = m.moths[m.sipper]
	var pos: Vector3 = bug.body.global_position
	if a.age<m.sip_at or m.sips>=3 or pos.distance_to(tip)>0.67 or not d.projectiles._ray(pos,tip).is_empty():
		return
	# A nibble weakens the waiting orb by one step. It cannot change
	# its school, fire it early, advance its fuse or take the player's aim.
	if orb.ev!=null and orb.ev.spec!=null and orb.ev.spec.power>0.0:
		orb.ev.spec.power *= 0.84
		m.sips += 1
		m.sip_at = a.age+float(spec.sip_step_s)
		d.flash(pos,HONEY,0.27)


static func _fly(body: VoxelPart, dest: Vector3, max_speed: float, acceleration: float, dt: float, response := 11.0) -> void:
	if dt<=0.0:
		return
	var goal := ((dest-body.global_position)*response).limit_length(max_speed)
	var dv := (goal-body.linear_velocity).limit_length(acceleration*dt)
	body.apply_central_impulse(dv*body.mass)


## Only steer horizontal flight. Losing the line breaks this pull for good.
## Knockdown, grip and planted attack tells keep priority. Their time
## is spent, never banked, and the player can still provoke a close attack.
static func _magnet(a: Creature) -> Vector3:
	var m := a.memory
	if a.age>=m.magnet_until:
		return Vector3.ZERO
	var target: Vector3 = a.director.player()
	var offset := (target-a.pos()).slide(UP)
	if m.fell or m.grounded or a.age<m.guard_until or a.age<m.vines_until or offset.length()<=2.75 \
			or not a.director.projectiles._ray(aim(a),target).is_empty():
		m.magnet_until = a.age
		return Vector3.ZERO
	if m.move in ["wing_gale","ember_rain","lantern_fall"] or (a.rx!=null and (a.rx.lying() or a.rx.gripped())):
		return Vector3.ZERO
	return offset.normalized()


static func _carrier(a: Creature, dt: float) -> void:
	var m := a.memory
	var lamp := a.torso
	var axis := _magnet(a)
	m.magnet_axis = axis
	if a.rx!=null and a.rx.busy():
		if axis.is_zero_approx() or dt<=0.0:
			return
		# A staggering carrier cannot fly under its own power. The magnet
		# still pulls on the brass. Brake the initial outward recoil with
		# a bounded external force along the line, leaving lift and spin alone.
		var dv := clampf(MAGNET_MPS-lamp.linear_velocity.dot(axis),0.0,CARRIER_ACCEL*dt)
		lamp.apply_central_impulse(axis*dv*lamp.mass)
		return
	a.face(a.director.player(),dt)
	if m.fell:
		lamp.gravity_scale = 1.0
		return
	lamp.gravity_scale = 0.0
	var at: Vector3 = a.director.player()
	var lateral := (a.pos()-at).slide(UP).normalized()
	var point := at+lateral*9.0
	point.x = clampf(point.x,-8.7,8.7)
	point.z = clampf(point.z,-6.7,6.7)
	if m.move!="" or a.age<m.guard_until or a.age<m.vines_until or a.age<float(m.hang_until):
		point = a.pos()
	var drift := sin(a.age*1.47)*0.23
	var target_y := float(_cfg.body.lift.height_m[int(m.stage)])
	if a.age<m.low_until:
		target_y -= 0.8
	if m.grounded:
		target_y = 1.80
	point.y = target_y+0.12*sin(2.4*a.age)
	if a.age>=m.vines_until:
		point += lateral.cross(UP)*drift
	var round_it := Acts.path(a,dt)
	if round_it.is_finite():
		_fly(lamp,round_it+UP*point.y,7.5,16.0,dt,4.0)
		return
	var speed := float(_cfg.locomotion.grounded_drag.speed_mps if m.grounded else _cfg.locomotion.carried.speed_mps)
	if not axis.is_zero_approx():
		# _fly converts offset to speed and applies one acceleration-limited
		# impulse. Preserve lift, body mass, recoil, collisions and silk tension.
		var goal := lamp.global_position+axis*(MAGNET_MPS/CARRIER_GAIN)
		point.x = goal.x
		point.z = goal.z
	_fly(lamp,point,speed,CARRIER_ACCEL,dt,CARRIER_GAIN)


static func _socket(a: Creature, slot: int) -> Vector3:
	var t := slot*TAU/4.0+0.26*sin(1.72*a.age)
	return a.torso.to_global(Vector3(1.36*cos(t)+0.35,3.10+0.17*sin(a.age*5+t),1.19*sin(t)-0.2))


static func _patrol(a: Creature, bug: Dictionary) -> Vector3:
	var m := a.memory
	var t := a.age+float(bug.index)*0.86
	var sign_x := float(bug.get("flank", 1.0 if int(bug.index)%2==0 else -1.0))
	var p: Vector3 = a.director.player()
	var dir := (a.pos()-p).slide(UP).normalized()
	var spread := dir.cross(UP)*sign_x
	var q := p+spread*(2.32+0.62*cos(t)) + dir*(2.35+0.72*sin(t*0.81))
	if int(bug.index)%4>=2:
		q += spread*0.57+dir*0.93+UP*0.85
	q.y += 0.87+sin(2.0*t)*0.58
	if a.age<m.lure_until:
		q = m.lure+Vector3(cos(t),0.26*sin(t*2.4),sin(t))
	elif a.age<m.quiet_until:
		q += spread*2.23+UP*1.74
	q.x = clampf(q.x,-10.9,10.9)
	q.z = clampf(q.z,-8.9,8.9)
	return q


static func _swarm(a: Creature, dt: float) -> void:
	var m := a.memory
	var t := a.age
	if t>=m.rekindle_at and m.stage>0 and t>=m.rekindle_stop:
		m.rekindle_at = INF
		var pair := 0
		for row: Dictionary in m.moths.values():
			if row.role=="fled":
				_flit(a,row,"return")
				pair += 1
				if pair==2:
					break
	var dir: Vector3 = (a.pos()-a.director.player()).slide(UP).normalized()
	for bug: Dictionary in m.moths.values():
		var part: VoxelPart = bug.body
		if bug.role=="dead":
			continue
		if part.severed or part.alive_count<=0:
			_kill(a,bug)
			continue
		if a.age<bug.stun:
			continue
		part.gravity_scale = 0.0
		var max_speed := float(_cfg.locomotion.hunter_patrol.speed_mps)
		var goal := part.global_position
		var accel := 30.0
		var elapsed := t-float(bug.start)
		var flap := 0.35*sin(23.0*t+float(bug.index)*1.21)
		match bug.role:
			"bearer","climb":
				goal = _socket(a,bug.socket)
				max_speed = 6.8
				if bug.role=="climb":
					var u := clampf(elapsed/float(_cfg.body.lift.climb_s),0.0,1.0)
					goal = (bug.from as Vector3).lerp(goal,u)+Vector3(sin(u*TAU),0,cos(u*TAU))*sin(u*PI)
					if t>=bug.until and part.global_position.distance_to(goal)<0.75:
						_flit(a,bug,"bearer")
				else:
					# A flexible thread pulls only under tension. Apply the
					# opposite impulse to the lamp and the individual bearer.
					var anchor := a.torso.to_global(Vector3(0.38,2.04,-0.20))
					var delta := part.global_position-anchor
					var pull := delta.normalized()*clampf((delta.length()-1.60)*56.0,0.0,48.0)*dt
					a.torso.apply_central_impulse(pull)
					part.apply_central_impulse(-pull)
			"fled":
				goal = bug.waypoint+UP*0.32*cos(t*1.7+float(bug.index))
			"fetch":
				goal = bug.waypoint
				max_speed = 4.2
			"return":
				var vent := a.torso.to_global(UP*1.48)
				var u := clampf(elapsed/4.0,0.0,1.0)
				goal = (bug.from as Vector3).lerp(vent,u)+Vector3(cos(t*4.0),0.3,sin(t*4.0))*sin(u*PI)*0.74
				max_speed = 3.0
				if part.global_position.distance_to(vent)<0.42 and String(m.fetcher)==String(bug.id):
					_flit(a,bug,"hunter")
					Acts.fed(a)
					continue
				if part.global_position.distance_to(vent)<0.42:
					m.kindling += 1
					_kill(a,bug)
					if m.kindling>=2:
						_feed(a)
					continue
			"hunter":
				if m.diver==bug.id:
					goal = bug.waypoint
					max_speed = float(_cfg.attacks.moth_dive.hit.speed_mps)
					accel = 130.0
					flap = 0.64
				elif m.chaser==bug.id:
					goal = m.shade.point
					if a.age<m.shade.bump-1.15:
						accel = 6.0
						flap = 1.21
				elif m.biter==bug.id or m.sipper==bug.id:
					var side := dir.cross(UP)*(0.42 if int(bug.index)%2==0 else -0.42)
					goal = _tip(a)+side+UP*0.28
					if m.biter==bug.id:
						var u := clampf(elapsed/float(bug.travel),0.0,1.0)
						goal += UP*0.64*sin(u*PI)
					max_speed = float(_cfg.attacks.line_feast.dart_mps)
					accel = 89.0
				else:
					goal = _patrol(a,bug)
		# During lift-off, peel outward before approaching the wand.
		# The front of the lantern stays clear for a fast opening shot.
		if t < 1.45 and bug.role == "hunter" and m.diver != bug.id:
			var flank := float(bug.get("flank", 1.0 if int(bug.index)%2==0 else -1.0))
			var peel := a.pos() + dir.cross(UP)*flank*3.4 - dir*2.2 + UP*0.82
			goal = peel.lerp(goal,smoothstep(0.52,1.45,t))
		_fly(part,goal,max_speed,accel,dt,17.0)
		var yaw := atan2(-dir.x,-dir.z)
		var roll := 0.15*sin(4.1*t+float(bug.index))
		var desired := Vector3(flap,yaw,roll)
		var error := desired-part.global_rotation
		error.y = angle_difference(part.global_rotation.y,yaw)
		part.angular_velocity = (error*12.0).limit_length(7.5)


static func tick(a: Creature, dt: float) -> void:
	var m := a.memory
	if m.move!="" and a.telegraph<=0.0:
		_stop(a)
	if m.move=="lantern_flare" and a.telegraph>0.34:
		m.target = a.director.player()
	_climb(a)
	_shade(a)
	_feast(a,dt)
	_sip(a,dt)
	_hazards(a)
	_blaze(a)
	_choose(a)
	_carrier(a,dt)
	_swarm(a,dt)
	if a.age>=m.next_draw and not a.director.yard.headless:
		Art.draw(a)
