-- 幻獣覚醒：バトルのルール（Web版 game.js と同じルール）
-- 画面を持たない純粋なロジック。B.step(kind, sec) が呼ばれたら画面を更新して待つ。
-- （Lua 5.1 でも動く書き方。テストは tests/battle_test.lua）
local M = {}
local D, C -- CardData, Config

function M.init(cardData, config) D = cardData; C = config end

local function card(id) return D.cards[id] end
local function other(w) if w == "me" then return "cpu" end return "me" end
local function copy(t) local o = {} for i, v in ipairs(t) do o[i] = v end return o end
local function indexOf(t, x) for i, v in ipairs(t) do if v == x then return i end end return nil end
local function maxHp(m) return card(m.id).hp end

local function log(B, text) B.log = text; B.logBy = B.view end
local function step(B, sec) if B.step then B.step(B, sec or 0) end end
local function pop(B, m, text, heal) table.insert(B.pops, { uid = m.uid, text = text, heal = heal }) end

local function shuffle(B, a)
	a = copy(a)
	for i = #a, 2, -1 do
		local j = B.rng(i)
		a[i], a[j] = a[j], a[i]
	end
	return a
end

local function expand(cards)
	local out = {}
	local ids = {}
	for id in pairs(cards) do table.insert(ids, id) end
	table.sort(ids)
	for _, id in ipairs(ids) do for _ = 1, cards[id] do table.insert(out, id) end end
	return out
end

local function anyBasic(hand) for _, id in ipairs(hand) do if C.isBasic(D, id) then return true end end return false end

local function mkSide(B, name, cards, types)
	local deck, hand
	repeat
		deck = shuffle(B, expand(cards))
		hand = {}
		for i = 1, 5 do hand[i] = deck[i] end
	until anyBasic(hand)
	for _ = 1, 5 do table.remove(deck, 1) end
	return { name = name, deck = deck, hand = hand, active = nil, bench = {}, points = 0, types = types,
		energy = nil, retreated = false, boost = 0, guard = 0, freeRt = false }
end

local function mkMon(B, id)
	B.uid = B.uid + 1
	return { uid = B.uid, id = id, hp = card(id).hp, en = {}, placed = B.turn }
end

