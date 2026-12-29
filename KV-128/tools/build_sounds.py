"""Cuts every sound of the addon out of the recordings in sound_sources/ (all CC0, listed in CLAUDE.md).

    blender -b --factory-startup --python-exit-code 1 -P tools/build_sounds.py -- <sound_sources dir> <addon dir>

Blender is only used as a Python with numpy and an audio decoder. Nothing is synthesised here:
the recordings are cut, filtered, levelled and layered.
"""

import glob
import os
import struct
import sys

import aud
import numpy as np

RATE = 44100
SOURCE_DIR, ADDON_DIR = sys.argv[sys.argv.index("--") + 1:][:2]
OUTPUT_DIR = os.path.join(ADDON_DIR, "sound", "kv128")


# --- Building blocks ------------------------------------------------------------------------------

def samples(seconds):
    """Number of samples in a time."""
    return int(seconds * RATE)


def resample(x, rate):
    """Converts a sound to RATE by cutting or padding its spectrum."""
    if rate == RATE:
        return x
    count = int(len(x) * RATE / rate)
    spectrum = np.fft.rfft(x)
    resized = np.zeros(count // 2 + 1, complex)
    shared = min(len(spectrum), len(resized))
    resized[:shared] = spectrum[:shared]
    return np.fft.irfft(resized, count) * count / len(x)


def cut(freesound_id, start, seconds):
    """Mono piece of a recording. Sounds in the world have to be mono."""
    path, = glob.glob(os.path.join(SOURCE_DIR, f"{freesound_id}_*.ogg"))
    sound = aud.Sound(path)
    rate = int(sound.specs[0])
    x = sound.data().astype(float)
    x = x.mean(axis=1) if x.ndim > 1 else x
    return resample(x[int(start * rate):int((start + seconds) * rate)], rate)


def high_pass(x, hertz):
    """Removes everything well below a frequency."""
    f = np.fft.rfftfreq(len(x), 1 / RATE)
    return np.fft.irfft(np.fft.rfft(x) / (1 + (hertz / np.maximum(f, 1e-3)) ** 4), len(x))


def fade(x, fade_in, fade_out):
    """Fades a sound in and out, times in seconds, so it does not click."""
    x = x.copy()
    x[:samples(fade_in)] *= np.linspace(0, 1, samples(fade_in))
    x[-samples(fade_out):] *= np.linspace(1, 0, samples(fade_out)) ** 2
    return x


def decay(x, seconds):
    """Shortens the tail of recordings that were compressed to a constant loudness."""
    return x * np.exp(-np.arange(len(x)) / RATE / seconds)


def layer(seconds, *parts):
    """Puts (start, gain, sound) parts on top of each other, each brought to the same peak first."""
    mix = np.zeros(samples(seconds))
    for start, gain, x in parts:
        begin = samples(start)
        end = min(len(mix), begin + len(x))
        mix[begin:end] += x[:end - begin] / np.abs(x).max() * gain
    return mix


def seamless(x, overlap=0.25):
    """Turns a steady passage into a loop: its end blends into what came before its start.

    The length is chosen so that both ends match best, which keeps engine beats regular.
    """
    n = samples(overlap)
    lead = x[:n]
    shortest = int(len(x) * 0.6)
    tails = x[shortest:]
    match = np.correlate(tails, lead, "valid")
    energy = np.convolve(tails ** 2, np.ones(n), "valid")
    match = match / np.sqrt(energy * (lead ** 2).sum())
    best = int(match.argmax())
    end = shortest + best

    ramp = np.linspace(0, 1, n)
    blend = x[end:end + n] * (1 - ramp) + lead * ramp
    # Unlike sounds lose level when mixed; the match tells by how much.
    blend /= np.sqrt((1 - ramp) ** 2 + ramp ** 2 + 2 * ramp * (1 - ramp) * max(match[best], 0))
    return np.concatenate([x[n:end], blend])


def limit(x, loudness):
    """Brings the average level up to `loudness` (RMS) and rounds off what then sticks out."""
    x = x - x.mean()
    return np.tanh(x * loudness / np.sqrt((x ** 2).mean()))


def write_wav(name, x, loop=False, peak=0.89):
    """Writes a 16-bit mono file. Peak: level of the loudest sample, 1 is the maximum."""
    x = x - x.mean()
    data = (x / np.abs(x).max() * peak * 32767).astype("<i2").tobytes()
    chunks = [(b"fmt ", struct.pack("<HHIIHH", 1, 1, RATE, RATE * 2, 2, 16)), (b"data", data)]
    if loop:    # Source loops a wave file from its first cue point
        chunks.append((b"cue ", struct.pack("<IIIIIII", 1, 1, 0, 0x61746164, 0, 0, 0)))
    body = b"WAVE" + b"".join(tag + struct.pack("<I", len(d)) + d + b"\0" * (len(d) % 2) for tag, d in chunks)
    with open(os.path.join(OUTPUT_DIR, name + ".wav"), "wb") as f:
        f.write(b"RIFF" + struct.pack("<I", len(body)) + body)


# --- Sounds ---------------------------------------------------------------------------------------

os.makedirs(OUTPUT_DIR, exist_ok=True)

# Engine: truck diesel when starting, idling and stopping, a real tank under load
write_wav("engine_start", limit(fade(cut(435656, 0.12, 3.8), 0.01, 1.2), 0.3))
write_wav("engine_idle_loop", limit(seamless(cut(435656, 20, 5)), 0.3), loop=True)
write_wav("engine_run_loop", limit(seamless(cut(572294, 22.4, 5)), 0.3), loop=True)
write_wav("engine_stop", limit(fade(cut(435667, 82.1, 3.2), 0.03, 1.5), 0.25))

# The digger's own engine is filtered out, the clatter of its tracks stays
write_wav("tracks_loop", limit(seamless(high_pass(cut(121531, 0.5, 5.5), 160)), 0.25), loop=True)
write_wav("turret_loop", limit(seamless(cut(683806, 3, 4)), 0.2), loop=True, peak=0.5)

write_wav("cannon_fire", fade(decay(cut(239135, 3.482, 3.8), 1.4), 0.001, 1.5), peak=0.98)
write_wav("explosion", fade(cut(182429, 0, 2.8), 0.001, 0.8), peak=0.98)
write_wav("mg42_fire", fade(cut(854641, 0.068, 0.34), 0.001, 0.15))
write_wav("dt_fire", limit(fade(decay(cut(538302, 6.685, 0.4), 0.14), 0.002, 0.15), 0.15))

# Breech opens, the shell slides in, breech closes
write_wav("cannon_reload", fade(layer(
    2.9,
    (0.0, 0.6, fade(cut(488221, 3.82, 0.85), 0.01, 0.2)),
    (0.85, 0.5, fade(cut(854481, 0.0, 0.6), 0.05, 0.1)),
    (1.45, 1.0, fade(cut(718445, 0.25, 1.4), 0.01, 0.6)),
), 0.001, 0.3))

# Sledge hammer on an anvil, with the boom of a large metal box
write_wav("armor_hit", limit(fade(layer(
    1.1,
    (0.0, 1.0, fade(cut(554012, 0.078, 0.85), 0.001, 0.3)),
    (0.0, 0.7, fade(cut(178835, 0.98, 1.05), 0.001, 0.4)),
), 0.001, 0.3), 0.12))

write_wav("switch", fade(cut(795663, 0.027, 0.27), 0.001, 0.1), peak=0.5)
