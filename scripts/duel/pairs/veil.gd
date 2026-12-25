extends MeshInstance3D
## What a blinded player sees on his own screen: rime over the middle of the view. One soft rise, a hold, one long fade.
## Never opaque, never at the edges, never flickering: he still sees where the walls are, and nothing strobes.
## It is drawn over the solid world and under everything that glows (render_priority): the line he draws stays above it,
## and so does the HUD, so a blinded man can still cast.
const LOOK := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
uniform float level = 0.0;
uniform float clear_from = 0.45;
uniform vec4 rime : source_color = vec4(0.80, 0.90, 0.95, 1.0);
float cell(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	// (blocks, like all ice here)
	vec2 grid = vec2(64.0, 36.0);
	vec2 b = (floor(SCREEN_UV * grid) + 0.5) / grid;
	float d = length((b - 0.5) * vec2(1.25, 1.0)) * 2.0 + (cell(floor(SCREEN_UV * grid)) - 0.5) * 0.16;
	ALBEDO = rime.rgb;
	ALPHA = level * (1.0 - smoothstep(clear_from, 1.0, d));
}
"""
const UNDER_THE_LINE := -20
var cfg: Dictionary
var duel: DuelMatch
var victim: Fighter
var t := 0.0
var span := 1.0
var top := 0.42                       # (blended in linear light: 0.42 looks like 60 % on the screen)


## Only the blinded player's own screen: `f` must be the wizard of the seat this machine plays.
static func mine(duel_: DuelMatch, f: Fighter) -> bool:
	return is_instance_valid(f) and duel_.wizard(int(duel_.opts.get("local_slot", 0))).f == f


static func over(home: Node, duel_: DuelMatch, f: Fighter, cfg_: Dictionary, secs: float, calm: bool) -> MeshInstance3D:
	var v: MeshInstance3D = load("res://scripts/duel/pairs/veil.gd").new()
	v.name = "SnowVeil"
	v.cfg = cfg_
	v.duel = duel_
	v.victim = f
	v.span = secs
	v.top = float(cfg_.veil_calm_top if calm else cfg_.veil_top)
	home.add_child(v)
	return v


func _ready() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	mesh = quad
	custom_aabb = AABB(Vector3.ONE * -1000.0, Vector3.ONE * 2000.0)     # (it is on the screen wherever he looks)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = LOOK
	m.render_priority = UNDER_THE_LINE
	m.set_shader_parameter("clear_from", float(cfg.veil_clear_from))
	material_override = m


## 0..top at `at` seconds.
func level(at: float) -> float:
	var rise := float(cfg.veil_rise_s)
	var hold := maxf(rise, span * float(cfg.veil_hold_k))
	return top * smoothstep(0.0, rise, at) * (1.0 - smoothstep(hold, span, at))


func _physics_process(dt: float) -> void:
	t += dt
	(material_override as ShaderMaterial).set_shader_parameter("level", level(t))
	if t >= span or not is_instance_valid(victim) or not victim.alive or not is_instance_valid(duel) or duel.phase != "fight":
		visible = false
		queue_free()
