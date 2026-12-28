"""cards.json 을 읽어 cards.lua(규칙과 글)와 card_art.lua(그림 번호)를 만든다. 카드는 cards.json 만 고친다."""
import json, os
G = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + '/'
D = json.load(open(G + 'cards.json'))
OPS = set('draw mp summon fill merge raise devour spit split storm meso shadow dice infinity undying recycle burn rewind bless gift nap park recruit rps chain train cube star evolve shatter hp_one poison control steal slow again rage infect transform mix damage heal holyheal buff tempbuff keyword haste freeze silence destroy bounce'.split())
PICK = set('any ally_monster enemy_monster any_monster enemy_any'.split())
FIXED = set('self my_hero enemy_hero all_enemies all_allies other_allies random_enemy random_ally random_enemy_any kin_allies kin_random taunt_allies all_others'.split())
NO_TARGET = set('draw mp summon fill merge raise devour spit split steal slow again storm meso shadow dice infinity undying recycle burn rewind bless gift nap park recruit rps'.split())

def check():
    ids = {c['id']: c for c in D['cards']}
    assert len(ids) == len(D['cards']), '번호가 겹침'
    assert len({c['name'] for c in D['cards']}) == len(ids), '이름이 겹침'
    rar = {r['id']: r['copies'] for r in D['rarity']}
    for c in D['cards']:
        n = c['name']
        assert c['rarity'] in rar and c['cost'] >= 0, n
        assert set(c.get('kw', [])) <= set(D['keyword']), n
        for e in c['effects']:
            assert e['op'] in OPS, (n, e)
            assert e['on'] in (('use',) if c['type'] == 'skill' else ('enter', 'death', 'turn_start', 'turn_end', 'attack', 'hurt', 'kin_death', 'skill', 'kin_shield', 'kill', 'guard_death')), (n, e)
            assert (e['op'] in NO_TARGET) != (e.get('target') in PICK | FIXED), (n, e)
            assert e.get('target') not in PICK or e['on'] in ('use', 'enter'), (n, e)
            assert e['op'] not in ('summon', 'fill') or ids[e['card']]['type'] == 'monster', (n, e)
            assert e.get('per') in (None, 'kin', 'allies', 'enemies', 'hand', 'grave'), (n, e)
            assert e.get('kw') is None or e['kw'] in D['keyword'], (n, e)
    for d in D['decks']:
        assert len(d['cards']) == 30, d['name']
        for i in set(d['cards']):
            assert not ids[i].get('token') and d['cards'].count(i) <= rar[ids[i]['rarity']], (d['name'], ids[i]['name'])

def lua(v):
    if isinstance(v, bool): return 'true' if v else 'false'
    if isinstance(v, (int, float)): return str(v)
    if isinstance(v, str): return json.dumps(v, ensure_ascii=False)
    if isinstance(v, list): return '{ ' + ', '.join(map(lua, v)) + ' }' if v else '{}'
    return '{ ' + ', '.join((k if k.isidentifier() else f'["{k}"]') + '=' + lua(x) for k, x in v.items()) + ' }'

if __name__ == '__main__':
    check()
    head = '-- tools/build_cards.py 가 cards.json 으로 만든 파일이다. 직접 고치지 말고 cards.json 을 고친다.\nreturn {\n'
    L = [head + '  rarity = ' + lua({r['id']: {'name': r['name'], 'copies': r['copies']} for r in D['rarity']}) + ',', '  keyword = ' + lua(D['keyword']) + ',', '  cards = {']
    L += ['    ' + lua({k: v for k, v in c.items() if k != 'art' and v != []}) + ',' for c in D['cards']]
    L += ['  },', '  decks = {'] + ['    ' + lua(d) + ',' for d in D['decks']] + ['  },', '}', '']
    open(G + 'cards.lua', 'w').write('\n'.join(L))
    A = [head] + [f'  [{c["id"]}] = ' + lua(c['art']['ruid']) + f',  -- {c["name"]}' for c in D['cards'] if c.get('art')] + ['}', '']
    open(G + 'card_art.lua', 'w').write('\n'.join(A))
    print(len(D['cards']), '장 확인')
