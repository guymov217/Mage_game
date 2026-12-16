class_name Ashes
extends Node3D
## The Phoenix's ashes. A beast whose kind says it is reborn (data/beasts_myth.json "rebirth") burns where it fell: its body crumbles to a heap
## of ash that smoulders, and the bout is not won while it does (Match.coming). If the heap is left WAIT seconds the Phoenix rises from it,
## once, smaller and less hardy than it was; whoever stands in the ash (a man, a beast: TREAD_T seconds of it) scatters it, and it does not.
## The host decides (a guest is told, and draws the heap: `show_heap`, `clear_heap`); nothing here harms anyone.

const WAIT := 7.0           # s from its death to its rising
const CRUMBLE_T := 1.2      # s the body lies before it turns to ash
const TREAD_R := 1.0        # m: how near to the heap a body stands to tread on it
const TREAD_T := 0.7        # s of it that scatters the ash
const REBORN_SCALE := 0.85
const REBORN_TOUGH := 0.75
const FLARE_BEFORE := 1.3   # s before it rises that the heap flares up (the last word that it is about to: the time to tread it out)

var m                       # the Match
var heaps: Array = []       # {id (the dead's entity id), p, t (seconds since it fell), tread, node, ember_t, crumbled, ent (host only)}

func _init(match_) -> void:
	m = match_
	name = "Ashes"

## The host: a beast that is reborn has died (Match._on_death).
func begin(dead: Dictionary) -> void:
	var f = dead.f
	if not is_instance_valid(f) or not (f is Beast) or dead.get("reborn", false) or m.role == "guest" or m.over:
		return
	if not bool(Data.beasts.get(String(f.species), {}).get("rebirth", false)):
		return
	if m.mode == "training" and m.training.get("respawn", true):
		return   # (Training brings an enemy back by itself)
	var p: Vector3 = f.torso.global_position
	p.y = 0.05
	var h := {"id": int(dead.id), "p": p, "t": 0.0, "tread": 0.0, "node": null, "ember_t": 0.0, "crumbled": false, "ent": dead}
	heaps.append(h)
	m.coming += 1   # (a foe is on its way: no round or wave is won while the ash smoulders)

## Each step, on the host: the heaps age, are trodden, and the Phoenix rises from one that is left. On every screen: the heap is drawn.
func update(dt: float) -> void:
	for h in heaps.duplicate():
		h.t = float(h.t) + dt
		if m.role != "guest":
			if m.over:
				_end(h, "gone")
				continue
			if not bool(h.crumbled) and float(h.t) >= CRUMBLE_T:
				_crumble(h)
			if bool(h.crumbled):
				if _trodden(h, dt):
					_end(h, "scatter")
					continue
				if float(h.t) >= WAIT:
					_end(h, "rise")
					continue
		_ember(h, dt)

## Whether a body is standing in the heap long enough to scatter it.
func _trodden(h: Dictionary, dt: float) -> bool:
	var on := false
	for e in m.entities:
		var f = e.f
		if not is_instance_valid(f) or not f.alive or f.petrified or int(e.id) == int(h.id):
			continue
		var d: Vector3 = f.torso.global_position - (h.p as Vector3)
		d.y = 0.0
		if d.length() < TREAD_R * maxf(1.0, f.S * 0.6):
			on = true
			break
	h.tread = float(h.tread) + dt if on else maxf(0.0, float(h.tread) - dt)
	return float(h.tread) >= TREAD_T

## The body turns to ash: it is gone from the sand, and the heap is there (and on every guest's screen).
func _crumble(h: Dictionary) -> void:
	h.crumbled = true
	hide_body(int(h.id))
	show_heap(int(h.id), h.p)
	if m.fx != null:
		m.fx.burst("dust", (h.p as Vector3) + Vector3(0, 0.2, 0), 18, Vector3.UP, 1.0, Color(0.34, 0.31, 0.3, 0.6))
		m.fx.burst("embers", (h.p as Vector3) + Vector3(0, 0.2, 0), 14, Vector3.UP, 0.8)
		m.fx.burst("blastfire", (h.p as Vector3) + Vector3(0, 0.3, 0), 22, Vector3.UP, 0.9)   # (it goes up in flame)
		m.fx.flash((h.p as Vector3) + Vector3(0, 0.6, 0), Color(1.0, 0.55, 0.2), 5.0, 5.0)
	m.sfx("whoosh", h.p, 0.8)
	if m.role == "host":
		Net.send_all("ash", {"k": "heap", "id": h.id, "p": [snappedf(h.p.x, 0.01), snappedf(h.p.y, 0.01), snappedf(h.p.z, 0.01)]})

