import numpy as np

# Absolute seconds on each library master. Each tuple is (singer, caption,
# mouth attacks, release). A=closed, B=consonants, C=spread, D=open,
# E=rounded, F=pursed, G=lip/teeth, H=tongue. A gap leaves the face at rest.
# Timed by ear against the isolated vocals, checked against CTC character
# emissions and Parakeet token starts. The parts are staging assignments.
LEAD = "adela_voss"
ANSWER = "lily"
PHRASES = {
"glass_orchard": [
 (LEAD,"","8.10F 10.92E 11.34D 12.62C 12.98D",13.79),
 (LEAD,"","14.49H 14.62D 15.20H 15.31D 15.93E 16.38F 19.92E 20.17D",21.69),
 (LEAD,"","22.62A 24.28B 24.52D 26.31C 26.51D",27.28)],
"stripes_of_velvet": [
 (ANSWER,"","0.36D 1.36C",1.84),
 (ANSWER,"","2.78A 3.67C 3.81A",4.76),
 (LEAD,"Stripes of light on velvet skin","5.34B 5.62D 5.87C 5.98A 6.08B 6.24D 6.34G 6.43H 6.54D 6.95C 7.13B 7.27E 7.53B 7.66G 7.79C 8.02H 8.16G 8.28C 8.53B 8.94C 9.62B",9.86),
 (LEAD,"A whispered command","10.4D 10.72F 10.79C 10.93B 11.04A 11.13C 11.28B 11.41D 11.54A 11.65D 11.94B",12.03),
 (LEAD,"Let the ritual begin","12.04H 12.14C 12.35B 12.53D 12.73B 12.91C 13.09B 13.23F 13.44D 13.57H 13.73A 13.88C 14.07B 14.19C 14.72B",14.9),
 (LEAD,"Now turn over for me, my dear","15.72B 15.84D 16.05F 16.19B 16.32C 16.64B 16.75E 16.95G 17.05C 17.18G 17.31E 17.64A 17.77C 18.38A 18.53D 18.85C 19.03B 19.15C 19.77B",19.98),
 (LEAD,"And leave behind all that you fear","20.53D 20.73B 20.86H 20.98C 21.17G 21.28A 21.38C 21.59D 21.87C 22.11B 22.32E 22.74H 22.92B 23.08D 23.38B 23.56F 23.96G 24.07C 24.56D 24.87C 25.20B",25.32),
 (ANSWER,"","25.82D 26.64E 26.82F 29.16E 29.35D",30.17)],
"bloom_in_the_quiet": [
 (LEAD,"Let the quiet start to bloom","5.74H 5.84C 6.06B 6.21D 6.34B 6.4F 6.5D 6.78C 6.94B 7.15D 7.43B 7.59F 7.76A 7.85H 7.92F 8.25A",8.4),
 (LEAD,"Just the hum inside this room","14.21B 14.33D 14.49B 14.69D 15.04A 15.27C 15.43B 15.59D 15.8C 15.94B 16.07C 16.24B 16.37F 16.65A",16.78),
 (LEAD,"This relief is mine to own","22.71B 22.79C 23.03B 23.17C 23.31H 23.42C 23.67G 23.78C 23.96B 24.06A 24.15D 24.34C 24.45B 24.62F 24.87E 25.37B",25.53)],
"under_the_canopy": [
 (LEAD,"","4.61C 4.91D 7.03C 7.2D 9.76E 10.02D 11.41C",11.83),
 (LEAD,"","18.14D 20.38C 20.64D 21.91E 22.09D 24.12C",24.66)],
"golden_hour_blinds": [
 (LEAD,"Golden hour on the blinds","3.28B 3.38E 3.67H 3.82B 3.93C 4.13D 4.55F 4.78B 4.98E 5.2B 5.46D 5.62A 5.72H 5.81D 6.06C 6.25B",6.38),
 (LEAD,"Leaving all the noise behind","6.48H 6.57C 6.86G 6.99C 7.26B 7.43E 7.63H 7.77B 7.88D 8.03B 8.14E 8.37C 8.52B 8.65A 8.76C 8.94D 9.19C 9.34B",9.46),
 (LEAD,"Clean desk, open window","9.73B 9.8H 9.91C 10.28B 10.6C 10.94B 11.41E 11.72A 11.81C 11.96B 12.08F 12.17C 12.34B 12.44E",12.7),
 (LEAD,"A brand new day is starting slow","12.76D 12.91A 13.01B 13.12D 13.32B 13.48F 13.75B 13.87C 14.42B 14.66D 14.93B 15.07C 15.23B 15.41H 15.54E",16.02),
 (LEAD,"Clean desk, open window","16.15B 16.25H 16.34C 16.74B 17.05C 17.39B 17.84E 18.16A 18.25C 18.4B 18.51F 18.62C 18.79B 18.91E",19.29),
 (LEAD,"Watching how the breezes blow","19.36F 19.47D 19.66B 19.83C 20.06B 20.22D 20.39F 20.53B 20.68D 20.87A 20.97B 21.08C 21.31B 21.47C 21.65B 21.81A 21.9H 22.01E",22.49)],
"a_threat_in_the_blue": [
 (LEAD,"Palm trees sway","3.01A 3.13D 3.61A 3.78B 3.98C 4.4B 4.58F 4.71C",5.35),
 (LEAD,"Asphalt shines","5.99D 6.43B 6.65G 6.82E 7.14H 7.29B 7.59D 7.95C 8.21B",8.5),
 (LEAD,"The sky is blue","11.72B 11.83D 12.03B 12.26D 12.76C 13.31B 13.49A 13.58H 13.68F",14.23),
 (LEAD,"By strict design","14.59A 14.69D 14.87C 14.99B 15.34C 15.55B 15.86C 16.02B 16.23D 16.66C 16.93B",17.08),
 (LEAD,"Everything stable","17.56C 17.87G 17.98C 18.35B 18.53C 18.82B 19.14C 19.63A 19.75D 19.93H",20.09),
 (LEAD,"Everything bright","20.5C 20.79G 20.92C 21.26B 21.45C 21.77B 22.02A 22.15B 22.29D 22.65C 22.85B",22.97),
 (LEAD,"A perfect day","23.35D 23.69A 23.82C 24.29G 24.46C 24.74B 25.06C",25.77),
 (LEAD,"That feels like a threat","26.22B 26.33D 26.51G 26.65C 26.91H 27.06B 27.2H 27.29D 27.52C 27.66B 27.78D 27.98B 28.2C 28.63B",28.78)],
"amber_rivers": [
 (LEAD,"","0.14D 2.61E 3.43F",5.97),
 (LEAD,"Amber rivers on my skin","6.28D 6.91A 7.04A 7.19C 7.91B 8.13C 8.69G 8.87C 9.31B 9.63E 10.06B 10.23A 10.36D 10.72C 10.94B 11.21C 11.8B",11.97),
 (LEAD,"Weightless now as the glow begins","12.41F 12.55C 13.09B 13.26H 13.44C 13.78B 14.08D 14.58F 14.89D 15.07B 15.27C 15.43B 15.56H 15.69E 16.32A 16.45C 16.85B 17.05C 17.93B",18.2),
 (LEAD,"Worth crashing into","18.61F 18.85C 20.06B 20.45D 20.8B 21.14C 21.67B 21.96C 22.4B 22.84F 26.42E 26.58F",29.54),
 (ANSWER,"Oh, so worth crashing into","24.89E 25.19B 25.34E 25.54F 25.64C 26.19B 26.5D 26.79B 26.94C 27.13B 27.32C 27.6B 27.86F",29.79)],
"the_third_thread": [
 (LEAD,"The path was set in two colors","4.48B 4.58D 4.75A 4.85D 5.21B 5.37F 5.48D 5.77B 6.02C 6.24B 6.35C 6.47B 6.56F 6.83B 6.98D 7.26H 7.45C 7.77B",7.9),
 (LEAD,"A fragile line","7.99D 8.14G 8.32D 8.61B 8.79C 9.01H 9.23D 10.43C 11.13B",11.4),
 (LEAD,"A third thread joins the pattern","13.51D 13.76B 13.97C 14.35B 14.58C 14.89B 15.11E 15.41C 15.58B 15.78D 15.92A 16.04D 16.3B 16.46C 16.76B",16.87),
 (LEAD,"And the vectors align","16.98D 17.13B 17.28C 17.38G 17.51C 17.65B 17.82C 17.99B 18.13D 18.27H 18.41D 19.36C 19.76B",20.02)],
"the_discipline_of_shadows": [
 (LEAD,"They sent me there","4.48B 4.58C 4.85B 5.03C 5.22B 5.32A 5.42C 5.65B 5.87C 6.23B",6.38),
 (LEAD,"To learn how to be a man","6.63B 6.76F 7.02H 7.16C 7.56B 7.79D 8.04F 8.18B 8.31F 8.49A 8.61C 9.01D 9.24A 9.4D 10.04B",10.27),
 (LEAD,"Another shadow in the perfect lines","16.24D 16.43B 16.58D 16.84B 16.97C 17.23B 17.48D 17.79B 17.94E 18.28C 18.46B 18.64D 18.82A 18.95C 19.18G 19.33C 19.59B 19.84H 20D 20.61C 21.02B",21.35)],
"kindness_for_the_unseen": [
 (LEAD,"","0.08A 0.43B 0.54A",.88),
 (LEAD,"A rainy Tuesday","0.94D 1.15B 1.3C 1.55B 1.66C 1.83B 1.98F 2.28B 2.49C",2.9),
 (LEAD,"A quiet policy that holds the space","3.42D 3.67B 3.76F 3.83D 4.04C 4.12A 4.23D 4.39H 4.52C 4.69B 4.8C 5B 5.12D 5.35E 5.55H 5.7B 5.82D 5.96B 6.08A 6.17C 6.49B",6.69),
 (LEAD,"A clause for the rainy days","6.92D 7.09B 7.17H 7.25E 7.53B 7.65G 7.75E 7.88B 8.01D 8.15B 8.25C 8.48B 8.59C 8.75B 8.9C 9.26B",9.45),
 (LEAD,"Protecting a soul I'll never see","10.36A 10.48B 10.57E 10.68B 10.78C 10.9B 11.05C 11.24B 11.32D 11.44B 11.57E 11.88H 12D 12.16H 12.29B 12.42C 12.59G 12.72C 12.87B 13.06C",13.75),
 (ANSWER,"","13.74F 15.12E 15.33F",16.59),
 (LEAD,"It's a shelter on a gray horizon","16.9C 17.07B 17.22D 17.39B 17.56C 17.73H 17.87B 18.02E 18.15B 18.25D 18.35B 18.52C 18.78D 18.94B 19.12D 19.37C 19.55B 19.67D 19.87B",20.02),
 (LEAD,"A kindness for the unseen","20.44D 20.6B 20.74D 20.95C 21.09B 21.26C 21.43B 21.58G 21.75E 21.94B 22.08D 22.51B 22.87C 23.52B",23.7),
 (ANSWER,"A kindness for the unseen","23.9D 24.08B 24.21D 24.46C 24.59B 24.72C 24.89B 25.04G 25.23E 25.39B 25.53D 25.96B 26.25C 26.74B",26.92)],
}

