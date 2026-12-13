"""Offline cue extraction for the seasonal trio. Requires NumPy and FFmpeg."""
from pathlib import Path
import hashlib, json, subprocess
import numpy as np

GAME = Path(__file__).resolve().parents[2] / "game"
STAGE = GAME / "showcase"
# Month order. Action, pedal attachment, light, and picture sequence.
SHOWS = [
 ("glass_orchard","Celesta",False,"a9cfff","truss keys bells floor strings river keys bow"),
 ("stripes_of_velvet","Reed",False,"ef749c","house bass reeds floor duet brushes strings bow"),
 ("bloom_in_the_quiet","Celesta",False,"f9b8a0","keys bells house floor river strings duet bow"),
 ("waiting_for_the_cloudburst","",False,"54cce9",""),
 ("under_the_canopy","Reed",True,"90e7ae","marquee reeds brushes floor jingle truss duet bow"),
 ("golden_hour_blinds","",True,"ffc36d","house keys strings floor jingle iron bass bow"),
 ("a_threat_in_the_blue","Reed",True,"478efe","iron drums reeds floor truss jingle strings bow"),
 ("amber_rivers","Reed",False,"ff9959","river reeds strings floor keys river duet bow"),
 ("the_third_thread","Celesta",True,"d49aff","strings bells jingle floor keys brushes strings bow"),
 ("the_discipline_of_shadows","Reed",False,"9162ce","marquee brushes iron floor reeds bass drums bow"),
 ("kindness_for_the_unseen","Celesta",False,"f6c594","house brushes bells floor river keys duet bow"),
 ("pull_up_a_chair","",False,"54cce9",""),
]


def reduce_track(name, shots):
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
    attacks, bass, energy = [], [], []
    for i,t in enumerate(beats):
        seg = x[int(t*16000):int(t*16000)+4096]
        spectrum = abs(np.fft.rfft(seg*np.hanning(len(seg)),16384))
        def pitch(low,high):
            return max(range(low,high),key=lambda m:spectrum[round(440*2**((m-69)/12)*16384/16000)])
        strength = round(float(np.clip(flux[max(0,int(100*t)-4):int(t*100)+1].max()/np.percentile(flux,98),.25,1)),3)
        energy.append(strength)
        for side,lo,hi in [("left",43,57),("right",60,79)]:
            attacks.append(dict(time=t,instrument="piano",side=side,midi=pitch(lo,hi),strength=strength))
        attacks.append(dict(time=t,instrument="hihat",side="left",strength=strength))
        attacks.append(dict(time=t,instrument="snare" if i%2 else "kick",side="right",strength=strength))
        bass.append(dict(seconds=t,midi=pitch(30,49),velocity=strength,duration=round(min(period*.008,len(x)/16000-t-.01),4)))
    cuts = [[0,shots[0]]]+[[snap(duration*f,27),shot] for f,shot in zip([.093,.185,.27,.545,.66,.79,.921],shots[1:])]
    return dict(master=name,sha256=hashlib.sha256(path.read_bytes()).hexdigest(),duration=duration,
                bpm=round(6000/period,2),beats=beats,energy=energy,attacks=attacks,bass_notes=bass,cuts=cuts,
                voices={"adela_voss":[dict(start=0,end=duration,value="X",strength=0)],"lily":[]},captions=[])


if __name__=="__main__":
    tracks=json.loads((GAME/"data/music_catalog.json").read_text(encoding="utf8"))["tracks"]
    season={}
    for name,action,jingle,tint,shots in SHOWS:
        title="Pull Up a Chair" if name=="pull_up_a_chair" else tracks[name]["title"]
        row=dict(title=title,action=action,jingle=jingle,tint=tint)
        if shots:
            row.update(reduce_track(name,shots.split()))
            print(name,row["duration"],row["bpm"])
        season[name]=row
    (STAGE/"season.json").write_text(json.dumps(season,ensure_ascii=False,separators=(",",":"))+"\n",encoding="utf8")
