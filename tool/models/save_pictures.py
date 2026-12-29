"""Puts the pictures of product_pictures.dart into the app.

    pip install pillow
    python tool/models/save_pictures.py <folder with the PNG files>

It cuts off empty borders and saves WebP. Pictures that end in _entrance keep
their borders, because they stand in for the model in the same place and size.
Those that end in _front or _back are for the 2D editor. Leave them out of the
app when the product has photos.
"""
import sys
from pathlib import Path

from PIL import Image

target = Path(__file__).parents[2] / 'assets/images/products'
for file in sorted(Path(sys.argv[1]).glob('*.png')):
    picture = Image.open(file).convert('RGBA')
    if file.stem.endswith('_entrance'):
        picture = picture.resize((640, 640), Image.LANCZOS)
    else:
        picture = picture.crop(picture.getbbox())
        height = 800 if file.stem.endswith(('_front', '_back')) else 560
        picture.thumbnail((height, height), Image.LANCZOS)
    picture.save(target / f'{file.stem}.webp', quality=82, method=6)
    print(file.stem, picture.size)
