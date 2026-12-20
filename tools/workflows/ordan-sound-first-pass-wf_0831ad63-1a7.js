export const meta = {
  name: 'ordan-sound-first-pass',
  description: 'Ordan sound, first pass: wizard voices (quiet wordless mumbling, breaths, efforts, pain) built from real CC0 human recordings, synthesized/CC0 effects, the in-game sound system and hooks; verify and fix. ElevenLabs effects and music come later.',
  phases: [
    { title: 'Build', detail: 'voices (real recordings) and synth/CC0 effects, in parallel' },
    { title: 'Integrate', detail: 'sound system, hooks, courtyard acoustics, demo video and reels' },
    { title: 'Verify', detail: 'independent check' },
    { title: 'Fix', detail: 'fix the findings' },
  ],
}

const G = '/opt/godot/Godot_v4.7.2-stable_linux.x86_64'
const SCR = '/home/user/mage_game/screens'
const COMMON = `
PROJECT: ORDAN (Godot 4.7.2 physics wizard duels in voxels, a night academy courtyard). Design doc docs/DESIGN.md (Hebrew; sound is the "סאונד" agent row of "סוכני הבנייה" plus wherever the doc mentions sound: the drawing sound rising with the charge, Ward, hits, breaking, the perfect-cast bell, music). Read /home/user/mage_game/CLAUDE.md first; binding here: the SOUND SOURCES rule (human voices NEVER AI, NEVER text-to-speech: built by our own tools from real CC0 / public-domain human recordings; ElevenLabs is NOT to be used in this workflow at all), every file's source and licence in art/CREDITS.md, no Hebrew a player can see, deterministic (sound must never touch physics or the game RNG: own RNG), numbers in data/tuning.json (impl:true).
THE OWNER'S VOICE ORDERS (exact): the characters must NOT speak any language; they MUMBLE, relatively quietly. They must not sound like "silly AI actors with TikTok voices": real, restrained, close, human; a wizard is a scholar, not a gladiator: no roars, no barbarian shouts.
WRECKSMITH (read-only, /home/user/guymov217/voxel_arena): its voices were built from real CC0 recordings by tools/build_voices.py + clean_voices.py (+ match_voices.py, sound_audit.py), sources in art/CREDITS.md (Warfork player voices CC0 and The Motion Monkey vocal pack CC0 via github.com/lavenderdotpet/cc0-public-domain-sounds; hoffspot/conquest CC0 cuts). Its audio (art/audio/clash, pots, voices, music) is already copied into Ordan; Ordan's wizards must NOT use the gladiator voice takes as they are.
NETWORK: github.com, raw.githubusercontent.com, codeload.github.com, api.github.com and package registries (pip/npm) are reachable; most other sites are not (no freesound, opengameart, archive.org, kenney.nl, huggingface). Search GitHub (api.github.com search) for CC0 / public-domain recordings and VERIFY each licence file before using anything; record source URL, commit and licence. Tools: python3 with numpy/scipy (pip install what you need, e.g. librosa, soundfile, pyworld or parselmouth for analysis/formant-preserving work), ffmpeg (check for rubberband; install the rubberband CLI via apt or pip if missing).
YOU CANNOT HEAR: judge audio by measurement and by LOOKING at spectrogram PNGs you render (Read them): loudness (ffmpeg ebur128 LUFS, true peak), duration, onset, f0 contour and range (per identity), jitter/shimmer, spectral centroid, noise floor, clipping, the artefacts of bad pitch/time stretching (warble/phasiness: compare spectrograms before/after), loop seams (cross-correlation at the joint).
COMMIT messages end with:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
NEVER modify /home/user/guymov217/voxel_arena or /home/user/mage_game except writing final deliverables into ${SCR}/ (audio reels into ${SCR}/audio/). Drafts for the lead go to /tmp/claude-0/s/000975821764/scratchpad/shots/ .
`

