export const meta = {
  name: 'ordan-hud-and-hub',
  description: 'Guy: invest a lot in the HUD and the academy hub, never cluttered. UI/UX director sets the minimal mostly-diegetic HUD and the hub plan with mockups; the academy hub is built as a walkable map (great hall to find a duel, library, lab, wand house, towers); UI + environment critics judge; fix loop',
  phases: [
    { title: 'Direction', detail: 'HUD inventory + hub plan + mockups' },
    { title: 'Hub build', detail: 'the academy hub map' },
    { title: 'Critics', detail: 'UI/clutter critic + environment critic' },
    { title: 'Fix', detail: 'fix and re-judge' },
  ],
}

const SP = '/tmp/claude-0/s/000975821764/scratchpad'
const WT = '/home/user/work/hub'
const BR = 'ui/hud-and-hub'
const COMMON = `
CONTEXT: Ordan (Godot 4.7.2, GDScript, Jolt 120 Hz), repo https://github.com/guymov217/Mage_game; main checkout /home/user/mage_game is READ-ONLY for you.
Guy's order: invest a lot in the HUD and in the academy HUB, BUT never cluttered and no unnecessary displays. Read /home/user/mage_game/CLAUDE.md
(rules: HUD AND THE ACADEMY HUB..., EVERYTHING IN A MAP BREAKS, effects first-class, 16 languages for every player-readable line via Loc.t() and
i18n/*.json, no Hebrew in the game, no magic numbers, deterministic) and docs/DESIGN.md (Hebrew): "ממשק" (no health bar; body read from the robe and
wounds; mana as the glow at the wand tip; the menu is the academy itself - walk to the great hall to find a duel), the academy places (הספרייה: the
spellbook, duel recordings, glyph lessons; מגדל המעבדה: combination lab on dummies; בית השרביטים: building/repairing wands; five towers per school
family with a short trial per school), build step 12 "ממשק" (menus, battle display: mana, Ward durability, dash charges; book, lab, lobby,
settings, apprentice guide line, 16 languages; every screen keyboard+gamepad), the new "צייר, ואז כוון" section (charged orb at the wand tip,
1.5 s, reticle shows the form), Ward, dash (2 charges), the 90 s round and the final test at 60 s, foe's glyph readability.
Current HUD (phase 2, branch phase2/casting at /home/user/work/phase2, read-only): two bars bottom-left (mana blue, focus gold, pale part = last
cost), spell name labels in the world (critic: they outshout the magic and linger), a rune crosshair. Effects critique: ${SP}/effects_polish_1.md.
Environment art bar: /home/user/work/env/docs/style/environment_bar.md (read-only; the env and library workflows own scripts/ordan/courtyard.gd,
the existing files in scripts/ordan/maps/*, docs/maps/courtyard_dressing.md, docs/maps/great_library.md - do not edit those). The destruction
system is being built on maps/everything-breaks (/home/user/work/breaks, read-only): use its API if ready, else make hub props plain Breakables and
note the conversion.
Tools: G=/opt/godot/Godot_v4.7.2-stable_linux.x86_64; suites $G --headless --path . --script res://tests/run_suites.gd; renders:
VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 --fixed-fps 30 [--write-movie x.avi],
ffmpeg to H.264. The machine is loaded: short renders.
Work tree ${WT} on ${BR} (create from main: git clone /home/user/mage_game ${WT}; origin = the GitHub URL main uses). Commits end with:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
Push (git push -u origin ${BR}, retry up to 4 times). No model names in the repo. Never touch main.`

const OUT = { type: 'object', properties: {
  summary: { type: 'string' }, deliverables: { type: 'array', items: { type: 'string' } },
  commits: { type: 'array', items: { type: 'string' } }, open_issues: { type: 'array', items: { type: 'string' } } },
  required: ['summary', 'deliverables'] }
const VERDICT = { type: 'object', properties: {
  pass: { type: 'boolean' }, scores: { type: 'string' },
  findings: { type: 'array', items: { type: 'object', properties: {
    priority: { type: 'string' }, problem: { type: 'string' }, evidence: { type: 'string' }, fix: { type: 'string' } },
    required: ['priority', 'problem', 'evidence', 'fix'] } },
  best: { type: 'string' } }, required: ['pass', 'findings'] }

