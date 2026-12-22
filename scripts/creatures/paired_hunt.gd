extends Node3D
## Two campaign rooms use the first pair from their chapter bestiary.
## Attach only after the course has named the story beat, before the first
## physics step. Practice, visitors and online games keep their
## encounter tables. All actual attacks and counters belong to the brains.
const Kit = preload("res://scripts/ordan/maps/garden_views.gd")
const Atlas = preload("res://scripts/ordan/maps/atlas_hall.gd")
const SHELF := "Flank the bookcase. Throw both stars with Telekinesis."
const LEAP := "Two leeches. Sidestep when a blue trail appears."
const TWO := {14:"star_grain",17:"mana_leech"}
const GOLD := Color("ffc667")
const FROST := Color("b3faff")
const BLUE := Color("579de8")
const BRASS := Color("a66c43")
var shelf: Breakable
var trails := {}
var _director: CreatureDirector


## Master Ink Vault, separate from the two-actor chapter. Hard leech
## groups begin at four. Two crawl while two wait above the side aisles.
static func open_master(d: CreatureDirector) -> Node3D:
	var scene := new()
	scene.name = "VaultHunt"
	d.add_child(scene)
	scene._director = d
	var first := d.active[0]
	if first.cid=="mana_leech":
		var start: Vector3 = d.yard.spawns[0].position
		var second := d.spawn(first.cid,first.home+Vector3(0.65,0,1.8))
		if second:
			second.stagger = 0.95
		for bank: float in [-1.0,1.0]:
			var high := start+Vector3(2.1,2.94,bank*1.85)
			var leech := d.spawn(first.cid,high)
			if not leech:
				continue
			leech.memory.perch = high
			leech.memory.drop_at = 3.1 if bank<0.0 else 5.4
			if not d.yard.headless:
				scene._pendant(high)
			for part: VoxelPart in leech.parts:
				part.gravity_scale = 0.0
		for a: Creature in d.active:
			a.moves.phase.connect(scene._jump.bind(a))
	return scene


## A suspended ink well under the vault ribs. The drip and the
## hanging leech line up with the metal nib over each side aisle.
func _pendant(at: Vector3) -> void:
	var art := Kit.new()
	add_child(art)
	var neck := at+Vector3.UP*0.31
	art._strut(neck,Vector3(at.x,17.6,at.z),0.038,BRASS,Kit.Surface.COPPER)
	for j in 6:
		var p := neck+Vector3.UP*(0.23+j*0.19)
		art._block(p,Vector3(0.09,0.09,0.09),GOLD,Kit.Surface.COPPER,Basis(Vector3.BACK,PI/4))
	for i in 4:
		var rim := Vector3.RIGHT.rotated(Vector3.UP,i*PI/2)*0.24
		art._strut(neck+Vector3.UP*0.40,neck+rim,0.041,BRASS,Kit.Surface.COPPER)
		art._strut(neck+rim,neck-Vector3.UP*0.13,0.055,GOLD,Kit.Surface.COPPER)
	art._block(neck,Vector3(0.19,0.28,0.19),BLUE,Kit.Surface.GLASS)
	art._flush(0)


## Let a player shake off a latch or use an exposed heart before the
## next ink trail. A lane committed earlier still follows its warning.
func reserve_floor() -> void:
	var trial = _director.challenge
	if trial.phase!="rest":
		return
	for a: Creature in _director.active:
		var m := a.memory
		if a.moves.busy() or m.get("attached",false) or a.age<float(m.get("exposed_until",-1.0)) \
				or a.age<float(m.get("recover_at",-1.0)):
			trial.left = maxf(float(trial.left),0.38)
			return