const VOICES = `
WORKSPACE: \`git clone -q /home/user/mage_game /home/user/work/voices 2>/dev/null || true; cd /home/user/work/voices; git checkout -B sound/voices 2>/dev/null || git checkout sound/voices\`. Work only there; write audio under art/audio/wizard_voices/ and tools/build_wizard_voices.py (+ its README section in art/CREDITS.md).
YOUR TASK: THE WIZARDS' VOICES, from real human recordings only.
1. SOURCES: find CC0 / public-domain HUMAN recordings reachable from here: the pools Wrecksmith used (verify), plus public-domain / CC0 SPEECH in several languages (for the mumble's raw syllables) and breaths/efforts/pain vocalizations. Verify every licence; list everything.
2. THE MUMBLE (the main voice of casting): while a wizard draws, he murmurs under his breath, quietly, close, in NO language: build it from real speech cut into syllables/demi-syllables, re-sequenced across speakers and languages (and partly reversed / re-ordered) so no word of any language survives, then shaped into a natural murmured prosody (phrases of 2-6 "syllables", soft onsets, the pitch falling at phrase ends, breathy, lips-close, low level: dark, lowpassed, mostly voiced-whisper). It must sound like a real person muttering a formula, not gibberish robots, not chipmunks, not a TikTok effect. Make: per identity a seamless-ish bed of murmur phrases (e.g. 12-20 phrases each 0.6-2.5 s) that the game strings together while drawing; slightly more intense variants for a charged (large/strong) stroke; a final short exhale/word-like breath at release.
3. NON-VERBAL SET per identity: draw-in breath (start of a stroke), release exhale/effort (small, medium, large spell; a large one a firm voiced "hh-uh" effort, never a roar), strain while holding a Beam (loop-able), pain light / heavy, burn (sharp pain), cold gasp, a limb lost (a real cry, short), exhausted panting (low mana loop), death (quiet, final). 3-5 takes each.
4. THREE IDENTITIES (match data/wizard_identities.json: the young adept, the scholar, the old master): different speakers or careful formant-preserving pitch/age shaping (the master older: lower, breathier, slight tremor, slower; the adept lighter, quicker). Never chipmunk or demon effects. Distinct from Wrecksmith's gladiators (compare and report).
5. QUALITY: clean (no clipping, low noise floor, no warble), loudness targets (mumble about -30 to -26 LUFS-short-term relative to efforts at about -20: the mumble is QUIET), consistent across identities. Render spectrograms of a sample of each and LOOK.
6. Deliverables: ${SCR}/audio/wizard_voices_reel.mp3 (each identity in turn: 6 s of mumble, then the non-verbal set with short gaps; a 0.5 s tone-free gap between groups) and ${SCR}/audio/wizard_voices_reel.png (its spectrogram with English labels). Commit.
Return: sources with licences, the method, measured numbers per identity (f0 ranges, LUFS, duration stats), honest weaknesses (what may still sound synthetic and why), file list.`

const SFX = `
WORKSPACE: \`git clone -q /home/user/mage_game /home/user/work/sfx 2>/dev/null || true; cd /home/user/work/sfx; git checkout -B sound/sfx 2>/dev/null || git checkout sound/sfx\`. Work only there; write under art/audio/sfx/ and tools/gen_sfx.py (+ CREDITS entries).
YOUR TASK: THE EFFECTS THAT ARE BEST MADE BY SYNTHESIS OR REAL CC0 RECORDINGS (the per-school spell sounds and the music will come later from ElevenLabs; do NOT make those now, except a quiet neutral placeholder cast/impact so the game has something).
1. DRAWING (synthesis, our own): the wand's drawing hum, a seamless loop whose pitch/brightness/level rise with the charge (doc: "צליל ציור שעולה עם הטעינה"; design it as layers or parameters the game drives); spark crackle ticks at the pen; the lock click (a soft rune "tik" when the aim locks); the cancel fizzle (the grey trace: a dying sputter); the perfect-cast bell (an additive bell with real-bell partials, warm, short, not a UI ding); a misfire/mixture sputter; Ward hum loop and Ward crack (for later). Elegant, magical, quiet enough to sit under the voices.
2. WORLD (real CC0 recordings, processed): footsteps of soft boots on stone flagstones (8+ variations), robe cloth swish (movement, turn, sudden), torch flame crackle loop, fountain water loop, night courtyard ambience bed (very quiet: air, distant wind, a far owl at most), stone/marble column: crack, topple groan, heavy crash, rubble settle; wood screen hit and wood burning crackle. Reuse Wrecksmith's CC0 clash/pots sounds where they fit (check their CREDITS).
3. BODY: flesh hit / bone crack / sever: reuse Wrecksmith's existing sounds where they exist and fit; list which.
4. QUALITY: loops seamless (prove at the joint), loudness normalized per category (table), no clipping; render spectrograms of a sample and LOOK.
5. Deliverables: ${SCR}/audio/sfx_reel.mp3 (every effect in turn with short gaps, grouped) and ${SCR}/audio/sfx_reel.png (spectrogram with English labels). Commit.
Return: sources and licences, method, the loudness table, honest weaknesses, file list.`

