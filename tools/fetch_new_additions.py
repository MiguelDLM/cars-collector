#!/usr/bin/env python3
"""Downloads photos and stages new additions for:
- Light Up (Race to Celebrate)
- Holiday / Christmas series
- Missing Color Changers
- Neon Racers
- Ice Racers
- Deleting fake Glow Racers

SAFETY GUARANTEE: Never overwrites existing photos in assets/photos/
"""
import io
import json
import re
import time
import urllib.parse
import urllib.request
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
PHOTOS_DIR = ROOT / 'assets' / 'photos'
CONTRIBUTED_PATH = ROOT / 'tools' / 'source' / 'contributed.json'
APP_EDITS_PATH = ROOT / 'tools' / 'source' / 'app_edits.json'

BROWSER = {
    'User-Agent': (
        'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36'
    )
}

PREFERRED = re.compile(
    r'worthpoint|picclick|ebayimg|amazon|media-amazon|mattel|walmart|target|'
    r'toywiz|entertainmentearth|bigbadtoystore|hobbydb|mercari|ecrater', re.I
)
AVOID = re.compile(r'pinterest|imdb|youtube', re.I)

MAX_W, MAX_H, QUALITY = 640, 480, 80


def get_vqd(query):
    try:
        url = 'https://duckduckgo.com/?' + urllib.parse.urlencode(
            {'q': query, 'iax': 'images', 'ia': 'images'}
        )
        html = urllib.request.urlopen(
            urllib.request.Request(url, headers=BROWSER), timeout=15
        ).read().decode('utf-8', 'ignore')
        m = re.search(r'vqd=[\'"]?([\d-]+)', html)
        return m.group(1) if m else None
    except Exception as e:
        print(f"  vqd error for '{query}': {e}")
        return None


def search_images(query):
    vqd = get_vqd(query)
    if not vqd:
        return []
    try:
        url = 'https://duckduckgo.com/i.js?' + urllib.parse.urlencode(
            {'l': 'us-en', 'o': 'json', 'q': query, 'vqd': vqd, 'f': ',,,', 'p': '1'}
        )
        req = urllib.request.Request(
            url, headers={**BROWSER, 'Referer': 'https://duckduckgo.com/'}
        )
        data = json.load(urllib.request.urlopen(req, timeout=15))
        return data.get('results', [])
    except Exception as e:
        print(f"  search error for '{query}': {e}")
        return []


def score_result(res):
    src = res.get('image', '')
    w, h = res.get('width', 0) or 1, res.get('height', 0) or 1
    s = 0
    if PREFERRED.search(src):
        s += 60
    if AVOID.search(src):
        s -= 80
    if 300 <= w <= 2400:
        s += 20
    ratio = max(w, h) / min(w, h)
    if ratio < 1.8:
        s += 20
    return s


def download_and_convert(image_url, target_path):
    if target_path.exists():
        print(f"  [SKIP] {target_path.name} already exists.")
        return True
    try:
        req = urllib.request.Request(image_url, headers=BROWSER)
        data = urllib.request.urlopen(req, timeout=15).read()
        im = Image.open(io.BytesIO(data))
        if im.mode in ('RGBA', 'LA', 'P'):
            im = im.convert('RGBA')
            bg = Image.new('RGB', im.size, (255, 255, 255))
            bg.paste(im, mask=im.split()[-1])
            im = bg
        else:
            im = im.convert('RGB')
        im.thumbnail((MAX_W, MAX_H), Image.LANCZOS)
        target_path.parent.mkdir(parents=True, exist_ok=True)
        im.save(target_path, 'WEBP', quality=QUALITY, method=6)
        print(f"  [OK] Saved {target_path.name}")
        return True
    except Exception as e:
        print(f"  [FAIL] Could not download {image_url}: {e}")
        return False


