extends CreatureBrain
## The Lantern Eater (docs/bestiary/lantern_eater.md, data/creatures/bestiary/lantern_eater.json) on the shared framework: a squat
## brass lantern cage on six wick-legs with a chimney-neck (the new body: art/creatures/source/spirits.py _eater, joints.json), 16 kg,
## soot packed solid inside. Spells are physical first (a medium bolt knocks it down, dv = 2 J / 16; Knockback, HitChips,
## CreatureReact); then its rules:
##   light    its damage depends on light: in its own dark x0.35 and it regrows soot (regrow_cells_per_s, tier), in ordinary light
##            x0.7, exposed x1.5 (x the tier's damage_k): a weighted wear of the cells each hit took; it dies when the weighted loss
##            of the wick heart reaches 60% or of the whole body 55%
##   A1 snuff the legs splay, the neck rears, the cap opens, every flame leans to it (0.8 s): then the dark (Director.disrupt "dark",
##            the tier's snuff_s); a light spell inside ends it and exposes it 4 s; a stagger in the inhale ends it (cooldown halved)
##   A2 gulp  only a HELD charged orb (never a glyph being drawn): the neck draws back into an S at the wand tip (the tier's
##            gulp_telegraph_s), the cap snaps shut over the orb: it is snuffed into the cage (Kit.drop_orb), a 1.5 kg x 5 m/s push on
##            the wand hand; a light or fire orb poisons it (exposed 4 s)
##   A3       soot_breath (tier): the neck arches over him, flakes fall before his face (0.6 s), then a cloud of 1.2 m at his head for
##            3 s: a 6 N s puff, then inside it he loses 10 focus/s; fire or light burn it off, walking 1.2 m clears it
##   A4 drop  cage_drop: in the open it pounces from 2 m onto the spot locked at the tell's start (a dust ring round his feet), the
##            effective-mass blow of 6.5 kg at 5.4 m/s (34.8 N s, a stagger); it lands on its back (1.2 s: the window)
##   AI       lurk -> stalk at 3-6 m (a tripod scuttle; dark_dash in its dark, closing to 1-2.4 m) -> snuff / gulp / breath / drop;
##            exposed it scuttles away 4 s

const Kit := preload("res://scripts/creatures/bestiary/beast_kit_b.gd")
const CHMAP := {"neck_0.x": "neck_0.h", "neck_1.x": "neck_1.h", "neck_2.x": "neck_2.h", "neck_0.y": "", "neck_1.y": "", "neck_2.y": "",
	"flue_door": "flue_door.h",
	"leg_fl.x": "leg_fl.h", "leg_fr.x": "leg_fr.h", "leg_ml.x": "leg_ml.h", "leg_mr.x": "leg_mr.h", "leg_bl.x": "leg_bl.h", "leg_br.x": "leg_br.h",
	"leg_fl.y": "", "leg_fr.y": "", "leg_ml.y": "", "leg_mr.y": "", "leg_bl.y": "", "leg_br.y": ""}
const LEGS := ["leg_fl", "leg_mr", "leg_bl", "leg_fr", "leg_ml", "leg_br"]   # (two tripods: the first three, the last three)
const EATEN := Color("fec6a1")
const FLUE := Color("fccdbf")

var gait := 0.0
var moving := 0.0
var cells_seen := -1
var heart_seen := -1
var spot := Vector3.ZERO
var air_t := 0.0
var landed := false
var cloud := {}                      # {at, until}
var dark_until := -1.0
var master := false
var watched: ChargedSpell


