"""Render For the Company File for Orison V4. Needs numpy and ffmpeg/libvorbis.
Run this file directly to rebuild game/showcase/v4/negative/*.ogg. No samples,
soundfonts, voices or recording devices are used. Time is local to each cut.
"""
from functools import lru_cache
from pathlib import Path
from subprocess import run
import numpy as np

ROOT = Path(__file__).resolve().parents[2] / "game/showcase/v4/negative"
SR = 32000
TAU = np.pi * 2
rng = np.random.default_rng(215)
DURATIONS = dict(car=32, mirror=33, company=17, work=11.5, home=11.5,
                 improvement=11.5, freedom=11.5, portrait=24, revisions=33,
                 collection=15, phone=15, roof=8)
EFFECTS = dict(bell=1.95, clack=.48, tap=.51, shutter=1.04,
               wind=1.27, stamp=.67, ring=2.8, lift=.58)


def clock(seconds):
    return np.arange(round(seconds * SR)) / SR


def soft(t, attack, release):
    return np.minimum(1, t / attack) * np.clip((t[-1] - t) / release, 0, 1)


def noise(t, lo, hi):
    # Band-limited noise with broad acoustic edges.
    freq = np.fft.rfftfreq(len(t), 1/SR)
    spectrum = np.fft.rfft(rng.normal(size=len(t)))
    spectrum /= np.sqrt(1+(freq/hi)**6)
    spectrum *= freq / np.hypot(freq, lo)
    y = np.fft.irfft(spectrum, n=len(t))
    return y / max(y.std(), 1.e-7)


def strike(f, decay, color="brass"):
    modes = {
        "brass": [1, 1.006, 2.14, 2.82, 4.05, 5.36, 6.84],
        "steel": [1, 1.46, 1.84, 2.67, 4.45, 5.2, 6.1],
        "wood": [1, 1.42, 2.07, 3.74, 4.6, 6.1, 7.27],
    }[color]
    t = clock(decay * 5 + .026)
    y = sum(np.sin(TAU * f * r * t)*np.exp(-t*(1+i*.58)/decay)/(1+i*.62)
            for i, r in enumerate(modes) if f*r < 14000)
    return (y + noise(t, 500, 6000)*.29*np.exp(-t*233))*soft(t,.00045,.012)


def brush(d, lo=1800, hi=7500):
    t = clock(d)
    return noise(t,lo,hi) * soft(t,d*.18,d*.67)


def slide(f, g, d):
    t = clock(d)
    phase = TAU*t*(f + .5*(g-f)*t/d)
    return np.sin(phase) * np.exp(-5*t/d) * soft(t,.002,.015)


def mix(buf, at, y, gain=1., pan=0.):
    i = int(at*SR)
    if i < 0:
        y = y[-i:]
        i = 0
    if i >= len(buf):
        return
    n = min(len(y), len(buf)-i)
    target = buf[i:i+n]
    pair = np.sqrt([1-pan, 1+pan])*gain
    target[:,0] += y[:n]*pair[0]
    target[:,1] += y[:n]*pair[1]


def track(seconds):
    return np.zeros((round(seconds*SR),2))


def room(x, size, wet):
    # Early sidewall and ceiling returns, then a diffuse tail with a darker
    # high end. The passage behind the ride has much longer first reflections.
    result = x.copy()
    t = clock(size)
    length = 1 << (len(x) + len(t) - 1).bit_length()
    for c in range(2):
        ir = noise(t,240,3400)*np.exp(-6*t/size)*np.minimum(t/(.12*size),1)
        ir *= .65 / np.linalg.norm(ir)
        for first, gain in [(.026,.63),(.052,-.48),(.077,.39),(.114,.22)]:
            ir[int((first+rng.uniform(0,.012))*len(t))] += gain
        src = x[:,c]*.71 + x[:,1-c]*.29
        result[:,c] += np.fft.irfft(np.fft.rfft(ir,length) *
                                    np.fft.rfft(src,length), length)[:len(x)] * wet
    return result


