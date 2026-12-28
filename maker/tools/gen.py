"""game/ 의 엔진, AI, 카드로 메월드 스크립트(CardCore, CardData)를 만들어 out/ 에 둔다.
python3 tools/gen.py   (먼저 game/tools/build_cards.py)   그림 크기는 tools/art_size.json 에 있다"""
import json, os, re, sys
M = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + '/'
G = os.path.dirname(M[:-1]) + '/game/'
sys.path.insert(0, G + 'tools')
import build_cards as B
import fx as FX
D = json.load(open(G + 'cards.json'))
S = json.load(open(M + 'tools/art_size.json'))
Z = json.load(open(M + 'tools/fx_size.json'))
V = json.load(open(M + 'tools/art_seen.json'))
SND = json.load(open(M + 'tools/sound.json'))
OUT = M + 'out/RootDesk/MyDesk/CardGame/'
os.makedirs(OUT, exist_ok=True)
DECK = {'버섯': ('머쉬맘', '몬스터를 늘리고\n함께 키워요'), '슬라임': ('킹슬라임', '쓰러지면 갈라지고\n다시 합쳐요'),
        '추억': ('예티와 페페', '추억의 이벤트와\n운이 판을 뒤집어요'),
        '언데드': ('리치', '쓰러질수록 이득을 보고\n되살아나요'), '골렘': ('킹 블록골렘', '길을 막고 버티다가\n크게 때려요')}
COLOR = {'normal': '#8C7A66', 'rare': '#2F7BD8', 'epic': '#8E44C9', 'unique': '#E0901A', 'legendary': '#3FA535'}  # 등급별 테두리
HELP = {'taunt': '상대는 이 몬스터부터 공격해야 해요', 'rush': '나온 턴에 적 몬스터를 바로 공격할 수 있어요', 'charge': '나온 턴에 상대 캐릭터까지 공격할 수 있어요',
        'shield': '처음 받는 피해를 한 번 막아요', 'stealth': '공격하기 전까지 상대가 고를 수 없어요', 'double': '한 턴에 두 번 공격할 수 있어요',
        'drain': '공격으로 준 피해만큼 내 캐릭터가 회복해요', 'revive': '처음 쓰러지면 HP 1로 다시 일어나요'}
WORD = {'등장': '손에서 낼 때 발동해요', '드롭': '쓰러질 때 발동해요', '파티': '같은 종족의 다른 내 몬스터가 있으면 발동해요', '빙결': '다음 공격 기회를 한 번 잃어요'}

def indent(text, n=2):
    return '\n'.join(('\t' * n + l) if l.strip() else '' for l in text.rstrip().split('\n'))

def builder(path, call):
    body = open(path).read()
    return f'''	@HideFromInspector
	property any {call.lower()} = nil

	method table {call}()
		-- 처음 부를 때 한 번 만들어 두고 계속 쓴다
		if self.{call.lower()} == nil then
			self.{call.lower()} = self:Build{call}()
		end
		return self.{call.lower()}
	end

	method table Build{call}()
		-- 원본: game/{os.path.basename(path)}
{indent(body)}
	end
'''