NEW_ITEMS = [
    # 1. Light Up Racers
    {
        'id': 'custom_lightup_mcqueen',
        'nameEn': 'Lightning McQueen',
        'nameEs': 'Rayo McQueen',
        'releaseYear': 2026,
        'code': 'JJW65',
        'movieAppearance': 'Cars (2006)',
        'collectionType': 'Light Up',
        'rarity': 'Standard',
        'castingName': 'Mattel 1:55 Lightning McQueen Mold',
        'query': 'Lightning McQueen Race to Celebrate Light Up Racers Mattel Cars diecast',
    },
    {
        'id': 'custom_lightup_boost',
        'nameEn': 'Boost',
        'nameEs': 'Boost',
        'releaseYear': 2026,
        'code': 'JJW68',
        'movieAppearance': 'Cars (2006)',
        'collectionType': 'Light Up',
        'rarity': 'Standard',
        'castingName': 'Mattel 1:55 Boost Mold',
        'query': 'Boost Race to Celebrate Light Up Racers Mattel Cars diecast',
    },

    # 2. Holiday / Christmas Series
    {
        'id': 'custom_holiday_hotshot_mcqueen',
        'nameEn': 'Holiday Hotshot Lightning McQueen',
        'nameEs': 'Rayo McQueen Holiday Hotshot',
        'releaseYear': 2010,
        'code': 'T2946',
        'movieAppearance': "Mater's Tall Tales",
        'collectionType': 'Holiday',
        'rarity': 'Exclusive',
        'castingName': 'Mattel 1:55 Holiday Hotshot Lightning McQueen Mold',
        'query': 'Holiday Hotshot Lightning McQueen Mattel Cars diecast',
    },
    {
        'id': 'custom_holiday_reindeer_mater',
        'nameEn': 'Reindeer Mater',
        'nameEs': 'Mate Reno',
        'releaseYear': 2010,
        'code': 'T2953',
        'movieAppearance': "Mater's Tall Tales",
        'collectionType': 'Holiday',
        'rarity': 'Exclusive',
        'castingName': 'Mattel 1:55 Tow Mater Tow Truck Mold',
        'query': 'Reindeer Mater Mattel Cars diecast Christmas',
    },
    {
        'id': 'custom_holiday_wheehoo_mater',
        'nameEn': 'Whee-Hoo Winter Mater',
        'nameEs': 'Mate Whee-Hoo Invernal',
        'releaseYear': 2010,
        'code': 'V1604',
        'movieAppearance': "Mater's Tall Tales",
        'collectionType': 'Holiday',
        'rarity': 'Exclusive',
        'castingName': 'Mattel 1:55 Tow Mater Tow Truck Mold',
        'query': 'Whee-Hoo Winter Mater Mattel Cars diecast',
    },
    {
        'id': 'custom_holiday_snow_day_sally',
        'nameEn': 'Snow Day Sally',
        'nameEs': 'Sally Día de Nieve',
        'releaseYear': 2011,
        'code': 'V9880',
        'movieAppearance': "Mater's Tall Tales",
        'collectionType': 'Holiday',
        'rarity': 'Exclusive',
        'castingName': 'Mattel 1:55 Porsche 911 Carrera Mold',
        'query': 'Snow Day Sally Mattel Cars diecast Christmas',
    },
    {
        'id': 'custom_holiday_ramone',
        'nameEn': 'Christmas Cruiser Ramone',
        'nameEs': 'Ramone Crucero de Navidad',
        'releaseYear': 2011,
        'code': 'V9885',
        'movieAppearance': "Mater's Tall Tales",
        'collectionType': 'Holiday',
        'rarity': 'Exclusive',
        'castingName': 'Mattel 1:55 1959 Chevrolet Impala Lowrider Mold',
        'query': 'Christmas Cruiser Ramone Mattel Cars diecast',
    },
    {
        'id': 'custom_holiday_decked_out_doc',
        'nameEn': 'Decked Out Doc Hudson',
        'nameEs': 'Doc Hudson Navideño',
        'releaseYear': 2011,
        'code': 'V9881',
        'movieAppearance': "Mater's Tall Tales",
        'collectionType': 'Holiday',
        'rarity': 'Exclusive',
        'castingName': 'Mattel 1:55 1951 Hudson Hornet Mold',
        'query': 'Decked Out Doc Hudson Mattel Cars diecast Christmas',
    },
    {
        'id': 'custom_holiday_spirit_sheriff',
        'nameEn': 'Holiday Spirit Sheriff',
        'nameEs': 'Sheriff Espíritu Navideño',
        'releaseYear': 2011,
        'code': 'V9882',
        'movieAppearance': "Mater's Tall Tales",
        'collectionType': 'Holiday',
        'rarity': 'Exclusive',
        'castingName': 'Mattel 1:55 1949 Mercury Eight Police Cruiser Mold',
        'query': 'Holiday Spirit Sheriff Mattel Cars diecast',
    },
    {
        'id': 'custom_holiday_fuel_tide_fillmore',
        'nameEn': 'Fuel Tide Cheer Fillmore',
        'nameEs': 'Fillmore Navideño',
        'releaseYear': 2011,
        'code': 'V9883',
        'movieAppearance': "Mater's Tall Tales",
        'collectionType': 'Holiday',
        'rarity': 'Exclusive',
        'castingName': 'Mattel 1:55 1960 VW Bus Fillmore Mold',
        'query': 'Fuel Tide Cheer Fillmore Mattel Cars diecast',
    },
    {
        'id': 'custom_holiday_luigi_guido',
        'nameEn': 'Holiday Luigi & Holiday Guido',
        'nameEs': 'Luigi y Guido Navideños',
        'releaseYear': 2011,
        'code': 'V9884',
        'movieAppearance': "Mater's Tall Tales",
        'collectionType': 'Holiday',
        'rarity': 'Exclusive',
        'castingName': 'Mattel 1:55 Fiat 500 Mold',
        'query': 'Holiday Luigi Guido Mattel Cars diecast',
    },
    {
        'id': 'custom_holiday_santa_car',
        'nameEn': 'Santa Car',
        'nameEs': 'Coche Santa Claus',
        'releaseYear': 2010,
        'code': 'T2954',
        'movieAppearance': "Mater's Tall Tales",
        'collectionType': 'Holiday',
        'rarity': 'Exclusive',
        'castingName': 'Mattel 1:55 1957 Motorama Show Car Mold',
        'query': 'Santa Car Mattel Cars diecast Christmas',
    },
    {
        'id': 'custom_holiday_snowplow_mcqueen',
        'nameEn': 'Snowplow Lightning McQueen',
        'nameEs': 'Rayo McQueen Quitanieves',
        'releaseYear': 2012,
        'code': 'W6681',
        'movieAppearance': "Mater's Tall Tales",
        'collectionType': 'Holiday',
        'rarity': 'Exclusive',
        'castingName': 'Mattel 1:55 Lightning McQueen Mold',
        'query': 'Snowplow Lightning McQueen Mattel Cars diecast',
    },

    # 3. Missing Color Changers
    {
        'id': 'custom_cc_cruz_ramirez_rusteze',
        'nameEn': 'Cruz Ramirez (Rust-eze)',
        'nameEs': 'Cruz Ramirez (Rust-eze)',
        'releaseYear': 2020,
        'code': 'GNY97',
        'movieAppearance': 'Cars 3',
        'collectionType': 'Color Changers',
        'rarity': 'Standard',
        'castingName': 'Mattel 1:55 Cruz Ramirez Mold',
        'query': 'Cruz Ramirez Rust-eze Color Changers Mattel Cars diecast',
    },
    {
        'id': 'custom_cc_dracula_mater',
        'nameEn': 'Dracula Mater',
        'nameEs': 'Mate Drácula',
        'releaseYear': 2015,
        'code': 'CKD22',
        'movieAppearance': "Mater's Tall Tales",
        'collectionType': 'Color Changers',
        'rarity': 'Standard',
        'castingName': 'Mattel 1:55 Tow Mater Tow Truck Mold',
        'query': 'Dracula Mater Color Changers Mattel Cars diecast',
    },
    {
        'id': 'custom_cc_cal_weathers',
        'nameEn': 'Cal Weathers',
        'nameEs': 'Cal Weathers',
        'releaseYear': 2020,
        'code': 'GPB03',
        'movieAppearance': 'Cars 3',
        'collectionType': 'Color Changers',
        'rarity': 'Standard',
        'castingName': 'Mattel 1:55 Cal Weathers Mold',
        'query': 'Cal Weathers Dinoco Color Changers Mattel Cars diecast',
    },

    # 4. Neon Racers
    {
        'id': 'custom_neon_lightning_mcqueen',
        'nameEn': 'Lightning McQueen',
        'nameEs': 'Rayo McQueen',
        'releaseYear': 2014,
        'code': 'BDX01',
        'movieAppearance': 'Cars 2',
        'collectionType': 'Neon Racers',
        'rarity': 'Standard',
        'castingName': 'Mattel 1:55 Lightning McQueen Mold',
        'query': 'Lightning McQueen Neon Racers Mattel Cars diecast',
    },
    {
        'id': 'custom_neon_francesco_bernoulli',
        'nameEn': 'Francesco Bernoulli',
        'nameEs': 'Francesco Bernoulli',
        'releaseYear': 2014,
        'code': 'BDX02',
        'movieAppearance': 'Cars 2',
        'collectionType': 'Neon Racers',
        'rarity': 'Standard',
        'castingName': 'Mattel 1:55 Francesco Bernoulli Mold',
        'query': 'Francesco Bernoulli Neon Racers Mattel Cars diecast',
    },
    {
        'id': 'custom_neon_shu_todoroki',
        'nameEn': 'Shu Todoroki',
        'nameEs': 'Shu Todoroki',
        'releaseYear': 2014,
        'code': 'BDX03',
        'movieAppearance': 'Cars 2',
        'collectionType': 'Neon Racers',
        'rarity': 'Standard',
        'castingName': 'Mattel 1:55 Shu Todoroki Mold',
        'query': 'Shu Todoroki Neon Racers Mattel Cars diecast',
    },
    {
        'id': 'custom_neon_nigel_gearsley',
        'nameEn': 'Nigel Gearsley',
        'nameEs': 'Nigel Gearsley',
        'releaseYear': 2014,
        'code': 'BDX04',
        'movieAppearance': 'Cars 2',
        'collectionType': 'Neon Racers',
        'rarity': 'Standard',
        'castingName': 'Mattel 1:55 Nigel Gearsley Mold',
        'query': 'Nigel Gearsley Neon Racers Mattel Cars diecast',
    },
    {
        'id': 'custom_neon_raoul_caroule',
        'nameEn': 'Raoul ÇaRoule',
        'nameEs': 'Raoul ÇaRoule',
        'releaseYear': 2014,
        'code': 'BDX05',
        'movieAppearance': 'Cars 2',
        'collectionType': 'Neon Racers',
        'rarity': 'Standard',
        'castingName': 'Mattel 1:55 Raoul ÇaRoule Mold',
        'query': 'Raoul CaRoule Neon Racers Mattel Cars diecast',
    },
    {
        'id': 'custom_neon_max_schnell',
        'nameEn': 'Max Schnell',
        'nameEs': 'Max Schnell',
        'releaseYear': 2014,
        'code': 'BDX06',
        'movieAppearance': 'Cars 2',
        'collectionType': 'Neon Racers',
        'rarity': 'Exclusive',
        'castingName': 'Mattel 1:55 Max Schnell Mold',
        'query': 'Max Schnell Neon Racers Mattel Cars diecast Target',
    },
    {
        'id': 'custom_neon_miguel_camino',
        'nameEn': 'Miguel Camino',
        'nameEs': 'Miguel Camino',
        'releaseYear': 2014,
        'code': 'BDX07',
        'movieAppearance': 'Cars 2',
        'collectionType': 'Neon Racers',
        'rarity': 'Standard',
        'castingName': 'Mattel 1:55 Miguel Camino Mold',
        'query': 'Miguel Camino Neon Racers Mattel Cars diecast',
    },
    {
        'id': 'custom_neon_lewis_hamilton',
        'nameEn': 'Lewis Hamilton',
        'nameEs': 'Lewis Hamilton',
        'releaseYear': 2014,
        'code': 'BDX08',
        'movieAppearance': 'Cars 2',
        'collectionType': 'Neon Racers',
        'rarity': 'Standard',
        'castingName': 'Mattel 1:55 Lewis Hamilton Mold',
        'query': 'Lewis Hamilton Neon Racers Mattel Cars diecast',
    },
    {
        'id': 'custom_neon_carla_veloso',
        'nameEn': 'Carla Veloso',
        'nameEs': 'Carla Veloso',
        'releaseYear': 2014,
        'code': 'BDX09',
        'movieAppearance': 'Cars 2',
        'collectionType': 'Neon Racers',
        'rarity': 'Standard',
        'castingName': 'Mattel 1:55 Carla Veloso Mold',
        'query': 'Carla Veloso Neon Racers Mattel Cars diecast',
    },
    {
        'id': 'custom_neon_rip_clutchgoneski',
        'nameEn': 'Rip Clutchgoneski',
        'nameEs': 'Rip Clutchgoneski',
        'releaseYear': 2014,
        'code': 'BDX10',
        'movieAppearance': 'Cars 2',
        'collectionType': 'Neon Racers',
        'rarity': 'Standard',
        'castingName': 'Mattel 1:55 Rip Clutchgoneski Mold',
        'query': 'Rip Clutchgoneski Neon Racers Mattel Cars diecast',
    },
    {
        'id': 'custom_neon_jeff_gorvette',
        'nameEn': 'Jeff Gorvette',
        'nameEs': 'Jeff Gorvette',
        'releaseYear': 2014,
        'code': 'BDX11',
        'movieAppearance': 'Cars 2',
        'collectionType': 'Neon Racers',
        'rarity': 'Standard',
        'castingName': 'Mattel 1:55 Jeff Gorvette Mold',
        'query': 'Jeff Gorvette Neon Racers Mattel Cars diecast',
    },

    # 5. Ice Racers
    {
        'id': 'custom_ice_lightning_mcqueen',
        'nameEn': 'Lightning McQueen',
        'nameEs': 'Rayo McQueen',
        'releaseYear': 2015,
        'code': 'CJN01',
        'movieAppearance': 'Cars 2',
        'collectionType': 'Ice Racers',
        'rarity': 'Standard',
        'castingName': 'Mattel 1:55 Lightning McQueen Mold',
        'query': 'Lightning McQueen Ice Racers Mattel Cars diecast',
    },
    {
        'id': 'custom_ice_francesco_bernoulli',
        'nameEn': 'Francesco Bernoulli',
        'nameEs': 'Francesco Bernoulli',
        'releaseYear': 2015,
        'code': 'CJN02',
        'movieAppearance': 'Cars 2',
        'collectionType': 'Ice Racers',
        'rarity': 'Standard',
        'castingName': 'Mattel 1:55 Francesco Bernoulli Mold',
        'query': 'Francesco Bernoulli Ice Racers Mattel Cars diecast',
    },
    {
        'id': 'custom_ice_shu_todoroki',
        'nameEn': 'Shu Todoroki',
        'nameEs': 'Shu Todoroki',
        'releaseYear': 2015,
        'code': 'CJN03',
        'movieAppearance': 'Cars 2',
        'collectionType': 'Ice Racers',
        'rarity': 'Standard',
        'castingName': 'Mattel 1:55 Shu Todoroki Mold',
        'query': 'Shu Todoroki Ice Racers Mattel Cars diecast',
    },
    {
        'id': 'custom_ice_raoul_caroule',
        'nameEn': 'Raoul ÇaRoule',
        'nameEs': 'Raoul ÇaRoule',
        'releaseYear': 2015,
        'code': 'CJN04',
        'movieAppearance': 'Cars 2',
        'collectionType': 'Ice Racers',
        'rarity': 'Standard',
        'castingName': 'Mattel 1:55 Raoul ÇaRoule Mold',
        'query': 'Raoul CaRoule Ice Racers Mattel Cars diecast',
    },
    {
        'id': 'custom_ice_miguel_camino',
        'nameEn': 'Miguel Camino',
        'nameEs': 'Miguel Camino',
        'releaseYear': 2015,
        'code': 'CJN05',
        'movieAppearance': 'Cars 2',
        'collectionType': 'Ice Racers',
        'rarity': 'Standard',
        'castingName': 'Mattel 1:55 Miguel Camino Mold',
        'query': 'Miguel Camino Ice Racers Mattel Cars diecast',
    },
    {
        'id': 'custom_ice_lewis_hamilton',
        'nameEn': 'Lewis Hamilton',
        'nameEs': 'Lewis Hamilton',
        'releaseYear': 2015,
        'code': 'CJN06',
        'movieAppearance': 'Cars 2',
        'collectionType': 'Ice Racers',
        'rarity': 'Standard',
        'castingName': 'Mattel 1:55 Lewis Hamilton Mold',
        'query': 'Lewis Hamilton Ice Racers Mattel Cars diecast',
    },
    {
        'id': 'custom_ice_vitaly_petrov',
        'nameEn': 'Vitaly Petrov',
        'nameEs': 'Vitaly Petrov',
        'releaseYear': 2015,
        'code': 'CJN07',
        'movieAppearance': 'Cars 2',
        'collectionType': 'Ice Racers',
        'rarity': 'Standard',
        'castingName': 'Mattel 1:55 Russian Racer Mold',
        'query': 'Vitaly Petrov Ice Racers Mattel Cars diecast',
    },
    {
        'id': 'custom_ice_carla_veloso',
        'nameEn': 'Carla Veloso',
        'nameEs': 'Carla Veloso',
        'releaseYear': 2015,
        'code': 'CJN08',
        'movieAppearance': 'Cars 2',
        'collectionType': 'Ice Racers',
        'rarity': 'Standard',
        'castingName': 'Mattel 1:55 Carla Veloso Mold',
        'query': 'Carla Veloso Ice Racers Mattel Cars diecast',
    },
    {
        'id': 'custom_ice_nigel_gearsley',
        'nameEn': 'Nigel Gearsley',
        'nameEs': 'Nigel Gearsley',
        'releaseYear': 2015,
        'code': 'CJN09',
        'movieAppearance': 'Cars 2',
        'collectionType': 'Ice Racers',
        'rarity': 'Standard',
        'castingName': 'Mattel 1:55 Nigel Gearsley Mold',
        'query': 'Nigel Gearsley Ice Racers Mattel Cars diecast',
    },
    {
        'id': 'custom_ice_rip_clutchgoneski',
        'nameEn': 'Rip Clutchgoneski',
        'nameEs': 'Rip Clutchgoneski',
        'releaseYear': 2015,
        'code': 'CJN10',
        'movieAppearance': 'Cars 2',
        'collectionType': 'Ice Racers',
        'rarity': 'Standard',
        'castingName': 'Mattel 1:55 Rip Clutchgoneski Mold',
        'query': 'Rip Clutchgoneski Ice Racers Mattel Cars diecast',
    },
    {
        'id': 'custom_ice_jeff_gorvette',
        'nameEn': 'Jeff Gorvette',
        'nameEs': 'Jeff Gorvette',
        'releaseYear': 2015,
        'code': 'CJN11',
        'movieAppearance': 'Cars 2',
        'collectionType': 'Ice Racers',
        'rarity': 'Standard',
        'castingName': 'Mattel 1:55 Jeff Gorvette Mold',
        'query': 'Jeff Gorvette Ice Racers Mattel Cars diecast',
    },
    {
        'id': 'custom_ice_frosty',
        'nameEn': 'Frosty',
        'nameEs': 'Frosty',
        'releaseYear': 2015,
        'code': 'CJN12',
        'movieAppearance': 'Cars 2',
        'collectionType': 'Ice Racers',
        'rarity': 'Exclusive',
        'castingName': 'Mattel 1:55 Frosty Mold',
        'query': 'Frosty Ice Racers Mattel Cars diecast Australia',
    },
    {
        'id': 'custom_ice_max_schnell',
        'nameEn': 'Max Schnell',
        'nameEs': 'Max Schnell',
        'releaseYear': 2015,
        'code': 'CJN13',
        'movieAppearance': 'Cars 2',
        'collectionType': 'Ice Racers',
        'rarity': 'Standard',
        'castingName': 'Mattel 1:55 Max Schnell Mold',
        'query': 'Max Schnell Ice Racers Mattel Cars diecast',
    },
]


