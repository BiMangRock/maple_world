"""python3 tests/run.py [판 수] [cards]   (pip install lupa 필요). cards 를 붙이면 카드별 승률도 보여 준다"""
import collections, json, os, sys
from multiprocessing import Pool
from lupa import lua53
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + '/'
D = json.load(open(ROOT + 'cards.json'))
def lua():
    L = lua53.LuaRuntime(); L.globals().ROOT = ROOT; return L
def job(a):
    L = lua(); L.execute(open(ROOT + 'tests/sim.lua').read())
    return collections.Counter({k: int(v) for k, v in (x.split('=') for x in L.globals().RUN(*a).split(','))})
def sim(name, n, l1, l2, mode):
    step = 32
    with Pool(4) as p: r = sum(p.imap_unordered(job, [(i, i + step - 1, l1, l2, mode) for i in range(0, n, step)]), collections.Counter())
    g = r['games']
    print(f"{name}: {g}판 오류 0, 무승부 {r['draw']}, 선공 승률 {r['first']/g:.1%}, 평균 {r['turns']/g:.1f}턴, 앞 좌석 승률 {r['seat1']/g:.1%}")
    return r
if __name__ == '__main__':
    n = int(sys.argv[1]) if len(sys.argv) > 1 else 1000
    print('규칙 시험', lua().execute(open(ROOT + 'tests/test_rules.lua').read()), '개 통과')
    r = sim('테마 덱끼리', n, 'normal', 'normal', 'theme')
    N = [d['name'] for d in D['decks']]
    for i, a in enumerate(N, 1):
        print(f"  {a}: 평균 {r[f'dw{i}']/max(1, r[f'dn{i}']):.1%} (" + ', '.join(f"{b} 상대 {r[f'w{i}_{j}']/max(1, r[f'm{i}_{j}']):.0%}" for j, b in enumerate(N, 1) if j != i) + ')')
    q = sim('무작위 덱끼리', n, 'normal', 'normal', 'random')
    C = [(q[f"cw{c['id']}"] / max(1, q[f"cn{c['id']}"]), q[f"cn{c['id']}"], c['name']) for c in D['cards'] if not c.get('token')]
    print('  한 번도 안 나온 카드:', [x[2] for x in C if x[1] == 0] or '없음')
    if 'cards' in sys.argv:
        for w, k, m in sorted(C): print(f'  {m} {w:.0%} ({k})')
    sim('보통 대 쉬움', max(200, n // 5), 'normal', 'easy', 'theme')
