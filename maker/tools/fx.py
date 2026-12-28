"""이펙트 표. 스킬 카드와 공통 효과에 어떤 메월드 이펙트를 쓸지 적는다.
gen.py 가 CardData 의 Fx 로 만든다. (카드 번호, 이펙트 이름) 은 cards.json 의 art.ruid 에서 찾는다"""
# 공통 효과. 전투에서 일어난 일(engine.lua 의 이벤트)이나 용어 이름으로 찾는다
EXTRA = {  # 카드 그림에 없어서 따로 찾은 것
    'bubble': 'ec0acf34d59043f695f43c55222a7b0e', 'bubble_on': '59f8bbfd8aa7448fb802fc3f85daee17', 'bubble_off': '224122b4e421480881d23acf23bd1e59',  # 홀리 매직쉘
    'rock': 'efc6902976eb4948989c5673874b2019', 'boom': '63074f3fcc2241118141656265e5422b', 'dust': '474ae7adb03548dd9c714efb9bc35fc6'}  # 떨어지는 바위, 터짐, 먼지
COMMON = {
    'damage': (72, 'attack1/info/hit'), 'big': (110, 'hit/0'), 'shield_break': ('x', 'bubble_off'), 'heal': (32, 'effect'),
    'buff': (84, 'affected'), 'summon': (95, 'effect'), 'legend': (88, 'affected'), 'revive': (88, 'affected'), 'comeback': (88, 'affected'),
    'freeze': (107, 'attack1/info/hit'), 'poison': (121, 'mob'), 'infect': (121, 'tile/1'), 'silence': (33, 'affected'), 'destroy': (29, 'attack1/info/hit'),
    'control': (95, 'effect'), 'transform': (95, 'effect'), 'bounce': (95, 'effect'), 'away': (95, 'effect'), 'merge': (37, 'affected'), 'star': (37, 'affected'),
    'again': (31, 'affected'), 'mp': (130, 'effect0'), 'dice': (120, 'affected/1'), 'fatigue': (98, 'attack1/info/hit'),
    'rush': (31, 'affected'), 'charge': (31, 'affected'), 'shield': ('x', 'bubble_on'), 'stealth': (95, 'effect'), 'double': (93, 'affected'),
    'taunt': (84, 'effect'), 'drain': (97, 'effect'),
    'act': (111, 'special'), 'drop': (113, 'special'), 'land': (95, 'effect'), 'crash': ('x', 'dust'), 'poisoned': (121, 'tile/1'), 'infected': (119, 'tile/0')}
