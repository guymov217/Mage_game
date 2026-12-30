extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, DE.
const BATCH_DE := ["emerald_lens", "gem_seal", "force_guard", "force_ram", "sure_hand", "high_draw"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_DE)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_DE)