# Shot entry in master seconds. Each wash follows a different dramatic rise:
# first pickup, full colour, musical crest, release.
EDITS = {
 "glass_orchard": ("0:truss 1.45:toast 2.64:bells 4.04:floor 7.82:profile 11.31:refrain 14.12:keys 16.23:river 19.66:adela 22.05:floor 26.08:duet 28.32:bow", [4,11.3,15.9,27.4]),
 "stripes_of_velvet": ("0:lily 2.56:smoke 5.14:profile 7.6:adela 10.02:floor 15.48:reeds 17.4:profile 20.32:refrain 25.45:reply 28.56:duet", [0,7.6,23.9,29.8]),
 "bloom_in_the_quiet": ("0:keys 1.46:fizz 2.74:bells 5.3:adela 8.57:floor 13.92:profile 17.02:brushes 19.68:river 22.28:refrain 25.79:bow", [5.5,14.3,24,28.4]),
 "under_the_canopy": ("0:fan 2.49:reeds 4.28:adela 8.22:duet 11.88:floor 17.87:profile 21.68:refrain 24.92:jingle 26.71:truss 28.76:bow", [3,8,21,27.8]),
 "golden_hour_blinds": ("0:house 1.74:keys 3.08:adela 6.35:profile 9.55:floor 15.97:duet 18.99:reply 22.68:till 24.94:iron 27.71:bow", [1,6,17.9,25]),
 "a_threat_in_the_blue": ("0:iron 1.53:permit 2.78:duet 5.78:adela 8.63:floor 13.41:profile 17.39:duet 20.32:tilt 23.18:truss 26.06:threat 28.91:drums", [11.72,17.6,26.3,30.6]),
 "amber_rivers": ("0:adela 3.32:river 6.1:profile 9.49:toast 11.98:floor 18.36:adela 22.67:refrain 24.79:reply 27.08:duet", [0,7.9,24.9,30.7]),
 "the_third_thread": ("0:strings 1.91:bells 3.14:jingle 4.31:profile 7.9:refrain 11.59:brushes 13.23:adela 16.9:duet 20.1:floor 26.37:dance 28.78:bow", [4.5,9.1,18.32,26]),
 "the_discipline_of_shadows": ("0:marquee 2.37:brushes 4.25:silhouette 6.62:profile 10.48:floor 15.92:tilt 18.68:threat 21.6:iron 23.57:smoke 25.78:bass 28.66:bow", [4,10,19.75,29]),
 "kindness_for_the_unseen": ("0:profile 3.22:adela 6.68:floor 11.3:refrain 13.65:lily 16.7:river 18.74:permit 20.26:adela 23.78:reply 27.1:bow", [3,10.5,23.88,29.4]),
}

