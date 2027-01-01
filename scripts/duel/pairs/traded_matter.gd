extends RefCounted
## He and a thing trade what they are made of. His robe, hat and plate keep every fold and every hole and are stone, wood, ice, iron or
## clay to look at, to walk in and to hit; the thing keeps standing and carrying, and hangs there in his cloth, hem and stitches
## and all. Flesh stays flesh. Both are given back at one moment, whatever ends it.
## One row: {f, kind, born, end, rise, mats, tough, thing, cloth}
const UP := Vector3.UP
const TAG := &"traded_matter"
const GUARD := &"heartwood_guard"        # (spell_hits asks its owner before a blow counts)
## kind -> [walk, share of a hit he takes, colour a, colour b, roughness, metal]
const MATTER := {
	"stone": [0.7, 0.5, Color("8d8b84"), Color("5f5e5a"), 0.92, 0.0], "marble": [0.7, 0.5, Color("e6e0d4"), Color("a7a29a"), 0.35, 0.0],
	"wood": [0.8, 1.0, Color("9a6b3c"), Color("5a3a1e"), 0.8, 0.0], "ice": [1.0, 1.0, Color("bfe6f7"), Color("6fb4d8"), 0.06, 0.1],
	"iron": [0.75, 0.6, Color("5a5f68"), Color("2c2f36"), 0.38, 0.85], "bronze": [0.75, 0.6, Color("b08a4a"), Color("5f4522"), 0.35, 0.85],
	"clay": [0.85, 1.0, Color("c27248"), Color("8a4a2c"), 0.95, 0.0]}
const PATCH := "
	if (trade_k > 0.5 && k != 0 && k != 6 && k != 9 && k != 12 && !(k == 2 && trade_skin_hair)) {
		vec3 trade_p = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		if (trade_p.y < trade_rise) {
			float lum = dot(ALBEDO, vec3(0.3, 0.6, 0.1)) / max(trade_mean, 0.004);
			float vein = 0.5 + 0.5 * sin(trade_p.y * 31.0 + 5.0 * sin(trade_p.x * 9.0 + trade_p.z * 7.0) + seed * 1.6);
			if (trade_grain > 0.5) { vein = step(0.62, fract(seed * 7.3 + vein * 0.35)); }
			vec3 m = mix(trade_a, trade_b, vein * 0.75);
			ALBEDO = m * clamp(0.55 + 0.45 * lum, 0.35, 1.3) * (0.92 + 0.16 * seed);
			ROUGHNESS = trade_rough; METALLIC = trade_metal; SPECULAR = 0.5;
			float line = smoothstep(0.05, 0.0, trade_rise - trade_p.y);
			EMISSION += vec3(1.0, 0.8, 0.4) * line * 2.0;
		}
	}
"
const HEAD := "
uniform float trade_k = 0.0;
uniform float trade_rise = 99.0;
uniform bool trade_skin_hair = false;
uniform vec3 trade_a : source_color = vec3(0.5);
uniform vec3 trade_b : source_color = vec3(0.3);
uniform float trade_mean = 0.08;
uniform float trade_grain = 0.0;
uniform float trade_rough = 0.9;
uniform float trade_metal = 0.0;
void fragment() {"
const CLOTH := "shader_type spatial; render_mode cull_disabled;
uniform vec3 robe : source_color = vec3(0.15, 0.25, 0.6);
uniform vec3 mid; uniform float y0 = 0.0; uniform float y1 = 2.0; uniform float age = 9.0;
varying vec3 wp;
float fold(vec3 p) { float a = atan(p.x - mid.x, p.z - mid.z); return sin(a * 13.0 + sin(p.y * 1.7) * 0.8) * 0.6 + sin(a * 29.0 + p.y * 0.9) * 0.25 + sin((p.x + p.z) * 24.0) * 0.15; }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float u = clamp((wp.y - y0) / max(0.01, y1 - y0), 0.0, 1.0);
	float f = fold(wp);
	vec3 c = robe * (0.62 + 0.42 * f);
	float hem = step(u, 0.055) + step(0.965, u);
	c = mix(c, vec3(0.86, 0.66, 0.24) * (0.8 + 0.2 * f), clamp(hem, 0.0, 1.0));
	float a = atan(wp.x - mid.x, wp.z - mid.z);
	float seam = step(abs(fract(a * 0.955) - 0.5), 0.012) * step(0.45, fract(wp.y * 11.0));
	c = mix(c, vec3(0.93, 0.9, 0.8), seam);
	c *= 0.9 + 0.1 * step(0.5, fract((wp.x + wp.y * 1.3) * 60.0));
	ALBEDO = c; ROUGHNESS = 0.95; SPECULAR = 0.1;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(cos(a * 13.0) * 0.55, 0.0, -sin(a * 13.0) * 0.55, 0.0)).xyz);
}"
static var _patched := {}
static var _cloth: Shader
var c: Node
var rows: Array = []