def main():
    ids = {c['name']: c['id'] for c in D['cards']}
    core = '@Logic\nscript CardCore extends Logic\n\n	-- maker/tools/gen.py 가 만든 파일이다. 규칙을 고칠 때는 game/engine.lua 와 game/ai.lua 를 고치고 다시 만든다\n'
    e = builder(G + 'engine.lua', 'Engine').replace('			self.engine = self:BuildEngine()', '			local e = self:BuildEngine()\n			e:Load(_CardData:Cards())\n			self.engine = e')
    open(OUT + 'CardCore.mlua', 'w').write(core + '\n' + e + '\n' + builder(G + 'ai.lua', 'Ai') + '\nend\n')
    rar = {r['id']: {'name': r['name'], 'copies': r['copies'], 'color': COLOR[r['id']]} for r in D['rarity']}
    kw = D['keyword']
    L = ['local D = { rarity = ' + B.lua(rar) + ', keyword = ' + B.lua(kw) + ', cards = {} }', 'local c = D.cards']
    L += ['c[#c + 1] = ' + B.lua({k: v for k, v in c.items() if k not in ('art', 'flavor') and v != []}) for c in D['cards']]
    decks = [{**d, 'info': DECK[d['name']][1], 'face': ids[DECK[d['name']][0]]} for d in D['decks']]
    L += ['D.decks = {'] + ['	' + B.lua(d) + ',' for d in decks] + ['}', 'return D']
    A = ['local a = {}']
    for c in D['cards']:
        if not c.get('art'): continue
        r = c['art']['ruid']; o = {k: r[k] for k in ('stand', 'die1', 'icon') if k in r}
        if 'stand' not in o and 'fly' in r: o['stand'] = r['fly']
        if 'stand' not in o: o['iw'], o['ih'], o['ix'], o['iy'] = S[o['icon']]
        if c['type'] == 'monster':  # 화면 높이 95~165, 폭 180 안으로
            w, h, px, py = S[o['stand']]
            l, b, rt, t = V[o['stand']]; vw, vh = rt - l, t - b   # 또렷한 부분
            k = min(min(165, 85 + vh * .55) / vh, 176 / vw) * (.9 if 'taunt' in c.get('kw', []) else 1); o['w'], o['h'] = round(w * k), round(h * k)
            o['vw'], o['vh'] = round(vw * k), round(vh * k)
            # 메월드는 움직임 그림의 기준점(피벗)을 자리 가운데에 맞춘다. x 는 그림을 가운데로, y 는 바닥을 발판으로 옮기는 값
            o['x'], o['y'] = round(-(l + rt) / 2 * k), round(-b * k)
            motion = c['art'].get('motion') or {}
            for name, clip in [(n, r[q]) for n, q in motion.items() if q in r and n != 'death'] + [(n, r[n]) for n in ('regen',) if n in r] + [(n, r[q]) for n, q in (('front', 'front'), ('die', 'die1')) if q in r]:
                mw, mh = S[clip][:2]
                if mw > 20: o[name] = {'r': clip, 'w': round(mw * k), 'h': round(mh * k), 's': round(max(.5, min(1.6, Z[clip][4] * .1)), 2) if clip in Z else 1}
            o.pop('die1', None)
            if 'front' in o: # 말풍선의 LV. 옆 빈칸
                fw, fh, fx, fy = S[r['front']]; o['lv'] = {'x': round((143 - fx) * k), 'y': round((142 - b - fy) * k)}
        A.append(f"a[{c['id']}] = " + B.lua(o))
    A.append('return a')
    common, skill = FX.table({'x': FX.EXTRA, **{c['id']: c['art']['ruid'] for c in D['cards'] if c.get('art')}}, Z)
    com, card = FX.sounds(SND, {c['id']: (c.get('art') or {}).get('motion') for c in D['cards']})
    N = ['local s = { common = ' + B.lua(com) + ', card = {} }'] + [f's.card[{k}] = ' + B.lua(v) for k, v in card.items()] + ['return s']
    X = ['local x = { common = {}, card = {} }'] + [f'x.common.{k} = ' + B.lua(v) for k, v in common.items()] + [f'x.card[{k}] = ' + B.lua(v) for k, v in skill.items()] + ['return x']
    H = ['local h = {}']
    for c in D['cards']:
        t = [f"{D['keyword'][k]}: {HELP[k]}" for k in c.get('kw', [])] + [f'{k}: {v}' for k, v in WORD.items() if k in c['text']]
        t += [f"{D['keyword'][e['kw']]}: {HELP[e['kw']]}" for e in c['effects'] if e.get('kw') and e['kw'] not in c.get('kw', [])]
        if any(e['op'] == 'haste' for e in c['effects']): t.append('신속: ' + HELP['rush'])
        if c.get('flavor') and c.get('rarity') == 'legendary' or c.get('set') == 'event' and c.get('flavor'): t.append('“' + c['flavor'] + '”')
        if t: H.append(f"h[{c['id']}] = " + json.dumps('\n'.join(dict.fromkeys(t)), ensure_ascii=False))
    H.append('return h')
    def part(name, body, note):
        return f'''	@HideFromInspector
	property any {name.lower()} = nil

	method table {name}()
		-- {note}
		if self.{name.lower()} == nil then
			self.{name.lower()} = self:Build{name}()
		end
		return self.{name.lower()}
	end

	method table Build{name}()
		-- 원본: game/cards.json
{indent(chr(10).join(body))}
	end
'''
    data = '@Logic\nscript CardData extends Logic\n\n	-- maker/tools/gen.py 가 만든 파일이다. 카드를 고칠 때는 game/cards.json 을 고치고 다시 만든다\n\n'
    data += part('Cards', L, '카드, 등급, 덱') + '\n' + part('Art', A, '카드 번호로 찾는 그림 번호(RUID)') + '\n' + part('Fx', X, '이펙트. common 은 일어난 일, card 는 카드 번호로 찾는다. 원본은 maker/tools/fx.py 다') + '\n' + part('Sounds', N, '소리. common 은 일어난 일, card 는 카드 번호로 찾는다') + '\n' + part('Helps', H, '카드 번호로 찾는 용어 설명')
    data += '''
	method string Help(integer id)
		-- 이 카드에 나오는 용어의 뜻
		return self:Helps()[id] or ""
	end

end
'''
    open(OUT + 'CardData.mlua', 'w').write(data)
    for f in ('CardBattle', 'CardBattleUI'):
        open(OUT + f + '.mlua', 'w').write(open(M + 'src/' + f + '.mlua').read())

if __name__ == '__main__':
    B.check(); main()
