"""Tegner egne øvelsesfigurer der Everkinetic mangler tegning. Bruk: figures.py <utmappe>"""
import subprocess, sys, os
INK = '#333'
STAND = dict(head=(150,38), sh=(150,70), hip=(150,122), arm=[(149,97),(154,123)], leg=[(152,160),(149,195),(166,198)])
HIGH = dict(head=(239,124), sh=(210,140), hip=(160,154), arm=[(211,168),(213,196)], leg=[(124,170),(90,186),(90,199)])
DOG = dict(head=(221,137), sh=(192,148), hip=(140,152), arm=[(192,172),(192,196)], leg=[(140,190),(104,194),(94,200)])
F = {
 'kneboy_kropp': [STAND, dict(head=(171,83), sh=(157,112), hip=(133,158), arm=[(184,117),(210,113)], leg=[(170,165),(150,196),(167,198)])],
 'utfall_kropp': [STAND, dict(head=(150,74), sh=(150,106), hip=(150,158), arm=[(149,133),(154,158)],
      leg=[(188,160),(188,196),(205,198)], far=[(143,194),(107,187),(103,198)])],
 'planke': [dict(head=(236,150), sh=(205,163), hip=(155,172), arm=[(205,195),(235,197)], leg=[(118,180),(82,187),(82,199)])],
 'mountain': [dict(HIGH, leg=[(196,166),(160,182),(166,193)], far=[(124,170),(90,186),(90,199)]),
              dict(HIGH, far=[(196,166),(160,182),(166,193)])],
 'beinhev': [dict(head=(159,46), sh=(150,72), hip=(150,124), arm=[(148,44),(150,12)], leg=[(152,162),(148,196),(160,204)], bar=1),
             dict(head=(159,46), sh=(150,72), hip=(150,124), arm=[(148,44),(150,12)], leg=[(188,118),(224,114),(228,100)], bar=1)],
 'situps': [dict(head=(68,184), sh=(98,188), hip=(150,190), arm=[(116,168),(128,184)], leg=[(180,163),(204,190),(221,198)]),
            dict(head=(146,108), sh=(135,140), hip=(150,190), arm=[(158,158),(150,138)], leg=[(180,163),(204,190),(221,198)])],
 'burpees': [STAND,
      dict(head=(208,116), sh=(180,136), hip=(138,162), arm=[(188,166),(196,196)], leg=[(174,170),(150,196),(167,198)]),
      HIGH,
      dict(head=(150,22), sh=(150,54), hip=(150,106), arm=[(160,28),(162,0)], leg=[(151,144),(147,178),(154,192)])],
 'veggsitt': [dict(head=(134,74), sh=(134,106), hip=(134,158), arm=[(142,132),(162,150)], leg=[(172,158),(172,196),(189,198)], wall=1)],
 'hoyekne': [dict(STAND, arm=[(141,96),(164,86)], leg=[(186,114),(184,150),(198,157)], far=STAND['leg']),
             dict(STAND, arm=[(158,96),(182,88)], far=[(186,114),(184,150),(198,157)])],
 'fuglhund': [dict(DOG), dict(DOG, arm=[(219,143),(247,137)], leg=[(102,150),(66,148),(63,160)], far=DOG['leg'], fararm=DOG['arm'])],
}
DOWN = F['kneboy_kropp'][1]
F.update({
 'goblet': [dict(STAND, arm=[(152,97),(168,80)], w=(176,78)), dict(DOWN, arm=[(168,138),(188,120)], w=(196,118))],
 'kbswing': [dict(head=(194,78), sh=(170,98), hip=(128,128), arm=[(160,124),(146,148)], leg=[(158,150),(150,196),(167,198)], w=(141,158)),
             dict(STAND, arm=[(177,74),(204,76)], w=(214,78))],
 'thruster': [dict(DOWN, arm=[(174,134),(184,110)], w=(186,102)), dict(STAND, arm=[(162,44),(166,16)], w=(166,7))],
 'vups': [dict(head=(66,188), sh=(96,190), hip=(148,190), arm=[(72,176),(50,172)], leg=[(188,188),(224,188),(230,176)]),
          dict(head=(104,122), sh=(116,152), hip=(150,192), arm=[(142,142),(168,132)], leg=[(176,162),(200,134),(210,126)])],
 'hollow': [dict(head=(74,160), sh=(100,178), hip=(150,192), arm=[(78,154),(56,138)], leg=[(188,180),(224,170),(232,160)])],
 'utfallshopp': [F['utfall_kropp'][1], F['burpees'][3]],
 'inchworm': [dict(head=(160,186), sh=(170,160), hip=(138,120), arm=[(190,178),(188,197)], leg=[(142,158),(138,196),(155,198)]), HIGH],
 'tahev_kropp': [STAND, dict(head=(150,28), sh=(150,60), hip=(150,112), arm=[(149,87),(154,113)], leg=[(152,150),(149,184),(162,198)])],
 'pikepush': [dict(head=(202,164), sh=(190,136), hip=(150,102), arm=[(206,162),(210,196)], leg=[(128,144),(106,184),(116,198)]),
              dict(head=(208,182), sh=(188,154), hip=(150,118), arm=[(182,180),(206,197)], leg=[(126,156),(104,186),(114,199)])],
 'bjorn': [dict(DOG, sh=(192,144), hip=(142,148), arm=[(192,170),(192,196)], leg=[(148,184),(110,184),(108,199)])],
 'hoppetau': [dict(STAND, arm=[(142,98),(164,112)], rope='M164,112C240,-40 60,-40 138,112'),
              dict(head=(150,26), sh=(150,58), hip=(150,110), arm=[(142,86),(164,100)], leg=[(153,148),(147,181),(158,192)], rope='M164,100C225,245 75,245 138,100')],
})
F['knebøyhopp'.replace('ø','o')] = [F['kneboy_kropp'][1], F['burpees'][3]]
def limb(pts, w):
    d = 'M' + 'L'.join(f'{x},{y}' for x, y in pts)
    a = 'fill="none" stroke-linecap="round" stroke-linejoin="round"'
    return f'<path d="{d}" {a} stroke="{INK}" stroke-width="{w+4}"/><path d="{d}" {a} stroke="#fff" stroke-width="{w}"/>'
