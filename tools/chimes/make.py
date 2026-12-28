"""Makes the app's own alert sounds, out of nothing but arithmetic.

    py -3 tools/chimes/make.py            (needs numpy)

One idea in three lengths: a phone calls with a warm, wooden rising fifth, and
the other one answers higher up, in glass. A code gets the whole of it, anything
else the call and a short answer, and a ringing phone a phrase that can go round.

The files are the app's: android/app/src/main/res/raw. Nothing is sampled, so
there is no licence to look after. Do not rename them: a notification channel
keeps a sound by its name for as long as the app is installed.
"""
import pathlib
import wave

import numpy as np

RATE = 44_100
RAW = pathlib.Path(__file__).parents[2] / "android/app/src/main/res/raw"

# E major pentatonic: any two of these sound well together. All above 600 Hz,
# since the speaker of a phone gives next to nothing below.
NOTE = {"E5": 659.26, "Gs5": 830.61, "B5": 987.77, "Cs6": 1108.73, "E6": 1318.51, "Fs6": 1479.98, "Gs6": 1661.22, "B6": 1975.53}


def struck(freq, partials, seconds, attack):
    """A struck thing: (ratio, loudness, seconds to fade) for each of its partials."""
    t = np.arange(int(seconds * RATE)) / RATE
    tone = sum(a * np.sin(2 * np.pi * freq * r * t) * np.exp(-t / d) for r, a, d in partials if freq * r < 15_000)
    return tone * np.sin(np.minimum(1, t / attack) * np.pi / 2) ** 2


def wood(freq):
    return struck(freq, [(1, 1, .30), (2, .22, .16), (3.93, .20, .055), (9.2, .05, .012)], 1.2, .003)


def glass(freq):
    # The second one, a hair higher, makes it shimmer slowly.
    return struck(freq, [(1, .8, .52), (1.0016, .5, .48), (2.0, .16, .30), (2.76, .13, .16), (5.4, .035, .05)], 1.6, .004)


def phrase(seconds, notes):
    out = np.zeros(int(seconds * RATE))
    for at, voice, name, loudness in notes:
        tone, start = voice(NOTE[name]) * loudness, int(at * RATE)
        end = min(len(out), start + len(tone))
        out[start:end] += tone[: end - start]
    return out


def in_a_room(dry, wet):
    rng = np.random.default_rng(11)
    t = np.arange(int(.6 * RATE)) / RATE
    room = np.convolve(rng.standard_normal(len(t)) * np.exp(-t / .11), np.ones(7) / 7, "same")
    room[: int(.012 * RATE)] = 0
    room /= np.sqrt((room ** 2).sum())
    size = len(dry) + len(room)
    return dry + wet * np.fft.irfft(np.fft.rfft(dry, size) * np.fft.rfft(room, size), size)[: len(dry)]


def finished(sound, peak_db):
    fade = int(.15 * RATE)
    sound[-fade:] *= np.cos(np.linspace(0, np.pi / 2, fade)) ** 2
    # A little of it pressed together: louder to the ear, no higher at its peak.
    sound = np.tanh(1.25 * sound / np.abs(sound).max())
    return sound / np.abs(sound).max() * 10 ** (peak_db / 20)


CALL = [(0, wood, "E5", .85), (.11, wood, "B5", 1)]
CHIMES = {
    # Call, answer, and the answer lands on a small open chord.
    "chime_code": (1.75, -2, CALL + [
        (.27, glass, "Gs5", .55), (.27, glass, "Cs6", .50), (.38, glass, "E6", .95), (.38, wood, "E6", .35),
        (.56, glass, "B6", .42), (.56, glass, "Gs6", .30),
    ]),
    # The same call, and one glass note back.
    "chime_note": (1.15, -5, CALL + [(.25, glass, "Gs6", .45), (.25, wood, "Gs5", .35)]),
    # Twice the call, twice the answer, and a breath before it goes round again.
    "chime_call": (2.80, -2, [
        (.00, wood, "E5", .85), (.13, wood, "B5", 1), (.26, wood, "Gs5", .8), (.39, wood, "B5", .95),
        (.62, glass, "E6", .85), (.62, wood, "E6", .4), (.75, glass, "Gs6", .6),
        (1.00, wood, "E5", .85), (1.13, wood, "B5", 1), (1.26, wood, "Cs6", .85), (1.39, wood, "B5", .95),
        (1.62, glass, "Fs6", .7), (1.62, wood, "B5", .4), (1.75, glass, "E6", .85),
    ]),
}


def main():
    RAW.mkdir(parents=True, exist_ok=True)
    for name, (seconds, peak_db, notes) in CHIMES.items():
        sound = finished(in_a_room(phrase(seconds, notes), .18), peak_db)
        with wave.open(str(RAW / f"{name}.wav"), "wb") as file:
            file.setnchannels(1)
            file.setsampwidth(2)
            file.setframerate(RATE)
            file.writeframes((sound * 32767).round().astype("<i2").tobytes())
        print(f"{name}.wav  {seconds:.2f} s")


if __name__ == "__main__":
    main()
