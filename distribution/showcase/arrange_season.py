"""Offline cue extraction for the seasonal trio. Requires NumPy and FFmpeg."""
from pathlib import Path
import hashlib, json, subprocess
import numpy as np
from season_direction import perform

GAME = Path(__file__).resolve().parents[2] / "game"
STAGE = GAME / "showcase"
# Month order. Action, pedal attachment, light.
SHOWS = [
 ("glass_orchard","Celesta",False,"a9cfff"),
 ("stripes_of_velvet","Reed",False,"ef749c"),
 ("bloom_in_the_quiet","Celesta",False,"f9b8a0"),
 ("waiting_for_the_cloudburst","",False,"54cce9"),
 ("under_the_canopy","Reed",True,"90e7ae"),
 ("golden_hour_blinds","",True,"ffc36d"),
 ("a_threat_in_the_blue","Reed",True,"478efe"),
 ("amber_rivers","Reed",False,"ff9959"),
 ("the_third_thread","Celesta",True,"d49aff"),
 ("the_discipline_of_shadows","Reed",False,"9162ce"),
 ("kindness_for_the_unseen","Celesta",False,"f6c594"),
 ("pull_up_a_chair","",False,"54cce9"),
]


def reduce_track(name, features):
    path = GAME / f"assets/audio/music/library/{name}.ogg"
    raw = subprocess.check_output(["ffmpeg","-v","error","-i",str(path),"-ar","16000","-ac","1","-f","f32le","-"])
    x = np.frombuffer(raw, dtype="<f4")
    # The Ogg end granule is the transport duration. FFmpeg can trim tail padding.
    duration = float(subprocess.check_output(["ffprobe","-v","error","-show_entries","stream=duration",
                                              "-of","csv=p=0",str(path)]))
    # Ten millisecond spectral flux, autocorrelation over a brush-ballad to swing range.
    frames = np.lib.stride_tricks.sliding_window_view(x,1024)[::160]
    spec = np.abs(np.fft.rfft(frames*np.hanning(1024),axis=1))
    flux = np.maximum(0,np.diff(np.log1p(spec),axis=0)).mean(axis=1)
    corr = np.correlate(flux-flux.mean(),flux-flux.mean(),"full")[len(flux)-1:]
    period = int(np.argmax(corr[43:97]))+43
    phase = max(range(period),key=lambda i:flux[i::period].mean())
    def snap(t, window):
        offset = max(0,round(t*100)-window)
        return round((offset+int(np.argmax(flux[offset:round(t*100)+window]))+3)/100,2)
    beats = [snap(t/100,6) for t in range(phase,len(flux)-18,period)]
    bass, energy = [], []
    for i,t in enumerate(beats):
        seg = x[int(t*16000):int(t*16000)+4096]
        spectrum = abs(np.fft.rfft(seg*np.hanning(len(seg)),16384))
        def pitch(low,high):
            return max(range(low,high),key=lambda m:spectrum[round(440*2**((m-69)/12)*16384/16000)])
        strength = round(float(np.clip(flux[max(0,int(100*t)-4):int(t*100)+1].max()/np.percentile(flux,98),.25,1)),3)
        energy.append(strength)
        bass.append(dict(seconds=t,midi=pitch(30,49),velocity=strength,duration=round(min(period*.008,len(x)/16000-t-.01),4)))
    audio_hash = hashlib.sha256(path.read_bytes()).hexdigest()
    assert audio_hash == features["master"], "recheck vocals against the new recording"
    # Keep the rhythm grid for body motion. Hand and foot attacks follow the stems.
    strikes = []
    for instrument, events in features["parts"].items():
        for i, (tick, velocity, *pitches) in enumerate(events):
            t = tick/100
            if t >= duration-.03: continue
            side = "left" if instrument == "hihat" else "right"
            if instrument=="piano":
                side = "left" if i%3==0 else "right"
            row = dict(time=t,instrument=instrument,side=side,strength=velocity/100)
            if pitches: row["midi"] = pitches[int(side=="right")]
            strikes.append(row)
    if features["bass"]:
        bass = []
        for i,(tick,velocity,midi) in enumerate(features["bass"]):
            start = tick/100
            end = features["bass"][i+1][0]/100 if i+1<len(features["bass"]) else duration
            if start < duration-.04:
                bass.append(dict(seconds=start, midi=midi, velocity=velocity/100,
                                 duration=round(min(.83,end-start-.01),4)))
    performance = perform(name,np.array(features["envelope"])/100)
    return dict(master=name,sha256=audio_hash,duration=duration,
                bpm=round(6000/period,2),beats=beats,energy=energy,
                attacks=sorted(strikes,key=lambda x:x["time"]),bass_notes=bass,**performance)


if __name__=="__main__":
    tracks=json.loads((GAME/"data/music_catalog.json").read_text(encoding="utf8"))["tracks"]
    season={}
    features=json.loads(Path(__file__).with_name("season_features.json").read_bytes())
    for name,action,jingle,tint in SHOWS:
        title="Pull Up a Chair" if name=="pull_up_a_chair" else tracks[name]["title"]
        row=dict(title=title,action=action,jingle=jingle,tint=tint)
        if name in features:
            row.update(reduce_track(name,features[name]))
            print(name,row["duration"],row["bpm"])
        season[name]=row
    (STAGE/"season.json").write_text(json.dumps(season,ensure_ascii=False,separators=(",",":"))+"\n",encoding="utf8")