local function randEnergy(B, s)
	local t = (#s.types > 0) and s.types or C.ELEMENTS
	return t[B.rng(#t)]
end

local function draw(s, n)
	for _ = 1, n do
		if #s.deck == 0 then return end
		table.insert(s.hand, table.remove(s.deck, 1))
	end
end

-- 新しいバトル。opts = { myCards, myTypes, diff, rng, step }
function M.new(opts)
	local rng = opts.rng or function(n) if n then return math.random(n) end return math.random() end
	local dd = D.diffs[opts.diff]
	local B = { d = opts.diff, turn = 0, cur = nil, phase = "setup", mode = nil, busy = false, log = "",
		pendingNext = nil, pendingIdx = nil, uid = 0, pops = {}, kos = 0, rng = rng, step = opts.step, result = nil }
	B.me = mkSide(B, "あなた", opts.myCards, opts.myTypes or C.suggestTypes(D, opts.myCards))
	B.cpu = mkSide(B, dd.cpu, dd.deck, C.suggestTypes(D, dd.deck))
	-- CPU の準備：HPが一番高い幻獣をバトル場、2体をベンチ
	local c = B.cpu
	local best, bi
	for i, id in ipairs(c.hand) do
		if C.isBasic(D, id) and (not best or card(id).hp > card(best).hp) then best, bi = id, i end
	end
	c.active = mkMon(B, table.remove(c.hand, bi))
	local k = 1
	while #c.bench < 2 and k <= #c.hand do
		if C.isBasic(D, c.hand[k]) then table.insert(c.bench, mkMon(B, table.remove(c.hand, k))) else k = k + 1 end
	end
	log(B, "手札からバトル場に出す幻獣を選んでね")
	return B
end

-- ---------- 対人戦 ----------
-- 盤面はいつも「me＝見ている人」の向きで計算する。2人目が操作するときは M.mirror で向きを入れかえる
function M.newPvp(o)
	local rng = o.rng or function(n) if n then return math.random(n) end return math.random() end
	local B = { pvp = true, view = "p1", turn = 0, cur = nil, phase = "setup", mode = nil, busy = false, log = "", uid = 0, pops = {},
		kos = 0, kosO = 0, awakens = 0, awakensO = 0, items = 0, itemsO = 0, rng = rng, step = o.step, ready = {} }
	B.me = mkSide(B, o.name1, o.cards1, o.types1 or C.suggestTypes(D, o.cards1))
	B.cpu = mkSide(B, o.name2, o.cards2, o.types2 or C.suggestTypes(D, o.cards2))
	log(B, "手札からバトル場に出す幻獣を選んでね")
	return B
end
local function flipW(w) if w == "me" then return "cpu" elseif w == "cpu" then return "me" end return w end
M.flipW = flipW
M.RFLIP = { win = "lose", lose = "win" }
function M.otherView(v) return (v == "p1") and "p2" or "p1" end
function M.mirror(B)
	B.me, B.cpu = B.cpu, B.me
	B.cur = flipW(B.cur); B.pendingNext = flipW(B.pendingNext); B.first = flipW(B.first)
	if B.result then B.result = M.RFLIP[B.result] or B.result end
	B.kos, B.kosO = B.kosO, B.kos
	B.awakens, B.awakensO = B.awakensO, B.awakens
	B.items, B.itemsO = B.itemsO, B.items
	B.view = M.otherView(B.view)
end
-- 相手の向きで書かれた文を、自分の向きになおす
function M.otherLog(text)
	text = text or ""
	if text == "" then return "" end
	if text:find("^あなたのターン") then return "相手のターン…" end
	if text:find("あなた", 1, true) or text:find("相手", 1, true) then
		text = text:gsub("あなた", "\1"); text = text:gsub("相手", "あなた"); text = text:gsub("\1", "相手")
		return text
	end
	return "相手：" .. text
end

function M.myTurn(B) return B.phase == "play" and B.cur == "me" and not B.busy end
-- 必殺技：覚醒した幻獣の技すべてと、SR・SSRのいちばん強い技（カットイン演出つき）
function M.isSpecial(id, i)
	local c = card(id)
	if not c or not c.atks or not c.atks[i] then return false end
	if c.from then return true end
	if c.r ~= "SR" and c.r ~= "SSR" then return false end
	local best = 1
	for k, a in ipairs(c.atks) do if a.d >= c.atks[best].d then best = k end end
	return best == i and c.atks[i].d > 0
end
-- 交代に使うエネルギーは、どの幻獣も最大1つ（0の幻獣は0のまま）
function M.rtCost(B, w) local s = B[w]; if s.freeRt or not s.active then return 0 end return math.min(C.RT_MAX or 1, card(s.active.id).rt) end

function M.canPay(en, cost)
	local pool = copy(en)
	local anyN = 0
	for _, c in ipairs(cost) do
		if c == "any" then anyN = anyN + 1
		else
			local i = indexOf(pool, c)
			if not i then return false end
			table.remove(pool, i)
		end
	end
	return #pool >= anyN
end

-- 技を使ったら、その技に必要な数だけエネルギーがなくなる（属性の決まったものから先に、残りは何でも）
function M.payEnergy(en, cost)
	local anyN, used = 0, 0
	for _, c in ipairs(cost) do
		if c == "any" then anyN = anyN + 1
		else
			local i = indexOf(en, c)
			if i then table.remove(en, i); used = used + 1 end
		end
	end
	for _ = 1, math.min(anyN, #en) do table.remove(en, 1); used = used + 1 end
	return used
end

function M.canAwakenOn(B, m, id)
	return m ~= nil and id ~= nil and card(id).from == m.id and m.placed < B.turn and B.turn > 2
end
function M.awakenTargets(B, who, id)
	local s, out = B[who], {}
	local all = { s.active }
	for _, m in ipairs(s.bench) do table.insert(all, m) end
	for _, m in ipairs(all) do if M.canAwakenOn(B, m, id) then table.insert(out, m) end end
	return out
end

-- 画面でタップできるか
function M.pickable(B, side, where, m)
	if B.mode == "awaken" then return side == "me" and M.canAwakenOn(B, m, B.me.hand[B.pendingIdx]) end
	if B.mode == "swapOpp" then return side == "cpu" and where == "bench" end
	if side ~= "me" then return false end
	if B.mode == "energy" then return true end
	return (B.mode == "retreat" or B.mode == "replace") and where == "bench"
end

local function finish(B, res)
	if B.phase == "over" then return end
	B.phase = "over"; B.result = res; B.busy = false; B.mode = nil
	step(B, 0)
end

-- ---------- 手札から出す ----------
function M.canPlay(B)
	return (B.phase == "setup" or (M.myTurn(B) and not B.mode)) and (not B.me.active or #B.me.bench < 3)
end
function M.playBasic(B, idx)
	local s = B.me
	local id = s.hand[idx]
	if not id or not C.isBasic(D, id) then return false, "" end
	if not M.canPlay(B) then
		if M.myTurn(B) and #s.bench >= 3 then return false, "ベンチがいっぱいです" end
		return false, ""
	end
	table.remove(s.hand, idx)
	if not s.active then s.active = mkMon(B, id) else table.insert(s.bench, mkMon(B, id)) end
	if B.phase == "setup" then log(B, "ベンチにも3体まで出せます。準備ができたら「準備完了！」")
	else log(B, card(id).name .. "をベンチに出した") end
	return true
end

-- ---------- 進行 ----------
local cpuTurn, doAttack, estDmg

local function startTurn(B, who)
	if B.phase == "over" then return end
	-- 聖なる泉：ターンを終えた人のバトル場の幻獣を回復
	local fc = B.field and card(B.field)
	if fc and fc.fx == "endHeal" and B.turn > 0 then
		local m = B[other(who)].active
		if m and m.hp > 0 and m.hp < maxHp(m) then
			m.hp = math.min(maxHp(m), m.hp + fc.v); pop(B, m, "+" .. fc.v, true)
		end
	end
	B.turn = B.turn + 1; B.cur = who
	local s = B[who]
	s.retreated = false; s.boost = 0; s.guard = 0; s.freeRt = false; B[other(who)].boost = 0
	if B.turn > (C.MAX_TURNS or 40) then return finish(B, "draw") end
	draw(s, 1)
	if B.turn == 1 then s.energy = nil else s.energy = randEnergy(B, s) end
	if who == "me" then
		log(B, "あなたのターン！" .. (s.energy and "\nエネルギーをタップしてつけよう" or ""))
		step(B, 0)
	else
		if B.pvp then
			-- 相手（人）の番：相手の向きのメッセージにして、操作を待つ
			log(B, "あなたのターン！" .. (s.energy and "\nエネルギーをタップしてつけよう" or ""))
			B.logBy = M.otherView(B.view)
			step(B, 0)
			return
		end
		log(B, "相手のターン…")
		step(B, 0.6)
		cpuTurn(B)
	end
end
M.startTurn = startTurn

function M.beginPlay(B)
	if not B.me.active or B.phase ~= "setup" then return false end
	B.phase = "play"
	B.first = (B.rng() < 0.5) and "me" or "cpu"
	log(B, (B.first == "me") and "コイントス：あなたが先攻！" or "コイントス：相手が先攻！")
	step(B, 1.4)
	startTurn(B, B.first)
	return true
end

function M.endTurn(B)
	if not M.myTurn(B) then return end
	B.me.energy = nil; B.mode = nil
	startTurn(B, "cpu")
end

function M.attachEnergy(B, m)
	if not M.myTurn(B) or not B.me.energy then return false end
	table.insert(m.en, B.me.energy); B.me.energy = nil; B.mode = nil
	log(B, card(m.id).name .. "にエネルギーをつけた")
	return true
end

function M.retreatTo(B, idx)
	local s = B.me
	local mon, old = s.bench[idx], s.active
	if not mon or not old or s.retreated then return false end
	local rt = M.rtCost(B, "me")
	if #old.en < rt then return false end
	for _ = 1, rt do table.remove(old.en, 1) end
	s.retreated = true; s.bench[idx] = old; s.active = mon; B.mode = nil
	log(B, card(mon.id).name .. "がバトル場に出た！")
	return true
end

-- 自分のバトル場がたおされた後、ベンチから出す
function M.replaceWith(B, idx)
	local s = B.me
	if B.mode ~= "replace" or not s.bench[idx] then return false end
	s.active = table.remove(s.bench, idx); B.mode = nil
	log(B, card(s.active.id).name .. "がバトル場に出た！")
	B.busy = false
	local n = B.pendingNext; B.pendingNext = nil
	step(B, 0.5)
	startTurn(B, n)
	return true
end

-- ---------- 覚醒 ----------
function M.awaken(B, who, m, idx)
	local s = B[who]
	local nid = table.remove(s.hand, idx)
	local dmg = maxHp(m) - m.hp
	local old = card(m.id).name
	m.id = nid; m.hp = math.max(1, card(nid).hp - dmg); m.placed = B.turn
	if who == "me" then B.awakens = (B.awakens or 0) + 1 end
	log(B, "✨ " .. (who == "me" and "" or "相手の") .. old .. "が" .. card(nid).name .. "に覚醒した！")
	pop(B, m, "覚醒！", true)
	B.flash = card(nid).r
	step(B, 1.0)
end

-- ---------- どうぐ ----------
function M.itemBlock(B, who, id)
	local s, o, c, a = B[who], B[other(who)], card(id), B[who].active
	local fx = c.fx
	if fx == "healAct" then if not a or a.hp >= maxHp(a) then return "HPが減っていません" end
	elseif fx == "healAll" then
		local hurt = a and a.hp < maxHp(a)
		for _, m in ipairs(s.bench) do if m.hp < maxHp(m) then hurt = true end end
		if not hurt then return "HPが減っている幻獣がいません" end
	elseif fx == "freeRt" then
		if s.freeRt then return "もう使っています" end
		if #s.bench == 0 then return "ベンチに幻獣がいません" end
	elseif fx == "draw" then if #s.deck == 0 then return "山札がありません" end
	elseif fx == "energy" then if not a then return "バトル場に幻獣がいません" end
	elseif fx == "guard" then if s.guard > 0 then return "もう使っています" end
	elseif fx == "swap" then if #o.bench == 0 then return "相手のベンチに幻獣がいません" end
	elseif fx == "boost" then if s.boost > 0 then return "もう使っています" end
	elseif fx == "benchDmg" then
		local hit = false
		for _, m in ipairs(o.bench) do if m.hp > 10 then hit = true end end
		if not hit then return "相手のベンチにダメージを受けられる幻獣がいません" end
	elseif fx == "search" then
		local found = false
		for _, x in ipairs(s.deck) do if C.isBasic(D, x) then found = true end end
		if not found then return "山札に覚醒前の幻獣がいません" end
	elseif fx == "moveEn" then
		if not a then return "バトル場に幻獣がいません" end
		local found = false
		for _, m in ipairs(s.bench) do if #m.en > 0 then found = true end end
		if not found then return "ベンチの幻獣にエネルギーがついていません" end
	end
	return nil
end

local function applyItem(B, who, idx)
	local s = B[who]
	local id = table.remove(s.hand, idx)
	local c, a = card(id), s.active
	if who == "me" then B.items = (B.items or 0) + 1 end
	if c.fx == "healAct" then a.hp = math.min(maxHp(a), a.hp + c.v); pop(B, a, "+" .. c.v, true)
	elseif c.fx == "healAll" then
		local all = { a }
		for _, m in ipairs(s.bench) do table.insert(all, m) end
		for _, m in ipairs(all) do m.hp = math.min(maxHp(m), m.hp + c.v); pop(B, m, "+" .. c.v, true) end
	elseif c.fx == "freeRt" then s.freeRt = true
	elseif c.fx == "draw" then draw(s, c.v)
	elseif c.fx == "energy" then for _ = 1, c.v do table.insert(a.en, randEnergy(B, s)) end
	elseif c.fx == "guard" then s.guard = c.v
	elseif c.fx == "boost" then s.boost = c.v
	elseif c.fx == "benchDmg" then
		for _, m in ipairs(B[other(who)].bench) do
			if m.hp > 10 then
				local d = math.min(c.v, m.hp - 10)
				m.hp = m.hp - d; pop(B, m, "-" .. d)
			end
		end
	elseif c.fx == "search" then
		for k, x in ipairs(s.deck) do
			if C.isBasic(D, x) then table.insert(s.hand, table.remove(s.deck, k)); break end
		end
	elseif c.fx == "moveEn" then
		local from
		for _, m in ipairs(s.bench) do if #m.en > 0 and (not from or #m.en > #from.en) then from = m end end
		if from and a then table.insert(a.en, table.remove(from.en)) end
	end
	log(B, (who == "me" and "" or "相手は") .. c.name .. "を使った！\n" .. (c.itemText or ""))
	step(B, 0.9)
end

-- 自分がどうぐを使う。swap は相手ベンチを選ぶモードになる
function M.useItem(B, idx)
	local id = B.me.hand[idx]
	if not id or not card(id).item or not M.myTurn(B) or B.mode then return false, "" end
	local why = M.itemBlock(B, "me", id)
	if why then return false, card(id).name .. "：" .. why end
	if card(id).fx == "swap" then
		B.mode = "swapOpp"; B.pendingIdx = idx
		log(B, "交代の巻物：相手のベンチから、バトル場に出す幻獣を選んでね")
		return true
	end
	applyItem(B, "me", idx)
	return true
end

function M.swapOpp(B, benchIdx)
	local o = B.cpu
	local mon = o.bench[benchIdx]
	if B.mode ~= "swapOpp" or not mon then return false end
	o.bench[benchIdx] = o.active; o.active = mon; B.mode = nil
	table.remove(B.me.hand, B.pendingIdx); B.pendingIdx = nil
	B.items = (B.items or 0) + 1
	log(B, "交代の巻物！相手の" .. card(mon.id).name .. "がバトル場に出てきた")
	return true
end

-- ---------- 場所カード ----------
-- 場に出せるなら nil、だめなら理由
function M.fieldBlock(B, id)
	if B.field == id then return "もう同じ場所です" end
	return nil
end

local function placeField(B, who, idx)
	local id = table.remove(B[who].hand, idx)
	B.field = id
	log(B, (who == "me" and "" or "相手は") .. "場所カード「" .. card(id).name .. "」を出した！\n" .. (card(id).itemText or ""))
	step(B, 0.9)
end

function M.playField(B, idx)
	local id = B.me.hand[idx]
	if not id or not card(id).field or not M.myTurn(B) or B.mode then return false, "" end
	local why = M.fieldBlock(B, id)
	if why then return false, card(id).name .. "：" .. why end
	placeField(B, "me", idx)
	return true
end

-- いまの場所カードで、この幻獣の技がどれだけ強くなるか
function M.fieldBoost(B, id)
	local f = B.field and card(B.field)
	if f and f.fx == "elBoost" and card(id).el == f.el then return f.v end
	return 0
end

-- ---------- 攻撃 ----------
local function cpuReplace(B)
	local c = B.cpu
	if #c.bench == 0 then return end
	local bi, bs = 1, -1
	for i, m in ipairs(c.bench) do
		local sc = #m.en * 30 + m.hp
		if sc > bs then bi, bs = i, sc end
	end
	c.active = table.remove(c.bench, bi)
	log(B, B.log .. "\n相手は" .. card(c.active.id).name .. "をバトル場に出した")
end

doAttack = function(B, who, i)
	local s, o = B[who], B[other(who)]
	local atk, def = s.active, o.active
	local a = card(atk.id).atks[i]
	B.busy = true; B.mode = nil
	local who_s = (who == "me") and "" or "相手の"
	log(B, who_s .. card(atk.id).name .. "の「" .. a.n .. "」！")
	-- 覚醒した幻獣の技は、カットイン演出を見せる
	if M.isSpecial(atk.id, i) then
		B.cutin = { id = atk.id, n = a.n, who = who }
		step(B, 1.6)
		B.cutin = nil
	end
	B.attacker = atk.uid
	step(B, 0.45)
	B.attacker = nil
	local dmg = a.d
	local notes = {}
	if C.ATTACK_USES_EN ~= false then
		local used = M.payEnergy(atk.en, a.cost)
		if used > 0 then table.insert(notes, "エネルギー-" .. used) end
	end
	if a.fx == "coin" then
		local head = B.rng() < 0.5
		table.insert(notes, head and "コイン：オモテ！" or "コイン：ウラ")
		if head then dmg = dmg + a.v end
	end
	if dmg > 0 and C.weakOf(card(def.id).el) == card(atk.id).el then dmg = dmg + 20; table.insert(notes, "弱点！+20") end
	local fb = M.fieldBoost(B, atk.id)
	if dmg > 0 and fb > 0 then dmg = dmg + fb; table.insert(notes, card(B.field).name .. "+" .. fb) end
	if dmg > 0 and s.boost > 0 then dmg = dmg + s.boost; table.insert(notes, "覚醒+" .. s.boost) end
	if dmg > 0 and o.guard > 0 then dmg = math.max(0, dmg - o.guard); table.insert(notes, "守り-" .. o.guard) end
	if dmg > 0 then def.hp = math.max(0, def.hp - dmg); pop(B, def, "-" .. dmg) end
	local sv = math.max(0, (a.v or 0) - o.guard)
	if a.fx == "snipe" and sv > 0 then
		for _, m in ipairs(o.bench) do m.hp = math.max(0, m.hp - sv); pop(B, m, "-" .. sv) end
	end
	if a.fx == "heal" then atk.hp = math.min(maxHp(atk), atk.hp + a.v); pop(B, atk, "+" .. a.v, true) end
	if a.fx == "healAll" then
		local all = { s.active }
		for _, m in ipairs(s.bench) do table.insert(all, m) end
		for _, m in ipairs(all) do m.hp = math.min(maxHp(m), m.hp + a.v); pop(B, m, "+" .. a.v, true) end
	end
	if a.fx == "draw" then draw(s, a.v) end
	if a.fx == "discard" then for _ = 1, math.min(a.v, #atk.en) do table.remove(atk.en, 1) end end
	log(B, who_s .. card(atk.id).name .. "の「" .. a.n .. "」！ " .. (dmg > 0 and (dmg .. "ダメージ ") or "") .. table.concat(notes, " "))
	step(B, 1.0)
	-- きぜつ判定
	local kos = {}
	if def.hp <= 0 then table.insert(kos, def) end
	for _, m in ipairs(o.bench) do if m.hp <= 0 then table.insert(kos, m) end end
	if #kos > 0 then
		B.koUids = {}
		for _, m in ipairs(kos) do B.koUids[m.uid] = true end
		step(B, 0.65)
		B.koUids = nil
	end
	local gained, names = 0, {}
	for _, m in ipairs(kos) do
		gained = gained + 1 -- どの幻獣も1体で1ポイント（SSR・覚醒も同じ）
		table.insert(names, card(m.id).name)
		if who == "me" then B.kos = B.kos + 1 end
		if o.active == m then o.active = nil else table.remove(o.bench, indexOf(o.bench, m)) end
	end
	s.points = s.points + gained
	if #kos > 0 then log(B, table.concat(names, "・") .. "をたおした！ " .. (who == "me" and "あなた" or "相手") .. "に+" .. gained .. "ポイント") end
	if s.points >= 3 or (not o.active and #o.bench == 0) then
		step(B, 0.6)
		return finish(B, (who == "me") and "win" or "lose")
	end
	if not o.active then
		if who == "me" and B.pvp then
			B.mode = "replace"; B.pendingNext = "cpu"; B.busy = false; B.cur = "cpu"
			log(B, B.log .. "\n相手がバトル場に出す幻獣を選んでいます")
			step(B, 0)
			return
		elseif who == "me" then cpuReplace(B); step(B, 0.8)
		else
			B.mode = "replace"; B.pendingNext = "me"; B.busy = false; B.cur = "me"
			log(B, B.log .. "\nベンチからバトル場に出す幻獣を選んでね")
			step(B, 0)
			return
		end
	end
	B.busy = false
	step(B, 0.4)
	if who == "me" then B.me.energy = nil; startTurn(B, "cpu") else startTurn(B, "me") end
end

function M.attack(B, i)
	local a = B.me.active
	if not M.myTurn(B) or not a or B.mode then return false end
	local atk = card(a.id).atks[i]
	if not atk or not M.canPay(a.en, atk.cost) then return false end
	doAttack(B, "me", i)
	return true
end

function M.surrender(B) finish(B, "lose"); B.surrendered = true end

-- ---------- CPU ----------
local function cpuItems(B, phase)
	local c, me = B.cpu, B.me
	for _ = 1, 6 do
		local idx
		for k, id in ipairs(c.hand) do
			local x = card(id)
			if x.item and not M.itemBlock(B, "cpu", id) then
				local a = c.active
				local ok = false
				if phase == "pre" then
					if x.fx == "healAct" then ok = a.hp <= maxHp(a) - x.v
					elseif x.fx == "healAll" then
						local t = maxHp(a) - a.hp
						for _, m in ipairs(c.bench) do t = t + maxHp(m) - m.hp end
						ok = t >= 40
					elseif x.fx == "draw" then ok = #c.hand <= 4
					elseif x.fx == "energy" then local atks = card(a.id).atks; ok = not M.canPay(a.en, atks[#atks].cost)
					elseif x.fx == "guard" then ok = B.d ~= "easy"
					elseif x.fx == "freeRt" then ok = a.hp <= 30 and #c.bench > 0 and B.d ~= "easy"
					elseif x.fx == "benchDmg" then ok = #me.bench > 0
					elseif x.fx == "search" then ok = #c.bench < 3
					elseif x.fx == "moveEn" then local atks = card(a.id).atks; ok = not M.canPay(a.en, atks[#atks].cost)
					end
				else
					if x.fx == "boost" then ok = true
					elseif x.fx == "swap" then
						for _, m in ipairs(me.bench) do if m.hp <= 60 and me.active.hp > 60 then ok = true end end
					end
				end
				if ok then idx = k; break end
			end
		end
		if not idx then return end
		if card(c.hand[idx]).fx == "swap" then
			table.remove(c.hand, idx)
			local ti = 1
			for i, m in ipairs(me.bench) do if m.hp < me.bench[ti].hp then ti = i end end
			local tgt = me.bench[ti]
			me.bench[ti] = me.active; me.active = tgt
			log(B, "相手は交代の巻物を使った！ あなたの" .. card(tgt.id).name .. "がバトル場に引きずり出された")
			step(B, 0.9)
		else
			applyItem(B, "cpu", idx)
		end
	end
end

cpuTurn = function(B)
	local c, me = B.cpu, B.me
	B.busy = true
	-- レアなカードから使う
	table.sort(c.hand, function(a, b)
		local ra, rb = C.RORDER[card(a).r], C.RORDER[card(b).r]
		if ra ~= rb then return ra > rb end
		return a < b
	end)
	local k = 1
	while #c.bench < 3 and k <= #c.hand do
		if C.isBasic(D, c.hand[k]) then
			table.insert(c.bench, mkMon(B, table.remove(c.hand, k)))
			log(B, "相手はベンチに幻獣を出した"); step(B, 0.45)
		else k = k + 1 end
	end
	k = 1
	while k <= #c.hand do
		local id = c.hand[k]
		local t = card(id).from and M.awakenTargets(B, "cpu", id)[1]
		if t then M.awaken(B, "cpu", t, k); k = 1 else k = k + 1 end
	end
	cpuItems(B, "pre")
	-- 場所カード：自分に得なら出す
	for k, id in ipairs(c.hand) do
		local f = card(id)
		if f.field and not M.fieldBlock(B, id) then
			local mine = (f.fx == "endHeal")
			if f.fx == "elBoost" then
				if card(c.active.id).el == f.el then mine = true end
				if me.active and card(me.active.id).el == f.el then mine = false end
			end
			if mine then placeField(B, "cpu", k); break end
		end
	end
	-- にげる：HPが少なく、ベンチにもっと元気なのがいるとき（初級はしない）
	local act = c.active
	local rt = M.rtCost(B, "cpu")
	if B.d ~= "easy" and act.hp <= 30 and #c.bench > 0 and #act.en >= rt then
		local bi = 1
		for i, m in ipairs(c.bench) do if m.hp > c.bench[bi].hp then bi = i end end
		local best = c.bench[bi]
		if best.hp > act.hp * 2 then
			for _ = 1, rt do table.remove(act.en, 1) end
			c.bench[bi] = act; c.active = best; act = best
			log(B, "相手は" .. card(best.id).name .. "に交代した"); step(B, 0.7)
		end
	end
	-- エネルギー：大技がまだ打てないならバトル場、打てるならベンチ
	-- （むずかしさで「うっかり」が入る：初級はよく、中級はときどき、ちがう幻獣につけてしまう）
	if c.energy then
		local atks = card(act.id).atks
		local target = act
		if M.canPay(act.en, atks[#atks].cost) and #c.bench > 0 then
			local list = copy(c.bench)
			table.sort(list, function(x, y)
				if #x.en ~= #y.en then return #x.en > #y.en end
				return card(x.id).hp > card(y.id).hp
			end)
			target = list[1]
		end
		if #c.bench > 0 and B.rng() < (C.CPU_MISS[B.d] or 0) then target = c.bench[math.floor(B.rng() * #c.bench) + 1] end
		table.insert(target.en, c.energy); c.energy = nil
		log(B, "相手は" .. card(target.id).name .. "にエネルギーをつけた"); step(B, 0.7)
		-- 中級・上級・伝説級：ときどき、もう1つ（大技がまだ打てない幻獣に）
		if B.rng() < (C.CPU_EXTRA_EN[B.d] or 0) then
			local t2 = act
			if M.canPay(act.en, atks[#atks].cost) then
				t2 = nil
				for _, m in ipairs(c.bench) do local a2 = card(m.id).atks; if not M.canPay(m.en, a2[#a2].cost) then t2 = m; break end end
			end
			if t2 then
				table.insert(t2.en, randEnergy(B, c))
				log(B, ((B.d == "legend") and "伝説の力！" or "本気の力！") .. " 相手は" .. card(t2.id).name .. "にもう1つエネルギーをつけた"); step(B, 0.7)
			end
		end
	end
	if B.phase == "over" then return end
	act = c.active
	local usable = {}
	for i, x in ipairs(card(act.id).atks) do if M.canPay(act.en, x.cost) then table.insert(usable, { x = x, i = i }) end end
	if #usable > 0 then
		cpuItems(B, "atk")
		local lowHp = act.hp <= maxHp(act) * 0.4
		local function score(o)
			local x = o.x
			local s = x.d
			if x.fx == "coin" then s = s + x.v / 2 end
			if (x.fx == "heal" or x.fx == "healAll") and lowHp then s = s + x.v end
			if x.fx == "snipe" then s = s + x.v * #me.bench end
			return s
		end
		table.sort(usable, function(p, q) return score(p) > score(q) end)
		local pick = usable[1]
		if B.rng() < (C.CPU_MISS[B.d] or 0) then pick = usable[#usable] end -- うっかり弱い技
		if not (B.d == "easy" or B.pvp) and M.holdForBig(B, "cpu", act, estDmg(B, "cpu", act, pick.x, me.active)) then
			B.busy = false
			log(B, "相手はエネルギーをためている…"); step(B, 0.6)
			return startTurn(B, "me")
		end
		return doAttack(B, "cpu", pick.i)
	end
	B.busy = false
	log(B, "相手はターンを終えた"); step(B, 0.6)
	startTurn(B, "me")
end

-- ---------- オートバトル（自分の側を自動で動かす） ----------
-- いまの盤面（サーバーの盤面でも、画面に届いた盤面でもOK）から、次にすることを1つ返す
-- 返すのはサーバーの操作名と引数： "play", i / "awaken", i, uid / "item", i / "swap", i, benchIdx / "field", i
-- "energy", uid / "retreat", benchIdx / "replace", benchIdx / "attack", i / "end" / "ready"
local function bestCost(m) local a = card(m.id).atks; return a[#a] and a[#a].cost end
-- この技で相手のバトル場に何ダメージ入るか（コインはオモテ半分で見る）
estDmg = function(B, who, m, a, def, boost)
	local d = a.d
	if a.fx == "coin" then d = d + (a.v or 0) / 2 end
	if d <= 0 or not def then return d end
	if C.weakOf(card(def.id).el) == card(m.id).el then d = d + 20 end
	d = d + M.fieldBoost(B, m.id) + (boost or B[who].boost or 0)
	return math.max(0, d - (B[other(who)].guard or 0))
end
-- 技でエネルギーを使うので、弱い技でエネルギーを使うより、次の番の強い技のためにためた方がいいか
-- （倒せるとき・次の番にやられそうなときは、ためずに今うつ）
function M.holdForBig(B, who, act, nowDmg)
	if C.ATTACK_USES_EN == false then return false end
	local def = B[other(who)].active
	if not act or not def or nowDmg >= def.hp then return false end
	local en = copy(act.en); table.insert(en, "any")
	local big = 0
	for _, a in ipairs(card(act.id).atks) do
		if not M.canPay(act.en, a.cost) and M.canPay(en, a.cost) then big = math.max(big, estDmg(B, who, act, a, def)) end
	end
	if big <= 0 or nowDmg >= big * 0.6 then return false end
	local oen = copy(def.en); table.insert(oen, "any")
	for _, a in ipairs(card(def.id).atks) do
		if M.canPay(oen, a.cost) then
			local d = a.d + ((a.fx == "coin") and (a.v or 0) or 0)
			if d > 0 and C.weakOf(card(act.id).el) == card(def.id).el then d = d + 20 end
			if d >= act.hp then return false end
		end
	end
	return true
end
-- 相手のバトル場の幻獣が、次の番にこちらへ与えられる一番大きいダメージ（エネルギー+1つまで見る）
local function threat(B, mine)
	local o = B.cpu.active
	if not o or not mine then return 0 end
	local en = copy(o.en); table.insert(en, "any")
	local best = 0
	for _, a in ipairs(card(o.id).atks) do
		if M.canPay(en, a.cost) or M.canPay(o.en, a.cost) then
			local d = a.d + ((a.fx == "coin") and (a.v or 0) or 0)
			if d > 0 and C.weakOf(card(mine.id).el) == card(o.id).el then d = d + 20 end
			best = math.max(best, d)
		end
	end
	return best
end
-- ベンチから出すなら、どれがいいか（弱点を突ける・HPが多い・エネルギーが多い）
local function pickBench(B, list)
	local def = B.cpu.active
	local bi, bs
	for i, m in ipairs(list) do
		local sc = m.hp + #m.en * 25
		if def and C.weakOf(card(def.id).el) == card(m.id).el then sc = sc + 60 end
		if def and C.weakOf(card(m.id).el) == card(def.id).el then sc = sc - 40 end
		if not bs or sc > bs then bi, bs = i, sc end
	end
	return bi
end
function M.autoPick(B)
	local me, op = B.me, B.cpu
	local function bestBasic()
		local bi, bh
		for i, id in ipairs(me.hand) do if C.isBasic(D, id) and (not bh or card(id).hp > bh) then bi, bh = i, card(id).hp end end
		return bi
	end
	if B.phase == "over" then return nil end
	if B.mode == "replace" and B.cur == "me" then return "replace", pickBench(B, me.bench) or 1 end
	if B.phase == "setup" then
		if B.readyMe then return nil end
		local bi = bestBasic()
		if bi and M.canPlay(B) and (not me.active or #me.bench < 3) then return "play", bi end
		if me.active then return "ready" end
		return nil
	end
	if not M.myTurn(B) or B.mode then return nil end
	local act = me.active
	-- 1. ベンチに出す・覚醒
	local bi = bestBasic()
	if bi and M.canPlay(B) and #me.bench < 3 then return "play", bi end
	for i, id in ipairs(me.hand) do
		if card(id).from then
			local list = M.awakenTargets(B, "me", id)
			local t = list[1]
			for _, m in ipairs(list) do if m == act then t = m end end -- バトル場を先に
			if t then return "awaken", i, t.uid end
		end
	end
	if not act then return "end" end
	local mx = maxHp(act)
	local function canBest(m) local c = bestCost(m); return c and M.canPay(m.en, c) end
	-- 2. 場所カード
	for i, id in ipairs(me.hand) do
		local f = card(id)
		if f.field and not M.fieldBlock(B, id) then
			local good = (f.fx == "endHeal" and act.hp < mx)
			if f.fx == "elBoost" then good = card(act.id).el == f.el and not (op.active and card(op.active.id).el == f.el) end
			if good and B.field ~= id then return "field", i end
		end
	end
	-- 3. どうぐ（攻撃の前に使うもの）
	for i, id in ipairs(me.hand) do
		local x = card(id)
		if x.item and not M.itemBlock(B, "me", id) then
			local fx, ok = x.fx, false
			if fx == "healAct" then ok = act.hp <= mx - math.min(x.v, 30)
			elseif fx == "healAll" then
				local t = mx - act.hp
				for _, m in ipairs(me.bench) do t = t + maxHp(m) - m.hp end
				ok = t >= 40
			elseif fx == "draw" then ok = #me.hand <= 5
			elseif fx == "search" then ok = #me.bench < 3
			elseif fx == "energy" or fx == "moveEn" then ok = not canBest(act)
			elseif fx == "benchDmg" then ok = #op.bench > 0
			elseif fx == "guard" then ok = threat(B, act) > 0
			elseif fx == "swap" then
				-- 相手のベンチに、いまの技で倒せる幻獣がいれば引きずり出す
				local can = 0
				for _, a in ipairs(card(act.id).atks) do if M.canPay(act.en, a.cost) then can = math.max(can, a.d + M.fieldBoost(B, act.id)) end end
				local cur = op.active and op.active.hp or 999
				for k, m in ipairs(op.bench) do
					if can >= m.hp and can < cur then return "swap", i, k end
				end
			end
			if ok then return "item", i end
		end
	end
	-- 4. 交代：このままだと次の番に倒されそうで、いま相手を倒せないとき
	local myBest = 0
	for _, a in ipairs(card(act.id).atks) do if M.canPay(act.en, a.cost) then myBest = math.max(myBest, estDmg(B, "me", act, a, op.active)) end end
	local koNow = op.active and myBest >= op.active.hp
	if not me.retreated and #me.bench > 0 and not koNow and threat(B, act) >= act.hp and #act.en >= M.rtCost(B, "me") then
		local list = {}
		-- 交代先は、すぐ技が打てて（エネルギー+1で打てる）、HPがじゅうぶんある幻獣だけ
		for _, m in ipairs(me.bench) do
			local en = copy(m.en); if me.energy then table.insert(en, me.energy) end
			local ready = false
			for _, a in ipairs(card(m.id).atks) do if a.d > 0 and M.canPay(en, a.cost) then ready = true end end
			if ready and m.hp > threat(B, m) and m.hp >= act.hp + 30 then table.insert(list, m) end
		end
		if #list > 0 then
			-- 交代の羽があれば先に使う
			for i, id in ipairs(me.hand) do if card(id).fx == "freeRt" and not M.itemBlock(B, "me", id) and M.rtCost(B, "me") > 0 then return "item", i end end
			local k = pickBench(B, list)
			return "retreat", indexOf(me.bench, list[k])
		end
	end
	-- 5. エネルギー：大技が打てないならバトル場、打てるなら大技に一番近いベンチ
	if me.energy then
		local target = act
		if canBest(act) and #me.bench > 0 then
			target = nil
			for _, m in ipairs(me.bench) do
				local en = copy(m.en); table.insert(en, me.energy)
				if not canBest(m) and (not target or #m.en > #target.en) then target = m end
			end
			target = target or act
		end
		return "energy", target.uid
	end
	-- 6. 攻撃：倒せる技があれば、それ（同じなら回復などのおまけつき）。なければ一番強い技
	local def = op.active
	local pick, ps
	for i, a in ipairs(card(act.id).atks) do
		if M.canPay(act.en, a.cost) then
			local d = estDmg(B, "me", act, a, def)
			local sc = d
			if def and d >= def.hp then sc = 1000 - #a.cost * 10 + d * 0.01 end
			if (a.fx == "heal" or a.fx == "healAll") and act.hp < mx then sc = sc + (a.v or 0) * 0.5 end
			if a.fx == "snipe" then sc = sc + (a.v or 0) * #op.bench end
			if a.fx == "discard" then sc = sc - 15 end
			if not ps or sc > ps then pick, ps = i, sc end
		end
	end
	if pick and M.holdForBig(B, "me", act, estDmg(B, "me", act, card(act.id).atks[pick], def)) then return "end" end
	if pick then
		-- ダメージアップのどうぐは、攻撃の直前に
		for i, id in ipairs(me.hand) do
			if card(id).fx == "boost" and not M.itemBlock(B, "me", id) and card(act.id).atks[pick].d > 0 then return "item", i end
		end
		return "attack", pick
	end
	return "end"
end

return M