static func wire(a: Creature, difficulty := "trials") -> CreatureBrain:
	var b := Kit.wire(a, load("res://scripts/creatures/bestiary/lantern_eater.gd"), difficulty, CHMAP)
	a.memory.state = "lurk"
	a.memory.wear = 0.0               # (the weighted share of the body lost, the light rule)
	a.memory.heart_wear = 0.0
	a.memory.eaten = 1                # (the lights it holds: one is enough to Snuff)
	a.memory.gulped = []
	if not bool(Kit.tv(a, "soot_breath", false)):
		a.moves.list.erase("soot_breath")
	var mv: Dictionary = a.moves.list
	if mv.has("snuff"):
		mv.snuff.active_s = float(Kit.tv(a, "snuff_s", mv.snuff.active_s))
	if mv.has("cage_drop"):
		mv.cage_drop.hit.J_Ns = Kit.effective_J(Kit.f(a, "attacks.cage_drop.hit.mass_kg", 6.5), Kit.f(a, "attacks.cage_drop.hit.speed_mps", 5.4), Kit.f(a, "attacks.cage_drop.hit.restitution", 0.1))
	a.moves.volume = func(c: Creature, m: Dictionary): return (c.brain as CreatureBrain).call("volume", m)
	a.moves.phase.connect(func(id: String, ph: String): (a.brain as CreatureBrain).call("on_phase", id, ph))
	a.anim.add_layer(func(key: String, _axis: Vector3, _t: float): return (a.brain as CreatureBrain).call("gait_layer", key))
	return b


func _init(owner: Creature, def: Dictionary, difficulty_ := "normal") -> void:
	super(owner, def, difficulty_)
	master = owner.director is CreatureDirector and owner.director.activity=="expert" and owner.director.yard.name=="InkVault"
	speed = Kit.f(owner, "locomotion.scuttle.speed_mps", 2.0)


func in_dark() -> bool:
	return c.age < dark_until


func exposed() -> bool:
	return c.age < float(c.memory.get("exposed_until", -1.0))


## The light rule's damage factor now (x the tier's damage_k).
func light_k() -> float:
	var k := Kit.f(c, "body.wear.dmg_lit", 0.7)
	if exposed():
		k = Kit.f(c, "body.wear.dmg_exposed", 1.5)
	elif in_dark():
		k = Kit.f(c, "body.wear.dmg_dark", 0.35)
	return k * float(Kit.tv(c, "damage_k", 1.0))


## The tripod gait and the neck's idle S as drawn layers (the keyed tracks add on top of them).
func gait_layer(key: String) -> float:
	if key.begins_with("leg_"):
		var group := 0.0 if LEGS.find(key) < 3 else PI
		return -0.35 * moving * maxf(0.0, sin(gait + group))
	match key:
		"neck_0":
			return 0.3 + 0.08 * sin(clock * 1.3)
		"neck_1":
			return 0.3 - 0.06 * sin(clock * 1.3 + 0.4)
		"neck_2":
			return 0.2 + 0.05 * sin(clock * 1.3 + 0.8)
	return 0.0


# ------------------------------------------------------------------------------------------------ the trial's spells

func cast(_a: Creature, school: String, _form: String, _power: float, aim: Vector3, payload: String) -> void:
	# (a light spell inside its dark ends it at once and exposes it)
	if "light" in [school, payload] and in_dark() and aim.distance_to(c.pos()) <= Kit.reach(c, "snuff", 7.0):
		_expose(Kit.f(c, "schools_rules.exposed_s", 4.0))
		_end_dark()
	if ("fire" in [school, payload] or "light" in [school, payload] or (master and "air" in [school,payload])) and not cloud.is_empty():
		if master:
			c.director.flash(cloud.at,FLUE,0.48)
			if not in_dark():
				c.director.disrupt("dark",0.0)
		cloud = {}   # (fire or light burns the soot cloud off)


func hit(_a: Creature, school: String, _form: String, _power: float, _at: Vector3, _dir: Vector3, payload: String) -> void:
	if not c.alive:
		return
	var pair := [school, payload]
	if "light" in pair:
		_expose(4.0)
		_end_dark()
	elif "fire" in pair:
		_expose(2.0)
	elif "lightning" in pair:
		_expose(1.5)
	if "water" in pair:
		c.memory.wet_until = c.age + 6.0
	if master and c.moves.cur.get("id","")=="snuff" and c.moves.cur.phase=="tell" and ("water" in pair or "light" in pair):
		c.moves.interrupt("wick")
	if "shadow" in pair:
		c.memory.wear = maxf(0.0, float(c.memory.wear) - 0.03)   # (shadow feeds it: it heals its soot)
	if "telekinesis" in pair and c.last_part in ["cap", "flue_door", "neck_2"]:
		c.memory.no_gulp = true
		if master:
			# A live move still needs its recovery data. Disable the
			# decision and cancel only the current windup.
			if c.moves.cur.get("id","")=="orb_gulp":
				c.moves.interrupt("cap")
		else:
			c.moves.list.erase("orb_gulp")
	_take()
	_wear()