func _init(cast: Node) -> void:
	c = cast


func has(f: Fighter) -> bool:
	return rows.any(func(e): return e.f == f)


## `rise`: 1: all of him at once; below: it has come so far up him (the Ray's).
func put(f: Fighter, kind: String, secs: float, thing: Breakable, rise := 1.0) -> bool:
	if not is_instance_valid(f) or not f.alive or f.has_meta(TAG) or not MATTER.has(kind):
		return false
	var m: Array = MATTER[kind]
	var e := {"f": f, "kind": kind, "born": c.age, "end": c.age + secs, "rise": rise, "mats": [], "tough": 1.0, "thing": thing, "last": Vector3.ZERO, "hits": 0}
	f.set_meta(TAG, c)
	if float(m[1]) < 1.0:
		e.tough = 1.0 / float(m[1])
		f.mods.toughness = float(f.mods.toughness) * float(e.tough)
		if not f.has_meta(GUARD):
			f.set_meta(GUARD, c)
	if kind in ["iron", "bronze"] and not f.has_meta(&"ord_iron_coat"):
		f.set_meta(&"ord_iron_coat", c)
	rows.append(e)
	dress(e)
	if is_instance_valid(thing):
		cloak(e, thing, robe_of(f))
	c.note("traded", kind)
	c.cue("ice_grow" if kind == "ice" else ("wood_groan" if kind == "wood" else ("brand_clang" if kind in ["iron", "bronze"] else "rock_knock")), f.torso.global_position)
	return true


static func robe_of(f: Fighter) -> Color:
	var w := f.get_parent()
	return WizardLook.hat_color(w) if w != null and w.get("robe") != null else Color("2b4fa8")


static func _shader(base: Shader) -> Shader:
	if _patched.has(base):
		return _patched[base]
	var code := base.code
	var at := code.find("	RIM_TINT = 0.6;")
	var out: Shader = null
	if at > 0 and code.contains("void fragment() {"):
		code = code.insert(at, PATCH)
		code = code.replace("void fragment() {", HEAD)
		out = Shader.new()
		out.code = code
	_patched[base] = out
	return out


