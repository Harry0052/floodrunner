"""Renders every sound in assets/audio for Floodrunner.

All audio is synthesised from scratch by tools/audiokit.py (no samples, no
third-party recordings), so it is original and reproducible:

    python3 tools/make_audio.py          # needs numpy, scipy, soundfile

Sound effects are 16-bit mono WAV; the music loop is stereo Ogg Vorbis.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np

import audiokit as ak

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
KEY = 79  # G5 - the theme is in G major, so every chime agrees with the music
fx = ak.SFX(key=KEY, voice="xylo", scale="major")
low = ak.SFX(key=KEY - 12, voice="marimba", scale="major")
bell = ak.SFX(key=KEY, voice="bell", scale="major")


def mono(parts):
    return ak._mono(parts)


SOUNDS = {
    # --- interface (tap layer)
    "tap": (low.tap(), dict(loud_db=-19)),
    "back": (low.back(), dict(loud_db=-19)),
    "toggle_on": (low.toggle(True), dict(loud_db=-19, max_len=0.25)),
    "toggle_off": (low.toggle(False), dict(loud_db=-19, max_len=0.25)),
    "equip": (fx.pickup(1), dict(loud_db=-17, max_len=0.3)),
    "locked": (low.error(), dict(loud_db=-21, max_len=0.35)),
    "new_best": (bell.win(), dict(loud_db=-15, verb=0.3)),
    # --- the climb (success layer)
    "jump": (fx.jump(), dict(loud_db=-20, max_len=0.25)),
    "land": (fx.land(), dict(loud_db=-21, max_len=0.2)),
    "rescue": (bell.success(), dict(loud_db=-15, verb=0.2)),
    "rescue_cat": (mono([(fx.chirp(), 0.0, 0.0), (fx.squeak(), 0.12, -4.0)]), dict(loud_db=-16, max_len=0.5)),
    "rescue_dog": (mono([(low.pop(0), 0.0, 0.0), (low.pop(2), 0.13, -1.0)]), dict(loud_db=-16, max_len=0.45)),
    "section": (mono([(fx.mallet(0), 0.0, 0.0), (fx.mallet(2), 0.08, 0.0), (fx.mallet(4), 0.16, 0.0)]), dict(loud_db=-17, max_len=0.7)),
    # --- the climb (failure layer)
    "missed": (low.back(), dict(loud_db=-22, max_len=0.3)),
    "splash": (fx.splash(), dict(loud_db=-16, max_len=0.55)),
    "die_water": (mono([(fx.splash(), 0.0, -3.0), (low.lose(), 0.1, 0.0)]), dict(loud_db=-15, max_len=1.3, verb=0.25)),
    "die_wire": (mono([(fx.sizzle(), 0.0, 0.0), (fx.laser(), 0.0, -9.0), (low.lose(), 0.18, -2.0)]), dict(loud_db=-15, max_len=1.3, verb=0.15)),
}

# Ambience layer: brisk and upbeat - a race, but a friendly one.
THEME = dict(
    bpm=132, root=55, mode="major", bars=16, seed=47, prog=[0, 0, 3, 4, 5, 3, 0, 4],
    reverb=dict(decay=1.0, bright=0.6, wet_db=-10), peak_db=-4.0,
    tracks=[
        dict(type="pad", gain=-26, send=0.4, kw=dict(cutoff=1700.0)),
        dict(type="bass", pattern="walk", gain=-12),
        dict(type="arp", inst="xylo", pattern="up16", gain=-19, oct=1, send=0.2),
        dict(type="melody", inst="whistle", style="sing", gain=-17, oct=1, send=0.3),
        dict(type="drums", pattern="backbeat", gain=-14),
    ],
)


def main():
    os.makedirs(OUT, exist_ok=True)
    print(f"{'sound':16s} {'sec':>5s} {'peak':>7s} {'rms':>7s} {'centroid':>9s}")
    for name, (raw, opts) in SOUNDS.items():
        x = ak.finish_sfx(raw, **opts)
        assert np.isfinite(x).all() and len(x) > 200, name
        ak.save_wav(os.path.join(OUT, name + ".wav"), x)
        st = ak.stats(x)
        print(f"{name:16s} {st['sec']:5.2f} {st['peak_db']:7.1f} {st['rms_db']:7.1f} {st['centroid_hz']:9d}")
    song = ak.Song(THEME).render()
    assert np.isfinite(song).all()
    ak.save_ogg(os.path.join(OUT, "theme.ogg"), song)
    st = ak.stats(song)
    print(f"{'theme (music)':16s} {st['sec']:5.2f} {st['peak_db']:7.1f} {st['rms_db']:7.1f} {st['centroid_hz']:9d}")


if __name__ == "__main__":
    main()
