"""Build small mono cues: Kenney chip foley, a mechanical ratchet and payout chimes."""

from pathlib import Path
import subprocess
import wave
import numpy as np

RATE = 24000
rng = np.random.default_rng(777)
OUT = Path('assets/sounds')
OUT.mkdir(exist_ok=True)


def sample(name):
    command = ['ffmpeg', '-v', 'error', '-i', 'audio/' + name, '-ac', '1',
               '-ar', str(RATE), '-f', 'f32le', '-']
    data = np.frombuffer(subprocess.check_output(command), dtype='<f4')
    return data[np.argmax(abs(data) > .035):] / np.max(abs(data))


def mix(track, at, clip, level, speed=1):
    start = round(RATE * at)
    resampled = np.interp(np.arange(0, len(clip), speed), np.arange(len(clip)), clip)
    dest = track[start:start + len(resampled)]
    dest += level * resampled[:len(dest)]


def bell(hz, decay=.14):
    t = np.arange(round(RATE * decay * 6)) / RATE
    phase = 2 * np.pi * hz * t
    tone = np.sin(phase) + .32 * np.sin(2.01 * phase) + .14 * np.sin(3.96 * phase)
    return tone * np.minimum(1, t * 600) * np.exp(-t / decay)


def save(name, track):
    track[-480:] *= np.linspace(1, 0, 480)
    assert np.max(abs(track)) < 1, name
    with wave.open(str(OUT / (name + '.wav')), 'wb') as f:
        f.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
        f.writeframes((track * 32767).astype('<i2').tobytes())


lay, clack = sample('chip-lay-1.ogg'), sample('chips-collide-2.ogg')
stack, handle = sample('chips-stack-1.ogg'), sample('chips-handle-1.ogg')
spin = np.zeros(round(RATE * 1.9))
mix(spin, .003, handle, .46, .83)
mix(spin, .32, stack, .38, .68)
mix(spin, .61, lay, .20, 1.25)
# The player fades the ratchet out at the actual stop time of the right reel.
at = .075
while at < 1.88:
    speed = rng.uniform(1.45, 1.9) - .22 * at
    mix(spin, at, clack[:900], .119 - at * .024, speed)
    mix(spin, at, bell(380 + 80 * speed, .012), .066)
    at += .036 + .016 * at**2
save('spin', spin)

for i, hz in enumerate([523.25, 659.25, 783.99]):
    stop = np.zeros(round(RATE * .4))
    mix(stop, 0, lay, .49, .74 + .1 * i)
    mix(stop, .008, bell(hz, .067), .26)
    mix(stop, .033, stack, .20, 1.05)
    save(f'stop{i}', stop)

win = np.zeros(round(RATE * .86))
for i, hz in enumerate([783.99, 1046.5, 1318.51, 1567.98]):
    mix(win, i * .086, bell(hz), .22)
save('win', win)

jackpot = np.zeros(round(RATE * 1.92))
coins = sample('payout.wav')[:round(RATE * 1.8)].copy()
coins[-12000:] *= np.linspace(1, 0, 12000)
mix(jackpot, .07, coins, .37)
for i, hz in enumerate([523.25, 659.25, 783.99, 1046.5, 1318.51, 1567.98, 2093, 1567.98, 2093]):
    mix(jackpot, i * .107, bell(hz, .175), .23)
save('jackpot', jackpot)