## Every drawing of him that has cloth, leather or metal in it gets a copy of its own material that knows the other matter.
func dress(e: Dictionary) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var m: Array = MATTER[e.kind]
	for p: VoxelPart in (e.f as Fighter).parts:
		if not is_instance_valid(p) or p.missing or p.severed:
			continue
		for node in p.find_children("*", "MultiMeshInstance3D", true, false):
			var mi := node as MultiMeshInstance3D
			var old := mi.material_override as ShaderMaterial
			if old == null and mi.multimesh != null and mi.multimesh.mesh != null and mi.multimesh.mesh.get_surface_count() > 0:
				old = mi.multimesh.mesh.surface_get_material(0) as ShaderMaterial
			if old == null or old.shader == null:
				continue
			var sh := _shader(old.shader)
			if sh == null:
				continue
			var mat := ShaderMaterial.new()
			mat.shader = sh
			for u: Dictionary in old.shader.get_shader_uniform_list():
				var v: Variant = old.get_shader_parameter(u.name)
				if v != null:
					mat.set_shader_parameter(u.name, v)
			mat.set_shader_parameter("trade_k", 1.0)
			mat.set_shader_parameter("trade_a", m[2])
			mat.set_shader_parameter("trade_b", m[3])
			mat.set_shader_parameter("trade_rough", m[4])
			mat.set_shader_parameter("trade_metal", m[5])
			mat.set_shader_parameter("trade_grain", 1.0 if e.kind == "stone" else 0.0)
			mat.set_shader_parameter("trade_skin_hair", p == e.f.head and mi.get_parent() == p)
			e.mats.append([mi, mi.material_override, mat])
			mi.material_override = mat


func cloak(e: Dictionary, b: Breakable, robe: Color) -> void:
	e["cloth"] = []
	b.set_meta(&"cloth_thing", c)
	if DisplayServer.get_name() == "headless":
		return
	if _cloth == null:
		_cloth = Shader.new()
		_cloth.code = CLOTH
	var box := AABB(b.global_position - Vector3.ONE * 0.5, Vector3.ONE)
	var first := true
	for node in b.find_children("*", "MeshInstance3D", true, false):
		var g := (node as MeshInstance3D).global_transform * (node as MeshInstance3D).get_aabb()
		box = g if first else box.merge(g)
		first = false
	var mat := ShaderMaterial.new()
	mat.shader = _cloth
	mat.set_shader_parameter("robe", robe)
	mat.set_shader_parameter("mid", box.get_center())
	mat.set_shader_parameter("y0", box.position.y)
	mat.set_shader_parameter("y1", box.end.y)
	e["box"] = box
	for node in b.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		e.cloth.append([mi, mi.material_override])
		mi.material_override = mat


## A thing alone takes on the look of another matter (the Raise).
func wrap_stone(e: Dictionary, b: Breakable, kind: String) -> void:
	e["cloth"] = []
	if DisplayServer.get_name() == "headless":
		return
	var m: Array = MATTER.get(kind, MATTER.stone)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = m[2]
	mat.roughness = m[4]
	mat.metallic = m[5]
	for node in b.find_children("*", "MeshInstance3D", true, false):
		e.cloth.append([node, node.material_override])
		node.material_override = mat


func things(b: Breakable, secs: float, robe: Color, kind := "") -> void:
	var e := {"f": null, "kind": "", "born": c.age, "end": c.age + secs, "rise": 1.0, "mats": [], "tough": 1.0, "thing": b, "hits": 0}
	rows.append(e)
	if kind == "":
		cloak(e, b, robe)
	else:
		wrap_stone(e, b, kind)
	c.note("thing_traded", b.kind)


func step(dt: float) -> void:
	for e: Dictionary in rows.duplicate():
		var f: Fighter = e.f if is_instance_valid(e.f) else null
		if c.age >= float(e.end) or (e.kind != "" and (f == null or not f.alive)) or (e.thing != null and not is_instance_valid(e.thing)) or (is_instance_valid(e.thing) and e.thing.broken):
			give_back(e)
			continue
		if is_instance_valid(e.thing) and e.thing.has_meta(&"cloth_thing"):
			_let_through(e)
		if f == null:
			continue
		var m: Array = MATTER[e.kind]
		if float(m[0]) < 1.0:
			f.slow(0.25, lerpf(1.0, float(m[0]), float(e.rise)))
		if e.kind == "ice":
			# What he has begun he goes on with: his own way of a moment ago pulls at him.
			var v := f.torso.linear_velocity.slide(UP)
			e.last = (e.last as Vector3).lerp(v, minf(1.0, dt * 1.6))
			if f.on_ground and f.state == "stand" and (e.last as Vector3).length() > 0.7:
				c.carry(f, (e.last as Vector3) * 1.15, 9.0, dt)
				c.note("slides_on", f)
		for row: Array in e.mats:
			if is_instance_valid(row[0]):
				var low: Vector3 = f.torso.global_position - UP * 1.25
				row[2].set_shader_parameter("trade_rise", 99.0 if float(e.rise) >= 1.0 else low.y + 2.3 * float(e.rise))