def effects():
    result = {}
    for name, seconds in EFFECTS.items():
        out = track(seconds)

        def knock(at, pitch, decay, g, color="steel", p=0):
            mix(out,at,strike(pitch,decay,color),g,p)

        if name == "bell":
            knock(.002,282,.035,.45)
            knock(.016,784,.365,.79,"brass")
            knock(.03,1177,.211,.23,"brass")
            knock(.092,232,.024,.16)
        if name == "tap":
            knock(.001,494,.076,.45)
            knock(.004,196,.039,.53,"wood")
            knock(.001,1894,.023,.23,"brass")
        if name == "clack":
            knock(.001,392,.026,.69)
            knock(.013,148,.042,.83,"wood",-.23)
            knock(.064,666,.015,.29)
            mix(out,.013,brush(.065),.108)
        if name == "stamp":
            mix(out,0.,brush(.09,320,1900),.125)
            knock(.067,116,.059,1.1,"wood")
            mix(out,.069,slide(124,37,.193),.964)
            knock(.075,680,.027,.35)
            mix(out,.102,brush(.087),.076)
            knock(.208,239,.032,.51,"wood")
        if name == "wind":
            for j in range(2):
                t0 = j*.524
                mix(out,t0,brush(.35,420,1850),.085)
                for i in range(12):
                    knock(t0+.015+i*.016+.0012*i*i, 920-i*21, .012,.19+i*.014,p=.2-j*.31)
                knock(t0+.395,312,.037,.92)
        if name == "shutter":
            mix(out,0,brush(.078,125,490),.141)
            knock(.028,331,.019,.4)
            knock(.045,1162,.044,.72)
            mix(out,.046,brush(.095),.32)
            knock(.074,141,.032,1.22,"wood")
            knock(.136,429,.033,.67)
            knock(.171,2102,.046,.175)
            mix(out,.102,brush(.39,1700,3800),.047)
        if name == "ring":
            for start in [0.,1.06]:
                for j in range(13):
                    pitch = [747,941][j%2]
                    knock(start+j*.049,pitch,.133,.53,"brass",(-1)**j*.285)
                    knock(start+j*.049,164,.017,.25)
        if name == "lift":
            knock(.003,151,.053,.81,"wood")
            mix(out,.021,brush(.126,270,1900),.103)
            knock(.058,604,.035,.31)
            knock(.106,329,.029,.56)
            knock(.132,1068,.016,.25)
            mix(out,.172,brush(.388,700,3200),.016)
        result[name] = room(out,.35 if name != "ring" else .81,.25)
    return result


# In F major, with borrowed iv and altered secondary dominants on the
# turnaround. Roots are sounding pitches. The bourdon walks below the frame.
CHANGES = [
    (41, [53,57,60,62]), (38,[53,57,60,64]),
    (43, [53,58,62,65]), (36,[52,58,62,69]),
    (41, [53,57,60,64]), (38,[54,57,60,63]),
    (43, [53,58,62,65]), (36,[52,58,62,67]),
    (34, [53,57,62,65]), (37,[53,56,59,63]),
    (41, [53,57,60,62]), (38,[54,57,60,64]),
    (43, [53,58,62,65]), (36,[52,58,62,69]),
    (41, [53,57,60,62]), (36,[52,55,58,62])
]

# Beat, pitch and held beats. Short pickup notes sit behind the wheel.
# Give us a smile for the company file / the smile goes home with you
# The plate stays here for a hundred years / in case we need another you
TUNE = [
    (0,69,.45),(.64,70,.28),(1,72,.42),(1.66,74,1.03),(3,72,.44),
    (3.67,69,.29),(4,65,.53),(4.67,69,.25),(5,72,.45),(5.66,76,1.43),
    (7.67,74,.28),(8,70,.91),(9,69,.40),(9.66,67,1.17),(11,65,.47),(12,64,2.32),
    (15.67,65,.25),(16,69,.53),(16.66,72,.27),(17,77,1.33),(18.67,76,.30),
    (19,72,.33),(19.66,69,.83),(20.67,72,.29),(21,75,1.56),(23.66,74,.27),
    (24,70,.61),(25,69,.39),(25.67,67,.83),(26.66,65,.31),
    (27,64,.36),(27.67,67,.28),(28,65,2.7)
]


