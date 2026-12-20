#!/usr/bin/env python3
"""Write data/music.json (proposed, brief 5.3 / 10.1): per music file the values the integration sets on the
AudioStreamOggVorbis (bpm, bar_beats, beat_count, loop, loop_offset) plus mode, measured loudness and source.
Reads screens/audio/music_ours_report.json (written by build_ours.py)."""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
REPO = os.path.abspath(os.path.join(HERE, '..', '..'))
from score import courtyard, library, theme  # noqa: E402

rep = json.load(open(os.path.join(REPO, 'screens', 'audio', 'music_ours_report.json')))
SRC_OWN = ('ours: score in code (tools/music/score/), CC0 samples (VSCO 2 CE, VCSL, Karoryfer Meatbass, War Tuba and D. Smolken Double Bass), '
           'University of Iowa MIS horn and bassoon (unrestricted-use statement) + '
           'our own synthesis and simulated rooms; art/CREDITS.md')
out = {'_about': 'Music files and the values the integration sets on each stream (Godot AudioStreamOggVorbis bpm, '
                  'bar_beats, beat_count, loop, loop_offset). Proposed by docs/style/music_brief.md 5.3; every value '
                  'impl: true (chosen while building). A file with loop_offset > 0 plays from its start once (an entry bar, '
                  'e.g. the final test\'s floor-drop hit) and then loops from loop_offset. switch_fade_ms: the fade at '
                  'a bar-synced layer switch. Two versions per piece: _own (ours) and _el (ElevenLabs, not '
                  'made yet: the API needs a paid plan). Guy chooses per piece. Built by tools/music/build_ours.py.',
       'integration': {
           'music_bus_reverb': False,
           'music_bus_reverb_why': 'the files carry their own simulated room; a bus reverb reverberates them twice',
           'duck_under_sfx': dict(depth_db=4.0, depth_by_layer=dict(a=4.0, b=4.0, prefinal=4.0, final=8.0),
                                  attack_ms=10.0, release_ms=250.0, sfx_threshold_db=-40.0,
                                  how='Music bus AudioEffectCompressor with sidechain = SFX bus (or a scripted '
                                      'volume ramp per spell/impact event), deeper in the final test (8 dB: its '
                                      'texture is the densest); best as a frequency-selective duck (a 1-4 kHz band '
                                      'of an AudioEffectEQ on the Music bus ramped down on each spell event) so '
                                      'the bass and air of the music stay. Measured by check.spell_masking(duck=...) '
                                      '(the gate) and check.spell_masking_aligned (what the duck does while the '
                                      'effect sounds)'),
           'switch_fade': 'switch_fade_ms 4: AudioStreamInteractive fade_beats = 4 ms in beats (0.0085 at 128 BPM, '
                          '0.0067 at 96 BPM) or FADE_DISABLED plus a 4 ms gain ramp',
           'stems': 'an alternative set: all stems of a layer, or the full layer file, never both together (stems '
                    'skip the master chain, so their sum is not sample-aligned with the full mix)',
           'impl': True},
       'files': {}}
t = rep['theme']
out['files']['theme_own'] = dict(path='res://art/music/ours/theme_own.ogg', bpm=theme.BPM, bar_beats=4, beat_count=4 * t.get('bars', 45),
                                 loop=True, loop_offset=t['loop_offset_s'], mode='D dorian (B section D aeolian)',
                                 lufs=t['lufs'], true_peak=t.get('ogg', {}).get('tp_file', t['tp']), source=SRC_OWN,
                                 impl=True)
for mod in (courtyard, library):
    mid = mod.__name__.split('.')[-1]
    r = rep[mid]
    for layer in ('a', 'b', 'prefinal', 'final', 'win', 'lose'):
        bars = r[layer].get('bars') or mod.LAYERS.get(layer, 1 if layer == 'prefinal' else 0)
        e = dict(path=f'res://art/music/ours/{mid}_{layer}_own.ogg', bpm=mod.BPM, bar_beats=4,
                 beat_count=4 * bars, loop=layer in ('a', 'b', 'final'), loop_offset=r[layer].get('loop_offset_s', 0.0),
                 mode=mod.MODE_NAMES[layer], lufs=r[layer].get('lufs'),
                 # the decoded OGG the game plays, the whole file (entry bar included)
                 true_peak=r[layer].get('ogg', {}).get('tp_file', r[layer].get('tp')),
                 source=SRC_OWN, impl=True)
        if layer in ('a', 'b', 'final'):
            e['stems'] = [f'res://art/music/ours/stems/{mid}_{layer}_{s}_own.ogg'
                          for s in ('low', 'pulse', 'motif', 'colour')
                          if os.path.exists(os.path.join(REPO, 'art', 'music', 'ours', 'stems', f'{mid}_{layer}_{s}_own.ogg'))]
        out['files'][f'{mid}_{layer}_own'] = e
    out['files'][f'{mid}_round'] = dict(b_latest_bar=mod.ROUND['b_bar'], prefinal_bar=mod.ROUND['prefinal_bar'],
                                        final_bar=mod.ROUND['final_bar'], timeout_bar=mod.ROUND['end_bar'],
                                        bar_s=mod.BAR_S, switch_fade_ms=4.0, impl=True)
json.dump(out, open(os.path.join(REPO, 'data', 'music.json'), 'w'), indent=1)
print('wrote data/music.json with', len(out['files']), 'entries')
