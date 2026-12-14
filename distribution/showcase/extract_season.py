"""Freeze measured inputs for the ten new arrangements. No audio is shipped here.
Run on CPU against per-track 44.1 kHz Demucs htdemucs_6s stems.json directories.
"""
import hashlib
import json
import sys
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy.ndimage import gaussian_filter1d
from scipy.signal import butter, find_peaks, sosfilt

from season_direction import PHRASES


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def rms(x):
    frames = x[:len(x)//441*441].reshape(-1,441)
    return np.sqrt(np.mean(frames**2,axis=1))


def attacks(samples, low, high, spacing):
    band = sosfilt(butter(3,[low,high],btype="bandpass",fs=44100,output="sos"),samples)
    env = rms(band)
    flux = np.maximum(0,env-np.roll(env,2))
    flux[:2] = 0
    peaks = find_peaks(flux, height=max(.00035,flux.max()*.065,np.quantile(flux,.82)), distance=spacing)[0]
    scale = max(.001,np.quantile(flux,.985))
    return [[int(t),int(np.clip(100*flux[t]/scale,18,100))] for t in peaks]


def extract(folder):
    receipt = json.loads((folder/"stems.json").read_bytes())
    stems = {}
    hashes = {}
    for item in receipt["stems"]:
        name = item["name"]
        path = folder/(name+".wav")
        hashes[name] = digest(path)
        assert hashes[name] == item["sha256"]
        audio,rate = sf.read(path,always_2d=True)
        assert rate==44100
        stems[name] = audio.mean(1)
    energy = gaussian_filter1d(rms(stems["vocals"]),1.6)
    scale = np.quantile(energy,.97)
    envelope = np.clip((energy/scale-.035)*104,0,100).round().astype(int).tolist()
    parts = {name:attacks(stems["drums"],low,high,space)
             for name,low,high,space in [("kick",35,155,22),("snare",200,3500,21),("hihat",4800,14000,18)]}
    tonal = stems["piano"] if np.std(stems["piano"])>.002 else stems["other"]+stems["guitar"]
    parts["piano"] = attacks(tonal,90,5000,20)
    for at in parts["piano"]:
        segment = tonal[441*at[0]:441*at[0]+8192]
        spec = np.abs(np.fft.rfft(segment*np.hanning(len(segment)),32768))
        for lo,hi in [(43,57),(60,79)]:
            at.append(max(range(lo,hi),key=lambda note:spec[round(440*2**((note-69)/12)*32768/44100)]))
    bass = stems["bass"]
    notes = []
    for t,strength in attacks(bass,40,220,23):
        wave = bass[t*441:t*441+10000]
        if len(wave)<1800: continue
        fft = abs(np.fft.rfft(wave*np.hanning(len(wave)),65536))
        midi = max(range(28,56),key=lambda m:fft[round(440*2**((m-69)/12)*65536/44100)])
        notes.append([t,strength,midi])
    return dict(master=receipt["source_sha256"],model=receipt["model_sha256"],stems=hashes,
                envelope=envelope,parts=parts,bass=notes)


if __name__=="__main__":
    results={name:extract(Path(sys.argv[1])/name) for name in PHRASES}
    Path(__file__).with_name("season_features.json").write_text(json.dumps(results,separators=(",",":"))+"\n")
