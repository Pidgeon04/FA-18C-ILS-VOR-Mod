#!/usr/bin/env python3
"""Draws the pictures of docs/PAGES.md into docs/images/pages. Our own drawings, not screenshots.

usage: python3 tools/draw-pages.py
Green is DCS's own, yellow is the mod's, and the blue numbers belong to the table under each picture.
"""
import math
import os

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'docs', 'images', 'pages')
STOCK, OURS, NOTE = '#3dff6e', '#ffd23d', '#2f7fe0'
MONO = "font-family='Consolas,Menlo,monospace'"
SANS = "font-family='Segoe UI,Arial,sans-serif'"


def text(x, y, s, color=STOCK, size=20, anchor='middle', font=MONO):
    s = s.replace('&', '&amp;').replace('<', '&lt;')
    return (f"<text x='{x:.1f}' y='{y + size * .35:.1f}' fill='{color}' font-size='{size}' text-anchor='{anchor}' "
            f"xml:space='preserve' {font}>{s}</text>")


def line(x1, y1, x2, y2, color=STOCK, width=2):
    return f"<path d='M{x1:.1f} {y1:.1f}L{x2:.1f} {y2:.1f}' stroke='{color}' stroke-width='{width}'/>"


def circle(x, y, r, color=STOCK, fill='none', width=2):
    return f"<circle cx='{x:.1f}' cy='{y:.1f}' r='{r}' stroke='{color}' stroke-width='{width}' fill='{fill}'/>"


def polygon(points, color):
    return f"<polygon points='{' '.join(f'{x:.1f},{y:.1f}' for x, y in points)}' stroke='{color}' stroke-width='2' fill='none'/>"


def note(x, y, n):
    return circle(x, y, 13, '#fff', NOTE, 1.5) + text(x, y, str(n), '#fff', 16, font=SANS)


def save(name, width, height, title, body):
    with open(os.path.join(OUT, name + '.svg'), 'w', encoding='utf-8', newline='\n') as f:
        f.write(f"<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 {width} {height}' role='img' aria-label='{title}'>"
                f"<rect width='{width}' height='{height}' rx='10' fill='#0b0f0d'/>{body}</svg>\n")


