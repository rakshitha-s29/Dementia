"""Builds the Find the Difference picture pack.

Input: a folder of puzzle images (original on the left, changed copy on the
right, split by a thin white line) and matching `-Key.jpg` answer keys that
circle every difference in red.

For each puzzle this:
  1. finds the white divider and splits the two pictures;
  2. finds the red circles in the key and fits each one (least squares), so
     circles cut off at the picture edge are still placed correctly;
  3. measures every difference: its size, how strongly the pixels change
     (contrast) and how busy the picture around it is (clutter);
  4. scores how hard each difference and each puzzle is (0 = easiest, 1 = hardest).

Output: `assets/spot_difference/images/<id>_a.jpg`, `<id>_b.jpg` and
`assets/spot_difference/puzzles.json` (positions in 0–1 picture coordinates).

The pictures themselves are git-ignored: only the JSON is committed. Use
pictures you own or have licensed before any public release.

Usage: python tool/spot_difference/analyze_pack.py "<input folder>" [--check <out.png>]
"""
import glob, json, os, re, sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, 'assets', 'spot_difference')


def find_divider(gray):
    """Columns of the white separator line near the middle."""
    # The divider is evenly white top to bottom; on white backgrounds many
    # columns are bright, so also require low variation and take the run of
    # such columns nearest the centre.
    w = gray.shape[1]
    means, stds = gray.mean(0), gray.std(0)
    ok = [x for x in range(int(w * 0.4), int(w * 0.6)) if means[x] > 235 and stds[x] < 12]
    if not ok:
        raise ValueError('no divider found')
    runs, start = [], ok[0]
    for prev, x in zip(ok, ok[1:] + [None]):
        if x != prev + 1:
            runs.append((start, prev))
            start = x
    return min(runs, key=lambda r: abs((r[0] + r[1]) / 2 - w / 2))


def red_mask(rgb):
    r, g, b = rgb[..., 0].astype(int), rgb[..., 1].astype(int), rgb[..., 2].astype(int)
    return (r > 170) & (g < 90) & (b < 100) & (r - g > 110)


def components(mask):
    """4-connected components; returns lists of (y, x)."""
    seen = np.zeros_like(mask, bool)
    out = []
    ys, xs = np.nonzero(mask)
    for y0, x0 in zip(ys, xs):
        if seen[y0, x0]:
            continue
        stack, pts = [(y0, x0)], []
        seen[y0, x0] = True
        while stack:
            y, x = stack.pop()
            pts.append((y, x))
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                ny, nx = y + dy, x + dx
                if 0 <= ny < mask.shape[0] and 0 <= nx < mask.shape[1] and mask[ny, nx] and not seen[ny, nx]:
                    seen[ny, nx] = True
                    stack.append((ny, nx))
        out.append(np.array(pts))
    return out


def fit_circle(pts):
    """Kasa least-squares circle fit -> (cx, cy, r)."""
    y, x = pts[:, 0].astype(float), pts[:, 1].astype(float)
    a = np.c_[2 * x, 2 * y, np.ones_like(x)]
    sol, *_ = np.linalg.lstsq(a, x * x + y * y, rcond=None)
    cx, cy = sol[0], sol[1]
    return cx, cy, float(np.sqrt(max(sol[2] + cx * cx + cy * cy, 0)))


def ring_fit(pts):
    """Robust ring fit: refit without pixels far from the ring (coloured objects
    touching the circle). Returns (cx, cy, r) or None when it is not a ring."""
    cx, cy, r = fit_circle(pts)
    for _ in range(3):
        d = np.hypot(pts[:, 1] - cx, pts[:, 0] - cy)
        keep = np.abs(d - r) < max(3.0, 0.18 * r)
        if keep.sum() < 30:
            return None
        cx, cy, r = fit_circle(pts[keep])
    d = np.hypot(pts[keep][:, 1] - cx, pts[keep][:, 0] - cy)
    if not (8 < r < 160) or d.std() > 0.12 * r:
        return None
    # A ring goes most of the way round (circles cut by the picture edge
    # still cover about half); a solid red object does not.
    ang = np.arctan2(pts[keep][:, 0] - cy, pts[keep][:, 1] - cx)
    coverage = len(np.unique(((ang + np.pi) / (2 * np.pi) * 36).astype(int))) / 36
    thickness = keep.sum() / (2 * np.pi * r * coverage + 1e-9)
    if coverage < 0.4 or thickness > max(0.35 * r, 6):
        return None
    return cx, cy, r


