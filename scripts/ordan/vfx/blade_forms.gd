extends RefCounted
## Shared cut for the Blades endings (DESIGN, "להבים"). The lit rim is the leading edge.
## Dark steel behind it keeps the profile legible against pale walls, even without bloom.
## All geometry goes into the form's existing multimesh. No additional lights or nodes.

static func crescent(out: Array, tip: Vector3, tangent: Vector3, forward: Vector3,
		width: float, glint: float, gain: float, pal: VfxPalette) -> void:
	if width <= 0.01 or gain <= 0.0:
		return
	var B := VfxData.dict("vfx.blades.edge")
	var half := clampi(ceili(width / float(B.pitch_m)), int(B.min_samples), int(B.max_samples))
	var v := width / float(half * 2)
	var steel := pal.color("blades", "matter")
	var gold := pal.color("blades", "core")
	var edge := pal.color("blades", "edge")
	var shine := roundi(glint * float(half))
	for i in range(-half, half + 1):
		var u := float(i) / float(half)
		var p := tip + tangent * (float(i) * v) - forward * (u * u * width * float(B.curve))
		var bright := i == shine
		var sz := v * gain * float(B.glint_k if bright else B.edge_k)
		var energy := float(B.glint_e if bright else B.edge_e) * gain
		out.append(VoxelShape.cube(p, sz, edge if bright else gold, energy, float(B.edge_bevel)))
		if absi(i) < half:
			out.append(VoxelShape.cube(p - forward * v, v * float(B.spine_k) * gain, steel, 0.0, float(B.bevel), float(B.sheen)))


## A fixed number of arcs keeps each blade traceable while the radius changes. Opposite
## winding and inward-facing edges make a trap close, versus an outward-moving wave.
static func ring(out: Array, center: Vector3, radius: float, count: int, turns: float,
		inward: bool, gain: float, pal: VfxPalette) -> void:
	if radius <= 0.01 or gain <= 0.0:
		return
	var B := VfxData.dict("vfx.blades.ring")
	var width := TAU * radius * float(B.coverage) / float(count)
	for i in count:
		var delay := float(i % int(B.fade_groups)) * float(B.stagger)
		var scale := maxf(0.0, (gain - delay) / (1.0 - delay))
		if scale <= 0.0:
			continue
		var th := TAU * (turns + float(i) / float(count))
		var d := Vector3(cos(th), 0.0, sin(th))
		var tg := Vector3(-d.z, 0.0, d.x)
		var cut := (-d if inward else d) + tg * float(B.rake)
		var across := tg + Vector3.UP * float(B.tilt) * (1.0 if i % 2 == 0 else -1.0)
		var gleam := fposmod(turns * float(B.sweep) + float(i) * float(B.phase), float(B.cycle)) - 1.0
		crescent(out, center + d * radius, across.normalized(), cut.normalized(), width, gleam, scale, pal)
