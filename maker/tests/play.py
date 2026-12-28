"""메이커 없이 만든 스크립트를 돌려 본다. python3 tests/play.py [판 수] [그림 폴더]   (lupa 필요)
서버와 화면을 가짜 메월드 위에서 돌리고, 사람 대신 버튼을 눌러 판이 끝날 때까지 간다"""
import json, os, re, sys
from lupa import lua53
M = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + '/'
OUT = M + 'out/'
def transpile(name):
    src = open(f'{OUT}RootDesk/MyDesk/CardGame/{name}.mlua').read().split('\n')
    o = [f'local C = {{ __name = "{name}", __props = {{}}, __space = {{}}, __types = {{}} }}']; space = None
    for l in src:
        if re.match(r'^(@Logic|script |end$)', l): o.append(''); continue
        m = re.match(r'^\t@ExecSpace\("(\w+)"\)', l)
        if m: space = m[1]; o.append(''); continue
        if l.startswith('\t@'): o.append(''); continue
        m = re.match(r'^\tproperty (\w+) (\w+) = (.+)$', l)
        if m: o.append(f'C.__props.{m[2]} = {{ {json.dumps(m[1])}, {m[3]} }}'); continue
        m = re.match(r'^\tmethod (\w+) (\w+)\((.*)\)', l)
        if m:
            args = [a.split() for a in m[3].split(',') if a.strip()]
            o.append(f'C.__space.{m[2]} = "{space or "All"}"; C.__types.{m[2]} = {{ {", ".join(json.dumps(a[0]) for a in args)} }}; function C.{m[2]}(self{"".join(", " + a[1] for a in args)})')
            space = None; continue
        o.append(l)
    return '\n'.join(o) + '\nreturn C'
def world(floats=False):
    L = lua53.LuaRuntime(unpack_returned_tuples=True)
    d = json.load(open(OUT + 'ui/CardGame.ui'))
    ents = sorted(d['ContentProto']['Entities'], key=lambda e: e['path'].count('/'))
    def lua(v):
        if isinstance(v, dict): return L.table_from({k: lua(x) for k, x in v.items()})
        if isinstance(v, list): return L.table_from([lua(x) for x in v])
        return v
    L.globals().FLOATS = floats
    boot = L.execute(open(M + 'tests/fake_world.lua').read())
    for e in ents:
        j = e['jsonString']
        boot.add(e['id'], e['path'], j['enable'], lua({c['@type'].split('.')[-1]: c for c in j['@components']}))
    for n in ('CardData', 'CardCore', 'CardBattle', 'CardBattleUI'):
        boot.script(n, L.execute(transpile(n)))
    return L, boot, [e['path'] for e in ents]
if __name__ == '__main__':
    n = int(sys.argv[1]) if len(sys.argv) > 1 else 5
    W, P = {}, 0
    for i in range(1, n + 1):
        L, boot, _ = world(i % 2 == 0)
        r = boot.game(i, (i - 1) % 5 + 1, i % 2 + 1)
        W[r] = W.get(r, 0) + 1; P += boot.placed or 0
    print(n, '판을 화면 버튼만 눌러 끝냈어요. 스크립트 오류 0.', W, '고른 자리에 선 몬스터', P)