## The heap is done with: "rise" (the Phoenix comes out of it), "scatter" (it was trodden), "gone" (the bout is over).
func _end(h: Dictionary, how: String) -> void:
	heaps.erase(h)
	var dead: Dictionary = h.ent
	m.coming = maxi(0, m.coming - 1)
	var p: Vector3 = h.p
	if h.node != null and is_instance_valid(h.node):
		(h.node as Node).queue_free()
	if m.fx != null and how == "scatter":
		_scatter_fx(p)
	if m.role == "host":
		Net.send_all("ash", {"k": how, "id": h.id, "p": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]})
	if how != "rise" or not bool(h.crumbled):
		return
	var spec: Dictionary = (dead.spec as Dictionary).duplicate(true)
	spec.erase("id")
	spec.pos = p + Vector3(0, 0.1, 0)
	spec.scale = (float(spec.scale) if spec.get("scale") != null else float(Data.beasts.get(String(spec.beast), {}).get("scale", 1.0))) * REBORN_SCALE
	var ne = m.spawn_beast(spec)
	if ne == null:
		return
	ne["reborn"] = true
	if dead.has("endless_wave"):
		ne["endless_wave"] = dead.endless_wave
	if dead.has("training"):
		ne["training"] = dead.training
	ne.f.mods.toughness = float(ne.f.mods.get("toughness", 1.0)) * REBORN_TOUGH
	if m.fx != null:
		_rise_fx(p)
	m.say(ne.f, "screech", 1.5, "call")

## The heap trodden out: the ash scattered, the embers thrown with it and put out (every screen).
func _scatter_fx(p: Vector3) -> void:
	m.fx.burst("dust", p + Vector3(0, 0.2, 0), 22, Vector3.UP, 1.4, Color(0.34, 0.31, 0.3, 0.6))
	m.fx.burst("embers", p + Vector3(0, 0.2, 0), 26, Vector3.UP, 1.6)
	m.fx.burst("smoke", p + Vector3(0, 0.3, 0), 6, Vector3.UP, 0.8)
	m.sfx("scrape", p, 0.8)

## The Phoenix comes up out of its ash, as the host's bring-up shows it (and a guest's, on the word that it did): a column of fire and a flash.
func _rise_fx(p: Vector3) -> void:
	m.fx.burst("blastfire", p + Vector3(0, 0.3, 0), 36, Vector3.UP, 1.0)
	m.fx.burst("emberstream", p + Vector3(0, 0.5, 0), 30, Vector3.UP, 1.5)
	m.fx.flash(p + Vector3(0, 1.0, 0), Color(1.0, 0.55, 0.2), 6.0, 6.0)
	m.sfx("whoosh", p, 1.4)

## What is left of the beast is hidden (drawing: the heap is where it was).
func hide_body(id: int) -> void:
	var e = m.entity_by_id(id)
	if e != null and is_instance_valid(e.f):
		e.f.visible = false
		for p in e.f.parts:
			p.collision_layer = 0
			p.collision_mask = 0

## A heap is drawn at `p` (on every screen; a guest keeps one by its id).
func show_heap(id: int, p: Vector3) -> void:
	var rec = null
	for h in heaps:
		if int(h.id) == id:
			rec = h
			break
	if rec == null:
		rec = {"id": id, "p": p, "t": CRUMBLE_T, "tread": 0.0, "node": null, "ember_t": 0.0, "crumbled": true, "ent": {}}
		heaps.append(rec)
	if rec.node != null or m.headless:
		return
	# A pile of ash as the game draws anything: a heap of small dark boxes laid in a cone, a few of them embers that glow (more as its time nears). The same pile on
	# every screen: it is laid from the dead's id.
	var root := Node3D.new()
	add_child(root)
	root.global_position = p
	var rng := RandomNumberGenerator.new()
	rng.seed = id * 7919 + 13
	root.add_child(_pile(rng, 90, false, null))
	var mat := StandardMaterial3D.new()   # (the embers' own: the glow of each heap is its own, brighter as it nears its time)
	mat.albedo_color = Color(0.95, 0.3, 0.06)
	mat.roughness = 1.0
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.36, 0.07)
	mat.emission_energy_multiplier = 0.8
	root.add_child(_pile(rng, 16, true, mat))
	rec.node = root
	rec["mat"] = mat
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.5, 0.18)
	light.light_energy = 0.25
	light.omni_range = 4.5
	light.shadow_enabled = false
	root.add_child(light)
	light.position = Vector3(0, 0.5, 0)
	rec["light"] = light

