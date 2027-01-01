"""Makes assets/print_shops/<country>.json: businesses that print, from Overture
Maps. Needs `pip install pyarrow` and access to Amazon S3.

    python tool/print_shops/print_shops.py [release]

Take the newest release from https://docs.overturemaps.org/release-calendar/.
Nothing is added by hand here. What a shop or the owner has confirmed goes into
assets/print_shops/confirmed.json, see SHOPPING_AND_PRINTING.md.
"""
import json
import math
import re
import sys
from pathlib import Path

import pyarrow.compute as pc
import pyarrow.dataset as ds
import pyarrow.fs as fs

RELEASE = sys.argv[1] if len(sys.argv) > 1 else '2026-12-16.0'
OUT = Path(__file__).parents[2] / 'assets' / 'print_shops'
COUNTRIES = {'EG', 'SA', 'AE', 'KW', 'QA', 'BH', 'OM', 'JO', 'LB', 'SD', 'LY', 'PS', 'IQ', 'MA', 'TN', 'DZ'}
# West, south, east, north. Together they hold all the countries.
BOXES = [(-17.2, 20.5, 12, 37.6), (12, 8.5, 39, 37.6), (34, 15.9, 60, 37.6)]

PRINTS = {'printing_service', 't_shirt_printing_service', 'custom_t_shirt_store'}
ON_CLOTHES = {'t_shirt_printing_service', 'custom_t_shirt_store'}

# What a name says about the way of printing. It is a hint, not a fact.
METHODS = {
    'dtf': r'\bdtf\b',
    'dtg': r'\bdtg\b',
    'screen': r'silk ?screen|screen ?print|سلك ?سكرين|سيلك ?سكرين|سلك سكرين',
    'sublimation': r'sublim|سبلم|سابلم',
    'embroidery': r'embroid|تطريز',
    'vinyl': r'\bvinyl|فينيل',
    'heat': r'heat ?(transfer|press)|حراري',
}
CLOTHES = re.compile(r't-? ?shirt|تيشيرت|تيشرت|تي شيرت|uniform|يونيفورم|ملابس', re.I)

# They sell machines, supplies or other things, and some print no pictures.
OTHERS = re.compile(
    r'ماكينات|ماكينة|مكينات|آلات|الات |مستلزمات|أحبار|احبار|ستائر|photocopier|machine|toner|cartridge|'
    r'\bink\b|suppl|equipment|spare|maintenance|صيانة|3 ?d\b|wallpaper|curtain|plotter|printers\b|طابعات|'
    r'كرتون|carton|packag|تغليف|باركود|barcode|motors|خامات',
    re.I,
)


def categories(place):
    kinds = place['taxonomy'] or {}
    return {kinds.get('primary'), *(kinds.get('alternates') or [])}


def read():
    folder = f'overturemaps-us-west-2/release/{RELEASE}/theme=places/type=place/'
    store = fs.S3FileSystem(anonymous=True, region='us-west-2')
    places = ds.dataset(folder, filesystem=store, format='parquet')
    side = lambda name: ds.field('bbox', name)
    columns = ['id', 'names', 'taxonomy', 'confidence', 'websites', 'socials', 'phones',
               'addresses', 'sources', 'operating_status', 'bbox']
    found = {}
    for west, south, east, north in BOXES:
        inside = ((side('xmin') >= west) & (side('xmax') <= east)
                  & (side('ymin') >= south) & (side('ymax') <= north))
        for batch in places.scanner(columns=columns, filter=inside).to_batches():
            kinds = batch.column('taxonomy')
            text = pc.binary_join_element_wise(
                pc.fill_null(kinds.field('primary'), ''),
                pc.fill_null(pc.binary_join(kinds.field('alternates'), ' '), ''),
                ' ',
            )
            for place in batch.filter(pc.match_substring_regex(text, 'print|t_shirt')).to_pylist():
                found[place['id']] = place
    return found.values()


def shop_of(place):
    name = ' '.join((place['names']['primary'] or '').split())
    address = (place['addresses'] or [{}])[0]
    if address.get('country') not in COUNTRIES or not name:
        return None
    if not categories(place) & PRINTS or OTHERS.search(name):
        return None
    if (place['operating_status'] or 'open') != 'open':
        return None
    methods = [key for key, words in METHODS.items() if re.search(words, name, re.I)]
    hint = 'name' if methods or CLOTHES.search(name) else 'listing' if categories(place) & ON_CLOTHES else None
    if place['confidence'] < (0.3 if hint == 'name' else 0.5):
        return None
    phones = [phone for phone in place['phones'] or [] if re.fullmatch(r'\+?\d{7,15}', phone)][:2]
    link = lambda urls: next((url for url in urls or [] if url.startswith('http')), None)
    website, social = link(place['websites']), link(place['socials'])
    if website and re.search(r'facebook\.com|instagram\.com', website):
        website, social = None, social or website
    if not phones and not website and not social:
        return None
    street = ' '.join((address.get('freeform') or '').split())
    town = address.get('locality') or ''
    shop = {
        'id': place['id'],
        'name': name,
        'address': ', '.join(part for part in [street, '' if town and town in street else town] if part),
        'at': [round(place['bbox']['ymin'], 5), round(place['bbox']['xmin'], 5)],
        'phones': phones,
        'website': website,
        'social': social,
        'clothes': hint,
        'methods': methods,
        'source': next(s['dataset'] for s in place['sources'] if not s['property']),
    }
    return (address['country'], place['confidence'],
            {key: value for key, value in shop.items() if value})


def metres(a, b):
    north = (a[0] - b[0]) * 111_000
    return math.hypot(north, (a[1] - b[1]) * 111_000 * math.cos(math.radians(a[0])))


def plain(name):
    return re.sub(r'[\W_]+', '', name.lower())


def main():
    shops = [shop for shop in map(shop_of, read()) if shop]
    # The entry that Overture trusts most stays when a business is there twice.
    shops.sort(key=lambda shop: (-shop[1], shop[2]['id']))
    # Shops with different addresses at one point are only known by their city.
    addresses = {}
    for _, _, shop in shops:
        addresses.setdefault(tuple(shop['at']), set()).add(shop.get('address'))
    for _, _, shop in shops:
        if len(addresses[tuple(shop['at'])]) > 1:
            shop['rough'] = True
    countries = {country: [] for country in sorted(COUNTRIES)}
    phones, names = set(), {}
    for country, _, shop in shops:
        known = names.setdefault((country, plain(shop['name'])), [])
        if phones & set(shop.get('phones', [])) or any(metres(shop['at'], at) < 1000 for at in known):
            continue
        phones.update(shop.get('phones', []))
        known.append(shop['at'])
        countries[country].append(shop)
    OUT.mkdir(parents=True, exist_ok=True)
    for country, found in countries.items():
        # A short list would look as if there were no more shops.
        if len(found) < 20:
            print(country, len(found), 'left out')
            continue
        found.sort(key=lambda shop: shop['id'])
        lines = ',\n'.join(json.dumps(shop, ensure_ascii=False, separators=(',', ':')) for shop in found)
        text = f'{{"release":"{RELEASE}","shops":[\n{lines}\n]}}\n'
        (OUT / f'{country.lower()}.json').write_text(text, encoding='utf-8')
        print(country, len(found), sum('clothes' in shop for shop in found), f'{len(text.encode()) // 1024} KB')


main()