func _expose(s: float) -> void:
	c.memory.exposed_until = maxf(float(c.memory.get("exposed_until", -1.0)), c.age + s)
	Kit.cue(c, "exposed")


func _end_dark() -> void:
	if not in_dark():
		return
	dark_until = -1.0
	var d = Kit.director_of(c)
	if d != null:
		d.disrupt("dark", 0.0)
	if c.moves.busy() and String(c.moves.cur.id) == "snuff":
		c.moves.interrupt("light")


## The cells each hit took, weighted by the light now (the wear rule's damage, not the voxels: those always go).
func _take() -> void:
	var n := int(c.visual.cell_count()) if c.visual != null else 0
	var h := int(c._remaining.get("heart", 0))
	if cells_seen >= 0 and n < cells_seen:
		var total := maxf(1.0, float(_stock_total()))
		c.memory.wear = float(c.memory.wear) + float(cells_seen - n) / total * light_k()
	if heart_seen >= 0 and h < heart_seen:
		c.memory.heart_wear = float(c.memory.heart_wear) + float(heart_seen - h) / maxf(1.0, float(c._stock.get("heart", 1))) * light_k()
	cells_seen = n
	heart_seen = h


func _stock_total() -> int:
	var t := 0
	for k: String in c._stock:
		t += int(c._stock[k])
	return t


func _wear() -> void:
	if not c.alive:
		return
	if float(c.memory.heart_wear) >= Kit.f(c, "body.wear.heart_lost_dead", 0.6) or float(c.memory.wear) >= Kit.f(c, "body.wear.cells_lost_dead", 0.55):
		_die("light" if exposed() else "worn")


func _die(why: String) -> void:
	if not c.alive:
		return
	c.memory.died = why
	_end_dark()
	Kit.cue(c, "death_" + why)
	if why == "light":
		for i in 8:
			Kit.mote(c, c.part_target("heart"), EATEN, 0.05, Vector3(cos(i * 0.8), 1.2, sin(i * 0.8)) * 1.5, 0.8)
	var d = Kit.director_of(c)
	if d != null and d.active.has(c):
		d.defeat(c)
	else:
		c.collapse()
		c.alive = false


# ------------------------------------------------------------------------------------------------ the brain

func tick(dt: float) -> void:
	clock += dt
	since += dt
	if not c.alive:
		go("dead")
		return
	_take()
	_regrow(dt)
	_wear()
	if not c.alive:
		return
	_cloud(dt)
	_look()
	var w := Kit.wiz(c)
	target = w if w != null and w.alive else null
	var rx := c.rx
	moving = move_toward(moving, 0.0, dt * 3.0)
	if rx != null and rx.lying():
		go("down")
		c.memory.state = "on_its_back"
		return
	if rx != null and rx.busy():
		go("hurt")
		return
	if c.moves.busy():
		go("attack")
		_in_move(dt)
		return
	if target == null or target.torso.global_position.distance_to(c.pos()) > 14.0:
		go("idle")
		c.memory.state = "lurk"
		return
	var tpos := target.torso.global_position
	var dist := Vector2(tpos.x - c.pos().x, tpos.z - c.pos().z).length()
	if exposed():
		go("approach")
		c.memory.state = "exposed"
		var away := c.pos() - tpos
		away.y = 0.0
		_scuttle(c.pos() + away.normalized() * 2.0, Kit.f(c, "schools_rules.exposed_flee_mps", 1.0), dt)
		return
	var id := _pick(dist)
	if id != "" and c.moves.start(id, target):
		_begin(id)
		go("attack")
		return
	# stalk at 3-6 m; in its own dark it closes to 1-2.4 m
	go("approach")
	c.memory.state = "hunt" if in_dark() else "stalk"
	var want := 1.8 if in_dark() else 4.5
	var sp := Kit.f(c, "locomotion.dark_dash.speed_mps", 3.5) if in_dark() else speed
	if c.age < float(c.memory.get("wet_until", -1.0)):
		sp *= 0.6
	var to := Vector3(c.pos().x - tpos.x, 0.0, c.pos().z - tpos.z).normalized()
	var side := Vector3(-to.z, 0.0, to.x) * 0.6 * sin(clock * 0.4)
	_scuttle(Vector3(tpos.x, 0.0, tpos.z) + (to + side).normalized() * want, sp, dt)
	c.face(tpos, dt)