def hz(note):
    return 440 * 2**((note-69)/12)


@lru_cache(192)
def note(kind, key, d, vowel=0):
    # Natural pitch transients for reeds, shapeable vowel resonances, and
    # struck courses with slightly sharp upper partials. Soft ends keep cuts clean.
    f = hz(key)
    t = clock(d+.09)
    if kind in ("pluck","felt","chop"):
        rate, fall, attack, width = {
            "pluck": (3.,.44,.008,.00006), "felt": (1.7,.73,.009,.00026),
            "chop": (6.,.55,.003,.00018)
        }[kind]
        y = np.zeros_like(t)
        for k in range(1,11):
            phase = t*TAU*f*k*(1+width*k*k) + .24*(1-np.exp(-t*19))
            y += np.sin(phase)*np.exp(-t*(rate+.65*k))/k**fall
        y += noise(t,200,1850)*.132*np.exp(-t*87)
        return y*soft(t,attack,.104)
    if kind == "glass":
        y = np.sin(TAU*f*t)*np.exp(-2.4*t)
        y += .232*np.sin(TAU*f*3.92*t)*np.exp(-5.5*t)
        y += .093*np.sin(TAU*f*6.22*t)*np.exp(-12*t)
        return y*soft(t,.003,.123)
    # Horn and a little ensemble of wordless voices singing through a
    # spring-driven phonograph. The soprano's vowel changes on the held "you".
    horn = kind == "horn"
    air = np.clip(t/.133,0,1)
    cents = np.sin(TAU*(4.85+.047*(key%7))*t + .41*key) * air*.0054
    cents += .0014*np.sin(TAU*.67*t) + .0017*np.sin(TAU*1.9*t)
    cents -= (.065 if horn else .028)*np.exp(-t*26.)
    phase = TAU*f*np.cumsum(1+cents)/SR
    color = [(785,1270,2870),(532,1833,2493),(401,903,2220),(465,2310,2940)][vowel]
    y = np.zeros_like(t)
    for k in range(1,min(25, int(6500/f))):
        h = k*f
        if horn:
            weight = (.36 + 1.43*np.exp(-((h-1210)/760)**2)) / k**.93
            weight = weight*(.69+air*.31) if k>2 else weight
        else:
            weight = .13 + sum(w*np.exp(-((h-c)/b)**2)
                         for c,w,b in zip(color,[1.28,.78,.46],[214,259,340]))
            weight /= k**.91
        y += np.sin(phase*k + k*k*.062)*weight
    y /= max(y.std(),.08)*1.58
    y += noise(t,450,2950)*(.017+.124*np.exp(-t*43))
    return y*soft(t,.047 if horn else .065,min(.21,d*.33+.06))


def line(buf, start, part, key, beats, volume, pan, vowel=0):
    mix(buf,start+rng.uniform(-.007,.009),
        note(part,key,round(beats*.5,3),vowel),volume,pan)


