"""카드 그림의 크기를 메월드 리소스 검색에서 받아 tools/art_size.json 에 적는다. 이미 있는 그림은 다시 받지 않는다.
{ RUID: [폭, 높이, 피벗 x, 피벗 y] }  움직임은 가장 큰 장면이 기준이다
tools/fx_size.json 에는 이펙트와 동작의 { RUID: [왼쪽, 아래, 오른쪽, 위, 장면 수] } 를 적는다. 기준점에서 잰 모든 장면의 테두리다"""
import json, os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
M = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + '/'
F = M + 'tools/art_size.json'
sys.path.insert(0, M + 'tools')
import fx
def payload(r):
    for _ in range(3):
        o = subprocess.run(['curl', '-sS', '-m', '20', 'https://maplestoryworlds-resourcesearch-new.nexon.com/api/v3/resources/' + r], capture_output=True, text=True).stdout
        try: return json.loads(o)['payload']
        except Exception: continue
def get(r):
    p = payload(r)
    if p is None: return
    f = max(p.get('frames') or [p], key=lambda x: x['width'] * x['height'])
    v = f['pivot']
    return [f['width'], f['height'], v['x'], v['y']]
def box(r):
    p = payload(r)
    if p is None: return
    F = [(-f['pivot']['x'], -f['pivot']['y'], f['width'], f['height']) for f in p.get('frames') or [p] if f['width'] > 4] or [(0, 0, 4, 4)]
    return [min(x for x, y, w, h in F), min(y for x, y, w, h in F), max(x + w for x, y, w, h in F), max(y + h for x, y, w, h in F), len(F)]
D = json.load(open(M + '../game/cards.json'))
S = {k: v for k, v in json.load(open(F)).items() if len(k) == 32} if os.path.exists(F) else {}
need = set()
for c in D['cards']:
    if not c.get('art'): continue
    r, m = c['art']['ruid'], c['art'].get('motion') or {}
    need |= {r[k] for k in ('stand', 'fly', 'front', 'icon', 'die1', 'regen') if k in r} | {r[v] for v in m.values() if v in r}
need = sorted(need - set(S))
with ThreadPoolExecutor(8) as ex: S.update({r: v for r, v in zip(need, ex.map(get, need)) if v})
json.dump(S, open(F, 'w'))
print(len(S), '개, 못 받은 것', [r for r in need if r not in S])
B = M + 'tools/fx_size.json'
Z = json.load(open(B)) if os.path.exists(B) else {}
ruid = {'x': fx.EXTRA, **{c['id']: c['art']['ruid'] for c in D['cards'] if c.get('art')}}
need = set(fx.clips(ruid)) | {r for c in D['cards'] if c.get('art') for r in [c['art']['ruid'].get(m) for m in ['die1', 'regen', *(c['art'].get('motion') or {}).values()]] if r}
need = sorted(need - set(Z))
with ThreadPoolExecutor(8) as ex: Z.update({r: v for r, v in zip(need, ex.map(box, need)) if v})
json.dump(Z, open(B, 'w'))
print('이펙트', len(Z), '개, 못 받은 것', [r for r in need if r not in Z])
# tools/art_seen.json 에는 서 있는 그림에서 또렷한 부분만의 [왼쪽, 아래, 오른쪽, 위] 를 적는다. 기준점에서 쟀고, 흐린 기운(스우의 어둠 등)은 뺀다
import io
from PIL import Image
Q = M + 'tools/art_seen.json'
V = json.load(open(Q)) if os.path.exists(Q) else {}
def seen(r):
    p = payload(r)
    f = (p.get('frames') or [p])[0]
    raw = subprocess.run(['curl', '-sS', '-f', '-m', '25', f"https://mod-resource-search-images.dn.nexoncdn.co.kr/maplestory_world/{f.get('spriteRuid', r)}.png"], capture_output=True).stdout
    im = Image.open(io.BytesIO(raw)).convert('RGBA'); w, h = im.size
    l, t, rr, b = im.getchannel('A').point(lambda a: 255 if a > 200 else 0).getbbox() or (0, 0, w, h)
    x, y = f['pivot']['x'], f['pivot']['y']
    return [l - x, h - b - y, rr - x, h - t - y]
need = sorted({c['art']['ruid'].get('stand') or c['art']['ruid'].get('fly') for c in D['cards'] if c['type'] == 'monster' and c.get('art')} - set(V) - {None})
with ThreadPoolExecutor(8) as ex: V.update(zip(need, ex.map(seen, need)))
json.dump(V, open(Q, 'w'))
print('또렷한 부분', len(V), '개')