## `n` boxes of a heap of ash (ash grey, or the embers in it if `embers`): their places in a cone, the middle highest, each its own size and turn.
func _pile(rng: RandomNumberGenerator, n: int, embers: bool, mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not embers
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	mm.mesh = bm
	mm.instance_count = n
	for i in n:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * (0.9 if not embers else 0.7)
		var top := 0.36 * pow(maxf(0.0, 1.0 - r / 0.95), 1.1)
		var y := rng.randf() * top if not embers else top * rng.randf_range(0.55, 1.0)
		var sz := rng.randf_range(0.07, 0.15) if not embers else rng.randf_range(0.045, 0.085)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sz, sz * rng.randf_range(0.6, 1.0), sz))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(cos(a) * r, y + sz * 0.3, sin(a) * r)))
		if not embers:
			var g := rng.randf_range(0.1, 0.27)
			mm.set_instance_color(i, Color(g, g * 0.95, g * 0.92))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if embers:
		mi.material_override = mat
	else:
		var am := StandardMaterial3D.new()
		am.vertex_color_use_as_albedo = true
		am.roughness = 1.0
		mi.material_override = am
	return mi

## The heap goes (a guest is told how): the Phoenix rose from it, or it was scattered.
func clear_heap(id: int, how: String, p: Vector3) -> void:
	for h in heaps.duplicate():
		if int(h.id) == id and (m.role == "guest" or (h.ent as Dictionary).is_empty()):
			if h.node != null and is_instance_valid(h.node):
				(h.node as Node).queue_free()
			heaps.erase(h)
	if m.fx != null and how == "scatter":
		_scatter_fx(p)
	elif m.fx != null and how == "rise":
		_rise_fx(p)

## How near a heap that has lain `t` seconds is to giving up the Phoenix, 0 when it crumbled to 1 when it rises.
static func readiness(t: float) -> float:
	return clampf((t - CRUMBLE_T) / (WAIT - CRUMBLE_T), 0.0, 1.0)

## The heap smoulders, and glows brighter and sends up more as its time nears (the Phoenix will rise when the last of it is reached: a heap that is about to is
## to be seen, and trodden out while there is time); in the last moments it flares.
func _ember(h: Dictionary, dt: float) -> void:
	if m.headless or h.node == null or m.fx == null:
		return
	var k := readiness(float(h.t))
	var heat := k * k
	if h.get("mat") != null:
		(h.mat as StandardMaterial3D).emission_energy_multiplier = 0.8 + 3.2 * heat
	if h.get("light") != null and is_instance_valid(h.light):
		(h.light as OmniLight3D).light_energy = 0.25 + 1.7 * heat
	var p: Vector3 = h.p
	h.ember_t = float(h.ember_t) - dt
	if float(h.ember_t) <= 0.0:
		h.ember_t = lerpf(0.5, 0.13, k)
		m.fx.burst("embers", p + Vector3(0, 0.3, 0), 2 + int(4.0 * k), Vector3.UP, 0.4 + 0.6 * k)
		if k > 0.6:
			m.fx.burst("ashspark", p + Vector3(0, 0.3, 0), 3, Vector3.UP, 1.0)
	if float(h.t) >= WAIT - FLARE_BEFORE and not bool(h.get("flared", false)) and bool(h.get("crumbled", false)):
		h["flared"] = true
		m.fx.burst("lowfire", p + Vector3(0, 0.25, 0), 12, Vector3.UP, 1.3)
		m.fx.burst("blastfire", p + Vector3(0, 0.3, 0), 6, Vector3.UP, 0.7)
		m.sfx("whoosh", p, 0.5)
