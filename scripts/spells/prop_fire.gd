extends RefCounted
## Slow-step material reactions. The prop keeps its normal collision shape until
## a piece burns through. The same Breakable code then releases unsupported wood.
const SteamLook = preload("res://scripts/ordan/vfx/mixed_fx.gd")
const FUEL := ["wood", "paper", "straw", "cloth"]
## Ordered changes only. The host reports the chunk it actually removed,
## without sending the prop table or asking clients to run combustion.
signal reaction(pid: int, event: Array)

var fires := {}
var visuals := {}
var _steam_cues: SoundCues


func contact(m: Node, b: Breakable, at: Vector3, heat: float, wet: float, lightless := false) -> void:
	if b == null or b.broken or b.kind not in FUEL or (heat == 0.0 and wet <= 0.0):
		return
	var ps: Dictionary = m.prop_state(b)
	var douse := Tuning.f("matter.douse_wet")
	var steam := false
	if wet > 0 or heat < 0:
		ps.wet = clampf(float(ps.wet) + wet, 0.0, 1.0)
		if heat < 0.0 or float(ps.wet) >= douse:
			steam = bool(ps.burning) and wet > 0
			ps.heat = 0.0
			ps.burning = false
			_out(b.pid)
	if heat > 0.0:
		if float(ps.wet) >= douse:
			# A damp board gives off vapour and stays damp for the rest of this pulse.
			steam = true
		else:
			ps.heat = minf(1.0, float(ps.heat) + heat)
			if float(ps.heat) >= douse:
				ps.burning = true
				var state: Dictionary = fires.get(b.pid, {"body": b, "time": 0.0})
				if lightless and not fires.has(b.pid):
					state["lightless"] = true
				elif not lightless:
					state.erase("lightless")
				state.at = at
				state.life = Tuning.f("matter.burn_spot_s")
				fires[b.pid] = state
				reaction.emit(b.pid, ["light", at])
	if steam:
		_cloud(m, b.pid, at)


func _out(id: int) -> void:
	if fires.erase(id):
		reaction.emit(id, ["douse"])
	if is_instance_valid(visuals.get(id)):
		visuals[id].queue_free()
	visuals.erase(id)


func _shape(m: Node, key: int) -> VoxelShape:
	if DisplayServer.get_name() == "headless":
		return null
	if not is_instance_valid(visuals.get(key)):
		var v := VoxelShape.new()
		v.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		m.add_child(v)
		visuals[key] = v
	return visuals[key]


func _cloud(m: Node, id: int, at: Vector3) -> void:
	for v: Dictionary in m.clouds:
		if v.id == id:
			# Repeated droplets from the same jet do not multiply the steam.
			return
	if m.clouds.size() >= Tuning.i("matter.max_clouds"):
		var first: Dictionary = m.clouds.pop_front()
		_out(-int(first.id)-1)
	var cfg: Dictionary = Tuning.value("matter.prop_fire")
	reaction.emit(id, ["steam", at])
	m.clouds.append({"centre": at, "origin": at, "radius": float(cfg.steam_m),
			"density": 1.0, "kind": "steam", "t": 0.0, "id": id, "life": float(cfg.steam_s)})
	if DisplayServer.get_name() != "headless":
		# Share the room's pool so simultaneous puffs share its voice cap.
		if not is_instance_valid(_steam_cues):
			_steam_cues = SoundCues.new()
			m.add_child(_steam_cues)
		_steam_cues.schedule("steam_hiss", 0, at, id)
		_steam_cues.tick(0)