def best_shift(a, b, search=3):
    """Small (dx, dy) aligning right picture to left (scans can be off by a pixel)."""
    best = None
    h, w = a.shape
    for dy in range(-search, search + 1):
        for dx in range(-search, search + 1):
            ya, yb = max(0, dy), max(0, -dy)
            xa, xb = max(0, dx), max(0, -dx)
            hh, ww = h - abs(dy), w - abs(dx)
            err = np.abs(a[ya:ya + hh, xa:xa + ww] - b[yb:yb + hh, xb:xb + ww]).mean()
            if best is None or err < best[0]:
                best = (err, dx, dy)
    return best[1], best[2]


def analyze(path, key_path, puzzle_id):
    img = Image.open(path).convert('RGB')
    key = np.asarray(Image.open(key_path).convert('RGB'))
    gray = np.asarray(img.convert('L')).astype(float)
    d0, d1 = find_divider(gray)
    left_w = d0
    right_x = d1 + 1
    width = min(left_w, gray.shape[1] - right_x)
    h = gray.shape[0]
    a_img = img.crop((0, 0, width, h))
    b_img = img.crop((right_x, 0, right_x + width, h))
    a = np.asarray(a_img.convert('L')).astype(float)
    b = np.asarray(b_img.convert('L')).astype(float)
    dx, dy = best_shift(a, b)
    # Colour difference map between the two pictures (aligned, lightly blurred
    # to ignore JPEG noise).
    a_rgb = np.asarray(a_img.filter(ImageFilter.GaussianBlur(1.2))).astype(float)
    b_rgb = np.asarray(b_img.filter(ImageFilter.GaussianBlur(1.2))).astype(float)
    b_rgb = np.roll(np.roll(b_rgb, -dy, 0), -dx, 1)
    diff = np.abs(a_rgb - b_rgb).max(2)
    edges = np.asarray(a_img.convert('L').filter(ImageFilter.FIND_EDGES)).astype(float)

    # Red circles: each difference is circled on both sides of the key.
    circles = []
    red = red_mask(key)
    # Join arcs of the same ring broken by JPEG noise, then fit on the real pixels.
    joined = np.asarray(Image.fromarray((red * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5))) > 0
    for comp in components(joined):
        pts = comp[red[comp[:, 0], comp[:, 1]]]
        if len(pts) < 40:
            continue
        fit = ring_fit(pts)
        if fit is None:
            continue
        cx, cy, r_mid = fit
        side = 'a' if cx < d0 else 'b'
        x = cx if side == 'a' else cx - right_x
        circles.append((side, x, cy, r_mid))

    # Merge the left/right copies of the same circle.
    merged = []
    for side, x, y, r in sorted(circles, key=lambda c: c[0]):
        for m in merged:
            if np.hypot(m['x'] - x, m['y'] - y) < max(m['r'], r) * 0.8:
                m['n'] += 1
                m['x'] = (m['x'] + x) / 2
                m['y'] = (m['y'] + y) / 2
                m['r'] = max(m['r'], r)
                break
        else:
            merged.append({'x': x, 'y': y, 'r': r, 'n': 1})

    yy, xx = np.mgrid[0:h, 0:width]
    diffs = []
    for m in merged:
        inside = (xx - m['x']) ** 2 + (yy - m['y']) ** 2 <= (m['r'] * 0.85) ** 2
        ring = ((xx - m['x']) ** 2 + (yy - m['y']) ** 2 <= (m['r'] * 2.2) ** 2) & ~inside
        changed = inside & (diff > 40)
        # Size of the actual change (not the circle): how much the eye has to catch.
        changed_frac = changed.sum() / (width * h)
        contrast = float(diff[inside].mean()) / 255
        clutter = float(edges[ring].mean()) / 255 if ring.any() else 0
        diffs.append({
            'x': round(m['x'] / width, 4),
            'y': round(m['y'] / h, 4),
            'r': round(m['r'] / width, 4),  # radius as a fraction of picture width
            'changedArea': round(float(changed_frac), 5),
            'contrast': round(contrast, 3),
            'clutter': round(clutter, 3),
            'bothSides': m['n'] >= 2,
        })

    return a_img, b_img, {
        'id': puzzle_id,
        'width': width,
        'height': h,
        'alignShift': [dx, dy],
        'sceneClutter': round(float(edges.mean()) / 255, 3),
        'differences': diffs,
    }


