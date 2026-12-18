-- lua5.1 roblox/tests/battle_test.lua  （roblox フォルダの親で実行）
local root = "roblox/src/shared/"
local D = dofile(root .. "CardData.lua")
local C = dofile(root .. "Config.lua")
local Bt = dofile(root .. "Battle.lua")
Bt.init(D, C)

local function check(cond, msg) if not cond then error(msg, 2) end end

-- 盤面がおかしくないか
local function sane(B)
	for _, w in ipairs({ "me", "cpu" }) do
		local s = B[w]
		check(#s.bench <= 3, "bench>3")
		local all = { s.active }
		for _, m in ipairs(s.bench) do table.insert(all, m) end
		for _, m in ipairs(all) do
			check(m.hp >= 0 and m.hp <= D.cards[m.id].hp, "hp out of range " .. m.id)
			check(not D.cards[m.id].item, "item on field")
		end
		check(#s.hand + #s.deck <= 20, "too many cards")
	end
end

math.randomseed(12345)
local results, totals = {}, { turns = 0, awakens = 0, items = 0, swaps = 0 }
local GAMES = tonumber(arg and arg[1]) or 300
for g = 1, GAMES do
	local diffs = { "easy", "mid", "hard", "legend" }
	local rentals = { "blaze", "storm", "night" }
	local rk = rentals[(g % 3) + 1]
	local B = Bt.new({ myCards = D.rental[rk].cards, myTypes = D.rental[rk].types, diff = diffs[(g % 4) + 1], step = sane })
	-- 準備：基本の幻獣を出せるだけ出す
	local i = 1
	while i <= #B.me.hand do
		if C.isBasic(D, B.me.hand[i]) and #B.me.bench < 3 then Bt.playBasic(B, i) else i = i + 1 end
	end
	check(Bt.beginPlay(B), "begin")
	local guard = 0
	while B.phase ~= "over" do
		guard = guard + 1
		check(guard < 5000, "stuck turn=" .. B.turn .. " mode=" .. tostring(B.mode) .. " cur=" .. tostring(B.cur) .. " busy=" .. tostring(B.busy))
		if B.mode == "replace" then
			check(Bt.replaceWith(B, math.random(#B.me.bench)), "replace")
		else
			check(Bt.myTurn(B), "not my turn: cur=" .. tostring(B.cur) .. " busy=" .. tostring(B.busy) .. " mode=" .. tostring(B.mode))
			local me = B.me
			local did = false
			-- 覚醒
			for k, id in ipairs(me.hand) do
				if D.cards[id].from then
					local t = Bt.awakenTargets(B, "me", id)[1]
					if t then Bt.awaken(B, "me", t, k); totals.awakens = totals.awakens + 1; did = true; break end
				end
			end
			-- どうぐ
			if not did then
				for k, id in ipairs(me.hand) do
					if D.cards[id].item and not Bt.itemBlock(B, "me", id) and math.random() < 0.7 then
						local ok = Bt.useItem(B, k)
						if ok and B.mode == "swapOpp" then check(Bt.swapOpp(B, 1), "swap"); totals.swaps = totals.swaps + 1 end
						if ok then totals.items = totals.items + 1; did = true; break end
					end
				end
			end
			-- ベンチに出す
			if not did then
				for k, id in ipairs(me.hand) do
					if C.isBasic(D, id) and #me.bench < 3 then Bt.playBasic(B, k); did = true; break end
				end
			end
			if not did and me.energy then
				local tgt = me.active
				if math.random() < 0.2 and #me.bench > 0 then tgt = me.bench[1] end
				check(Bt.attachEnergy(B, tgt), "energy"); did = true
			end
			if not did and not me.retreated and #me.bench > 0 and me.active.hp <= 30 and #me.active.en >= Bt.rtCost(B, "me") then
				check(Bt.retreatTo(B, 1), "retreat"); did = true
			end
			if not did then
				local atks = D.cards[me.active.id].atks
				for k = #atks, 1, -1 do
					if Bt.canPay(me.active.en, atks[k].cost) then Bt.attack(B, k); did = true; break end
				end
			end
			if not did then Bt.endTurn(B) end
		end
	end
	results[B.result] = (results[B.result] or 0) + 1
	totals.turns = totals.turns + B.turn
end
print(string.format("games=%d win=%d lose=%d draw=%d avgTurns=%.1f awakens=%d items=%d swaps=%d", GAMES,
	results.win or 0, results.lose or 0, results.draw or 0, totals.turns / GAMES, totals.awakens, totals.items, totals.swaps))

-- 対人戦：2人ともランダムに動かす（2人目は向きを入れかえて操作）
local function botMove(B)
	local me = B.me
	for k, id in ipairs(me.hand) do
		if D.cards[id].from then
			local t = Bt.awakenTargets(B, "me", id)[1]
			if t then Bt.awaken(B, "me", t, k); return end
		end
	end
	for k, id in ipairs(me.hand) do
		if D.cards[id].item and not Bt.itemBlock(B, "me", id) and math.random() < 0.5 then
			local ok = Bt.useItem(B, k)
			if ok and B.mode == "swapOpp" then Bt.swapOpp(B, 1) end
			if ok then return end
		end
	end
	for k, id in ipairs(me.hand) do
		if C.isBasic(D, id) and #me.bench < 3 then Bt.playBasic(B, k); return end
	end
	if me.energy then Bt.attachEnergy(B, me.active); return end
	local atks = D.cards[me.active.id].atks
	for k = #atks, 1, -1 do
		if Bt.canPay(me.active.en, atks[k].cost) then Bt.attack(B, k); return end
	end
	Bt.endTurn(B)
end
local pv = {}
for g = 1, math.floor(GAMES / 3) do
	local r1, r2 = D.rental.blaze, D.rental[(g % 2 == 0) and "storm" or "night"]
	local B = Bt.newPvp({ cards1 = r1.cards, types1 = r1.types, name1 = "A", cards2 = r2.cards, types2 = r2.types, name2 = "B", step = sane })
	local function as(v, fn) if B.view ~= v then Bt.mirror(B) end fn(B); if B.view ~= "p1" then Bt.mirror(B) end end
	for _, v in ipairs({ "p1", "p2" }) do
		as(v, function(B)
			local i = 1
			while i <= #B.me.hand do if C.isBasic(D, B.me.hand[i]) and #B.me.bench < 2 then Bt.playBasic(B, i) else i = i + 1 end end
			B.ready[v] = true
		end)
	end
	as("p1", Bt.beginPlay)
	local guard = 0
	while B.phase ~= "over" do
		guard = guard + 1
		check(guard < 3000, "pvp stuck")
		check(not B.busy, "pvp busy at rest")
		local actor = (B.cur == "me") and "p1" or "p2"
		as(actor, function(B)
			check(B.cur == "me", "actor turn")
			if B.mode == "replace" then check(Bt.replaceWith(B, math.random(#B.me.bench)), "pvp replace") else botMove(B) end
		end)
	end
	check(B.view == "p1", "view restored")
	pv[B.result] = (pv[B.result] or 0) + 1
	-- 2人目から見た結果は逆
	Bt.mirror(B); local r2v = B.result; Bt.mirror(B)
	check(B.result == "draw" or Bt.RFLIP[B.result] == r2v, "mirror result")
end
print("pvp p1 win/lose/draw", pv.win or 0, pv.lose or 0, pv.draw or 0)

-- パックとおまかせデッキ
local rng = function(n) if n then return math.random(n) end return math.random() end
local cnt = { N = 0, R = 0, SR = 0, SSR = 0 }
for _ = 1, 2000 do for _, id in ipairs(C.drawPack(D, rng, "normal")) do local r = D.cards[id].r; cnt[r] = cnt[r] + 1 end end
print("pack rarity N/R/SR/SSR", cnt.N, cnt.R, cnt.SR, cnt.SSR)
local owned = {}
check(C.autoDeck(D, owned) == nil, "empty deck should be nil")
for _ = 1, 8 do for _, id in ipairs(C.drawPack(D, rng, "normal")) do owned[id] = (owned[id] or 0) + 1 end end
local dk = C.autoDeck(D, owned)
if dk then
	local n = 0
	for id, k in pairs(dk.cards) do n = n + k; check(k <= 2 and k <= owned[id], "deck copies") end
	print("autoDeck size", n, "types", table.concat(dk.types, ","))
else print("autoDeck nil after 8 packs") end
-- 天井
local pity, maxSR, maxSSR, sinceSR, sinceSSR, gods = {}, 0, 0, 0, 0, 0
for _ = 1, 20000 do
	local ids, info = C.openPack(D, rng, "normal", pity)
	check(#ids == 5, "5 cards")
	local best = 0
	for _, id in ipairs(ids) do best = math.max(best, C.RORDER[D.cards[id].r]) end
	sinceSR = (best >= 2) and 0 or sinceSR + 1
	sinceSSR = (best >= 3) and 0 or sinceSSR + 1
	maxSR = math.max(maxSR, sinceSR); maxSSR = math.max(maxSSR, sinceSSR)
	if info.god then gods = gods + 1 end
	check(pity.sr == sinceSR and pity.ssr == sinceSSR, "pity counters")
end
print("pity: longest without SR+", maxSR, "without SSR", maxSSR, "god packs", gods)
check(maxSR <= C.PITY_SR - 1 and maxSSR <= C.PITY_SSR - 1, "pity works")
local dl, dt = C.dupes(D, { fire_fox = 5, a_white_dragon = 3, panda = 2 })
check(#dl == 2 and dt == 3 * 5 + 100, "dupes " .. dt)
-- デッキのチェック
local full = {}
for _, c in ipairs(D.list) do full[c.id] = 2 end
local ad = C.autoDeck(D, full)
check(C.deckProblem(D, ad, full) == nil, "auto deck valid")
check(C.deckProblem(D, { cards = { fire_fox = 3 }, types = { "fire" } }, full) ~= nil, "3 copies invalid")
check(C.deckProblem(D, ad, { fire_fox = 1 }) ~= nil, "not owned invalid")
local only = { cards = { i_potion = 2, a_fire_fox = 2 }, types = { "fire" } }
check(C.deckProblem(D, only, full) ~= nil, "no basic invalid")
-- クエスト
local prof = { cards = {}, stats = { wins = 5, dw = { mid = 1 } }, daily = { packs = 1, claimed = { d_login = true } }, claimed = {} }
for _, q in ipairs(C.QUESTS) do
	local st = C.questState(D, q, prof)
	if q.id == "d_login" then check(st == "claimed", "login claimed") end
	if q.id == "q_win5" or q.id == "q_mid" or q.id == "d_pack" then check(st == "ready", q.id .. " ready") end
	if q.id == "q_win20" then check(st == "doing", "win20 doing") end
end
-- ---------- 月影と雷鳴パック ----------
-- パックごとに出るカードが分かれている
for _ = 1, 500 do
	for _, id in ipairs(C.drawPack(D, rng, "normal", "tsuki")) do check(D.cards[id].pk == "tsuki", "tsuki pack " .. id) end
	for _, id in ipairs(C.drawPack(D, rng, "normal", "base")) do check(D.cards[id].pk == "base", "base pack " .. id) end
end
local seen = {}
for _ = 1, 3000 do
	local ids = C.openPack(D, rng, "premium", {}, nil)
	for _, id in ipairs(ids) do seen[D.cards[id].pk] = true end
end
check(seen.base and seen.tsuki, "premium has both packs")
for _ = 1, 500 do for _, id in ipairs((C.openPack(D, rng, "premium", {}, "tsuki"))) do check(D.cards[id].pk == "tsuki", "tsuki premium " .. id) end end
for _ = 1, 3000 do
	local ids, info = C.openPack(D, rng, "normal", { sr = 9, ssr = 49 }, "tsuki")
	for _, id in ipairs(ids) do check(D.cards[id].pk == "tsuki", "tsuki pity " .. id) end
end
do -- 時間交代：3時間ごとに base → tsuki → base …
	local a, b, l = C.packAt(D, 0); check(a == "base" and b == "tsuki" and l == 10800, "packAt 0")
	a, b, l = C.packAt(D, 10800 + 60); check(a == "tsuki" and b == "yuki" and l == 10740, "packAt 1")
	a, b = C.packAt(D, 21600); check(a == "yuki" and b == "base", "packAt 2")
	a = C.packAt(D, 32400); check(a == "base", "packAt 3")
end
check(C.validPack(D, "tsuki") and C.validPack(D, "base") and not C.validPack(D, "xx"), "validPack")
check(not C.isBasic(D, "f_fullmoon") and not C.isMon(D, "f_fullmoon"), "field is not a monster")

-- 効果のチェック用の盤面
local function testBoard()
	local B = Bt.new({ myCards = D.rental.storm.cards, myTypes = D.rental.storm.types, diff = "mid" })
	local i = 1
	while i <= #B.me.hand do
		if C.isBasic(D, B.me.hand[i]) and #B.me.bench < 3 then Bt.playBasic(B, i) else i = i + 1 end
	end
	B.rng = function(n) if n then return 1 end return 0.1 end -- 先攻は me
	Bt.beginPlay(B)
	B.rng = rng
	return B
end
-- 満月の夜：闇の技+10
local B = testBoard()
check(Bt.myTurn(B), "my turn")
table.insert(B.me.hand, "f_fullmoon")
check(Bt.playField(B, #B.me.hand), "play field")
check(B.field == "f_fullmoon", "field set")
check(Bt.fieldBlock(B, "f_fullmoon") ~= nil, "same field blocked")
check(Bt.fieldBoost(B, "moon_bat") == 10 and Bt.fieldBoost(B, "fire_fox") == 0, "field boost")
table.insert(B.me.hand, "f_thundercloud")
check(Bt.playField(B, #B.me.hand) and B.field == "f_thundercloud", "replace field")
-- 聖なる泉：ターンの終わりに回復
B.field = "f_holyspring"
local a = B.me.active
a.hp = a.hp - 30
local before, got = a.hp, nil
B.step = function() if not got then got = a.hp end end -- 相手の番のはじめ（攻撃される前）のHP
Bt.endTurn(B)
check(got == before + 10, "end heal " .. before .. "->" .. tostring(got))
-- 雷鳴の角笛
B = testBoard()
while #B.cpu.bench < 2 do -- 乱数で相手のベンチが少ないときは、たす
	local x = {}; for k, v in pairs(B.cpu.active) do x[k] = v end; x.uid = 9000 + #B.cpu.bench; x.en = {}
	table.insert(B.cpu.bench, x)
end
for _, m in ipairs(B.cpu.bench) do m.hp = 15 end
B.cpu.bench[1].hp = 10
table.insert(B.me.hand, "i_horn")
do local ok, why = Bt.useItem(B, #B.me.hand); check(ok, "horn " .. tostring(why) .. " my=" .. tostring(Bt.myTurn(B)) .. " mode=" .. tostring(B.mode)) end
for k, m in ipairs(B.cpu.bench) do check(m.hp == 10, "horn floor " .. k .. " " .. m.hp) end
table.insert(B.me.hand, "i_horn")
check(Bt.itemBlock(B, "me", "i_horn") ~= nil, "horn blocked at 10hp")
-- 月の砂時計
B = testBoard()
local nb = 0
for _, id in ipairs(B.me.deck) do if C.isBasic(D, id) then nb = nb + 1 end end
table.insert(B.me.hand, "i_hourglass")
local hn = #B.me.hand
if nb > 0 then
	check(Bt.useItem(B, hn), "hourglass")
	check(#B.me.hand == hn and C.isBasic(D, B.me.hand[#B.me.hand]), "hourglass gives basic")
end
B.me.deck = { "i_potion" }
table.insert(B.me.hand, "i_hourglass")
check(Bt.itemBlock(B, "me", "i_hourglass") ~= nil, "hourglass blocked")
-- 星渡りの橋
B = testBoard()
check(#B.me.bench > 0, "need bench")
B.me.bench[1].en = { "fire", "water" }
local ae = #B.me.active.en
table.insert(B.me.hand, "i_bridge")
check(Bt.useItem(B, #B.me.hand), "bridge")
check(#B.me.active.en == ae + 1 and #B.me.bench[1].en == 1, "bridge moved")
for _, m in ipairs(B.me.bench) do m.en = {} end
table.insert(B.me.hand, "i_bridge")
check(Bt.itemBlock(B, "me", "i_bridge") ~= nil, "bridge blocked")

-- 新しいカードだけのデッキで、CPU とたくさん戦わせる
local tsukiDeck, tn = {}, 0
local function addT(id) if not tsukiDeck[id] and tn < 20 then tsukiDeck[id] = 1; tn = tn + 1 end end
for _, c in ipairs(D.list) do if c.pk == "tsuki" and (c.field or c.item) then addT(c.id) end end
for _, c in ipairs(D.list) do if c.pk == "tsuki" and c.from then addT(c.from); addT(c.id) end end
for _, c in ipairs(D.list) do if c.pk == "tsuki" and C.isBasic(D, c.id) then addT(c.id) end end
check(tn == 20, "tsuki deck size " .. tn)
local hard = D.diffs.hard.deck
D.diffs.hard.deck = tsukiDeck
local tr, fields = {}, 0
for g = 1, 200 do
	local B = Bt.new({ myCards = tsukiDeck, diff = "hard", step = sane })
	local i = 1
	while i <= #B.me.hand do
		if C.isBasic(D, B.me.hand[i]) and #B.me.bench < 3 then Bt.playBasic(B, i) else i = i + 1 end
	end
	if not B.me.active then for k, id in ipairs(B.me.hand) do if C.isBasic(D, id) then Bt.playBasic(B, k); break end end end
	check(Bt.beginPlay(B), "tsuki begin")
	local guard = 0
	while B.phase ~= "over" do
		guard = guard + 1
		check(guard < 5000, "tsuki stuck")
		if B.mode == "replace" then check(Bt.replaceWith(B, math.random(#B.me.bench)), "tsuki replace")
		else
			local did = false
			for k, id in ipairs(B.me.hand) do
				if D.cards[id].field and not Bt.fieldBlock(B, id) and math.random() < 0.5 then
					check(Bt.playField(B, k), "tsuki field"); fields = fields + 1; did = true; break
				end
			end
			if not did then botMove(B) end
		end
		if B.field then check(D.cards[B.field].field, "field is field") end
	end
	tr[B.result] = (tr[B.result] or 0) + 1
end
D.diffs.hard.deck = hard
print("tsuki games win/lose/draw", tr.win or 0, tr.lose or 0, tr.draw or 0, "fields played", fields)
check(fields > 0, "fields were played")

-- キラ版
local kc, total = 0, 0
for _ = 1, 4000 do
	local ids, info = C.openPack(D, rng, "normal", {}, "base")
	for i = 1, #ids do total = total + 1; if info.kira[i] then kc = kc + 1 end end
end
print("kira rate normal", kc / total)
check(math.abs(kc / total - C.KIRA_RATE.normal) < 0.01, "kira rate")
local dl2 = C.dupes(D, { fire_fox = 6, panda = 3 }, { fire_fox = 4 })
local sold = {}
for _, e in ipairs(dl2) do sold[e[1]] = e[2] end
check(sold.fire_fox == 2 and sold.panda == 1, "dupes keep kira")
check(C.tradeCheck(D, { fire_fox = 3 }, { fire_fox = 2 }, { fire_fox = 2 }) ~= nil, "kira not tradeable")
check(C.tradeCheck(D, { fire_fox = 3 }, { fire_fox = 1 }, { fire_fox = 2 }) == nil, "normal copy tradeable")
for _, q in ipairs(C.QUESTS) do
	if q.src == "pack" then
		local n = 0
		for _, c in ipairs(D.list) do if c.pk == q.key then n = n + 1 end end
		check(n == q.g, "pack quest goal " .. q.id .. " " .. n)
	end
	if q.id == "q_kiraAll" or q.id == "q_kindAll" then check(q.g == #D.list, "all goal " .. q.id) end
end
check(C.questProgress(D, { src = "kiras" }, { cards = { panda = 1 }, kira = { panda = 3, fire_fox = 1 } }) == 1, "kira progress")
-- 幻獣8枚以上ルール / おまかせは2属性
do
	local own, cards, n = {}, {}, 0
	for _, c in ipairs(D.list) do own[c.id] = 9 end
	local mons = 0
	for _, c in ipairs(D.list) do
		if n < 16 and (c.item or c.field) then cards[c.id] = 2; n = n + 2 end
	end
	for _, c in ipairs(D.list) do
		if n < 20 and C.isBasic(D, c.id) then cards[c.id] = 2; n = n + 2 end
	end
	for id, k in pairs(cards) do if not D.cards[id].item and not D.cards[id].field then mons = mons + k end end
	local why = C.deckProblem(D, { cards = cards, types = { "fire" } }, own)
	if mons < 8 then check(why and why:find("8枚以上"), "min monsters rule: " .. tostring(why)) end
	local ad = C.autoDeck(D, own)
	local els = {}
	for id in pairs(ad.cards) do local c = D.cards[id]; if not c.item and not c.field then els[c.el] = true end end
	local ne = 0 for _ in pairs(els) do ne = ne + 1 end
	check(ne <= 2, "auto deck uses <= 2 elements")
	check(C.deckProblem(D, ad, own) == nil, "auto deck valid")
end
-- オートバトルの作戦（Battle.autoPick）：どの難しさでも止まらずに最後まで戦える
do
	local function mons(B) local t = { B.me.active }; for _, m in ipairs(B.me.bench) do table.insert(t, m) end return t end
	local function byUid(B, uid) for _, m in ipairs(mons(B)) do if m and m.uid == uid then return m end end end
	local wins, n = {}, 0
	for _, diff in ipairs({ "easy", "mid", "hard", "legend" }) do
		wins[diff] = 0
		for g = 1, 40 do
			math.randomseed(g * 13 + 5)
			local B = Bt.new({ myCards = D.rental.storm.cards, diff = diff, step = sane })
			local guard, last = 0, nil
			while B.phase ~= "over" do
				guard = guard + 1; check(guard < 3000, "auto stuck " .. diff)
				local a, x, y = Bt.autoPick(B)
				check(a, "autoPick returned nothing: phase=" .. B.phase .. " mode=" .. tostring(B.mode))
				local sig = B.turn .. a .. tostring(x) .. tostring(y) .. #B.me.hand
				check(sig ~= last, "auto repeats " .. a)
				last = sig
				if a == "play" then Bt.playBasic(B, x)
				elseif a == "ready" then Bt.beginPlay(B)
				elseif a == "awaken" then Bt.awaken(B, "me", byUid(B, y), x)
				elseif a == "item" then Bt.useItem(B, x)
				elseif a == "swap" then if Bt.useItem(B, x) then Bt.swapOpp(B, y) end
				elseif a == "field" then Bt.playField(B, x)
				elseif a == "energy" then Bt.attachEnergy(B, byUid(B, x))
				elseif a == "retreat" then check(Bt.retreatTo(B, x), "auto retreat")
				elseif a == "replace" then check(Bt.replaceWith(B, x), "auto replace")
				elseif a == "attack" then check(Bt.attack(B, x), "auto attack")
				elseif a == "end" then Bt.endTurn(B) end
			end
			if B.result == "win" then wins[diff] = wins[diff] + 1 end
			n = n + 1
		end
	end
	print("auto wins /40", wins.easy, wins.mid, wins.hard, wins.legend)
	check(wins.easy > wins.mid and wins.mid > wins.legend, "difficulty order")
end
-- 伝説のSSRパック：5枚ぜんぶSSR
do
	local seq = 0
	local ids, info = C.openPack(D, function(n) if n then seq = seq + 1; return (seq % n) + 1 end return 0.00005 end, "normal", { sr = 0, ssr = 0 }, "base")
	check(info.legend and info.god, "ssr pack flag")
	for _, id in ipairs(ids) do check(D.cards[id].r == "SSR", "ssr pack card " .. id) end
	local _, info2 = C.openPack(D, function(n) if n then return 1 end return 0.0005 end, "normal", { sr = 0, ssr = 0 }, "base")
	check(info2.god and not info2.legend, "kirakira pack still works")
end
print("OK")
-- 技を使うと、その技のエネルギーがなくなる
do
	local en = { "fire", "water", "fire" }
	check(Bt.payEnergy(en, { "fire", "any" }) == 2 and #en == 1, "attack uses its energy " .. #en)
	local B2 = testBoard()
	local a2 = B2.me.active
	local atk = D.cards[a2.id].atks[1]
	a2.en = {}
	for _, c in ipairs(atk.cost) do table.insert(a2.en, c == "any" and D.cards[a2.id].el or c) end
	table.insert(a2.en, D.cards[a2.id].el)
	check(Bt.attack(B2, 1), "attack ok")
	check(#a2.en == 1 or B2.phase == "over" or B2.me.active ~= a2, "energy left after attack " .. #a2.en)
	print("energy pay OK")
end
-- プレゼント：伝説のSSRパックを必ず出す
do
	local ids, info = C.openPack(D, math.random, "premium", { sr = 0, ssr = 0 }, D.packs[1].id, "legend")
	local all = true
	for _, id in ipairs(ids) do if D.cards[id].r ~= "SSR" then all = false end end
	check(all and info.legend, "forced legend pack")
	local ids2, info2 = C.openPack(D, math.random, "normal", { sr = 0, ssr = 0 }, D.packs[1].id, "god")
	local srUp = true
	for _, id in ipairs(ids2) do if C.RORDER[D.cards[id].r] < 2 then srUp = false end end
	check(srUp and info2.god and not info2.legend, "forced god pack")
	for _ = 1, 200 do
		local ids3 = C.openPack(D, math.random, "normal", { sr = 0, ssr = 0 }, D.packs[1].id, "god")
		local n = 0
		for _, id in ipairs(ids3) do if D.cards[id].r == "SSR" then n = n + 1 end end
		check(n >= 1, "god pack has an SSR")
	end
	print("legend gift OK")
end
-- 期間限定パック（クリスマス）：期間中はずっと並ぶ、期間外は交代にも交換所にも出ない
do
	local X
	for _, k in ipairs(D.packs) do if k.id == "xmas" then X = k end end
	check(X and X.limited, "xmas pack")
	local before, inside, after = X.from - 1, X.from + 86400 * 5, X.to
	for t = before - 86400 * 3, before, 3600 do check(C.packAt(D, t) ~= "xmas", "not before") end
	local now, nxt, left, lim = C.packAt(D, inside)
	check(now == "xmas" and lim == X and left == X.to - inside and nxt ~= "xmas", "xmas during event")
	check(C.packAt(D, X.to - 1) == "xmas" and C.packAt(D, after) ~= "xmas", "event end")
	check(C.packAt(D, before - 86400 * 7, true) == "xmas" and C.packAt(D, before - 86400 * 7) ~= "xmas", "early access before the event")
	check(C.packAt(D, after, true) ~= "xmas", "early access ends with everyone")
	for t = 0, 86400 * 30, C.EXCH_SEC do
		for _, id in ipairs((C.exchangeAt(D, t))) do check(D.cards[id].pk ~= "xmas", "no xmas in exchange") end
	end
	local n = 0
	for _, c in ipairs(D.list) do if c.pk == "xmas" then n = n + 1; check(c.s == 8, "xmas series") end end
	check(n == 16, "16 xmas cards")
	for _ = 1, 30 do
		local ids = C.openPack(D, math.random, "normal", { sr = 0, ssr = 0 }, "xmas")
		for _, id in ipairs(ids) do check(D.cards[id].pk == "xmas", "xmas pack only xmas cards") end
	end
	print("xmas pack OK")
end
-- ログインボーナス：7日で1周、7日目はプレミアム券
check(#C.LOGIN_BONUS == 7 and C.LOGIN_BONUS[7].prem == 1, "login bonus table")
print("login bonus OK")
-- 自動イベント：日付・曜日で自動で始まって終わる
do
	local function at(y, m, d, h) return os.time({ year = y, month = m, day = d, hour = h or 12 }) - 9 * 3600 + (os.time() - os.time(os.date("!*t"))) end
	local function keys(t) local o = {} for _, e in ipairs(C.eventsAt(t)) do table.insert(o, e.key) end return table.concat(o, ",") end
	check(keys(at(2027, 1, 1)) == "newyear", "newyear " .. keys(at(2027, 1, 1)))
	check(keys(at(2027, 1, 8, 1)) == "", "newyear over " .. keys(at(2027, 1, 8, 1)))
	check(keys(at(2026, 12, 19)) == "weekend", "saturday " .. keys(at(2026, 12, 19)))
	check(keys(at(2026, 12, 20)) == "xmas,weekend", "xmas sunday " .. keys(at(2026, 12, 20)))
	check(keys(at(2026, 12, 21)) == "xmas", "xmas monday")
	check(keys(at(2026, 12, 18)) == "", "friday none")
	check(C.coinMult(at(2026, 12, 19)) == 2 and C.coinMult(at(2026, 12, 18)) == 1 and C.coinMult(at(2027, 3, 26)) == 1.5, "mult")
	check(C.boostCoin(50, at(2026, 12, 19)) == 100 and C.boostCoin(50, at(2026, 12, 18)) == 50, "boost")
	print("events OK")
end