def chorus(buf, start, volume, flush=False, limit=32, instrumental=False):
    for i,(beat, key, length) in enumerate(TUNE):
        if beat >= limit:
            break
        at = start+beat*.5
        if instrumental:
            line(buf,at,"glass",key,length+.45,volume,-.26)
            if length > .8:
                line(buf,at+.036,"horn",key-12,length,volume*.91,.16)
            continue
        vowel = 2 if i in (15,31) else [3,0,1,0,1,2][i%6]
        line(buf,at,"choir",key,length,volume*.72,-.109,vowel)
        if length>.32:
            line(buf,at+.013,"choir",key+.095,length*.976,volume*.39,.27,vowel)
        if length>.91:
            chord = CHANGES[(int(beat)//4) % 16][1]
            third = max(n for n in chord if n < key-1)
            line(buf,at+.025,"choir",third-.04,length,volume*.41,.042,vowel)
            line(buf,at+.061,"horn",key-12,length*.88,volume*.38,-.28)
        if flush and beat in (12,28):
            line(buf,at+.66,"choir",key-12 if beat==12 else key+7,1.04,volume*.8,.39,2)
    for beat, key in [(7.33,62),(7.68,65),(14.63,60),(15.04,62),(15.34,64),
                      (22.7,69),(23.05,67),(30.62,60),(31.02,57),(31.63,55)]:
        if beat < limit and not instrumental:
            line(buf,start+beat*.5,"horn",key,.36,volume*.53,.23)


def band(out, bars, level, offset=0., index=0, style="soft"):
    for j in range(bars):
        root, chord = CHANGES[(j+index)%16]
        start = offset+2*j
        if style == "parlour":
            line(out,start,"felt",root,2.5,level*.74,-.1)
            for k,i in enumerate([1,3,2,0,1,3]):
                line(out,start+[0,.34,.5,1,1.34,1.5][k],"felt",chord[i],
                     1.75,level*.34,.21)
            continue
        for k in range(4):
            time = start+k*.5
            if k in (0,2):
                key = root if k==0 else (root+7 if root<40 else root-5)
                line(out,time,"pluck",key,1.65,level*1.21,-.04)
                mix(out,time,slide(103,37,.145),level*.47)
            else:
                for m,key in enumerate(chord):
                    line(out,time+.006*m,"chop" if j%4!=3 else "felt",
                         key,.39,level*.2,.223)
                mix(out,time,brush(.122),level*.168,-.17)
            mix(out,time+.31,brush(.126,740,3670),level*(.047 if k!=3 else .078),.36)
        if j%2:
            line(out,start+1.66,"pluck",CHANGES[(j+1+index)%16][0]-1,.5,level*.83,-.03)


def water(out, t, level):
    for p in [-.68,.68]:
        y = noise(t,64,380) + .37*noise(t,740,4600)
        mix(out,0,y*(.73+.25*np.sin(t*2.9+p)+.24*np.cos(t*4.17)), level,p)


def wheels(out, t, level):
    rumble = noise(t,34,110) + noise(t,279,918)*.36
    mix(out, 0, rumble*(.61+.18*np.sin(t*TAU*2)+.14*np.sin(t*TAU*.5)),level*.19)
    for i in range(int(t[-1]*2)+1):
        at = i*.5
        pan = np.sin(at/1.7)*.33
        accent = level*[1.,.52,.76,.49][i%4]
        mix(out,at,strike(91+i%3,.044,"wood"), accent*.94,pan)
        mix(out,at+.057,strike(217,.033),accent*.52,-pan)
        mix(out,at+.014,brush(.133,310,2000),accent*.185,pan)
    for at in np.arange(3,t[-1],11):
        squeal = clock(1.45)
        y = np.sin(squeal*TAU*741+np.sin(squeal*14)*1.35)*soft(squeal,.31,.87)
        mix(out,at,y,level*.036,.43)


def crank(out, start, fx, level):
    # Punch, bell, cock, till. Leave the next step bare.
    for i,name in enumerate(["clack","bell","shutter","stamp"]):
        effect = fx[name].mean(axis=1)
        mix(out,start+i*.5,effect,level*[.6,.31,.38,.63][i],(i-1.5)*.232)


def record(out, t):
    hiss = noise(t,400,5100)*.011
    for i in np.arange(0.,t[-1],.7692):
        mix(out,i,brush(.016),rng.uniform(.025,.071))
    mix(out,0,hiss)
    # Gramophone saturation and a rounded top end, retaining the acoustic bass.
    freq = np.fft.rfftfreq(len(t),1/SR)
    horn = (1.+.29*np.exp(-((freq-1210)/575)**2))/np.sqrt(1+(freq/4520)**6)
    for i in [0,1]:
        out[:,i] = np.fft.irfft(np.fft.rfft(np.tanh(out[:,i]*.65))*horn,n=len(t))/.65


def reel(name, seconds, fx):
    t = clock(seconds)
    out = track(seconds)
    space, wet = .83,.32
    if name == "car":
        wheels(out,t,1.)
        crank(out,3.,fx,.78)
        band(out,12,.56,6.)
        chorus(out,8.,.49,instrumental=True)
        for i,k in enumerate([65,69,72,74,72,69,65]):
            line(out,25.+i*.34,"horn",k,.57,.42,-.2)
        crank(out,28.,fx,.58)
        mix(out,30,slide(123,32,1.8),.69)
        mix(out,30,brush(1.92,40,270),.241)
    if name == "mirror":
        water(out,t,.044)
        band(out,16,.58)
        chorus(out,0,.58)
        chorus(out,16,.53,True)
        for i in range(4):
            mix(out,31+i*.33,strike(431+i*110,.114,"brass"),.138,-.48+i*.29)
    if name == "company":
        # Portrait strips march in regimented blocks with one delayed voice.
        crank(out,0,fx,.75)
        band(out,6,.47,3.,8)
        for j, bar in enumerate([3.,5.,7.,9.,11.,13.]):
            for i,k in enumerate(CHANGES[j+8][1][1:]):
                line(out,bar+i*.168,"horn",k,.70,.218,-.23+i*.21)
            line(out,bar+.84,"felt",CHANGES[j+8][1][2]+12,.94,.33,.12)
        mix(out,15.13,fx["wind"].mean(axis=1),.44)
    if name in ("work","home","improvement","freedom"):
        idx = ["work","home","improvement","freedom"].index(name)
        water(out,t,.019)
        if idx == 0:
            band(out,5,.52,0)
            chorus(out,0,.44,limit=15,instrumental=True)
            for i in range(8):
                mix(out,1.+i,strike([698,881,784,659][i%4],.131,"brass"),.158,
                    -.6+.16*i)
                mix(out,1.34+i,fx["clack"].mean(axis=1),.147)
            crank(out,9.,fx,.47)
        if idx == 1:
            band(out,5,.67,0,8,"parlour")
            for i,k in enumerate([74,72,70,69,68,65,72,69,65,62,64,67]):
                line(out,i*.75,"glass",k,1.87,.19,-.37)
            mix(out,9.49,brush(.552,245,1614),.128)
            line(out,10.03,"felt",65,2.4,.32,.18)
        if idx == 2:
            band(out,5,.5,0,4)
            for j in range(4):
                for i in range(4-j):
                    line(out,j*2+i*.333,"horn",[65,69,72,76][i]-j,.56,.36,-.19)
                mix(out,j*2+1.48,brush(.355,580,3370),.137,.33)
            for k in range(7):
                line(out,8.21+.246*k,"glass",72-2*k,.64,.24,.46-k*.128)
        if idx == 3:
            for j in range(3):
                chorus(out,2*j,.49,limit=3)
            for beat in [6.02,6.36,6.51,7.17,7.51]:
                mix(out,beat,strike(339,.068,"wood"),.41,-.42)
                mix(out,beat+2.,strike(229,.065,"wood"),.35,.57)
    if name in ["car","mirror","company","work","home","improvement","freedom"]:
        record(out,t)
    if name == "portrait":
        band(out,3,.43,0,4)
        chorus(out,0,.404,limit=11)
        mix(out,6.1,brush(.617),.089)
        # 02:15, needle in the groove. Sustained voices enter in pairs.
        for i,k in enumerate([41,53,57,65,72,74]):
            line(out,7.+i*.036,"choir" if i else "horn",k,34,.17,-.4+.14*i,2)
        for pos in np.arange(7.,24.,.7692):
            mix(out,pos,brush(.036,760,3860),.062)
        water(out,t,.017)
        out *= (1.-.57*np.clip((t-7.1)/3.7,0.,1.))[:,None]
        space,wet = 1.72,.48
    if name == "revisions":
        space,wet = 3.15,.91
        water(out,t,.061)
        for bar in [0,4,8,14,18,24,28]:
            pan = np.sin(.454*bar)*.63
            mix(out,bar,slide(459,1285,.123),.33,pan)
            mix(out,bar+.5,strike(142,.047,"wood"),.48,pan)
            mix(out,bar+1.,slide(951,1714,.07),.23,-pan)
            mix(out,bar+1.5,strike(188,.056,"wood"),.37,-pan)
        for at in [2.9,6.43,13.11,20.83,26.43,31.29]:
            for i in range(3):
                mix(out,at+i*.14,brush(.26,450,2250),.048+i*.018,.42-i*.3)
        for at in [3.6,12.75,22.09]:
            mix(out,at,strike(213,.214),.113,.12)
            mix(out,at+.06,brush(.49,150,707),.075,-.32)
    if name == "collection":
        water(out,t,.037)
        band(out,6,.57,1.,8,"parlour")
        for j,k in enumerate([74,72,70,69,68,65]):
            line(out,1.22+j*1.5,"choir",k,2.84,.132,-.24,2)
        for at in [2.5,3.,9.,9.5]:
            mix(out,at,strike(869,.046),.26,.25)
        for i,k in enumerate([65,69,72,74]):
            line(out,11.55+i*.32,"glass",k,3.27,.179,.37)
        space,wet=1.91,.51
    if name == "phone":
        water(out,t,.033)
        mix(out,0,noise(t,1610,4600)*np.clip(t/15,0,1),.035)
        for i,k in enumerate([53,57,60,64,69,67,65]):
            line(out,2.+i*1.5,"felt",k,5.44,.151,-.25+i*.08)
        space,wet=1.8,.55
    if name == "roof":
        wheels(out,t,.24)
        for n,key in enumerate([41,53,57,60,65,69]):
            line(out,n*.192,"felt",key,5.46,.441,.074*n-.22)
        for beat,k in [(1,69),(1.34,70),(1.5,72),(1.83,74),(2.5,72),(3,69),(4,65)]:
            line(out,beat,"horn",k,1.27 if beat < 3. else 3.2,.232,.123)
        space,wet=2.4,.46
    return room(out,space,wet)


def save(name, data):
    t = clock(len(data)/SR)
    # Prevent compression from pumping during silence. Match level to the
    # arrangement, then apply a fixed soft knee and leave voice-over headroom.
    level = {"car":-20, "mirror":-20, "company":-22, "portrait":-24,
             "revisions":-30, "collection":-24, "phone":-30, "roof":-23}
    is_effect = name in EFFECTS
    peak = np.max(np.abs(data))
    gain = .64/peak if is_effect else 10**(level.get(name,-22)/20)/np.sqrt(np.mean(data**2))
    out = np.tanh(data * gain / .81)*.81
    out *= soft(t,.00045 if is_effect else .005,
                .005 if is_effect or name=="portrait" else (1.55 if name=="roof" else .22))[:,None]
    assert np.isfinite(out).all() and np.max(abs(out)) > .04
    path = ROOT / (name + ".ogg")
    run(["ffmpeg","-loglevel","error","-y","-f","f32le","-ar",str(SR),"-ac","2",
         "-i","pipe:0","-c:a","libvorbis","-q:a","4","-metadata",
         "title=For the Company File - "+name.title(),str(path)],
        input=out.astype("<f4").tobytes(),check=True)
    print(name, len(out)/SR, round(20*np.log10(out.std()),1), path.stat().st_size,flush=True)


if __name__ == "__main__":
    ROOT.mkdir(exist_ok=True)
    fx = effects()
    for action, audio in fx.items():
        save(action, audio)
    for section, duration in DURATIONS.items():
        save(section, reel(section, duration, fx))