## Cloth does not stop a stone. It goes through with a third of its pace.
func _let_through(e: Dictionary) -> void:
	var b: Breakable = e.thing
	if not is_instance_valid(SolidPieces.current):
		return
	var a := preload("res://scripts/duel/pairs/growth.gd").box_of(b)
	for p: SolidPieces.Piece in SolidPieces.current.pieces:
		if p.state != SolidPieces.FLY or p.has_meta(&"through_cloth") or p.vel.length() < 2.0:
			continue
		var next := p.pos + p.vel / 60.0
		if not a.grow(p.radius + 0.05).intersects_segment(p.pos, next + p.vel.normalized() * 0.1):
			continue
		p.set_meta(&"through_cloth", true)
		var d := p.vel.normalized()
		var far: Variant = a.grow(p.radius + 0.06).intersects_segment(p.pos + d * (a.size.length() + 1.0), p.pos)
		p.pos = (far as Vector3) if far is Vector3 else p.pos + d * (a.size.length() + 0.2)
		p.prev = p.pos
		p.vel *= 0.33
		c.note("through_cloth", p.id)
		c.cue("hand_open", p.pos)


## (asked by spell_hits.gd, GUARD): a blow on stone counts for less, and takes a chip with it.
func hit_on(f: Fighter, ev: HitEvent, part: VoxelPart) -> bool:
	for e: Dictionary in rows:
		if e.f == f and e.kind != "":
			e.hits += 1
			var m: Array = MATTER[e.kind]
			c.splash(ev.point, -ev.velocity.normalized() + UP * 0.5, 9 if e.kind != "clay" else 16, 2.6, 0.05, [m[2], m[3], (m[2] as Color).lightened(0.2)])
			c.cue("brand_clang" if e.kind in ["iron", "bronze"] else ("ice_crack" if e.kind == "ice" else ("impact_wood" if e.kind == "wood" else "rock_knock")), ev.point)
			c.note("chipped", part)
			if e.kind == "wood" and ev.school == "fire":
				ClothLayer.ignite(f, part, ev.point, 1.0)
				c.note("caught_fire", f)
			return float(m[1]) < 1.0
	return false


func give_back(e: Dictionary) -> void:
	if e not in rows:
		return
	rows.erase(e)
	for row: Array in e.mats:
		if not is_instance_valid(row[0]):
			continue
		var mi: MultiMeshInstance3D = row[0]
		if mi.material_override == row[2]:
			mi.material_override = row[1]
		elif mi.material_override is ShaderMaterial:
			(mi.material_override as ShaderMaterial).set_shader_parameter("trade_k", 0.0)      # (a copy of it was made when his robe was torn)
	if is_instance_valid(e.f):
		var f: Fighter = e.f
		if f.has_meta(TAG) and f.get_meta(TAG) == c:
			f.remove_meta(TAG)
		f.mods.toughness = float(f.mods.toughness) / float(e.tough)
		for key: StringName in [GUARD, &"ord_iron_coat"]:
			if f.has_meta(key) and f.get_meta(key) == c:
				f.remove_meta(key)
	if is_instance_valid(e.thing) and e.has("cloth"):
		if e.thing.has_meta(&"cloth_thing"):
			e.thing.remove_meta(&"cloth_thing")
		for row: Array in e.cloth:
			if is_instance_valid(row[0]):
				row[0].material_override = row[1]
	c.note("given_back", e.kind)
	if is_instance_valid(e.f):
		c.cue("hand_open", e.f.torso.global_position)


func clear() -> void:
	for e: Dictionary in rows.duplicate():
		give_back(e)