def score(puzzles):
    """Hardness of each difference and puzzle, 0 (easy) – 1 (hard), relative to the pack."""
    allds = [d for p in puzzles for d in p['differences']]

    def rank(values, v):
        values = sorted(values)
        return sum(1 for x in values if x < v) / max(1, len(values) - 1)

    areas = [d['changedArea'] for d in allds]
    contrasts = [d['contrast'] for d in allds]
    clutters = [d['clutter'] for d in allds]
    for d in allds:
        # Small, low-contrast changes in busy surroundings are hardest to see.
        d['hardness'] = round(
            0.45 * (1 - rank(areas, d['changedArea'])) +
            0.35 * (1 - rank(contrasts, d['contrast'])) +
            0.20 * rank(clutters, d['clutter']), 3)
    scenes = [p['sceneClutter'] for p in puzzles]
    for p in puzzles:
        hs = sorted((d['hardness'] for d in p['differences']), reverse=True)
        top = hs[:3]
        p['difficulty'] = round(
            0.55 * (sum(top) / len(top)) +
            0.25 * rank(scenes, p['sceneClutter']) +
            0.20 * min(1, len(hs) / 8), 3)


def main():
    src = sys.argv[1]
    check = sys.argv[sys.argv.index('--check') + 1] if '--check' in sys.argv else None
    os.makedirs(os.path.join(OUT, 'images'), exist_ok=True)
    puzzles, previews = [], []
    for path in sorted(glob.glob(os.path.join(src, '*.jpg'))):
        if path.lower().endswith('-key.jpg'):
            continue
        key_path = path[:-4] + '-Key.jpg'
        if not os.path.exists(key_path):
            print('skip (no key):', os.path.basename(path))
            continue
        num = re.search(r'(\d+)', os.path.basename(path))
        pid = f'sd{int(num.group(1)):02d}' if num else os.path.basename(path)[:-4]
        a_img, b_img, info = analyze(path, key_path, pid)
        a_img.save(os.path.join(OUT, 'images', f'{pid}_a.jpg'), quality=88)
        b_img.save(os.path.join(OUT, 'images', f'{pid}_b.jpg'), quality=88)
        puzzles.append(info)
        previews.append((info, b_img))
        print(f"{pid}: {len(info['differences'])} differences, shift {info['alignShift']}")
    score(puzzles)
    puzzles.sort(key=lambda p: p['difficulty'])
    with open(os.path.join(OUT, 'puzzles.json'), 'w', encoding='utf-8') as f:
        json.dump({'version': 1, 'puzzles': puzzles}, f, indent=1)
    for p in puzzles:
        print(p['id'], 'difficulty', p['difficulty'], 'n', len(p['differences']),
              'hardness', [d['hardness'] for d in p['differences']])
    if check:
        # Contact sheet: detected circles drawn on the changed picture, for review.
        tiles = []
        for info, b_img in sorted(previews, key=lambda t: t[0]['difficulty']):
            t = b_img.copy()
            dr = ImageDraw.Draw(t)
            for d in info['differences']:
                cx, cy, r = d['x'] * info['width'], d['y'] * info['height'], d['r'] * info['width']
                dr.ellipse((cx - r, cy - r, cx + r, cy + r), outline=(0, 255, 0), width=4)
            dr.rectangle((0, 0, 230, 34), fill=(0, 0, 0))
            dr.text((6, 8), f"{info['id']}  d={info['difficulty']}  n={len(info['differences'])}", fill=(255, 255, 255))
            tiles.append(t.resize((t.width // 2, t.height // 2)))
        cols = 4
        tw, th = tiles[0].size
        sheet = Image.new('RGB', (tw * cols, th * ((len(tiles) + cols - 1) // cols)), 'white')
        for i, t in enumerate(tiles):
            sheet.paste(t, ((i % cols) * tw, (i // cols) * th))
        sheet.save(check)


if __name__ == '__main__':
    main()