func tick(m: Node, dt: float) -> void:
	if fires.is_empty() and m.clouds.is_empty():
		return
	var cfg: Dictionary = Tuning.value("matter.prop_fire")
	for id: int in fires.keys():
		var f: Dictionary = fires[id]
		var ps: Dictionary = m.props[id]
		if not is_instance_valid(f.body) or f.body.broken or not ps.burning:
			ps.burning = false
			_out(id)
			continue
		var b: Breakable = f.body
		var local_flame := dt
		if b.is_inside_tree() and b.get_tree().has_group(&"graded_ember_clocks"):
			for lens: Node in b.get_tree().get_nodes_in_group(&"graded_ember_clocks"):
				local_flame = minf(local_flame,dt*float(lens.ember_scale(b,f.at)))
		f.time += local_flame
		f.life -= local_flame
		# Shelves and desks full of paper char at the map's tuned rate.
		ps.burn_frac += local_flame * float(b.get_meta("burn_mul", 1.0)) / float(cfg.char_piece_s)
		if float(ps.burn_frac) >= 1.0:
			ps.burn_frac -= 1.0
			ps["char"] += 1.0
			var part := _char(b, f, cfg)
			reaction.emit(id, ["char", f.at, part, 0.0 if b.broken else b.hp])
		if b.broken or float(f.life) <= 0.0:
			ps.burning = false
			_out(id)
			continue
		_show_fire(m, id, f)
	_tick_steam(m, dt)


func _show_fire(m: Node, id: int, f: Dictionary) -> void:
	var node := _shape(m, id)
	if node != null:
		_draw_flames(node, f)


func _tick_steam(m: Node, dt: float) -> void:
	if m.clouds.is_empty():
		return
	var cfg: Dictionary = Tuning.value("matter.prop_fire")
	for i in range(m.clouds.size() - 1, -1, -1):
		var v: Dictionary = m.clouds[i]
		v.t += dt
		var key := -int(v.id)-1
		if v.t >= v.life:
			_out(key)
			m.clouds.remove_at(i)
			continue
		var t := float(v.t)
		v.density = minf(1.0, (float(v.life) - t) / float(cfg.clear_s))
		v.centre = v.origin + Vector3.UP * maxf(0.0,t - float((Tuning.value("combo.duel") as Dictionary).steam_rise_delay_s)) * float((Tuning.value("combo.duel") as Dictionary).steam_bottom_mps)
		var node := _shape(m, key)
		if node != null:
			SteamLook.draw(node, {"at":v.origin, "to":v.origin + Vector3.BACK, "radius":v.radius,
					"shape":"cloud", "life":v.life}, t, "steam_cloud", "water", "fire")


static func _char(b: Breakable, f: Dictionary, cfg: Dictionary) -> int:
	b._assemble()
	var closest := -1
	var best := INF
	for i in b._chunks.size():
		if not b._chunks[i].alive:
			continue
		var d := b.to_global(b._chunks[i].c).distance_squared_to(f.at)
		if d < best:
			best = d
			closest = i
	if closest >= 0:
		f.at = b.to_global(b._chunks[closest].c)
		b.burn_away(closest)
	if not b.broken:
		b.hp = maxf(0.0, b.hp - b.hp_max * float(cfg.hp_share))
		if b.hp <= 0.0:
			b.collapse(f.at, Vector3.DOWN, Breakable.J_MIN)
	return closest


static func _draw_flames(node: VoxelShape, f: Dictionary) -> void:
	node.global_position = f.at
	var out := []
	var t := float(f.time)
	var pal := VfxPalette.get_default()
	for i in 7:
		var angle := TAU * float(i) / 7.0
		var foot := Vector3(cos(angle), 0.0, sin(angle)) * 0.12
		for j in 5:
			var u := fposmod(t * 1.45 + angle + float(j) / 5.0, 1.0)
			var p := foot * (1.0-u*0.55) + Vector3(0.07*sin(t*11.0+angle),u*(0.44+0.14*sin(angle+t)),0.0)
			var tint := pal.color("fire","core" if u < 0.3 else "body")
			if f.get("lightless",false):
				tint = Color("211928").lerp(Color("9a8a9b"),u)
			out.append(VoxelShape.cube(p, 0.092*(1.0 - u*0.78), tint, 0.0 if f.get("lightless",false) else 1.45))
	node.set_cubes(out)
	node.set_fade(minf(1.0, float(f.life) * 4.0))