func _pick(dist: float) -> String:
	if master and (c.age<0.65 or c.director.challenge.lane_due() or c.director.challenge.phase=="fade"):
		return ""
	var mv: Dictionary = c.moves.list
	if mv.has("orb_gulp") and c.moves.ready("orb_gulp") and _can_gulp():
		return "orb_gulp"
	if mv.has("snuff") and c.moves.ready("snuff") and not in_dark() and dist <= Kit.reach(c, "snuff", 7.0) \
			and int(c.memory.eaten) >= int(Kit.f(c, "attacks.snuff.needs_eaten", 1)) and c.age >= float(c.memory.get("wet_until", -1.0)):
		return "snuff"
	if mv.has("soot_breath") and c.moves.ready("soot_breath") and dist <= Kit.reach(c, "soot_breath", 2.4):
		return "soot_breath"
	if mv.has("cage_drop") and c.moves.ready("cage_drop") and dist <= 2.0 and (in_dark() or rng.randf() < float(tier.get("aggression", 0.6))):
		return "cage_drop"
	return ""


func _scuttle(goal: Vector3, sp: float, dt: float) -> void:
	var g := Vector3(goal.x, 0.0, goal.z)
	c.seek(g, sp, dt)
	var v := Vector2(c.torso.linear_velocity.x, c.torso.linear_velocity.z).length()
	moving = clampf(v / maxf(speed, 0.1), 0.0, 1.0)
	gait += dt * TAU / Kit.f(c, "locomotion.scuttle.cycle_s", 0.6) * maxf(moving, 0.2)


func _begin(id: String) -> void:
	var tpos := target.torso.global_position
	match id:
		"snuff":
			c.memory.state = "snuff"
			Kit.cue(c, "inhale")
		"orb_gulp":
			c.memory.state = "gulp"
			if master:
				watched = c.director.caster.charge
				Kit.streak(c,c.part_target("cap"),Kit.tip(c),FLUE,0.055,c.telegraph)
			Kit.cue(c, "door_click")
		"soot_breath":
			c.memory.state = "soot_breath"
			c.memory.breath_at = target.by_name["head"].global_position if target.by_name.has("head") else tpos + Vector3.UP * 0.5
			if master:
				var at: Vector3 = c.memory.breath_at
				var side := at.direction_to(c.pos()).cross(Vector3.UP).normalized()
				for i in range(-2,3):
					var edge := at+side*i*0.59
					Kit.streak(c,edge+Vector3.UP*0.5,edge+Vector3.DOWN*0.36,FLUE,0.044,c.telegraph)
		"cage_drop":
			c.memory.state = "cage_drop"
			spot = Vector3(tpos.x, 0.0, tpos.z)   # (locked at the tell's start)
			landed = false
			air_t = 0.0
			Kit.mark(c, spot, Color("8a7d66"), 1.0, Kit.tell_for(c, "cage_drop") + 0.2, true, 0.9)


func _in_move(dt: float) -> void:
	var id := String(c.moves.cur.id)
	var ph := String(c.moves.cur.phase)
	if target == null:
		return
	if ph == "tell" and id != "cage_drop":
		c.face(target.torso.global_position, dt)
	match id:
		"snuff":
			# Snuff's active phase lasts as long as the dark. Waiting
			# for the move to finish would skip the entire dark dash.
			if master and ph=="active" and in_dark():
				var p := target.torso.global_position
				var away := (c.pos()-p).slide(Vector3.UP).normalized()
				var wet := c.age < float(c.memory.get("wet_until",-1.0))
				_scuttle(p+away*1.8,Kit.f(c,"locomotion.dark_dash.speed_mps",3.5)*(0.6 if wet else 1.0),dt)
				c.face(p,dt)
		"soot_breath":
			if ph == "tell" and int(c.age * 12.0) % 2 == 0:
				var at: Vector3 = c.memory.breath_at
				Kit.mote(c, at + Vector3(rng.randf_range(-0.3, 0.3), 0.4, 0.0), Color("1a1512"), 0.03, Vector3.DOWN * 0.8, 0.7)
		"cage_drop":
			if ph == "active" and not landed:
				air_t += dt
				if air_t > 0.15 and absf(c.torso.linear_velocity.y) < 0.4:
					landed = true
					_drop_lands()


