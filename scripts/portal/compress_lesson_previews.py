from pathlib import Path
from PIL import Image, ImageChops

folder=Path('../Audit SI/Slides/ganjil2026/images')
review=Path('tmp/lesson-style-review')
for index in range(1,35):
    source=folder/f'slide-{index:02d}.png'
    with Image.open(source) as image:
        image.save(folder/f'slide-{index:02d}.webp',format='WEBP',lossless=True,method=5)
        if index==1:
            with Image.open(review/'cover-before.png') as original:
                assert ImageChops.difference(image.convert('RGB'),original.convert('RGB')).getbbox() is None
        with Image.open(folder/f'slide-{index:02d}.webp') as result:
            assert ImageChops.difference(image.convert('RGB'),result.convert('RGB')).getbbox() is None
    source.replace(review/source.name)
print('34 lossless slide previews exported; cover matches original pixels.')
