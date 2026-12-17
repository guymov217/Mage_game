"""The stage: one seating plan for every piece (where each section sits, how wide, how far back), and the
per-section timing habits a real ensemble has.

pan      -1 left .. +1 right (audience view, the usual orchestral seating: violins left, cellos and basses right,
         horns left behind the woodwinds, trombones and tuba right at the back, timpani at the back left of centre)
width    how much of the sample's own stereo image is kept (sections wide, solos narrow, basses narrow)
row      'front' | 'mid' | 'back': picks the stage seat of the room (its early reflections and pre-delay, space.py),
         the reverb send and a gentle air roll-off for distance
lag_ms   the section's habitual placement against the beat (low strings and brass speak a little late, plucks and
         percussion sit on it); constant per section, a few ms of seeded variation per piece (score.humanize)
jitter   per-note timing spread (ms, 1 sd) of that section's players, before the phrase-shaped drift

A part can keep its own pan (Part.seat='own'), e.g. the theme's two muted horns answering from either side.
"""

# family: (pan, width, row, lag_ms, jitter_ms)
FAMILY = {
    'violins': (-0.40, 0.70, 'front', 4.0, 7.0),
    'violin_solo': (-0.15, 0.35, 'front', 3.0, 6.0),
    'violas': (0.15, 0.65, 'front', 5.0, 7.0),
    'cellos': (0.35, 0.65, 'front', 6.0, 7.0),
    'basses': (0.50, 0.30, 'mid', 9.0, 7.0),
    'harp': (-0.40, 0.55, 'front', 0.0, 4.0),
    'plucked': (-0.25, 0.50, 'front', 0.0, 3.5),
    'flute': (-0.10, 0.35, 'mid', 2.0, 6.0),
    'clarinet': (-0.15, 0.35, 'mid', 3.0, 6.0),
    'bassoon': (0.15, 0.35, 'mid', 5.0, 6.0),
    'recorder': (0.05, 0.35, 'mid', 2.0, 6.0),
    'horns': (-0.30, 0.50, 'back', 8.0, 6.0),
    'trombones': (0.30, 0.45, 'back', 8.0, 6.0),
    'tuba': (0.40, 0.30, 'back', 9.0, 6.0),
    'timpani': (-0.15, 0.55, 'back', 0.0, 3.0),
    'drums': (0.10, 0.50, 'back', 0.0, 3.5),
    'chimes': (-0.20, 0.60, 'mid', 0.0, 3.0),
    'drone': (0.0, 0.80, 'mid', 0.0, 0.0),
}

INST_FAMILY = {
    'vln_sus': 'violins', 'vln_spic': 'violins', 'vln_pizz': 'violins',
    'violin_solo': 'violin_solo',
    'viola_sus': 'violas', 'viola_spic': 'violas', 'viola_pizz': 'violas',
    'cello_sus': 'cellos', 'cello_spic': 'cellos', 'cello_pizz': 'cellos', 'cello_trem': 'cellos',
    'bass_sus': 'basses', 'bass_spic': 'basses', 'bass_pizz': 'basses', 'bass_trem': 'basses',
    'mbass_arco': 'basses', 'mbass_pizz': 'basses', 'sbass_arco': 'basses', 'sbass_pizz': 'basses',
    'harp': 'harp', 'folk_harp': 'harp',
    'psaltery_bow': 'plucked', 'psaltery_pluck': 'plucked', 'psaltery_spic': 'plucked', 'strumstick': 'plucked',
    'zither': 'plucked', 'piano_low': 'harp', 'dulcimer': 'plucked',
    'flute_sus': 'flute', 'clarinet_sus': 'clarinet', 'clarinet_stac': 'clarinet',
    'bassoon_sus': 'bassoon', 'bassoon_stac': 'bassoon', 'ibassoon_sus': 'bassoon',
    'brec_sus': 'recorder', 'brec_stac': 'recorder', 'trec_sus': 'recorder', 'arec_sus': 'recorder',
    'horn_sus': 'horns', 'horn_mute': 'horns', 'horn_stac': 'horns', 'ihorn_sus': 'horns',
    'tbn_sus': 'trombones', 'tbn_stac': 'trombones', 'otbn_sus': 'trombones', 'otbn_short': 'trombones',
    'tuba_sus': 'tuba', 'wtuba_sus': 'tuba', 'wtuba_stac': 'tuba',
    'timpani': 'timpani', 'frame_drum': 'drums', 'marimba': 'chimes', 'balafon': 'chimes',
    'lithophone': 'chimes', 'drone': 'drone',
}

# reverb send per row (linear, before the part's own send is averaged in) and the air roll-off for distance
ROW_SEND = {'front': 0.20, 'mid': 0.28, 'back': 0.36}
ROW_AIR_DB = {'front': 0.0, 'mid': -1.0, 'back': -2.0}     # high shelf above 5 kHz on the dry signal


def family(inst):
    return INST_FAMILY.get(inst, 'plucked')


def seat(part):
    """(pan, width, row, send) for a part: the family's seat; a second part of the same family sits a little apart
    (Part.pan nudges it by up to ±0.1) so doubled lines do not stack on one point."""
    pan, width, row, _, _ = FAMILY[family(part.inst)]
    if getattr(part, 'seat', '') == 'own':
        pan, width = part.pan, part.width
    else:
        pan = max(-0.9, min(0.9, pan + max(-0.1, min(0.1, 0.25 * (part.pan - pan)))))
    send = 0.5 * ROW_SEND[row] + 0.5 * part.send
    return pan, width, row, send


def timing(inst):
    _, _, _, lag, jit = FAMILY[family(inst)]
    return lag, jit
