"""Build the arcade cues and robot voice. No recordings from videos are used."""
from pathlib import Path
import subprocess
import wave
import numpy as np

RATE = 24000
OUT = Path('assets/sounds/arcade')
OUT.mkdir(exist_ok=True)
rng = np.random.default_rng(77)


def time(length):
    return np.arange(round(length * RATE)) / RATE


def put(track, at, clip, gain=1):
    offset = round(at * RATE)
    dest = track[offset:offset + len(clip)]
    dest += gain * clip[:len(dest)]


def save(name, samples, rms):
    samples -= samples.mean()
    samples[:40] *= np.linspace(0, 1, 40)
    samples[-300:] *= np.linspace(1, 0, 300)
    samples *= rms / samples.std()
    samples = .90 * np.tanh(samples / .90)
    with wave.open(str(OUT / f'{name}.wav'), 'wb') as f:
        f.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
        f.writeframes((samples * 32767).astype('<i2').tobytes())


def voice(name, words, pitch, speed, duration):
    # Build-only dependency; the extension just plays short PCM samples.
    raw = Path(f'.build/{name}.wav')
    script = '''
        const [file, text, pitch, speed] = process.argv.slice(1);
        const root = './.build/speech/node_modules/mespeak';
        const speaker = require(root);
        speaker.loadConfig(require(root + '/src/mespeak_config.json'));
        speaker.loadVoice(require(root + '/voices/en/en-us.json'));
        const audio = speaker.speak(text, {rawdata: 'buffer', pitch: +pitch, speed: +speed});
        require('fs').writeFileSync(file, audio);
    '''
    subprocess.run(['node', '-e', script, raw, words, str(pitch), str(speed)], check=True)
    with wave.open(str(raw), 'rb') as f:
        x = np.frombuffer(f.readframes(f.getnframes()), '<i2').astype(float)
    voiced = np.flatnonzero(abs(x) > 160)
    x = x[max(0, voiced[0]-100):voiced[-1]+200]
    x = np.interp(np.linspace(0, len(x)-1, round(duration * RATE)), np.arange(len(x)), x)
    # A two-tap slapback and a crunchy handheld-speaker texture.
    x = np.round(64 * np.tanh(x / 8300)) / 64
    put(x, .051, x.copy(), .17)
    save(name, x, .19)


voice('go', "Let's go gambling!", 72, 152, 1.21)
voice('dang', 'Aw dang it!', 48, 177, .86)
voice('winning', "I can't stop winning!", 60, 153, 1.52)


def ping(hz, life):
    t = time(life * 6)
    phase = 2*np.pi*hz*t
    return (np.sin(phase) + .36*np.sin(2.013*phase) + .2*np.sin(3.88*phase)) * np.exp(-t/life)


def kick(hz):
    t = time(.34)
    return np.tanh(1.7*np.sin(2*np.pi*(hz*t + 3*(1-np.exp(-65*t))))) * np.exp(-t/.072)


# Ratchet, motor and a detuned upward sweep until the last reel lands.
t = time(1.95)
phase = 2*np.pi*(125*t + 96*t**2)
roll = .07 * (np.sin(phase) + np.sin(phase*1.012)) * np.minimum(1, t*9)
put(roll, 0, kick(74), .75)
put(roll, .31, kick(91), .45)
tap = time(.067)
clack = (rng.normal(size=len(tap))*.65 + np.sin(2*np.pi*450*tap)) * np.exp(-tap/.009)
for i in range(38):
    at = .028 + i*.033 + .00055*i*i
    put(roll, at, clack, .18 if i%3 else .38)
    put(roll, at, ping(520 + 20*i, .014), .14)
save('roll', roll, .085)

# Three clicks 100 ms apart, then the short rasp of a gameshow buzzer.
ticks = np.zeros(round(RATE * .3))
for i in range(3):
    put(ticks, i*.1, clack, .85)
    put(ticks, i*.1, ping(640+i*92, .016), .42)
    put(ticks, i*.1, kick(112), .21)
save('ticks', ticks, .19)
t = time(.415)
freq = 176 + 8*np.exp(-10*t) + 2*np.sin(2*np.pi*13*t)
phase = 2*np.pi*np.cumsum(freq)/RATE
buzz = sum(np.sin(n*phase)/n for n in range(1, 15))
buzz += .63*np.sin(9*phase) + .52*np.sin(10*phase) + .42*np.sin(8.5*phase)
buzz *= np.minimum(1, (.415-t)/.074)
save('buzzer', np.tanh(buzz), .17)

# Cabinet bass hit, coin waterfall and a double-time victory arpeggio.
for big in [False, True]:
    track = np.zeros(round(RATE * (1.90 if big else 1.09)))
    for i, note in enumerate([0, 4, 7, 12, 16, 19, 24] * (2 if big else 1)):
        at = i * .074
        put(track, at, ping(523.25 * 2**(note/12), .116), .34)
        put(track, at+.095, ping(261.63 * 2**(note/12), .09), .16)
    for i in range(4 if big else 2):
        put(track, i*.294, kick([65, 98, 131, 98][i]), .57)
    if big:
        for note in [0, 4, 7, 12]:
            put(track, 1.04, ping(523.25 * 2**(note/12), .245), .19)
        with wave.open('audio/payout.wav', 'rb') as f:
            coins = np.frombuffer(f.readframes(f.getnframes()), '<i2') / 32768
            put(track, .07, np.interp(np.arange(0, len(coins), f.getframerate()/RATE), np.arange(len(coins)), coins), .95)
        track[-7200:] *= np.linspace(1, 0, 7200)
    save('jackpot' if big else 'win', track, .168)