const INTEGRATE = (v, s) => `
WORKSPACE: \`git clone -q /home/user/mage_game /home/user/work/sound 2>/dev/null || true; cd /home/user/work/sound; git checkout -B sound/first-pass 2>/dev/null || git checkout sound/first-pass\`, then pull both builders' branches: \`git pull -q --no-edit /home/user/work/voices sound/voices && git pull -q --no-edit /home/user/work/sfx sound/sfx\` (resolve CREDITS conflicts by keeping both).
PARALLEL WORK (do not touch their files more than a hook line): phase 2 casting in /home/user/work/phase2 (Caster, mana, cancel; caster_input.gd, wand_trace.gd, caster*.gd), the conducting arm in /home/user/work/arm (wand_conduct.gd), phase 3 foundations in /home/user/work/p3 (breakable topple, scripts/spells/). Your base is main. Put everything in NEW files (scripts/ordan/sound_director.gd, data/sounds.json, default_bus_layout) and connect to existing SIGNALS (CasterInput stroke started/sample/released/cancelled, Breakable events, Fighter hit/death/sever if they exist; if a signal is missing, add the smallest emit in the source and list it in merge notes).
YOUR TASK: THE SOUND SYSTEM.
1. data/sounds.json: every event -> files (takes), volume, pitch jitter, bus, 3D or not, max instances, cooldown; slots left for the ElevenLabs per-school spell sounds and music (marked pending, falling back to the neutral placeholder or silence).
2. SoundDirector: positional AudioStreamPlayer3D pool, buses (Master, Voices, Sfx, Ambience, Music) and the courtyard's stone reverb (a short bright stone slap + medium tail) on Sfx/Voices sends; the drawing hum driven live by the stroke (charge -> pitch/level), the MUMBLE strung from phrases while a wizard draws (its intensity follows the stroke's size/charge, it stops with a soft breath at release, a cut-off at cancel), breaths/efforts/pain/death per the wizard's identity, footsteps from the feet's contacts (or the walk cycle), cloth on fast turns, ambience beds (torches near their positions, the fountain at its position, the night bed), column crack/topple/crash. Its own RNG; never affects physics or determinism (prove: the court probe HASH and the magister probe STROKE md5 are unchanged with sound on).
3. Tests (gate: add to tests/GATE.txt, raise GATE.min): every event in sounds.json resolves to existing files; per-identity voice sets complete; no file with an ElevenLabs or TTS source among human voices (from CREDITS / a manifest); determinism unchanged; a headless run of a cast plays the expected event sequence (lock -> hum+mumble -> release breath) without errors.
4. DEMO: ${SCR}/stage_sound_demo.mp4 (10-15 s WITH AUDIO: Godot Movie Maker records audio into the AVI; encode with \`-c:v libx264 -pix_fmt yuv420p -crf 20 -c:a aac -b:a 160k\`): the courtyard at night (torches, fountain), a wizard walks a few steps, aims, locks, draws an M while murmuring, releases, draws again and cancels (fizzle), a column is struck and topples (crack, groan, crash); the camera close enough to hear him. Render: \`VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" ${G} --path . --resolution 1600x900 --fixed-fps 30 --write-movie out.avi ...\` (the machine is busy: timeout 2400+). Also extract the demo's audio to ${SCR}/audio/stage_sound_demo.mp3 and render its spectrogram ${SCR}/audio/stage_sound_demo.png with English event labels; LOOK at it and at a few video frames.
5. Run the full physics gate (\`sh tools/gate.sh\`) and the Ordan suites (\`${G} --headless --path . --script res://tests/run_suites.gd\`). Commit.
VOICES BUILDER REPORT: ${String(v).slice(0, 5000)}
SFX BUILDER REPORT: ${String(s).slice(0, 5000)}
Return: files, event list, measured mix levels in the demo (LUFS per bus), gate counts, honest judgement, merge notes.`

