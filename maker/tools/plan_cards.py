"""계획서의 카드 목록을 game/cards.json 에 맞춘다: python3 tools/plan_cards.py"""
import json, os, re, html
R = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))) + '/'
D = json.load(open(R + 'game/cards.json')); P = R + 'plan/index.html'
rar = {r['id']: r['name'] for r in D['rarity']}; order = [r['id'] for r in D['rarity']]
C = [c for c in D['cards'] if not c.get('token')]  # 토큰은 뺀다
def row(c):
    st = f"공격력 {c['atk']}, HP {c['hp']}" if c['type'] == 'monster' else (c.get('job') or '공용')
    return f"<tr><td>{html.escape(c['name'])}</td><td>{rar[c['rarity']]}</td><td>{c['cost']}</td><td>{st}</td><td>{html.escape(c['text']) or '능력 없음'}</td></tr>"
def group(name, cs):
    cs = sorted(cs, key=lambda c: (c['cost'], order.index(c['rarity'])))
    return f'<details><summary>{name} {len(cs)}종</summary><div class="scroll" tabindex="0" role="region" aria-label="{name} 카드 목록"><table class="cl"><thead><tr><th>이름</th><th>등급</th><th>MP</th><th>능력치</th><th>효과</th></tr></thead><tbody>{"".join(map(row, cs))}</tbody></table></div></details>'
G = [(t, [c for c in C if t in (c.get('tribes') or [])]) for t in ('버섯', '슬라임', '언데드', '골렘')]
G += [('종족 없는 몬스터', [c for c in C if c['type'] == 'monster' and not c.get('tribes')]), ('스킬', [c for c in C if c['type'] == 'skill'])]
s = open(P).read()
s = re.sub(r'<div id="list">.*?<!--/list-->', lambda m: '<div id="list">' + ''.join(group(*g) for g in G) + '</div><!--/list-->', s, flags=re.S)
open(P, 'w').write(s)