def leg(p, pts): return limb([pts[1], pts[2]], 7) + limb([p['hip'], pts[0], pts[1]], 13)
def draw(p):
    far = p.get('far', p['leg'])
    s = f'<path d="M50,206H270" stroke="#bbb" stroke-width="2"/>'
    if p.get('bar'): s = f'<path d="M110,10H200" stroke="{INK}" stroke-width="5" stroke-linecap="round"/>'
    if p.get('wall'): s += f'<path d="M118,40V206" stroke="{INK}" stroke-width="4"/>'
    s += leg(p, far)
    if p.get('fararm'): s += limb([p['sh'], *p['fararm']], 9)
    s += limb([p['sh'], *p['arm']], 9) if p.get('bar') else ''
    s += limb([p['sh'], p['hip']], 24)
    s += leg(p, p['leg'])
    hx, hy = p['head']
    s += limb([p['sh'], p['head']], 8)
    s += f'<ellipse cx="{hx}" cy="{hy}" rx="13" ry="15" fill="#fff" stroke="{INK}" stroke-width="2.2"/>'
    s += limb([p['sh'], *p['arm']], 9)
    if p.get('w'): s += f'<circle cx="{p["w"][0]}" cy="{p["w"][1]}" r="10" fill="{INK}"/>'
    if p.get('rope'): s += f'<path d="{p["rope"]}" fill="none" stroke="{INK}" stroke-width="2.5"/>'
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="40 -16 240 232"><rect x="40" y="-16" width="240" height="232" fill="#fff"/>{s}</svg>'
for k, poses in F.items():
    for n, p in enumerate(poses, 1):
        subprocess.run(['rsvg-convert', '-w', '480', '-o', os.path.join(sys.argv[1], f'{k}_{n}.png')], input=draw(p).encode(), check=True)
