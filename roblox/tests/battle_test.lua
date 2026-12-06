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
	local diffs = { "easy", "mid", "hard" }
	local rentals = { "blaze", "storm", "night" }
	local rk = rentals[(g % 3) + 1]
	local B = Bt.new({ myCards = D.rental[rk].cards, myTypes = D.rental[rk].types, diff = diffs[(g % 3) + 1], step = sane })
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
print("OK")
