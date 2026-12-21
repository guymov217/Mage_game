extends RefCounted
## A single shared, shallow skin below the 3D material in a combination field.
## Its parent owns the transform, clock, removal and any relocation. A break in
## the shore reveals the floor, but the outer glints still end at contact range.
const TYPES := {"magma_pool":0, "magma_roll":1, "mud_pool":2, "permafrost":3,
	"torrent":4, "move_pool":5, "freeze_lane":6, "wet_line":7}
const SURFACE := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// Metres along +Z, radius, height difference between endpoints and style.
instance uniform vec4 channel;
instance uniform vec2 life;
varying vec2 pos;

float rand2(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * vec3(0.1031, 0.1137, 0.0973));
	p += dot(p, p.zxy + 33.33);
	return fract((p.x + p.y) * p.z);
}

// A broken plate has its own value and a shared fault with the next plate.
vec2 plates(vec2 p) {
	vec2 d = vec2(8.0);
	float stone = 0.0;
	vec2 cell = floor(p);
	for (int i=-1; i<=1; i++) {
		for (int j=-1; j<=1; j++) {
			vec2 step_cell = vec2(float(i), float(j));
			float h = rand2(cell + step_cell);
			vec2 off = step_cell + vec2(0.11) + 0.78 * vec2(h, fract(h * 37.29)) - fract(p);
			float k = dot(off, off);
			if (k < d.x) {
				d = vec2(k, d.x);
				stone = h;
			} else {
				d.y = min(d.y, k);
			}
		}
	}
	return vec2(sqrt(d.y) - sqrt(d.x), stone);
}

void vertex() {
	pos = VERTEX.xz * vec2(channel.y * 2.0, channel.x + channel.y * 2.0);
	pos.y += channel.x * 0.5;
	float t = life.x;
	float style = channel.w;
	float travel = pos.y - t * 1.65;
	float swell = 0.5 + 0.5 * sin(6.2 * travel + pos.x * pos.x * 2.4);
	float relief = style < 3.5 ? 0.018 * rand2(floor(pos * 4.5)) : 0.0;
	if (style > 3.5 && style < 5.5) {
		relief = 0.056 * swell * swell;
	}
	VERTEX.y += channel.z * clamp(pos.y / max(channel.x, 0.0001), 0.0, 1.0) + relief * life.y;
}