static func open(d: CreatureDirector) -> Node3D:
	var step := int(d.get_meta("story_beat",-1))
	if not TWO.has(step) or d.active.size()!=1 or d.active[0].cid!=TWO[step] \
			or d.finished or d.mystery or d.activity!="" or d.has_meta("paired_hunt"):
		return null
	if (step==14 and not (d.yard is Atlas)) or (step==17 and d.yard.name!="InkVault"):
		return null
	var scene := new()
	scene.name = "PairedHunt"
	d.set_meta("paired_hunt",true)
	d.add_child(scene)
	scene._director = d
	scene._place(step)
	return scene


func _place(step: int) -> void:
	var d := _director
	var first := d.active[0]
	var middle := first.pos()
	var start: Vector3 = d.yard.spawns[0].position
	# Keep the initial camera centred between the two paths. No snap after
	# the player starts drawing. The second attack has its own tell.
	var offset := Vector3.BACK * 1.43 if step==14 else Vector3(-0.9,0,1.68)
	var second := d.spawn(first.cid, middle-offset)
	if second == null:
		return
	first.home = middle+offset
	var facing := d.player()-first.home
	first.set_pose(Transform3D(Basis(Vector3.UP,atan2(facing.x,facing.z)),first.home))
	if step==14:
		second.stagger = 1.45
		var hall := d.yard as Atlas
		shelf = hall._book_prop("lib_bookcase",start+Vector3.RIGHT*3.35,-PI*0.5,Vector3(2.4,2.7,0.6))
		shelf.name = "StarShelf"
		shelf.hit.connect(_chipped.unbind(3),CONNECT_ONE_SHOT)
		shelf.broke.connect(_chipped,CONNECT_ONE_SHOT)
		hall.columns.append(shelf)
		if not hall.headless:
			var carving := Kit.new()
			shelf.add_child(carving)
			_chart(carving)
			shelf.broke.connect(func(_item: Breakable): carving.queue_free(),CONNECT_ONE_SHOT)
		d.note(Loc.t(SHELF))
		set_physics_process(false)
	else:
		# The first can spring from the start. The other must crawl in from
		# the opposite bank. Its aim will lock AFTER the first sidestep.
		second.stagger = 0.55
		d.note(Loc.t(LEAP))
		for actor: Creature in [first,second]:
			actor.moves.phase.connect(_jump.bind(actor))


## Leave the initial flanking puzzle alone. Only a damaged shelf and
## its solid loose pieces can trigger a detour. Remember the position,
## since the shelf itself can disappear while the rubble stays.
func _chipped(item: Breakable) -> void:
	for a: Creature in _director.active:
		if a.cid=="star_grain" and not a.memory.has("orbit_path"):
			var path := {"blocked":0.0,"travel":0.0,"side":0.0,"rest":0.0}
			a.memory.orbit_path = _round_shelf.bind(item.global_position,path)


func _round_shelf(a: Creature, dt: float, centre: Vector3, path: Dictionary) -> Vector3:
	var p := a.pos()
	var rel := p-centre
	if path.rest>0.0:
		path.rest -= dt
		return Vector3.INF
	# Same mask as a bolt. A player-built wall or a far bookcase must
	# not lure a star across the room. A brief crossing is normal.
	var hit: Dictionary = _director.projectiles._ray(_director.hand(),p)
	var solid: Object = hit.get("collider")
	var blocked := (is_instance_valid(shelf) and solid==shelf) or (solid is Breakable.Piece \
			and ((hit.position as Vector3)-centre).slide(Vector3.UP).length()<2.7)
	if path.side==0.0:
		if not blocked or absf(rel.x)>3.4 or absf(rel.z)>2.1:
			path.blocked = 0.0
			return Vector3.INF
		path.blocked += dt
		if path.blocked<0.55:
			return Vector3.INF
		# Two stars caught at the centre choose opposite ends. Keep
		# that choice even if the wizard changes aisles mid-turn.
		path.side = signf(rel.z if absf(rel.z)>0.40 else a.home.z-centre.z)
		path.bank = 1.0 if rel.x>=0.0 else -1.0
		path.climb = false
		path.start = p
		path.travel = 0.0
	path.travel += dt
	var past := rel.z*float(path.side)>1.85
	if (past and not blocked) or path.travel>3.0:
		path.side = 0.0
		path.blocked = 0.0
		path.rest = 0.85
		return Vector3.INF
	# Slide along the face before rounding the end. If a settled
	# heap pins the grain, rise over it using the same physical drive.
	var x := clampf(_director.hand().x-centre.x,-1.4,1.4) if past else float(path.bank)*1.18
	if path.travel>0.70 and p.distance_to(path.start)<0.52:
		path.climb = true
	var y := 3.46 if path.get("climb",false) and not past else 1.65
	return centre+Vector3(x,y,float(path.side)*2.55)