LOOP = ('poisoned', 'infected')   # 몬스터에 계속 붙어 있는 것
# 카드마다. cast 는 쓸 때 한 번(at: hero 쓴 사람, target 대상, foes 적 전장, mine 내 전장), ball 은 쓴 사람에게서 대상으로 날아가는 것,
# fall 은 맞을 자리로 떨어지는 것, hit 는 이 카드에 맞은 자리마다 나오는 것, buff 는 강화된 자리마다 나오는 것, late 는 hit 가 떨어지는 데 걸리는 초
SKILL = {
    31: {'cast': 'effect', 'at': 'hero'}, 33: {'cast': 'effect', 'at': 'target'}, 34: {},
    32: {'hit': 'effect'}, 35: {'cast': 'effect', 'at': 'hero', 'ball': 'ball', 'hit': (110, 'hit/0')},
    36: {'cast': 'effect', 'at': 'target', 'hit': (107, 'attack1/info/hit')}, 37: {'cast': 'effect', 'at': 'mine'}, 38: {'cast': 'effect', 'at': 'target'},
    39: {'cast': 'effect', 'at': 'hero', 'hit': (107, 'attack1/info/hit')}, 40: {'cast': 'effect', 'at': 'target'},
    84: {'cast': 'effect', 'at': 'hero', 'buff': 'affected'}, 85: {'cast': 'effect', 'at': 'mine', 'buff': 'affected'},
    86: {'cast': 'effect', 'at': 'foes', 'hit': (98, 'attack1/info/hit')}, 87: {}, 88: {'cast': 'effect', 'at': 'mine'},
    89: {'hit': 'effect'}, 90: {'cast': 'effect0', 'at': 'foes', 'hit': 'tile/1', 'late': 0.7}, 91: {'cast': 'effect', 'at': 'hero', 'hit': (108, 'attack1/info/hit')},
    92: {'cast': 'effect', 'at': 'foes', 'ball': (116, 'ball'), 'hit': (116, 'hit/0')}, 93: {'cast': 'effect', 'at': 'mine', 'buff': 'affected'},
    94: {'cast': 'effect', 'at': 'hero', 'ball': 'ball', 'hit': 'mob'}, 95: {}, 96: {'cast': 'effect', 'at': 'target'}, 97: {'cast': 'effect', 'at': 'target'},
    98: {'fall': ('x', 'rock'), 'hit': ('x', 'boom')}, 49: {'hit': (110, 'hit/0')}, 79: {'hit': (108, 'attack1/info/hit')}, 82: {'hit': (110, 'hit/0')},
    125: {'hit': (118, 'hit/0')}, 126: {'hit': (122, 'hit/0')},
    100: {}, 110: {'cast': 'effect0', 'at': 'hero', 'hit': 'tile/1', 'late': 0.8}, 111: {'cast': 'effect0', 'at': 'hero'},
    112: {'cast': 'effect', 'at': 'foes', 'hit': 'hit/0'}, 113: {'cast': 'effect', 'at': 'hero'}, 114: {'hit': 'hit/0'}, 115: {'cast': 'effect', 'at': 'mine'},
    116: {'cast': 'keydown', 'at': 'hero', 'ball': 'ball', 'hit': 'hit/0'}, 117: {'cast': (119, 'special'), 'at': 'target'}, 118: {'cast': 'hit/0', 'at': 'mine'},
    119: {'cast': 'special', 'at': 'mine'}, 120: {'cast': 'effect', 'at': 'hero'}, 121: {'cast': 'effect', 'at': 'foes'}, 122: {'cast': 'hit/0', 'at': 'mine'},
    123: {'cast': 'skill4', 'at': 'foes', 'hit': (98, 'attack1/info/hit')}, 124: {'cast': 'special', 'at': 'foes'}, 127: {'cast': 'effect', 'at': 'hero'},
    128: {'cast': 'effect0', 'at': 'mine'}, 129: {'cast': 'effect', 'at': 'hero', 'hit': 'hit/0'}, 130: {'cast': 'effect', 'at': 'hero'},
    131: {'cast': 'coach', 'at': 'target'}, 133: {'cast': (130, 'special'), 'at': 'target'}, 134: {'cast': (37, 'affected'), 'at': 'target'}, 135: {},
    136: {'cast': (37, 'affected'), 'at': 'hero'}, 137: {'cast': (93, 'effect'), 'at': 'target'}, 141: {'cast': (119, 'special'), 'at': 'mine'}}
BALL = 1.9   # 날아가는 것의 배율

# 소리. (카드 번호, 소리 이름) 은 tools/sound.json 에서 찾는다
SOUND = {'click': '972843e759204d3e9ad84e7d3fa94f83', 'draw': '159bf70a74634bfc8e91a29e527a4be5', 'turn': (31, 'Use'), 'enter': (95, 'Use'), 'die': (2, 'Die'), 'hurt': (2, 'Damage'),
         'attack': (29, 'Attack1'), 'heal': (32, 'Use'), 'buff': (84, 'Use'), 'shield': (34, 'Use'), 'shield_break': (36, 'Hit'), 'freeze': (36, 'Use'), 'silence': (33, 'Use'),
         'poison': (121, 'Hit'), 'revive': (88, 'Use'), 'rush': (31, 'Use'), 'stealth': (95, 'Use'), 'taunt': (84, 'Use'), 'act': (37, 'Use'), 'star': (37, 'Use'), 'destroy': (110, 'Hit')}