phase('Direction')
const dir = await agent(`${COMMON}

YOUR JOB: UI/UX + ART DIRECTOR. Create the work tree/branch. Write docs/style/hud_hub.md (English):
PART A - THE DUEL HUD. Start from the question "what can the player NOT read from the world?" and keep only that on screen. Inventory every candidate (mana, focus, charged-spell timer, Ward durability, dash charges, round timer, final-test warning, score/rounds, foe state, injuries, hit markers, damage direction, tracking-lock warning (red symbol over your head per DESIGN), spell names, crosshair/reticle per form, apprentice guide line, ping/network) and decide for each: diegetic in the world (wand-tip mana glow, fuse ring around the charged orb, cracks on the Ward itself, glowing boot runes for dash charges, robe/wounds for health...), minimal screen element, or nothing. Hard budget: at most 3 small screen elements visible in a calm moment, none in the centre 40% except the crosshair/reticle; everything fades when not changing. Spell names: decide when/where/how small they are (the critic said they outshout the magic) - e.g. tiny, for the caster only, after the effect, or only in recordings. Typography for 16 languages incl. CJK/Thai/Cyrillic (font stack, min sizes at 1080p and the Steam Deck), colour-blind safety, gamepad. States: calm, drawing, charged, hit, low mana, Ward broken, final test, round end.
PART B - THE ACADEMY HUB (the menu is the academy). Layout plan (a compact, walkable night academy: an entrance court where you spawn, the GREAT HALL to find/join a duel (a duel board / portal arch with queues as physical objects), the LIBRARY (the spellbook as a book you open; glyph lessons), the LAB tower door (combination lab on dummies), the WAND HOUSE (workshop), the FIVE TOWERS' doors around (one per school family; trials later), a practice yard to cast freely (things break - and the academy repairs them over seconds, a visible effect), settings/quit via a minimal pause overlay (the only flat menu), friends/party later. Walking times (<= 15 s from spawn to the great hall), signage without words (icons, light, banners per family), how a new player is guided (light, sound, the apprentice), performance budget, how text appears when needed (diegetic plaques with Loc text in 16 languages, large enough).
Make MOCKUPS: ${SP}/shots/hud_mock_states.png (the duel HUD in 6 states as paintovers on real frames from /home/user/mage_game/screens or ${SP}/shots), ${SP}/shots/hub_plan.png (top-down plan with walking paths and places), ${SP}/shots/hub_concept.png (an eye-level concept of the entrance court and the great hall). Commit, push.`, { label: 'UI/UX director: HUD + hub plan', phase: 'Direction', schema: OUT, effort: 'high' })

phase('Hub build')
let hub = await agent(`${COMMON}

YOUR JOB: HUB BUILDER. Read ${WT}/docs/style/hud_hub.md (director: ${dir ? dir.summary.slice(0, 2000) : ''}). Build the academy hub as a walkable map in new files (e.g. scripts/ordan/maps/academy_hub.gd + its art via a NEW art tool file or new functions, new tests): the entrance court, the great hall with the physical duel board/portal (interaction: walk up, a prompt glyph appears, pressing the use key starts a local duel vs a dummy/bot placeholder in the Duel Courtyard - wire as far as the existing game allows, else a clear stub), the library entrance with the spellbook lectern (opening it shows a placeholder book page with Loc text in all 16 languages), the lab door, the wand house, the five tower doors with family banners, the practice yard (cast freely; broken props repair themselves over seconds with a visible effect), the minimal pause overlay (settings/quit, Loc in 16 languages, keyboard+gamepad). Night academy look at the environment bar's level (lighting, set dressing, readable paths, no clutter). Wizards walk it with the real wizard and magister camera. Tests: spawn-to-great-hall walking time <= 15 s along the path, every interaction reachable, no Hebrew, every string in all 16 languages (test_loc), performance counts. Probe: scripts/main.gd -- --probe academy_hub. Deliverables (copy to ${SP}/shots/ and ${WT}/screens/): hub_overview.png, hub_entrance.png, hub_great_hall.png, hub_walk.mp4 (<= 15 s, walking from spawn to the duel board and opening it), hub_practice_repair.mp4 (<= 8 s, a prop broken by a spell and repairing). Commit, push.`, { label: 'build: academy hub', phase: 'Hub build', schema: OUT, effort: 'high' })

async function critics(round, h) {
  return await parallel([
    () => agent(`${COMMON}

YOUR JOB: INDEPENDENT UI/UX CRITIC, round ${round} (you built none of it). Judge the HUD plan and mockups (${SP}/shots/hud_mock_states.png, docs/style/hud_hub.md) and the hub's interactions/overlay/plaques (${JSON.stringify((h && h.deliverables) || [])}) for: clutter (Guy: never crowded, no unnecessary display - count elements per state), what is shown that the world already tells (cut it), readability at 1080p and on a Steam Deck-sized screen, the 16 languages (render the longest strings in de/ru/th/ja/zh into the plaques and the overlay; nothing cut or overflowing), colour-blind, gamepad/keyboard flow, the new-player path in the hub (can someone find a duel in 15 s without words?). Score 1-5 each; anything under 4 is a finding with a concrete fix.`, { label: `UI critic r${round}`, phase: 'Critics', schema: VERDICT, effort: 'high' }),
    () => agent(`${COMMON}

YOUR JOB: INDEPENDENT ENVIRONMENT CRITIC, round ${round} (you built none of it). Judge the academy hub (${JSON.stringify((h && h.deliverables) || [])}; render your own extra views with --probe academy_hub as needed, short) against /home/user/work/env/docs/style/environment_bar.md: composition, lighting (night academy, warm vs cool), set dressing density without clutter, wayfinding by light and landmarks, scale vs the wizard, material quality, the repair effect, performance counts, everything-breaks compliance. Score 1-5; anything under 4 is a finding with a concrete fix.`, { label: `env critic r${round}`, phase: 'Critics', schema: VERDICT, effort: 'high' }),
  ])
}

let v = await critics(1, hub)
for (let round = 1; round <= 2; round++) {
  if (v.filter(Boolean).length === 2 && v.every(x => x && x.pass)) { log('Critics passed at round ' + round); break }
  phase('Fix')
  hub = await agent(`${COMMON}

YOUR JOB: fix round ${round}. Fix every finding (P1 first) in ${WT} - the HUD doc/mockups and the hub - keeping what the critics called best:
UI: ${JSON.stringify(v[0]).slice(0, 8000)}
ENV: ${JSON.stringify(v[1]).slice(0, 8000)}
Re-render deliverables with the same names (${SP}/shots/ and ${WT}/screens/), commit, push, report.`, { label: `fix r${round}`, phase: 'Fix', schema: OUT, effort: 'high' })
  v = await critics(round + 1, hub)
}
return { dir, hub, critics: v }