func on_phase(id: String, ph: String) -> void:
	match [id, ph]:
		["snuff", "active"]:
			dark_until = c.age + float(Kit.tv(c, "snuff_s", 3.2))
			var d = Kit.director_of(c)
			if d != null:
				d.disrupt("dark", float(Kit.tv(c, "snuff_s", 3.2)), Kit.f(c, "attacks.snuff.light_level", 0.1))
			Kit.cue(c, "thoomp")
		["snuff", "interrupted"]:
			c.moves.ready_at["snuff"] = c.moves.clock + c.moves.cooldown_of("snuff") * 0.5
		["orb_gulp", "active"]:
			_gulp()
		["soot_breath", "active"]:
			var at: Vector3 = c.memory.get("breath_at", target.torso.global_position if target != null else c.pos())
			if master and (not _clear_to(at) or _front_ward()):
				Kit.cue(c,"clang")
				return
			cloud = {"at": at, "until": c.age + Kit.f(c, "attacks.soot_breath.active_s", 3.0)}
			if target != null and (not master or _head_at(target).distance_to(at)<=Kit.f(c,"attacks.soot_breath.cloud_r_m",1.2)):
				Kit.blast(c, target, c.part_target("cap"), Kit.f(c, "attacks.soot_breath.hit.J_Ns", 6.0), Kit.f(c, "attacks.soot_breath.hit.radius_m", 1.2) + c.part_target("cap").distance_to(at), "push", "shadow")
			Kit.cue(c, "exhale")
		["cage_drop", "active"]:
			var to := spot - c.pos()
			to.y = 0.0
			var T := 0.5
			c.kick((to / T + Vector3.UP * (9.81 * T * 0.5 + 2.0 / T)) * c.total_mass())   # (a pounce from 2 m: its cage comes down on him)
			Kit.cue(c, "pounce")
		[_, "done"], [_, "interrupted"]:
			watched = null
			c.memory.state = "stalk"


func _head_at(f: Fighter) -> Vector3:
	var head: VoxelPart = f.by_name.get("head",f.torso)
	return head.global_position if is_instance_valid(head) else f.torso.global_position


