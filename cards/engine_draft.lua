-- 테마 덱 시험에 쓴 새 효과. engine.lua 전체가 아니라 덧씌우는 부분만 있다.
-- 쓰는 법: local E, A = dofile("engine.lua"), dofile("ai.lua"); dofile("engine_draft.lua")(E, A)
-- 없는 것: 미스틱 도어(손패로 되돌리기), 샤프 아이즈(이번 턴만 강화), 럭키 세븐(무작위 피해)
-- 뜻: raise 는 토큰을 빼고, 되살린 몬스터는 HP 1 에 부활 키워드가 없고, 되살리면 쓰러진 목록에서 빠진다. 등장 효과는 발동하지 않는다.
--     merge 로 삼킨 몬스터는 쓰러진 것이 아니라서 드롭이 발동하지 않고 쓰러진 목록에도 안 들어간다.
--     kin_* 와 taunt_allies 는 자신을 뺀다. fill 은 전장 7칸까지 채운다. holyheal 은 언데드 몬스터에게 피해 3.
return function(E, A)
local function has(id,t) for _,x in ipairs(E.Cards[id].tribes or {}) do if x==t then return true end end return false end
local FT=E.FixedTargets
function E:FixedTargets(s,seat,src,t)
  local out={}
  if t=="kin_allies" or t=="kin_random" or t=="taunt_allies" then
    for _,m in ipairs(s.seats[seat].board) do
      if m.hp>0 and m.uid~=src.uid and ((t=="taunt_allies" and m.kw.taunt) or (t~="taunt_allies" and self:SharesTribe(m.id,src.id))) then out[#out+1]={seat=seat,id=m.uid} end end
    if t=="kin_random" and #out>0 then out={out[self:Rand(s,#out)]} end
    return out
  elseif t=="all_others" then
    for i=1,2 do for _,m in ipairs(s.seats[i].board) do if m.uid~=src.uid then out[#out+1]={seat=i,id=m.uid} end end end
    return out
  end
  return FT(self,s,seat,src,t)
end
local F=E.Fire
function E:Fire(s,seat,m,when,p,ev)
  if when=="death" and not self.Cards[m.id].token then local g=s.seats[seat]; g.grave=g.grave or {}; g.grave[#g.grave+1]=m.id end
  return F(self,s,seat,m,when,p,ev)
end
local Rn=E.Run
function E:Run(s,seat,src,e,picked,ev)
  if e.op=="raise" then
    local g=s.seats[seat].grave or {}
    for _=1,e.value do
      local c={} ; for i,id in ipairs(g) do if not e.tribe or has(id,e.tribe) then c[#c+1]=i end end
      if #c==0 or #s.seats[seat].board>=7 then return end
      local k=c[self:Rand(s,#c)]; local m=self:Summon(s,seat,table.remove(g,k),ev); m.hp=1; m.kw.revive=nil
    end return
  elseif e.op=="merge" then
    local b,i=s.seats[seat].board,1
    while i<=#b do local m=b[i]
      if m.uid~=src.uid and self:SharesTribe(m.id,src.id) then src.atk=src.atk+m.atk; src.hp=src.hp+m.hp; src.maxHp=src.maxHp+m.hp; table.remove(b,i) else i=i+1 end end
    return
  elseif e.op=="fill" then while #s.seats[seat].board<7 do self:Summon(s,seat,e.card,ev) end return
  elseif e.op=="holyheal" then
    if picked and picked.id~=0 then local m=self:Find(s,picked.seat,picked.id); if m and has(m.id,"언데드") then self:Damage(s,picked,3,ev) return end end
    if picked then self:Heal(s,picked,e.value,ev) end return
  end
  return Rn(self,s,seat,src,e,picked,ev)
end
local MS=A.MonsterScore
function A:MonsterScore(m) local v=MS(self,m) if not m.silenced then for _,e in ipairs(E.Cards[m.id].effects or {}) do if e.on=="death" then v=v+(e.op=="summon" and 2.5*e.value or 1.5) elseif e.on=="turn_end" then v=v+2.5 end end end return v end
end
