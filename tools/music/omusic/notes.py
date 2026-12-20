"""Pitch names, modes and scale degrees.

MIDI numbers, A4 = 69 = 440 Hz, C4 = 60 (scientific pitch: middle C is C4).
"""
import re

NAMES = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}
_RX = re.compile(r'^([A-G])([#b]?)(-?\d)$')

# mode intervals from the tonic
MODES = {
    'ionian': [0, 2, 4, 5, 7, 9, 11],
    'dorian': [0, 2, 3, 5, 7, 9, 10],
    'phrygian': [0, 1, 3, 5, 7, 8, 10],
    'lydian': [0, 2, 4, 6, 7, 9, 11],
    'mixolydian': [0, 2, 4, 5, 7, 9, 10],
    'aeolian': [0, 2, 3, 5, 7, 8, 10],
    'locrian': [0, 1, 3, 5, 6, 8, 10],
}

# the effects' key (sound_style.md 2.5): D minor pentatonic. Every mode used must contain these.
EFFECT_PCS = {2, 5, 7, 9, 0}
FORBIDDEN_PCS = {1, 6, 8}   # C#, F#, G#/Ab: never sustained or structural


def m(name):
    """'D4' -> 62, 'Bb2' -> 46, 'F#3' -> 54. An int passes through."""
    if isinstance(name, int):
        return name
    g = _RX.match(name)
    if not g:
        raise ValueError(f'bad pitch {name!r}')
    pc = NAMES[g.group(1)] + {'': 0, '#': 1, 'b': -1}[g.group(2)]
    return 12 * (int(g.group(3)) + 1) + pc


def name(midi):
    n = ['C', 'C#', 'D', 'Eb', 'E', 'F', 'F#', 'G', 'Ab', 'A', 'Bb', 'B'][midi % 12]
    return f'{n}{midi // 12 - 1}'


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12.0)


class Mode:
    """A mode on a tonic. deg(1) is the tonic in the octave given by `tonic`; degrees go past 7 and below 1."""

    def __init__(self, tonic, mode):
        self.tonic = m(tonic)
        self.steps = MODES[mode]
        self.mode = mode
        pcs = {(self.tonic + s) % 12 for s in self.steps}
        missing = EFFECT_PCS - pcs
        if missing:
            raise ValueError(f'{name(self.tonic)} {mode} lacks the effects\' notes {sorted(missing)}')

    def deg(self, d, octave=0):
        """Scale degree (1-based; 8 = tonic an octave up; 0 = degree 7 below; -1 = degree 6 below)."""
        i = d - 1
        o, k = divmod(i, 7)
        return self.tonic + 12 * (o + octave) + self.steps[k]

    def pcs(self):
        return {(self.tonic + s) % 12 for s in self.steps}

    def contains(self, midi):
        return midi % 12 in self.pcs()