# These are staged harmony passages in a combined vocal stem. Lily joins only
# the refrains, slightly behind the lead. The other answers have their own cues.
HARMONIES = {"golden_hour_blinds":[4,5], "a_threat_in_the_blue":[0,1,4,5,7]}


def perform(name, envelope):
    voices = {LEAD: [], ANSWER: []}
    captions = []
    for i, (who, lyric, notes, release) in enumerate(PHRASES[name]):
        keys = [(float(x[:-1]), x[-1]) for x in notes.split()]
        if lyric:
            # The caption layer picks the first active block. Give the reply
            # the screen as soon as it starts, even while a lead vowel sustains.
            if captions and captions[-1]["end"] > keys[0][0]:
                captions[-1]["end"] = keys[0][0]
            captions.append(dict(start=keys[0][0], end=release, text=[lyric]))
        for (a, shape), (b, _) in zip(keys, keys[1:] + [(release, "")]):
            assert a < b and shape in "ABCDEFGH", (name,a,b,shape)
            # Rearticulate a sustained vowel with the actual swell of the voice.
            edges = np.linspace(a,b,1+int(np.ceil((b-a)/.15)))
            for x,y in zip(edges,edges[1:]):
                level = float(np.mean(envelope[round(x*100):round(y*100)]))
                if level < .025: continue
                strength = round(.38 + .62*level**.65,3)
                voices[who].append(dict(start=round(float(x),3), end=round(float(y),3),value=shape,strength=strength))
                if i in HARMONIES.get(name,[]):
                    voices[ANSWER].append(dict(start=round(float(x)+.035,3),end=round(float(y)+.035,3),
                                               value=shape,strength=round(strength*.82,3)))
    edit,wash = EDITS[name]
    cuts = [[float(at),shot] for at,shot in (part.split(":") for part in edit.split())]
    return dict(voices=voices, captions=captions, cuts=cuts, wash=wash)
