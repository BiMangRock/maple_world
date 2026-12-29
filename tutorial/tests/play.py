"""메이커 없이 튜토리얼을 돌려 본다. python3 tests/play.py [CardGame 화면이 있는 out 폴더]   (lupa 필요)
기존 파일은 임시 폴더에 복사해서 연결 지점(tools/apply_hooks.py)을 넣고, maker/tests 의 가짜 메월드 위에서 사람 대신 누른다"""
import json, multiprocessing, os, shutil, subprocess, sys, tempfile
from lupa import lua53
T = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + '/'
P = os.path.dirname(T[:-1]) + '/'
sys.path[:0] = [P + 'maker/tests', T + 'tools']
sys.dont_write_bytecode = True
import apply_hooks, play
BASE = (sys.argv[1].rstrip('/') if len(sys.argv) > 1 else P + 'maker/out') + '/'
CG = 'RootDesk/MyDesk/CardGame/'
TMP = tempfile.mkdtemp() + '/'
shutil.copytree(BASE + CG, TMP + CG)
if '_CardTutorial:Deal()' not in open(TMP + CG + 'CardBattleUI.mlua').read(): apply_hooks.apply(TMP + CG)   # 합친 판에는 벌써 들어 있다
shutil.copy(T + 'src/CardTutorial.mlua', TMP + CG)
play.OUT = TMP
SRC = {n: play.transpile(n) for n in sorted(f[:-5] for f in os.listdir(TMP + CG) if f.endswith('.mlua'))}
ENTS = [e for e in json.load(open(BASE + 'ui/CardGame.ui'))['ContentProto']['Entities'] if not (e['path'] + '/').startswith('/ui/CardGame/Tutorial/')]
for f in sorted(os.listdir(BASE + 'ui')):  # 유저 대전처럼 따로 있는 화면도 불러온다
    if f.endswith('.ui') and f != 'CardGame.ui': ENTS += json.load(open(BASE + 'ui/' + f))['ContentProto']['Entities']
ENTS += json.loads(subprocess.run(['node', T + 'tests/ui_stub.cjs', P + 'maker/tools/build_ui.cjs', T + 'src/ui_part.cjs'], capture_output=True, text=True, check=True).stdout)
for e in ENTS:  # 메이커는 파일에 적힌 UIScale 을 쓰지 않는다. 기대면 여기서도 작게 나오게 한다
    for c in e['jsonString']['@components']:
        if c['@type'].endswith('.UITransformComponent'): c['UIScale'] = {'x': 1.0, 'y': 1.0, 'z': 1.0}
ENTS.sort(key=lambda e: e['path'].count('/'))
def world(floats=False, seen=False):
    L = lua53.LuaRuntime(unpack_returned_tuples=True)
    def lua(v):
        if isinstance(v, dict): return L.table_from({k: lua(x) for k, x in v.items()})
        if isinstance(v, list): return L.table_from([lua(x) for x in v])
        return v
    L.globals().FLOATS, L.globals().SEEN = floats, seen
    W = L.execute(open(P + 'maker/tests/fake_world.lua').read())
    for e in ENTS:
        j = e['jsonString']
        W.add(e['id'], e['path'], j['enable'], lua({c['@type'].split('.')[-1]: c for c in j['@components']}))
    boot = L.execute(open(T + 'tests/tutorial.lua').read())
    boot.setup(W)
    for n, s in SRC.items(): W.script(n, L.execute(s))
    boot.begin()
    return L, W, boot
def job(a):   # 시험 하나. 서로 상관이 없어 나눠서 돌린다
    kind, *a = a
    if kind == 'play':
        b = world(a[1])[2]; n = b.play(a[0], 7)
        return f"{a[0]} {'실수로 바뀐 수' if a[1] else '정수'} 끝까지 {n} 단계, 게임 시간 {round(b.seconds())} 초"
    if kind == 'quit': world(seen=a[1] == 'quit')[2].quit(*a)
    if kind == 'hello': world(seen=a[0])[2].hello(a[0])
    if kind == 'normal': world(a[0] % 2 == 0, True)[2].normal(a[0])
if __name__ == '__main__':
    n = world()[2].steps()
    jobs = [('play', k, f) for f in (False, True) for k in ('drag', 'click', 'wrong', 'lazy')]
    jobs += [('quit', i, how) for i in range(1, n + 1) for how in ('skip', 'quit')] + [('hello', False), ('hello', True)] + [('normal', s) for s in range(1, 7)]
    with multiprocessing.get_context('fork').Pool(min(3, os.cpu_count())) as pool:
        for r in pool.imap(job, jobs, 1):
            if r: print(r)
    print('단계마다 건너뛰기와 나가기', n * 2, '번. 처음 온 사람에게만 묻기. 키워드 책 모두 넘겨 보기. 보통 판 6판도 그대로')
    print('스크립트 오류 0')