func _chart(art: Kit) -> void:
	# The face points down the lane. A pair of brass arrows frames a
	# little broken-line constellation inset in the back of the bookcase.
	const LAMP := Kit.Surface.LAMP
	const METAL := Kit.Surface.COPPER
	for side: float in [-1.0,1.0]:
		var centre := Vector3(0.0,1.56,0.345*side)
		art._block(centre,Vector3(0.53,0.53,0.045),BRASS,METAL,Basis(Vector3.BACK,PI/4))
		art._block(centre+Vector3.BACK*side*0.03,Vector3(0.21,0.21,0.04),GOLD,LAMP,Basis(Vector3.BACK,PI/4))
		for k in 8:
			var a := k*PI/4
			var ray := Vector3(cos(a),sin(a),0)
			art._block(centre+ray*0.25+Vector3.BACK*side*0.03,Vector3(0.11,0.027,0.035),FROST,LAMP,Basis(Vector3.BACK,a))
		for hand: float in [-1.0,1.0]:
			for i in 2:
				var point := centre+Vector3(hand*(0.75+0.27*i),0,0)
				for tilt: float in [-1.0,1.0]:
					art._strut(point,point+Vector3(-0.19*hand,tilt*0.21,0),0.047,GOLD if i else FROST,LAMP)
	art._flush(0)


func _jump(move: String, phase: String, actor: Creature) -> void:
	if move not in ["leap_latch","swarm_cling"]:
		return
	if phase!="tell":
		_hide(actor.serial)
		return
	if _director.finished or not actor.alive or not actor.memory.has("aim"):
		return
	_hide(actor.serial)
	# The same locked point the ballistic leap uses. A spell can still
	# interrupt it. These chevrons never follow a dodging player.
	var aim: Vector3 = actor.memory.aim
	var art: Kit
	if not _director.yard.headless:
		art = Kit.new()
		add_child(art)
		_path(art,actor.pos(),aim)
	trails[actor.serial] = {"actor":actor,"aim":aim,"art":art}


func _path(art: Kit, start: Vector3, aim: Vector3) -> void:
	var flat := (aim-start).slide(Vector3.UP)
	if flat.length_squared()<0.01:
		return
	var along := flat.normalized()
	var across := along.cross(Vector3.UP)
	for i in 7:
		var front := start+flat*(0.12+i*0.14)
		front.y = 0.028
		for side: float in [-1.0,1.0]:
			var base := front-along*0.135+across*side*0.078
			art._strut(base,front,0.026,FROST if i%2==0 else BLUE,Kit.Surface.LAMP)
	var tip := Vector3(aim.x,0.034,aim.z)
	for side: float in [-1.0,1.0]:
		var arm := along*0.17+across*side*0.17
		art._strut(tip-arm,tip+arm,0.037,GOLD,Kit.Surface.LAMP)
	art._flush(0)


func _hide(serial: int) -> void:
	if not trails.has(serial):
		return
	var entry: Dictionary = trails[serial]
	if is_instance_valid(entry.art):
		entry.art.queue_free()
	trails.erase(serial)


func _physics_process(_dt: float) -> void:
	for id: int in trails.keys():
		var a: Creature = trails[id].actor if is_instance_valid(trails[id].actor) else null
		if _director.finished or a==null or not a.alive or not _director.active.has(a):
			_hide(id)