# --- UFC --------------------------------------------------------------------------------------------
def ufc(name, title, left, number, options, marked, notes=()):
    """options: five labels, ':' in front = in use. marked: keys to outline."""
    def key(x, y, w, h, label, size=18):
        edge, width = (OURS, 2.5) if label in marked else ('#565c62', 1)
        return (f"<rect x='{x}' y='{y}' width='{w}' height='{h}' rx='5' fill='#2b2f33' stroke='{edge}' stroke-width='{width}'/>"
                + text(x + w / 2, y + h / 2, label, '#fff', size, font=SANS))

    def window(x, y, w):
        return f"<rect x='{x}' y='{y}' width='{w}' height='44' fill='#050805' stroke='#565c62'/>"

    s = window(30, 28, 270) + text(44, 50, left, OURS, 26, 'start') + text(286, 50, number, OURS, 26, 'end')
    for i, label in enumerate(['1', '2', '3', '4', '5', '6', '7', '8', '9', 'CLR', '0', 'ENT']):
        s += key(30 + i % 3 * 92, 88 + i // 3 * 54, 86, 46, label)
    for i, label in enumerate(['A/P', 'IFF', 'TCN', 'ILS', 'D/L', 'BCN', 'ON/OFF']):
        s += key(30 + i * 68, 326, 62, 42, label, 14)
    for i, label in enumerate(options):
        y = 28 + i * 58
        edge = OURS if f'opt{i + 1}' in marked else '#565c62'
        s += circle(344, y + 22, 17, edge, '#2b2f33') + text(344, y + 22, str(i + 1), '#fff', 15, font=SANS) + window(372, y, 122)
        s += text(380, y + 22, label if label[:1] == ':' else ' ' + label, OURS, 26, 'start')
    for x, y, n in notes:
        s += note(x, y, n)
    save(name, 530, 392, title, s)


# --- HSI, in the pixels of a 740 x 740 display ------------------------------------------------------
C, ROSE, MAP, SCALE = 370, 286, 266, 40  # centre, compass dots, map radius, NM on that radius
TRACK = 211


def at(bearing, r):
    a = math.radians(bearing - TRACK)
    return C + r * math.sin(a), C - r * math.cos(a)


def label(x, y, s, ours=False, boxed=False, vertical=False):
    color = OURS if ours else STOCK
    if vertical:
        out = ''.join(text(x, y + (i - (len(s) - 1) / 2) * 22, c, color, 22) for i, c in enumerate(s))
        w, h = 22, 22 * len(s) + 6
    else:
        out, w, h = text(x, y, s, color, 22), 12.5 * len(s) + 8, 28
    if boxed:
        out += f"<rect x='{x - w / 2}' y='{y - h / 2}' width='{w}' height='{h}' fill='none' stroke='{color}' stroke-width='2'/>"
    return out


def arrow(x, y, up):
    d = -1 if up else 1
    return line(x, y - 24 * d, x, y + 24 * d) + line(x, y + 24 * d, x - 6, y + 12 * d) + line(x, y + 24 * d, x + 6, y + 12 * d)


def hexagon(x, y, side, color=OURS, turn=0):
    return polygon([(x + side * math.sin(math.radians(turn + i * 60)), y - side * math.cos(math.radians(turn + i * 60)))
                    for i in range(6)], color)


def course_line(bearing, distance, course, color):
    """Through the station, from rose to rose, with an arrow at the far end."""
    sx, sy = at(bearing, distance / SCALE * MAP)
    a = math.radians(course - TRACK)
    ux, uy = math.sin(a), -math.cos(a)
    along = (sx - C) * ux + (sy - C) * uy
    off2 = (sx - C) ** 2 + (sy - C) ** 2 - along ** 2
    half = math.sqrt(MAP ** 2 - off2)
    x0, y0 = sx - along * ux, sy - along * uy
    x1, y1, x2, y2 = x0 - half * ux, y0 - half * uy, x0 + half * ux, y0 + half * uy
    s = line(x1, y1, x2, y2, color)
    for side in (150, 210):
        b = a + math.radians(side)
        s += line(x2, y2, x2 + 16 * math.sin(b), y2 - 16 * math.cos(b), color)
    return s


def tacan(bearing, distance, rows):
    x, y = at(bearing, distance / SCALE * MAP)
    s = polygon([(x, y + 11), (x - 11, y - 8), (x + 11, y - 8)], STOCK) + circle(x, y - 1, 2)
    x, y = at(bearing, 323)
    s += polygon([(x, y - 10), (x - 9, y + 8), (x + 9, y + 8)], STOCK)
    for i, row in enumerate(rows):
        s += text(40 if i in (0, 3) else 62, 77 + i * 28, row, STOCK, 22, 'start')
    return s


def data(rows, corner):
    return ''.join(text(34, 560 + i * 28, row, OURS, 22, 'start') if corner == 'bottom' else
                   text(40 if i in (0, 3) or row.startswith('V') else 62, 77 + i * 28, row, OURS, 22, 'start')
                   for i, row in enumerate(rows))


def vor(bearing, distance, rows, corner):
    x, y = at(bearing, distance / SCALE * MAP)
    s = hexagon(x, y, 10) + circle(x, y, 1.5, OURS)
    x, y = at(bearing, 323)
    s += hexagon(x, y, 9) + circle(*at(bearing + 180, 323), 4.5, OURS)
    return s + data(rows, corner)


def hsi(name, title, boxed, second, body, csel=None, csel_ours=True, offset=None, notes=()):
    s = ''.join(label(x, 14, t) for x, t in ((127, 'POS/AINS'), (367, 'SCL/40'), (487, 'MK1'), (607, 'DATA')))
    s += ''.join(label(x, 714, t) for x, t in ((127, 'SENSORS'), (472, 'TIME'), (524, 'UFC'), (607, 'AUTO')))
    s += label(15, 146, 'TCN', boxed='TCN' in boxed, vertical=True)
    s += label(15, 266, second, True, second in boxed, True)
    s += label(15, 386, 'MODE', vertical=True) + label(15, 505, 'VEC', vertical=True) + label(15, 625, 'ACL', vertical=True)
    s += label(718, 146, 'WYPT', boxed='WYPT' in boxed, vertical=True) + arrow(720, 266, True) + text(720, 322, '8', size=20)
    s += arrow(720, 386, False) + label(718, 505, 'WPDSG', vertical=True) + label(718, 625, 'SEQ1', vertical=True)
    for d in range(0, 360, 10):
        x, y = at(d, ROSE)
        if d % 30:
            s += circle(x, y, 2.5, STOCK, STOCK)
        else:
            s += text(x, y, {0: 'N', 90: 'E', 180: 'S', 270: 'W'}.get(d, str(d // 10)), size=20)
    s += line(C, 40, C, 62, width=3)
    s += circle(C, C, 7) + line(C - 34, C - 7, C + 34, C - 7) + line(C, C + 7, C, C + 30) + line(C - 8, C + 28, C + 8, C + 28)
    s += text(C - 62, C + 9, '226T', size=20) + text(C + 62, C + 9, '223G', size=20)
    s += text(698, 77, '028°/  6.1', size=22, anchor='end') + text(698, 105, '00:01:38', size=22, anchor='end')
    s += text(34, 644, '16:05:44', size=20, anchor='start') + text(50, 676, 'HSEL', size=20) + text(50, 700, '000°', size=20)
    s += body
    if csel:
        color = OURS if csel_ours else STOCK
        s += text(706, 676, 'CSEL', size=20, anchor='end') + text(706, 700, csel, color, 20, 'end')
        if offset:
            s += text(700, 650, offset, color, 20, 'end')
    for x, y, n in notes:
        s += note(x, y, n)
    save(name, 740, 736, title, s)


def data_page():
    s = ''.join(label(x, 14, t, boxed=t == 'WYPT') for x, t in ((127, 'A/C'), (247, 'WYPT'), (367, 'TCN'), (487, 'MDATA'), (607, 'HSI')))
    for y, t in ((146, 'UFC'), (266, 'SLEW'), (386, 'GPS'), (625, 'SEQUFC')):
        s += label(15, y, t, vertical=True)
    s += label(718, 146, 'NAVCK', vertical=True) + arrow(720, 266, True) + text(720, 326, '27', size=20) + arrow(720, 386, False)
    s += label(718, 625, 'SEQ1', vertical=True)
    s += label(127, 714, 'PRECISE') + label(367, 714, 'OVFLY27') + label(607, 714, 'FLRP')
    s += text(370, 110, 'WYPT 27', size=30)
    for i, row in enumerate(["N 36°14.10'", "W 115°02.05'", 'GRID 11S PA 761174', 'ELEV 1870FT']):
        s += text(150, 200 + i * 40, row, size=24, anchor='start')
    for i, row in enumerate(['O/S RNG   0FT', 'O/S BRG', 'O/S GRID', 'O/S ELEV']):
        s += text(150, 400 + i * 40, row, size=24, anchor='start')
    s += note(247, 48, 1) + note(686, 266, 2) + note(686, 326, 3) + note(686, 386, 2)
    save('hsi-data-waypoint', 740, 736, 'The HSI DATA page for waypoints', s)


# --- HUD --------------------------------------------------------------------------------------------
def hud(name, title, body, lines, notes=()):
    x, y = 260, 190
    s = circle(x, y, 9) + line(x - 26, y, x - 9, y) + line(x + 9, y, x + 26, y) + line(x, y - 9, x, y - 19)
    s += ''.join(line(x + d * 90, 36, x + d * 90, 46) + text(x + d * 90, 22, t, size=18) for d, t in ((-1, '20'), (0, '21'), (1, '22')))
    s += body
    for i, row in enumerate(lines):
        s += text(410, 330 + i * 30, row, OURS, 20, 'start')
    for nx, ny, n in notes:
        s += note(nx, ny, n)
    save(name, 540, 390, title, s)


def needles(loc, gs=None):
    s = line(260 + loc, 100, 260 + loc, 280, OURS, 2.5)
    return s if gs is None else s + line(170, 190 + gs, 350, 190 + gs, OURS, 2.5)


def adi():
    s = "<path d='M130 190A140 140 0 0 1 410 190Z' fill='#17321f'/>" + circle(270, 190, 140)
    s += line(130, 190, 410, 190) + ''.join(line(270 - w, 190 + y, 270 + w, 190 + y) for y, w in ((-60, 30), (-30, 18), (30, 18), (60, 30)))
    s += line(215, 190, 245, 190, width=4) + line(295, 190, 325, 190, width=4) + circle(270, 190, 4)
    s += line(300, 70, 300, 310, OURS, 3) + line(150, 215, 390, 215, OURS, 3) + note(300, 52, 1) + note(424, 215, 2)
    save('adi-ils', 540, 370, 'The ILS bars on the attitude display', s)


def main():
    os.makedirs(OUT, exist_ok=True)
    keypad = [(286, 20, 2), (44, 20, 1)]
    ufc('ufc-ils', 'The UFC page with ILS selected', 'ON', '109.10', ['VOR', ':ILS', '', '', 'ICLS'], {'ILS', 'ON/OFF', 'ENT', 'opt2'},
        keypad + [(506, 40, 3), (506, 98, 4), (506, 272, 5), (265, 378, 6), (469, 378, 7)])
    ufc('ufc-vor', 'The UFC page with VOR selected', 'ON', '116.90', [':VOR', 'ILS', '', '', 'ICLS'], {'ILS', 'ON/OFF', 'ENT', 'opt1'},
        keypad + [(506, 40, 3)])
    ufc('ufc-crs', 'The UFC page asking for the course', 'ON', '209', ['VOR', ':ILS', ':CRS', ':STRG', 'ICLS'], {'ENT', 'opt3', 'opt4'},
        [(286, 20, 1), (506, 156, 2), (506, 214, 3)])
    ufc('ufc-csel', 'The UFC while a course is typed', '', '200', ['', '', '', '', 'CSEL'], {'ENT'}, [(286, 20, 1), (506, 272, 2)])
    ufc('ufc-wypt', 'The UFC while a waypoint number is typed', '', '27', ['', '', '', '', 'WYPT'], {'ENT'}, [(286, 20, 1), (506, 272, 2)])

    lsv = tacan(209, 14.7, ['209°/ 14.7', ' 3:57', ' LSV'])
    off = lambda bearing, distance, course: f'{abs(distance * math.sin(math.radians(bearing - course))):.1f}C'
    x, y = at(205, 15 / SCALE * MAP)
    dot = f"<circle cx='{x:.1f}' cy='{y:.1f}' r='5' fill='{OURS}'/>"
    hsi('hsi-ils', 'The HSI with ILS boxed', {'ILS'}, 'ILS', dot + course_line(205, 15, 225, OURS)
        + data(['', '13.4NM', 'IDIQ'], 'bottom'), '225°',
        notes=[(46, 266, 1), (x - 24, y, 2), (406, 180, 3), (638, 688, 4), (15, 580, 5), (138, 588, 6)])
    x, y = at(240, 24 / SCALE * MAP)
    mx, my = at(240, 323)
    hsi('hsi-vor', 'The HSI with VOR boxed and no TACAN data', {'VOR'}, 'VOR',
        vor(240, 24, ['240°/ 24.0', ' 6:27', ' LAS', '9871'], 'top') + text(40, 133, 'V', OURS, 22, 'start') + course_line(240, 24, 255, OURS),
        '255°', offset=off(240, 24, 255),
        notes=[(46, 266, 1), (194, 77, 2), (x + 26, y + 6, 3), (mx + 24, my + 4, 4), (618, 650, 5), (638, 688, 6)])
    x, y = at(240, 24 / SCALE * MAP)
    hsi('hsi-tacan-vor', 'The HSI with TACAN and VOR on, TCN boxed', {'TCN'}, 'VOR',
        tacan(200, 14.7, ['200°/ 14.7', ' 3:57', ' LSV', '10471']) + course_line(200, 14.7, 185, STOCK)
        + vor(240, 24, ['V240°', '/24.0', 'LAS'], 'bottom'), '185°', False, off(200, 14.7, 185),
        notes=[(15, 88, 1), (194, 77, 2), (46, 266, 3), (122, 588, 4), (x + 26, y + 6, 5), (638, 688, 6)])
    data_page()

    cx = 260
    ils_dots = lambda side: ''.join(circle(cx + side * x, 190, 4, OURS) for x in (70, 140))
    hud('hud-ils', 'The HUD on an ILS approach', needles(45, 26) + ils_dots(1),
        [' 6.2 IDIQ', 'OM'], [(305, 88, 1), (158, 216, 2), (388, 330, 3), (388, 360, 4), (cx + 140, 168, 5)])
    hud('hud-back-course', 'The HUD on a back course approach', needles(-30) + ils_dots(-1), [' 6.2 IDIQ', 'BC'],
        [(230, 88, 1), (388, 330, 2), (388, 360, 3)])
    def turned(right, up, a=math.radians(15)):  # beside the velocity vector, for a course 15 degrees right of the track
        return cx + right * math.cos(a) + up * math.sin(a), 190 + right * math.sin(a) - up * math.cos(a)
    tail, tip = turned(100, -40), turned(100, 40)
    shaft = ''.join(line(*a, *b, OURS, 2.5) for a, b in ((tail, tip), (tip, turned(91, 24)), (tip, turned(109, 24))))
    dots = ''.join(circle(*turned(x, 0), 4, OURS) for x in (70, 140))
    hud('hud-vor', 'The HUD with VOR boxed', shaft + dots, ['24.0 LAS'], [(cx + 114, 158, 1), (cx + 155, 226, 2), (388, 330, 3)])
    adi()


if __name__ == '__main__':
    main()