def sounds(found, motion):
    """found 는 카드 번호로 찾는 { 소리 이름: RUID }, motion 은 카드 번호로 찾는 동작 이름"""
    com = {k: v if isinstance(v, str) else found[str(v[0])].get(v[1]) for k, v in SOUND.items()}
    card = {}
    for i, f in found.items():
        m = motion.get(int(i)) or {}
        up = lambda k: f.get((m.get(k) or '-').capitalize())
        o = {'use': f.get('Use'), 'hit': f.get('Hit'), 'die': f.get('Die'), 'hurt': f.get('Damage'), 'attack': f.get('Attack1'),
             'enter': f.get('Regen') or up('enter'), 'skill': next((up(k) for k in m if k not in ('attack', 'enter', 'death') and up(k)), None)}
        o = {k: v for k, v in o.items() if v}
        if o: card[int(i)] = o
    return {k: v for k, v in com.items() if v}, card

def clips(ruid):
    """쓰는 이펙트의 RUID 를 모두 모은다. ruid 는 카드 번호로 찾는 art.ruid"""
    out = [ruid[i][k] for i, k in COMMON.values()]
    for c, d in SKILL.items():
        out += [ruid[c][v] if isinstance(v, str) else ruid[v[0]][v[1]] for k, v in d.items() if k not in ('at', 'late')]
    return out + [r['attack1/info/hit'] for r in ruid.values() if 'attack1/info/hit' in r]

def spec(r, size, wide=False, ball=False):
    """이펙트 하나를 어떻게 놓을지. size 는 [왼쪽, 아래, 오른쪽, 위, 장면 수] 로 기준점에서 잰 모든 장면의 테두리다"""
    l, b, rr, t, n = size
    w, h = rr - l, t - b
    k = BALL if ball else min(1250 / w, 640 / h, 3.2) if wide else max(.6, min(300 / w, 340 / h, 2.8))
    tall = h > w * 1.25 and not wide      # 기둥처럼 긴 것은 가운데가 아니라 발밑에 맞춘다
    sec = n * .1
    rate = max(1, sec / 1.3)              # 길면 빨리 돌린다. 한 장면은 0.1초쯤이다
    return {'r': r, 'k': round(k, 2), 'x': round(-(l + rr) / 2 * k), 'y': round((-b * k - 95) if tall else -(b + t) / 2 * k), 'v': round(rate, 2), 's': round(max(.35, sec / rate), 2)}

def table(ruid, size):
    ref = lambda c, v: ruid[c][v] if isinstance(v, str) else ruid[v[0]][v[1]]
    out = {k: spec(ruid[i][n], size[ruid[i][n]]) for k, (i, n) in COMMON.items()}
    for k in LOOP:   # 몬스터 너비에 맞춘다
        l, b, r, t, n = size[out[k]['r']]; z = 185 / (r - l); out[k].update(k=round(z, 2), x=round(-(l + r) / 2 * z), y=round(-(b + t) / 2 * z))
    skill = {}
    for c, d in SKILL.items():
        o = {k: d[k] for k in ('at',) if k in d}
        for k in ('cast', 'hit', 'buff', 'ball', 'fall'):
            if k in d: r = ref(c, d[k]); o[k] = spec(r, size[r], k == 'cast' and d['at'] in ('foes', 'mine'), k in ('ball', 'fall'))
        if 'late' in d: o['hit']['d'] = d['late']
        skill[c] = o
    for c, r in ruid.items():
        if 'attack1/info/hit' in r and c not in skill: skill[c] = {'hit': spec(r['attack1/info/hit'], size[r['attack1/info/hit']])}
    return out, skill
