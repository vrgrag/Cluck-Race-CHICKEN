# Renders the four shell screens with the button overlays that
# nudge_prompt_stage.dart / lost_signal_stage.dart would draw. Purely
# for visual QA — the output PNGs live under build/_preview_mock_*.png
# and are NOT bundled with the app.

from PIL import Image, ImageDraw, ImageFont, ImageFilter

ASSETS = r'D:\flutter_proj\CHICKEN_Cluck_Race\assets'
OUT = r'D:\flutter_proj\CHICKEN_Cluck_Race\build'

def load(name):
    return Image.open(rf'{ASSETS}\{name}.webp').convert('RGBA')

def gold_pill(w, h, radius=22):
    img = Image.new('RGBA', (w, h+8), (0,0,0,0))
    d = ImageDraw.Draw(img)
    # shadow layer
    d.rounded_rectangle((0, 5, w-1, h+7), radius=radius, fill=(184,107,27,220))
    # face gradient (approximated by top/bottom bands)
    face = Image.new('RGBA', (w, h), (0,0,0,0))
    fd = ImageDraw.Draw(face)
    for y in range(h):
        t = y/h
        r = int(255*(1-t)+242*t)
        g = int(224*(1-t)+155*t)
        b = int(102*(1-t)+30*t)
        fd.line((0, y, w, y), fill=(r,g,b,255))
    mask = Image.new('L', (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0,0,w-1,h-1), radius=radius, fill=255)
    face.putalpha(mask)
    img.paste(face, (0,0), face)
    # rim
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((0,0,w-1,h-1), radius=radius, outline=(255,255,255,255), width=4)
    return img

def coop_pill(w, h, radius=22):
    img = Image.new('RGBA', (w, h+8), (0,0,0,0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((0, 5, w-1, h+7), radius=radius, fill=(32,79,39,220))
    face = Image.new('RGBA', (w, h), (0,0,0,0))
    fd = ImageDraw.Draw(face)
    for y in range(h):
        t = y/h
        r = int(180*(1-t)+62*t)
        g = int(230*(1-t)+158*t)
        b = int(162*(1-t)+74*t)
        fd.line((0, y, w, y), fill=(r,g,b,255))
    mask = Image.new('L', (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0,0,w-1,h-1), radius=radius, fill=255)
    face.putalpha(mask)
    img.paste(face, (0,0), face)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((0,0,w-1,h-1), radius=radius, outline=(255,255,255,255), width=4)
    return img

def label(pill_img, text, fontsize):
    try:
        f = ImageFont.truetype('arialbd.ttf', fontsize)
    except OSError:
        f = ImageFont.load_default()
    d = ImageDraw.Draw(pill_img)
    tw, th = d.textbbox((0,0), text, font=f)[2:]
    x = (pill_img.width - tw)//2
    y = (pill_img.height - 8 - th)//2
    d.text((x+2, y+2), text, fill=(122,75,18,220), font=f)
    d.text((x, y), text, fill=(255,255,255,255), font=f)
    return pill_img

def render_nudge(orientation):
    portrait = (orientation == 'portrait')
    bg_name = 'Vertical_Notifications_Screen' if portrait else 'Horizontal_Notifications_Screen'
    bg = load(bg_name)
    W, H = bg.size

    if portrait:
        bw = int(W * 0.68)
        bh = int(H * 0.045)
        gap = 18
        # bottom 9% of screen height
        y_bottom = int(H - H * 0.09)
        accept = label(gold_pill(bw, bh), 'ACCEPT', int(bh*0.55))
        skip = label(coop_pill(bw, bh), 'SKIP', int(bh*0.55))
        # skip sits below accept
        bg.paste(accept, ((W-bw)//2, y_bottom - bh*2 - gap), accept)
        bg.paste(skip, ((W-bw)//2, y_bottom - bh - 4), skip)
    else:
        bw = int(W * 0.24)
        bh = int(H * 0.09)
        gap = 22
        total = bw*2 + gap
        y_bottom = int(H - H * 0.07)
        accept = label(gold_pill(bw, bh), 'ACCEPT', int(bh*0.42))
        skip = label(coop_pill(bw, bh), 'SKIP', int(bh*0.42))
        left = (W - total)//2
        bg.paste(accept, (left, y_bottom - bh), accept)
        bg.paste(skip, (left+bw+gap, y_bottom - bh), skip)

    out = f'{OUT}\\_preview_mock_nudge_{orientation}.png'
    bg.save(out)
    print('wrote', out)

def render_offline(orientation):
    portrait = (orientation == 'portrait')
    bg_name = 'Vertical_Nowifi_Screen' if portrait else 'Horizontal_Nowifi_Screen'
    bg = load(bg_name)
    W, H = bg.size

    if portrait:
        bw = int(W * 0.7)
        bh = int(H * 0.045)
        y_bottom = int(H - H * 0.08)
    else:
        bw = int(W * 0.35)
        bh = int(H * 0.09)
        y_bottom = int(H - H * 0.09)

    retry = label(gold_pill(bw, bh), 'RETRY', int(bh*0.5))
    bg.paste(retry, ((W-bw)//2, y_bottom - bh), retry)
    out = f'{OUT}\\_preview_mock_offline_{orientation}.png'
    bg.save(out)
    print('wrote', out)

for o in ('portrait','landscape'):
    render_nudge(o)
    render_offline(o)