void fragment() {
	float r = channel.y;
	float style = channel.w;
	float t = life.x;
	vec2 p = pos;
	float gap = r - length(vec2(p.x, p.y - clamp(p.y, 0.0, channel.x)));
	float aa = clamp(0.55 * length(fwidth(p)), 0.003, 0.045);
	float fleck = rand2(floor(p * 15.0));
	float inlet = 0.42 + 0.20 * sin(8.7 * p.x + 5.8 * p.y) + 0.19 * sin(9.5 * p.y - 3.4 * p.x) + 0.10 * fleck;
	float broken = rand2(floor(p * 6.6));
	float end_fray = clamp((abs(p.y - 0.5 * channel.x) - 0.5 * channel.x) / r, 0.0, 1.0);
	float fringe = channel.x > 0.0 ? r * (0.39 + end_fray * 0.48) : min(0.35, r * 0.26);
	float shore = gap - fringe * (inlet + 0.31 * broken);
	float skin = smoothstep(-aa, aa, shore);
	float edge = 1.0 - smoothstep(0.012, 0.037 + aa, abs(shore));
	// Occasional loose flecks at exact range in place of a continuous rim.
	float range_mark = (1.0 - smoothstep(0.009, 0.025 + aa, abs(gap - 0.022))) * step(0.78, broken) * fleck;
	vec3 color = vec3(0.0);
	vec3 rim = vec3(1.0);
	float opacity = 0.89;
	if (style < 3.5 || (style > 5.5 && style < 6.5)) {
		vec2 uv = p * (style > 5.5 ? vec2(3.9, 2.9) : vec2(2.8, 2.7));
		uv += 0.12 * sin(uv.yx * 3.2) + vec2(0.38, 0.19);
		vec2 rock = plates(uv);
		float line = 1.0 - smoothstep(0.02, 0.07 + aa * 2.4, rock.x);
		float rough = 0.70 + 0.20 * rock.y + 0.10 * fleck;
		if (style < 1.5) {
			float pulse = 0.5 + 0.5 * sin(t * 5.2 - p.y * 4.7 + sin(p.x * 7.2));
			float molten = 1.0 - smoothstep(0.0, 0.13 + pulse * 0.16, rock.x);
			if (style > 0.5) {
				float track = abs(abs(p.x) - (0.32 + 0.065 * sin(p.y * 9.0 - t * 6.0)) * r);
				molten = max(molten, 1.0 - smoothstep(0.02, 0.14, track));
			}
			rim = vec3(1.0, 0.23, 0.028);
			vec3 crust = vec3(0.049, 0.026, 0.034) * (0.42 + rock.y + fleck * 0.6);
			color = mix(crust, vec3(1.22, 0.095, 0.008), molten * molten);
			color += vec3(0.83, 0.46, 0.04) * line * (0.48 + pulse * 0.52);
			opacity = 0.96;
		} else if (style < 2.5) {
			// Viscous eddies in the depressions between clay clods.
			float churning = 0.5 + 0.5 * cos(22.0 * rock.x + 6.8 * rock.y - t * 3.1);
			rim = vec3(0.69, 0.36, 0.14);
			color = mix(vec3(0.055, 0.021, 0.012), vec3(0.29, 0.125, 0.042), rock.y) * rough;
			color *= 1.0 - line * 0.68;
			color += vec3(0.36, 0.27, 0.15) * smoothstep(0.92, 1.0, churning) * (1.0 - smoothstep(0.07, 0.27, rock.x));
		} else {
			float lane = step(5.5, style);
			float advance = p.y + abs(p.x) * 0.67;
			float sweep = pow(max(0.0, cos(advance * 4.5 - t * 6.1)), 6.0);
			float frozen = smoothstep(0.22, 0.43, rock.y + 0.34 * lane);
			rim = vec3(0.48, 0.92, 1.0);
			color = mix(vec3(0.048, 0.067, 0.095), vec3(0.04, 0.40, 0.58), frozen * rough);
			color += vec3(0.19, 0.32, 0.36) * (sweep * 0.69 + 0.32 * rock.y);
			color = mix(color, rim, line * (0.68 + 0.32 * sweep));
			// A social freeze can continue into a second strip from impact.
			// Leave the teal plates and their rim visible at the shared end.
			opacity = mix(0.78, 0.30 + 0.13 * line, lane);
		}
	} else {
		vec2 q = p / r;
		float flow = p.y - t * 1.65;
		float swash = 6.2 * flow + p.x * p.x * 2.4 + 0.22 * sin(p.x * 11.3 + flow * 3.0);
		if (style > 4.5 && style < 5.5) {
			swash = 13.0 * length(q) + 2.0 * atan(q.y, q.x + 0.0001) + t * 5.0;
		}
		float breaker = 0.5 + 0.5 * sin(swash);
		float lace = smoothstep(0.84, 1.0, breaker) * (0.4 + 0.6 * fleck);
		rim = vec3(0.55, 0.89, 1.0);
		color = mix(vec3(0.006, 0.035, 0.185), vec3(0.03, 0.34, 0.55), breaker);
		opacity = 0.62 + 0.20 * lace;
		if (style > 6.5) {
			// A narrow water cut flashes at its centre as the current passes.
			float cut = abs(q.x + 0.15 * sin(5.5 * flow));
			color = mix(color, vec3(0.98, 0.82, 0.32), (1.0 - smoothstep(0.025, 0.16, cut)) * breaker);
			lace *= 0.26;
		} else if (style > 4.5) {
			rim = vec3(0.68, 0.31, 1.0);
		}
		color = mix(color, rim, lace);
	}
	color = mix(color, rim, edge * (0.34 + 0.35 * fleck));
	ALBEDO = mix(color, rim, range_mark * 0.85);
	ALPHA = max(skin * opacity, 0.30 * range_mark) * smoothstep(0.0, aa, gap) * life.y;
}
"""

static var _surface: PlaneMesh


static func show_on(node: VoxelShape, kind: String, end: Vector3, r: float, age: float, fade: float, bias: float) -> void:
	if DisplayServer.get_name() == "headless" or not node.is_inside_tree():
		return
	var skin := node.get_node_or_null("Terrain") as MeshInstance3D
	if skin == null:
		if _surface == null:
			var shader := Shader.new()
			shader.code = SURFACE
			var mat := ShaderMaterial.new()
			mat.shader = shader
			_surface = PlaneMesh.new()
			_surface.size = Vector2.ONE
			_surface.subdivide_width = 16
			_surface.subdivide_depth = 28
			_surface.material = mat
		skin = MeshInstance3D.new()
		skin.name = "Terrain"
		skin.mesh = _surface
		skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		skin.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		node.add_child(skin)
	var span := maxf(0.0, end.z)
	var track := Vector4(span, r, end.y, float(TYPES[kind]))
	if skin.get_meta("track", Vector4.ZERO) != track:
		skin.set_meta("track", track)
		skin.position = Vector3(0.0, 0.019 - bias, span * 0.5)
		skin.scale = Vector3(2.0 * r, 1.0, span + 2.0 * r)
		skin.extra_cull_margin = absf(end.y) + 0.1
		skin.set_instance_shader_parameter(&"channel", track)
	skin.set_instance_shader_parameter(&"life", Vector2(age, fade))


const Y := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK


static func _cell(out: Array, p: Vector3, width: float, tint: Color, strength := 0.0) -> void:
	out.append(VoxelShape.cube(p, width, tint, strength, 0.0 if strength > 0.0 else 1.0, 0.55))


## Distribute material across the footprint without making concentric bands.
## Static anchors stay put as a vent erupts or a clod subsides.
static func _patch(i: int, n: int, r: float) -> Vector3:
	var angle := float(i) * 2.399963
	return Vector3(cos(angle), 0, sin(angle)) * r * 0.84 * sqrt((i + 0.4) / n)


static func relief(out: Array, kind: String, r: float, age: float, end: Vector3, bias: float, pal: VfxPalette) -> void:
	var floor_at := Y * (0.029 - bias)
	var stone := pal.color("earth", "matter")
	var glow := pal.color("fire", "body")
	var foam := pal.color("water", "core")
	var deep := pal.color("water", "body")
	var blue := pal.color("water", "accent")
	var frost := pal.color("ice", "body")
	var ice := pal.color("ice", "accent")
	var ph := age * TAU
	match kind:
		"magma_pool", "magma_roll":
			var crust := pal.color("fire", "matter")
			var coal := pal.color("fire", "edge")
			for i in 19:
				var p := floor_at + _patch(i, 19, r)
				var w := r * (0.09 + 0.036 * (i % 3))
				var u := fposmod(age * 1.24 + i * 0.382, 1.0)
				var plume := 4.0 * u * (1.0 - u)
				_cell(out, p, w, crust.lerp(stone, i % 4 * 0.10))
				_cell(out, p + X * (0.51 * w), w * 0.69, coal, 0.69 + 0.56 * plume)
				if i % 3 != 0:
					continue
				for j in 4:
					var d := j / 3.0
					var q := p - X * w * 0.44 + Y * (w * 0.52 + d * plume * 0.35) + Z * d * d * 0.095
					_cell(out, q, w * (0.88 - d * 0.55), glow if j < 2 else coal, 1.56 - d * 0.38)
				_cell(out, p + X * (u * 0.18) + Y * (0.08 + plume * 0.72), w * 0.35, glow, 1.96)
			if kind == "magma_roll":
				var hub := floor_at + Y * 0.35
				_cell(out, hub, 0.46, coal, 1.07)
				for i in 22:
					var h := (i + 0.5) / 11.0 - 1.0
					var radius := sqrt(1.0 - h * h)
					var angle := 2.4 * i + ph * 1.2
					var d := Vector3(h, cos(angle) * radius, sin(angle) * radius)
					_cell(out, hub + d * 0.29, 0.155, crust.lerp(stone, 0.25))
					if i % 2 == 0:
						_cell(out, hub + d * 0.37, 0.081, glow, 1.58)
		"mud_pool":
			var clay := pal.color("earth", "body")
			var wet := pal.color("earth", "light")
			for i in 22:
				var p := floor_at + _patch(i, 22, r)
				var w := r * (0.077 + 0.023 * (i % 4))
				_cell(out, p - Y * 0.034, w, clay.lerp(stone, 0.1 * (i % 4)))
				_cell(out, p + Z * w * 0.6, w * 0.52, wet, 0.46)
				if i % 2 == 0:
					var u := fposmod(age * 0.79 + i * 0.371, 1.0)
					var rise := sin(u * PI) * (0.18 + w * 0.48)
					for j in 3:
						var q := p + Y * rise * (j / 2.0) + X * w * 0.47
						_cell(out, q, w * (0.85 - j * 0.16), clay.lerp(wet, j * 0.19), 0.8)
					var droplet := fposmod(u + 0.38, 1.0)
					_cell(out, p + Y * sin(droplet * PI) * 0.38 - Z * droplet * 0.14, w * 0.36, wet, 0.78)
		"permafrost":
			# Broad grey basalt in the gaps, with narrow branching ice spurs.
			for i in 17:
				var p := floor_at + _patch(i, 17, r)
				var width := 0.14 + 0.03 * (i % 4)
				_cell(out, p, width, stone)
				var vector := Vector3(sin(i * 2.4), 2.3, cos(i * 2.4))
				var rise := smoothstep(0.0, 0.36, age + 0.08 - i * 0.008)
				var length := (0.11 + 0.032 * (i % 5)) * rise
				for j in 5:
					var tip := p + vector * length * (j / 4.0)
					var w := width * (0.85 - 0.15 * j)
					_cell(out, tip, w, frost.lerp(ice, j * 0.21), 0.7 + j * 0.12)
					if j in [1, 2, 3]:
						_cell(out, tip - X * (j * 0.046), w * 0.63, ice, 0.78 + 0.32 * sin(ph + i))
		"torrent":
			# Curved breakers curl forward along the cast axis. Their tips
			# separate into a thin, ballistic spray beyond the foam.
			for i in 2:
				var u := fposmod(age * 0.64 + i * 0.5 + 0.16, 1.0)
				var z := r * (u * 1.40 - 0.68)
				var swell := sin(PI * u)
				for j in range(-9, 10):
					var side := j / 9.0
					var width := clampf(r * 0.083, 0.055, 0.17)
					var p := floor_at + Vector3(side * r * (0.43 + swell * 0.31), 0.0, z - side * side * r * 0.16)
					var h := swell * (0.35 + 0.12 * sin(3 * ph + j)) * (1.0 - 0.59 * side * side)
					for k in 4:
						var a := k / 3.0
						var q := p + Y * h * a + Z * h * a * a * 0.45
						_cell(out, q, width * (1.05 - a * 0.30), deep.lerp(blue, a), 0.63 + a * 0.36)
					_cell(out, p + Y * (h + 0.056) + Z * h * 0.59, width * (0.52 + 0.23 * cos(j)), foam, 1.07)
					if j % 2 == 0:
						var drop := fposmod(u * 2.4 + j * 0.33, 1.0)
						_cell(out, p + Y * (h + sin(drop * PI) * 0.23) + Z * (h * 0.57 + drop * 0.27), width * 0.39, foam, 0.94)
		"move_pool":
			var grip := pal.color("telekinesis", "body")
			for i in 3:
				for j in 21:
					var t := j / 20.0
					var angle := 2.094 * i - ph * 0.91 + t * 2.5
					var d := Vector3(cos(angle), 0.0, sin(angle))
					var p := floor_at + d * r * (0.82 - t * 0.65) + Y * (0.12 + t * 0.48 + sin(ph + i) * 0.08)
					_cell(out, p, r * (0.055 + 0.087 * t), deep.lerp(blue, t), 0.89)
					_cell(out, p - Y * (0.048 + 0.085 * t), r * 0.053, grip, 1.23)
					if j % 3 == 0:
						_cell(out, p + Y * 0.15, r * 0.067, foam, 1.07)
		"wet_line", "freeze_lane":
			# Samples are bounded even across the longest sight line. Follow
			# both endpoints, including the drop from a step to the floor.
			var frozen := kind == "freeze_lane"
			var count := clampi(ceili(end.length() / (0.26 if frozen else 0.19)), 4, 62)
			for i in count:
				var p := floor_at + end * ((i + 0.5) / count)
				var sign_x := 1.0 if i % 2 else -1.0
				var side := X * sign_x * r * (0.55 + 0.21 * sin(i * 2.4))
				var sweep := pow(maxf(0.0, cos(4.5 * p.z - ph)), 4.0)
				if frozen:
					# A broken fringe leaves the centre open to the social ice.
					var spike := side * 0.28 + Y * (0.065 + 0.083 * (i % 3))
					for j in 3:
						_cell(out, p + side + spike * j * 0.5, r * (0.20 - j * 0.049), ice if j == 2 else frost, 0.72 + 0.39 * sweep)
				else:
					_cell(out, p + side * 0.58, r * 0.36, blue, 0.73)
					_cell(out, p + Y * (0.04 + sweep * 0.11) + side, r * 0.22, foam, 0.82)
					if sweep > 0.36:
						_cell(out, p - side * 0.72 + Y * sweep * 0.21, r * 0.29, pal.color("blades", "core"), 1.2)
