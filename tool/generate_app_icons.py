#!/usr/bin/env python3
"""Generate platform icon files from the checked-in pixel-art source.

Run with Pillow installed: python3 tool/generate_app_icons.py
Generated files are committed; Pillow is not required to build the app.
"""
import json
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'assets/branding/app-icon-source.png'
image = Image.open(SOURCE).convert('RGB')
if image.size != (512, 512):
    raise SystemExit('Expected a square 512x512 master icon')

# Nearest-neighbour preserves the supplied pixel-art edges, including at 2x.
def resized(size):
    return image.resize((size, size), Image.Resampling.NEAREST)

def save(path, size, img=None):
    path = ROOT / path
    path.parent.mkdir(parents=True, exist_ok=True)
    (img if img is not None else resized(size)).save(path, format='PNG', optimize=True)

# Keep content well inside platform masking safe zones. The surrounding colour
# is sampled from the source's navy background, and the original artwork is
# otherwise left intact.
def padded(size, fraction, transparent=False):
    inner = round(size * fraction)
    canvas = Image.new('RGBA' if transparent else 'RGB', (size, size),
                       (0, 0, 0, 0) if transparent else (3, 53, 125))
    canvas.paste(resized(inner), ((size-inner)//2, (size-inner)//2))
    return canvas

for density, size in [('mdpi',48),('hdpi',72),('xhdpi',96),('xxhdpi',144),('xxxhdpi',192)]:
    save(f'android/app/src/main/res/mipmap-{density}/ic_launcher.png', size)
for density, size in [('mdpi',108),('hdpi',162),('xhdpi',216),('xxhdpi',324),('xxxhdpi',432)]:
    save(f'android/app/src/main/res/mipmap-{density}/ic_launcher_foreground.png', size,
         padded(size, .60, transparent=True))

for platform in ['ios', 'macos']:
    directory = Path(platform) / 'Runner/Assets.xcassets/AppIcon.appiconset'
    data = json.loads((ROOT / directory / 'Contents.json').read_text())
    for item in data['images']:
        if 'filename' in item:
            pixels = round(float(item['size'].split('x')[0]) * int(item['scale'][0]))
            save(directory / item['filename'], pixels)

# Play Console requires a 512px 32-bit PNG, with an alpha channel.
save('assets/branding/play-store-icon-512.png', 512, image.convert('RGBA'))

save('web/favicon.png', 32)
for size in [192, 512]:
    save(f'web/icons/Icon-{size}.png', size)
    save(f'web/icons/Icon-maskable-{size}.png', size, padded(size, .70))
save('linux/runner/resources/app_icon.png', 256)

# ICO includes standard Windows icon sizes, including the 256px PNG entry.
resized(256).save(ROOT / 'windows/runner/resources/app_icon.ico', format='ICO',
                  sizes=[(16,16),(24,24),(32,32),(48,48),(64,64),(128,128),(256,256)])
print('Generated Android, iOS, macOS, web, Linux, and Windows icons.')
