extends Node3D
## The way of a straight light: legs without a bend, turned at true angles off iron, wet floor and polished stone. route() is what the
## hand, the strike and a bot all read. The node draws one figure: first a thread that runs ahead, then all of it at once.
const Wire := preload("res://scripts/duel/pairs/arc_path.gd")
const UP := Vector3.UP
const LIT := "shader_type spatial; render_mode unshaded, cull_disabled, shadows_disabled, blend_add, depth_draw_never; uniform vec3 tint : source_color = vec3(1.0); uniform float k = 1.0; void fragment(){ ALBEDO = tint * k; ALPHA = clamp(k, 0.0, 1.0); }"
const SHINY := ["iron", "bronze", "marble", "glass", "ice"]
static var _shader: Shader
var bars: Array = []                    # [thread, core, halo] of each leg
var stars: Array = []


## [{a, b, n (the face it turns on), turns}] from `from` along `dir`. No body stops it here: who stands in it is the strike's to say.
static func route(c: Node, from: Vector3, dir: Vector3, legs: int, far: float) -> Array:
	var out := []
	var a := from
	var d := dir.normalized()
	var skip: Array[RID] = []
	skip.assign(c.home.room.own_rids(c.source.slot))
	for i in legs:
		if far <= 0.1:
			break
		var q := PhysicsRayQueryParameters3D.create(a, a + d * far, c.MASK, skip)
		var hit: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			out.append({"a": a, "b": a + d * far, "n": Vector3.ZERO, "turns": false})
			break
		var turns := shines(c, hit) and i < legs - 1
		out.append({"a": a, "b": hit.position, "n": hit.normal, "turns": turns, "to": hit.collider})
		far -= a.distance_to(hit.position)
		if not turns:
			break
		d = d.bounce(hit.normal).normalized()
		a = hit.position + (hit.normal as Vector3) * 0.012
	return out


static func shines(c: Node, hit: Dictionary) -> bool:
	var b := SolidPieces.breakable_of(hit.collider)
	if b != null and b.kind in SHINY:
		return true
	return (hit.normal as Vector3).y > 0.7 and c.home.soaked(hit.position)


static func length(way: Array) -> float:
	var s := 0.0
	for leg: Dictionary in way:
		s += (leg.a as Vector3).distance_to(leg.b)
	return s


func _bar(w: float, tint: Color) -> MeshInstance3D:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = LIT
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(w, w, 1.0)
	mi.mesh = box
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("tint", tint)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi


static func _lay(mi: MeshInstance3D, a: Vector3, b: Vector3, k: float) -> void:
	var d := b - a
	mi.visible = d.length() > 0.01 and k > 0.01
	if not mi.visible:
		return
	var up := UP if absf(d.normalized().y) < 0.98 else Vector3.RIGHT
	mi.global_transform = Transform3D(Basis.looking_at(d.normalized(), up) * Basis.from_scale(Vector3(1.0, 1.0, d.length())), (a + b) * 0.5)
	(mi.material_override as ShaderMaterial).set_shader_parameter("k", k)


## `way`: the legs; `lead` 0..1: how much of it the thread has drawn; `burn` 0..1: how bright the whole figure is.
func draw(way: Array, lead: float, burn: float, gold: Color) -> void:
	if DisplayServer.get_name() == "headless":
		return
	while bars.size() < way.size():
		bars.append([_bar(0.024, Color("fff9d3")), _bar(0.08, Color.WHITE), _bar(0.24, gold)])
		var star := []
		for i in 4:
			star.append(_bar(0.07, Color.WHITE))
		stars.append(star)
	var left := length(way) * lead
	for i in bars.size():
		var on := i < way.size()
		for mi: MeshInstance3D in bars[i] + stars[i]:
			mi.visible = false
		if not on:
			continue
		var leg: Dictionary = way[i]
		var long := (leg.a as Vector3).distance_to(leg.b)
		var got := clampf(left / maxf(long, 0.001), 0.0, 1.0)
		left -= long
		if burn <= 0.0:
			if got > 0.0:
				_lay(bars[i][0], leg.a, (leg.a as Vector3).lerp(leg.b, got), 1.0)
			continue
		_lay(bars[i][1], leg.a, leg.b, minf(1.0, burn * 1.6))
		_lay(bars[i][2], leg.a, leg.b, burn * 0.5)
		if leg.n != Vector3.ZERO:
			var n: Vector3 = leg.n
			var u := n.cross(UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
			var v := n.cross(u)
			var size := (0.85 if leg.turns else 0.4) * (0.55 + 0.45 * burn)
			for k in 4:
				var ray: Vector3 = [u, v, -u, -v][k]
				_lay(stars[i][k], leg.b + n * 0.03, leg.b + n * 0.03 + ray * size, burn)