func _clear_to(at: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(c.part_target("cap"),at,VoxelPart.LAYER_WORLD|Breakable.LAYER_RUBBLE|SpellLayers.LAYER_SPELL)
	ray.collide_with_areas = true
	ray.hit_from_inside = true
	return c.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _front_ward() -> bool:
	return Kit.warded(c) and c.director.aim().dot(c.part_target("cap")-c.director.player())>0.0


func _can_gulp() -> bool:
	var reach := Kit.reach(c,"orb_gulp",2.4)
	var tip := Kit.tip(c)
	if not master:
		return not Kit.held_orb(c).is_empty() and tip.distance_to(c.part_target("cap"))<=reach+0.6
	return not c.memory.get("no_gulp",false) and not Kit.drawing(c) and c.director.caster.charge!=null \
			and tip.distance_to(c.part_target("cap"))<=reach and _clear_to(tip)


func _gulp() -> void:
	if target==null or not _can_gulp():
		return
	var cap := c.part_target("cap")
	var tip := Kit.tip(c)
	if master and (not watched or c.director.caster.charge!=watched):
		return
	var blocked := _front_ward() if master else Kit.warded(c)
	if blocked:
		if master:
			# The same directional block and break rules as a trial shot.
			c.director.strike_at(cap,"shadow",10.0/float(Tuning.arr("defense.ward_bolt_damage")[0]),"",null,{},c.director.player()-cap)
		Kit.cue(c, "clang")
		return
	var got := watched.seen() if master else Kit.drop_orb(c)
	if master:
		c.director.caster.drop_charge("fizzled")
	var g: Array = c.memory.gulped
	g.append(got)
	c.memory.eaten = int(c.memory.eaten) + 1
	var side := Kit.wand_side(c)
	var hand: VoxelPart = target.arm[side].fore if target.arm.has(side) else target.torso
	Kit.blow(c, hand, Kit.f(c, "attacks.orb_gulp.hit.mass_kg", 1.5) * Kit.f(c, "attacks.orb_gulp.hit.speed_mps", 5.0), "push", tip, cap - tip, "shadow")
	Kit.cue(c, "gulp")
	if String(got.get("school", "")) in ["light", "fire"]:
		_expose(4.0)   # (a light or fire orb poisons it)
		if master:
			_end_dark()


## The cage lands: a wizard within 1.0 m of the spot takes the blow on his head or shoulders; it lands on its back (the window).
func _drop_lands() -> void:
	Kit.mark(c, Vector3(c.pos().x, 0.0, c.pos().z), Color("8a7d66"), 0.5, 0.4, true, 3.0)
	Kit.cue(c, "cage_land")
	if target != null:
		var feet := Vector3(target.torso.global_position.x, 0.0, target.torso.global_position.z)
		if feet.distance_to(spot) <= Kit.reach(c, "cage_drop", 1.0) and feet.distance_to(Vector3(c.pos().x, 0.0, c.pos().z)) <= 1.2:
			var head: VoxelPart = target.by_name.get("head", target.torso)
			Kit.blow(c, head, float(c.moves.list.cage_drop.hit.J_Ns), "blunt", head.global_position, Vector3.DOWN + (feet - spot), "beasts")
			c.memory.dropped_on = c.age
	c.stagger = maxf(c.stagger, 1.2)
	if master:
		c.memory.recover_at = c.age+1.2


func volume(_m: Dictionary) -> Array:
	return [Vector3(0, -1000, 0), 0.01]   # (its blows are its own: the gulp, the puff and the cage's landing)


## In its own dark it regrows soot: the weighted wear heals at regrow_cells_per_s.
func _regrow(dt: float) -> void:
	if not in_dark() or exposed():
		return
	var total := maxf(1.0, float(_stock_total()))
	c.memory.wear = maxf(0.0, float(c.memory.wear) - float(Kit.tv(c, "regrow_cells_per_s", 3.0)) * dt / total)


## The soot cloud: inside it he loses focus (10/s) and sees only emissive things; walking 1.2 m out clears it.
func _cloud(dt: float) -> void:
	if cloud.is_empty():
		return
	if c.age > float(cloud.until):
		cloud = {}
		return
	cloud.at = (cloud.at as Vector3) + Vector3.RIGHT * Kit.f(c, "attacks.soot_breath.drift_mps", 0.3) * dt
	if int(c.age * 10.0) % 3 == 0:
		Kit.mote(c, (cloud.at as Vector3) + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 0.6), rng.randf_range(-1, 1)) * 0.8, Color(0.06, 0.05, 0.05, 0.8), 0.18, Vector3.UP * 0.1, 0.6)
	var w := Kit.wiz(c)
	var d = Kit.director_of(c)
	if w == null or d == null:
		return
	var head: Vector3 = w.by_name["head"].global_position if w.by_name.has("head") else w.torso.global_position
	if head.distance_to(cloud.at) <= Kit.f(c, "attacks.soot_breath.cloud_r_m", 1.2):
		d.caster.pool.focus = maxf(0.0, d.caster.pool.focus - Kit.f(c, "attacks.soot_breath.focus_per_s", 10.0) * dt)
		d.disrupt("dark", 0.2, Kit.f(c, "attacks.soot_breath.blind", 0.8))
		c.memory.blinding = c.age


## The heart and the flue glow: brighter as it holds more light; exposed, the bars glow and the heart shows.
func _look() -> void:
	var heart := Kit.part_mesh(c, "heart")
	var n := Kit.glow_node(c, "heart_glow", heart, Vector3.ONE * 0.09, EATEN, Vector3.ZERO, true)
	Kit.set_glow(n, EATEN, 1.0 + 0.6 * float(c.memory.get("eaten", 1)) + (4.0 if exposed() else 0.0))
	var cap := Kit.part_mesh(c, "cap")
	var f := Kit.glow_node(c, "flue_glow", cap, Vector3.ONE * 0.05, FLUE, Vector3.ZERO, true)
	var open := c.moves.busy() and String(c.moves.cur.phase) == "tell"
	Kit.set_glow(f, FLUE, 3.0 if open else 0.8)