const FINDINGS = {
  type: 'object',
  properties: {
    tests_run: { type: 'string' }, audio_reviewed: { type: 'string' },
    findings: { type: 'array', items: { type: 'object', properties: {
      severity: { type: 'string', enum: ['blocker', 'major', 'minor', 'cosmetic'] },
      title: { type: 'string' }, evidence: { type: 'string' } }, required: ['severity', 'title', 'evidence'] } },
  },
  required: ['tests_run', 'audio_reviewed', 'findings'],
}

phase('Build')
const [v, s] = await parallel([
  () => agent(COMMON + VOICES, { label: 'build:voices', phase: 'Build' }),
  () => agent(COMMON + SFX, { label: 'build:sfx', phase: 'Build' }),
])
phase('Integrate')
const i = await agent(COMMON + INTEGRATE(v, s), { label: 'integrate:sound', phase: 'Integrate' })
phase('Verify')
const ver = await agent(`${COMMON}
YOU ARE AN INDEPENDENT VERIFIER of Ordan's first sound pass on branch sound/first-pass in /home/user/work/sound (cd there; do not change system code; you MAY add tests/test_verify_sound*.gd and commit them).
Reports to check, not trust:
VOICES: ${String(v).slice(0, 4000)}
SFX: ${String(s).slice(0, 4000)}
INTEGRATION: ${String(i).slice(0, 5000)}
Check: LICENCES: open every source's licence file yourself (CC0 / public domain really, the exact files used); no human voice from AI/TTS/ElevenLabs. THE MUMBLE: no language: cut out 20 random 1 s windows and check, by syllable boundaries and spectra, that no long natural-speech run (> ~2 syllables from one source utterance in order) survives; it is quiet relative to efforts (LUFS); prosody natural (f0 contours falling at phrase ends, no robotic constant pitch, no clicks at joints: look at waveform joints). Voices: per identity distinct f0/formants, no chipmunk/demon, no warble (spectrograms). SFX: loops seamless, levels consistent, the bell inharmonic like a real bell. Integration: run the gate and suites; determinism hashes unchanged; the demo video has audio (ffprobe), events happen at the right moments (onsets vs. the video frames). Look at every PNG you render.
Return findings with severity and evidence.`, { label: 'verify:sound', phase: 'Verify', schema: FINDINGS })
phase('Fix')
const real = (ver && ver.findings || []).filter(f => f.severity !== 'cosmetic')
const f = await agent(`${COMMON}
You are the BUILDER of Ordan's first sound pass on branch sound/first-pass in /home/user/work/sound (cd there; the voices and sfx sources are in /home/user/work/voices and /home/user/work/sfx if you need to rebuild: rebuild there, then pull into sound/first-pass). An independent verifier reported the findings below. Reproduce each; fix if right (re-render affected deliverables in ${SCR}/ and ${SCR}/audio/ and check them), or dispute with evidence. Cosmetic: fix if cheap. Keep the verifier's tests (GATE.txt). Run the gate and suites, commit.
VERIFIER: tests=${ver ? ver.tests_run : 'none'}
AUDIO: ${ver ? ver.audio_reviewed : 'none'}
FINDINGS: ${JSON.stringify(real)}
COSMETIC: ${JSON.stringify((ver && ver.findings || []).filter(x => x.severity === 'cosmetic'))}
Return: each finding -> fixed/disputed, final deliverables (one honest line each), gate counts, remaining gaps, merge notes.`, { label: 'fix:sound', phase: 'Fix' })
return { voices: v, sfx: s, integrate: i, verify: ver, fix: f }
