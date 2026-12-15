"""Draw the V3 trade marks. Run from any directory with Pillow and numpy."""
from pathlib import Path
from math import cos, sin, pi

import numpy as np
from PIL import Image, ImageDraw, ImageFont

GAME = Path(__file__).resolve().parents[2] / 'game'
FONTS = GAME / "assets/fonts"
FACES = ["abrilfatface/AbrilFatface-Regular", "limelight/Limelight-Regular",
         "oldstandardtt/OldStandard-Bold", "courier_prime/CourierPrime-Bold"]
COPY = [
    ("Violet Tide", "S I L K S   •   D Y E   W O R K S", "542641", "f4ae79"),
    ("POLAR ICE", "PURE  BRINE    —    DAILY  DELIVERY", "144259", "96d4cc"),
    ("SPINE & SON", "BOOKBINDERS     •     GILT  EDGES", "922816", "f6c655"),
    ("Last Cup", "H O T   C O F F E E   •   5 ¢", "47211d", "ee743b"),
    ("PIGEON POST", "OVERNIGHT   •   ALL  BOROUGHS", "163450", "ec7861"),
    ("BIAS CUT", "DRESSMAKING     &     ALTERATIONS", "194335", "f4ba56"),
    ("Borrowed Time", "W A T C H E S    •    R E P A I R S", "372939", "e49246"),
    ("SUNDAY BEST", "SHIRTS   •   COLLARS   •   STEAM", "284854", "a7d7bd"),
    ("Lost Letters", "P O S T A L   A R C H I V E", "672f22", "efac62"),
    ("NIGHT EDITION", "TOMORROW’S   NEWS    TONIGHT", "201f26", "ee4b2d"),
    ("BLUE NOTE", "PHONOGRAPH    RECORDS", "152b50", "6fb7bb"),
    ("Left Luggage", "PIERS   2    •    5    •    9", "254537", "deb770"),
    ("Glass Garden", "THE   BELL   FLOWERS    IN    BLOOM", "1d453e", "aacd70"),
    ("RENT PARTY", "U P R I G H T    &    T U B", "6f2637", "fbb955"),
    ("Night Press", "MUSIC   ON   THE   LATE   SHIFT", "14314b", "ef693c"),
    ("Shadow House", "M O V I N G    P I C T U R E S", "28213b", "e3a859"),
]


def sign(i):
    main, small, bg, accent = COPY[i]
    bg, accent, ivory, ink = '#' + bg, '#' + accent, '#fff2cb', '#171416'
    img = Image.new('RGB', (768, 320), bg)
    d = ImageDraw.Draw(img)
    for border, width, color in [(0, 10, ivory), (11, 5, ink), (20, 3, accent)]:
        d.rounded_rectangle((border, border, 767-border, 319-border), 3+i%4*6, outline=color, width=width)
    for x in (51, 717):
        for y in (52, 268):
            d.polygon([(x-13,y), (x,y-13), (x+13,y), (x,y+13)], accent)
    for side in (-1, 1):
        for j in range(3):
            d.line((384+side*53, 48+j*9, 384+side*(252-j*39), 48+j*9), accent, 4)
    d.ellipse((344, 15, 424, 95), ivory, ink, 4)
    d.ellipse((350, 21, 418, 89), bg, accent, 3)
    # One pictogram for each firm.
    if i in (0, 1, 12):
        for j in range(6):
            a = j*pi/3
            x, y = 384+17*cos(a), 55+17*sin(a)
            if i == 1:
                d.line((384,55,x+8*cos(a),y+8*sin(a)), ivory, 4)
            else:
                d.ellipse((x-8,y-8,x+8,y+8), accent)
        d.ellipse((377,48,391,62), ivory)
    elif i in (2, 4, 8, 9, 14):
        d.rectangle((362,41,406,70), ivory)
        if i in (4, 8):
            d.line((362,41,384,59,406,41), bg, 3)
            d.ellipse((380,55,388,63), accent)
        else:
            d.line((384,41,384,70), bg, 3)
            for j in range(4):
                d.line((365,46+5*j,380,46+5*j), bg, 2)
            d.rectangle((388,46,402,60), bg)
    elif i in (3, 11):
        d.ellipse((391,45,408,60), outline=ivory, width=4)
        d.rectangle((364,44,400,63), ivory)
        if i == 3:
            d.line((361,68,404,68), accent, 4)
        else:
            d.rectangle((376,38,391,47), outline=ivory, width=3)
            for x in (371,393):
                d.line((x,45,x,63), bg, 4)
    elif i in (5, 7):
        for j in (-1,1):
            d.ellipse((377+j*10,58,391+j*10,72), outline=ivory, width=4)
            d.line((384+j*10,59,384-j*14,36), ivory, 4)
    elif i in (6, 10, 15):
        d.ellipse((361,32,407,78), ink, ivory, 3)
        if i == 6:
            d.line((384,36,384,55,396,61), ivory, 4)
        elif i == 10:
            d.ellipse((374,45,394,65), accent)
            d.ellipse((381,52,387,58), ivory)
        else:
            d.ellipse((373,39,402,68), ivory)
            d.ellipse((381,36,404,62), ink)
    else:
        d.line((390,64,390,37,404,46), ivory, 5)
        d.ellipse((369,58,391,72), ivory)

    def text(words, face, width, height, y, color, shadow):
        font = ImageFont.truetype(str(FONTS / (FACES[face]+'.ttf')), 176)
        bbox = font.getbbox(words)
        mask = Image.new('L', (bbox[2]-bbox[0], bbox[3]-bbox[1]))
        ImageDraw.Draw(mask).text((-bbox[0],-bbox[1]), words, 255, font)
        mask = mask.resize((width, height), Image.Resampling.LANCZOS)
        x = 384 - width//2
        if shadow:
            for k in range(9,0,-1):
                img.paste(ink, (x+k,y+k), mask)
        img.paste(color, (x,y), mask)

    text(main, [0,1,2,0,1,1,2,0,2,3,1,0,0,1,2,0][i], 649, 105, 103, ivory, True)
    d.line((91,229,677,229), accent, 3)
    text(small, 3, 549, 32, 249, accent, False)
    return np.asarray(img)


def main():
    atlas = Image.new("RGBA", (3072,1280))
    rng = np.random.default_rng(1929)
    for i in range(16):
        alpha = rng.normal(178, 30, (320,768))
        for width in (4, 16, 64):
            grain = Image.fromarray(rng.normal(0, 24, (320//width,768//width)).astype('float32'))
            alpha += np.asarray(grain.resize((768,320), Image.Resampling.BICUBIC))
        alpha[::18,:] *= .45
        for y in range(0,320,18):
            alpha[y:y+18,(y//18%2)*23::46] *= .48
        alpha[alpha < 98] *= .15
        art = Image.fromarray(np.dstack((sign(i), alpha.clip(0,235).astype('uint8'))))
        atlas.paste(art, (i%4*768,i//4*320))
    atlas.save(GAME / "showcase/ward_type.webp", quality=92, method=5)


if __name__ == "__main__":
    main()