def main():
    print(f"Processing {len(NEW_ITEMS)} additions...")
    staged = {'releases': {}, 'photos': {}}
    if CONTRIBUTED_PATH.exists():
        raw = json.loads(CONTRIBUTED_PATH.read_text())
        staged['releases'] = {r['id']: r for r in raw.get('releases', [])}
        staged['photos'] = dict(raw.get('photos', {}))

    for item in NEW_ITEMS:
        rid = item['id']
        photo_filename = f"contrib_{rid}.webp"
        photo_path = PHOTOS_DIR / photo_filename

        print(f"\nProcessing {rid}: {item['nameEn']} ({item['collectionType']})")

        # 1. Search and download photo if not already on disk
        if photo_path.exists():
            print(f"  Photo already present on disk: {photo_filename}")
            staged['photos'][rid] = photo_filename
        else:
            results = search_images(item['query'])
            if results:
                results.sort(key=score_result, reverse=True)
                downloaded = False
                for res in results[:3]:
                    img_url = res.get('image')
                    if not img_url:
                        continue
                    if download_and_convert(img_url, photo_path):
                        staged['photos'][rid] = photo_filename
                        downloaded = True
                        break
                if not downloaded:
                    print(f"  Could not download candidate images for {rid}")
            else:
                print(f"  No search results for query: {item['query']}")
            time.sleep(0.5)

        # 2. Stage release
        staged['releases'][rid] = {
            'id': rid,
            'nameEn': item['nameEn'],
            'nameEs': item['nameEs'],
            'releaseDate': '',
            'releaseYear': item['releaseYear'],
            'code': item['code'],
            'packagingCode': '',
            'stampCode': '',
            'seriesNumber': '',
            'blindBagCode': '',
            'movieAppearance': item['movieAppearance'],
            'collectionType': item['collectionType'],
            'rarity': item['rarity'],
            'castingId': '',
            'castingName': item['castingName'],
            'descriptionEn': '',
            'descriptionEs': '',
            'contributed': True,
        }

    # Save contributed.json
    CONTRIBUTED_PATH.parent.mkdir(parents=True, exist_ok=True)
    CONTRIBUTED_PATH.write_text(json.dumps({
        'releases': sorted(staged['releases'].values(), key=lambda r: r['id']),
        'photos': dict(sorted(staged['photos'].items())),
    }, ensure_ascii=False, indent=1))
    print(f"\nUpdated {CONTRIBUTED_PATH}")

    # 3. Update app_edits.json with fake glow deletions
    if APP_EDITS_PATH.exists():
        app_edits = json.loads(APP_EDITS_PATH.read_text())
        deleted_ids = {d['id'] for d in app_edits.get('deleted', [])}
        fake_glows = [
            'glow_mcqueen',
            'glow_jackson_storm',
            'glow_cruz_ramirez',
            'glow_ramone',
            'glow_mater',
            'dp_glow__mater_m',
            'glow_racers_flo',
            'glow_doc_hudson',
            'glow_sheriff',
            'glow_chick_hicks',
            'glow_guido_luigi',
            'glow_miss_fritter',
            'glow_cal_weathers',
            'glow_danny_swervez',
            'glow_tim_treadless',
            'glow_brick_yardley',
            'glow_red',
            'dp_glow__flip_dover_(glow_racers)_hvf06',
            'dp_glow__ray_reverham_(glow_racers)_hvf09',
            'dp_glow__sally_(glow_racers)_hvf10',
            'dp_glow__sheldon_shifter_(glow_racers)_hvf07',
        ]
        for fg in fake_glows:
            if fg not in deleted_ids:
                app_edits['deleted'].append({'id': fg})
                deleted_ids.add(fg)
        app_edits['counts']['deleted'] = len(app_edits['deleted'])
        APP_EDITS_PATH.write_text(json.dumps(app_edits, ensure_ascii=False, indent=2))
        print(f"Updated {APP_EDITS_PATH} with fake glow deletions")


if __name__ == '__main__':
    main()
