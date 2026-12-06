-- 幻獣覚醒：サーバー（セーブ・パック・コイン）
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local D = require(Shared:WaitForChild("CardData"))
local C = require(Shared:WaitForChild("Config"))
local Battle = require(Shared:WaitForChild("Battle"))
Battle.init(D, C)

local api = Instance.new("RemoteFunction")
api.Name = "Api"
api.Parent = ReplicatedStorage
-- バトル：画面からは「何をしたか」だけ届き、計算はすべてサーバーで行う
local battleAct = Instance.new("RemoteEvent")
battleAct.Name = "BattleAct"
battleAct.Parent = ReplicatedStorage
local battleState = Instance.new("RemoteEvent")
battleState.Name = "BattleState"
battleState.Parent = ReplicatedStorage
-- トレード：サーバーから画面へのお知らせ
local tradeEvt = Instance.new("RemoteEvent")
tradeEvt.Name = "TradeEvt"
tradeEvt.Parent = ReplicatedStorage

local store
local okStore = pcall(function() store = DataStoreService:GetDataStore("GenjuSave_v1") end)
if not okStore then store = nil end

local profiles = {}  -- [player] = データ
local dirty = {}
local battles = {}   -- [player] = { B, diff, t, running, rewarded }
local tradeOf = {}   -- [player] = いま開いているトレード
local requests = {}  -- [申し込まれた人] = { from, t }
local rand = Random.new()
local function rng(n) if n then return rand:NextInteger(1, n) end return rand:NextNumber() end

local function fresh()
	return {
		cards = {}, coins = C.START_COINS,
		packBase = os.time() - C.PACK_INTERVAL * C.PACK_MAX,
		stats = { wins = 0, battles = 0, packs = 0, kos = 0, loginDays = 0, awakens = 0, items = 0, dw = { easy = 0, mid = 0, hard = 0 } },
		daily = { date = "", wins = 0, battles = 0, packs = 0, kos = 0, trades = 0, claimed = {} },
		pity = { sr = 0, ssr = 0 },
		tickets = { prem = 0 },
		claimed = {},
		v = 1,
	}
end

local function load(player)
	local data
	if store then
		for _ = 1, 3 do
			local ok, res = pcall(function() return store:GetAsync("u_" .. player.UserId) end)
			if ok then data = res; break end
			task.wait(1)
		end
	end
	local p = fresh()
	if type(data) == "table" then
		for k, v in pairs(data) do p[k] = v end
		p.stats = p.stats or fresh().stats
		p.daily = p.daily or fresh().daily
		p.pity = p.pity or { sr = 0, ssr = 0 }
	end
	-- 古いセーブに足りない項目をおぎなう
	local f = fresh()
	for k, v in pairs(f.stats) do if p.stats[k] == nil then p.stats[k] = v end end
	for k, v in pairs(f.daily) do if p.daily[k] == nil then p.daily[k] = v end end
	p.tickets = p.tickets or { prem = 0 }
	p.claimed = p.claimed or {}
	p.tradeMode = p.tradeMode or "all"
	p.tradeLog = p.tradeLog or {}
	return p
end

local function save(player)
	local p = profiles[player]
	if not p or not store then return end
	local ok = pcall(function() store:SetAsync("u_" .. player.UserId, p) end)
	if ok then dirty[player] = nil end
end

local function charges(p)
	return math.min(C.PACK_MAX, math.floor((os.time() - p.packBase) / C.PACK_INTERVAL))
end

-- クライアントに渡す情報
local function view(p)
	local c = charges(p)
	local nextIn = 0
	if c < C.PACK_MAX then nextIn = C.PACK_INTERVAL - ((os.time() - p.packBase) % C.PACK_INTERVAL) end
	return { cards = p.cards, coins = p.coins, charges = c, nextIn = nextIn, stats = p.stats, now = os.time(), pity = p.pity,
		daily = p.daily, claimed = p.claimed, tickets = p.tickets, deck = p.deck, tradeMode = p.tradeMode }
end

-- 日がかわったらデイリーをリセットし、ログイン日数を数える
local function dailyCheck(p)
	local t = C.today()
	if p.daily.date ~= t then
		p.daily = { date = t, wins = 0, battles = 0, packs = 0, kos = 0, trades = 0, claimed = {} }
		p.stats.loginDays = (p.stats.loginDays or 0) + 1
	end
end

local function addCards(p, ids)
	local isNew = {}
	for i, id in ipairs(ids) do
		isNew[i] = (p.cards[id] or 0) == 0
		p.cards[id] = (p.cards[id] or 0) + 1
	end
	return isNew
end

local function openPack(player, p, kind)
	local ids, info = C.openPack(D, rng, kind, p.pity)
	local isNew = addCards(p, ids)
	p.stats.packs = (p.stats.packs or 0) + 1
	p.daily.packs = (p.daily.packs or 0) + 1
	dirty[player] = true
	return { ids = ids, isNew = isNew, kind = kind, god = info.god, pity = info.pity }
end

local actions = {}
function actions.get(player, p) dailyCheck(p); dirty[player] = true; return {} end

function actions.claim(player, p, qid)
	dailyCheck(p)
	local q
	for _, x in ipairs(C.QUESTS) do if x.id == qid then q = x end end
	if not q then return { err = "?" } end
	if C.questState(D, q, p) ~= "ready" then return { err = "まだ受け取れません" } end
	if q.cat == "daily" then p.daily.claimed[q.id] = true else p.claimed[q.id] = true end
	p.coins = p.coins + (q.r.c or 0)
	p.tickets.prem = (p.tickets.prem or 0) + (q.r.prem or 0)
	dirty[player] = true
	return { reward = q.r }
end

function actions.ticketPack(player, p)
	if (p.tickets.prem or 0) < 1 then return { err = "プレミアムパック券がありません" } end
	p.tickets.prem = p.tickets.prem - 1
	return openPack(player, p, "premium")
end

function actions.saveDeck(player, p, deck)
	if type(deck) ~= "table" then return { err = "?" } end
	local clean = { cards = {}, types = {} }
	if type(deck.cards) == "table" then for id, k in pairs(deck.cards) do if type(id) == "string" then clean.cards[id] = k end end end
	if type(deck.types) == "table" then for i = 1, math.min(2, #deck.types) do clean.types[i] = deck.types[i] end end
	local why = C.deckProblem(D, clean, p.cards)
	if why then return { err = why } end
	clean.saved = true
	p.deck = clean
	dirty[player] = true
	return { ok = true }
end

function actions.freePack(player, p)
	local c = charges(p)
	if c < 1 then return { err = "パックはまだ回復中です" } end
	if c >= C.PACK_MAX then p.packBase = os.time() - C.PACK_INTERVAL * (C.PACK_MAX - 1)
	else p.packBase = p.packBase + C.PACK_INTERVAL end
	return openPack(player, p, "normal")
end

function actions.buyPack(player, p, kind)
	local price = C.PRICE[kind]
	if not price then return { err = "?" } end
	if p.coins < price then return { err = "コインが足りません" } end
	p.coins = p.coins - price
	return openPack(player, p, kind)
end

function actions.sellDupes(player, p)
	local list, total = C.dupes(D, p.cards)
	if total <= 0 then return { err = "3枚以上持っているカードはありません" } end
	for _, e in ipairs(list) do p.cards[e[1]] = 2 end
	p.coins = p.coins + total
	dirty[player] = true
	return { gained = total }
end

function actions.exchange(player, p, id)
	local c = D.cards[id]
	if type(id) ~= "string" or not c then return { err = "?" } end
	local price = C.EXCH[c.r]
	if p.coins < price then return { err = "コインが足りません" } end
	p.coins = p.coins - price
	p.cards[id] = (p.cards[id] or 0) + 1
	dirty[player] = true
	return { id = id }
end

-- 画面に送る盤面（山札・相手の手札の中身は送らない）
local function monSnap(m)
	if not m then return nil end
	return { uid = m.uid, id = m.id, hp = m.hp, en = table.clone(m.en), placed = m.placed }
end
local function zeros(n) local o = {} for i = 1, n do o[i] = 0 end return o end
local function sideSnap(s, showHand)
	local bench = {}
	for i, m in ipairs(s.bench) do bench[i] = monSnap(m) end
	return { name = s.name, points = s.points, energy = s.energy, retreated = s.retreated, boost = s.boost, guard = s.guard,
		freeRt = s.freeRt, types = table.clone(s.types), active = monSnap(s.active), bench = bench,
		deck = zeros(#s.deck), hand = showHand and table.clone(s.hand) or zeros(#s.hand) }
end
local function snapshot(B)
	local ko = {}
	for uid in pairs(B.koUids or {}) do table.insert(ko, uid) end
	local pops = {}
	for i, p in ipairs(B.pops) do pops[i] = { uid = p.uid, text = p.text, heal = p.heal } end
	return { d = B.d, turn = B.turn, cur = B.cur, phase = B.phase, mode = B.mode, busy = B.busy, log = B.log, first = B.first,
		result = B.result, surrendered = B.surrendered, pops = pops, ko = ko, attacker = B.attacker, flash = B.flash,
		kos = B.kos, me = sideSnap(B.me, true), cpu = sideSnap(B.cpu, false) }
end
local function sendState(player, B, extra)
	local snap = snapshot(B)
	if extra then for k, v in pairs(extra) do snap[k] = v end end
	B.pops = {}; B.flash = nil
	battleState:FireClient(player, snap)
end

-- バトルのごほうび（サーバーが見ていた結果だけで決める）
local function battleReward(player, p, b)
	local B = b.B
	dailyCheck(p)
	local coin, first = 0, false
	local res = B.surrendered and "surrender" or B.result
	local long = os.clock() - b.t >= 20 -- あまりに早い終了にはコインなし
	if res == "win" and long then
		first = p.daily.wins == 0
		coin = C.COIN_WIN[b.diff] + (first and C.COIN_FIRST_WIN or 0)
		p.daily.wins = p.daily.wins + 1
		p.stats.wins = (p.stats.wins or 0) + 1
		p.stats.dw[b.diff] = (p.stats.dw[b.diff] or 0) + 1
	elseif (res == "lose" or res == "draw") and long then
		coin = C.COIN_LOSE
	end
	local kos = B.kos or 0
	p.stats.kos = (p.stats.kos or 0) + kos
	p.daily.kos = (p.daily.kos or 0) + kos
	p.stats.awakens = (p.stats.awakens or 0) + (B.awakens or 0)
	p.stats.items = (p.stats.items or 0) + (B.items or 0)
	p.coins = p.coins + coin
	dirty[player] = true
	return { coin = coin, first = first }
end

-- バトル開始：デッキはサーバーが持っているデータから決める
-- deckKey = "my"（マイデッキ）か レンタルデッキの名前
function actions.battleStart(player, p, diff, deckKey)
	if not D.diffs[diff] then return { err = "?" } end
	if tradeOf[player] then return { err = "トレード中はバトルできません" } end
	local deck
	if deckKey == "my" then
		if p.deck and C.deckProblem(D, p.deck, p.cards) == nil then deck = p.deck else deck = C.autoDeck(D, p.cards) end
		if not deck then return { err = "マイデッキが作れません" } end
	else
		local r = D.rental[deckKey] or D.rental.blaze
		deck = { cards = r.cards, types = r.types }
	end
	dailyCheck(p)
	p.stats.battles = (p.stats.battles or 0) + 1
	p.daily.battles = (p.daily.battles or 0) + 1
	dirty[player] = true
	local b = { diff = diff, t = os.clock(), running = false, rewarded = false }
	b.B = Battle.new({ myCards = deck.cards, myTypes = deck.types, diff = diff, rng = rng,
		step = function(B, sec)
			if battles[player] ~= b then error("battle closed") end
			sendState(player, B)
			if sec and sec > 0 then task.wait(sec) end
		end })
	battles[player] = b
	return { ok = true, snap = snapshot(b.B) }
end

local function idxOf(t, x) for i, v in ipairs(t) do if v == x then return i end end return nil end
local function findMine(B, uid)
	if B.me.active and B.me.active.uid == uid then return B.me.active end
	for _, m in ipairs(B.me.bench) do if m.uid == uid then return m end end
	return nil
end

local acts = {}
acts.ready = function(B) Battle.beginPlay(B) end
acts.play = function(B, i) Battle.playBasic(B, i) end
acts.energy = function(B, uid)
	local m = findMine(B, uid)
	if m then Battle.attachEnergy(B, m) end
end
acts.retreat = function(B, i) if Battle.myTurn(B) and not B.mode then Battle.retreatTo(B, i) end end
acts.replace = function(B, i) Battle.replaceWith(B, i) end
acts.awaken = function(B, hidx, uid)
	local m, id = findMine(B, uid), B.me.hand[hidx]
	if Battle.myTurn(B) and not B.mode and m and id and Battle.canAwakenOn(B, m, id) then Battle.awaken(B, "me", m, hidx) end
end
acts.item = function(B, i)
	local id = B.me.hand[i]
	if id and D.cards[id].item and D.cards[id].fx ~= "swap" then Battle.useItem(B, i) end
end
acts.swap = function(B, i, bidx)
	local id = B.me.hand[i]
	if not (id and D.cards[id].item and D.cards[id].fx == "swap" and B.cpu.bench[bidx]) then return end
	if Battle.useItem(B, i) and B.mode == "swapOpp" then
		if not Battle.swapOpp(B, bidx) then B.mode = nil; B.pendingIdx = nil end
	end
end
acts.attack = function(B, i) Battle.attack(B, i) end
acts["end"] = function(B) Battle.endTurn(B) end

local function afterAct(player, b)
	local B = b.B
	if B.phase == "over" and not b.rewarded then
		b.rewarded = true
		local p = profiles[player]
		local rw = p and battleReward(player, p, b) or { coin = 0 }
		rw.profile = p and view(p)
		battles[player] = nil
		sendState(player, B, { reward = rw })
	else
		sendState(player, B)
	end
end

battleAct.OnServerEvent:Connect(function(player, action, a1, a2)
	local b = battles[player]
	if not b or type(action) ~= "string" then return end
	if action == "surrender" then
		if b.running then b.quit = true return end
		Battle.surrender(b.B)
		return afterAct(player, b)
	end
	if b.running then return end -- 相手のターン中など。盤面はそのうち届く
	local f = acts[action]
	if not f or b.B.phase == "over" then return sendState(player, b.B) end
	b.running = true
	local ok, err = pcall(f, b.B, tonumber(a1), tonumber(a2))
	b.running = false
	if battles[player] ~= b then return end
	if not ok and not tostring(err):find("battle closed", 1, true) then warn("[genju] battle " .. tostring(err)) end
	if b.quit and b.B.phase ~= "over" then Battle.surrender(b.B) end
	afterAct(player, b)
end)

-- ---------- トレード（同じサーバーの人と） ----------
local tradeSeq = 0
local function pname(pl) if pl.DisplayName and pl.DisplayName ~= pl.Name then return pl.DisplayName .. "(@" .. pl.Name .. ")" end return pl.Name end
local function tradesLeft(p) dailyCheck(p); return C.TRADE_PER_DAY - (p.daily.trades or 0) end
local function findPlayer(uid)
	for _, pl in ipairs(Players:GetPlayers()) do if pl.UserId == uid then return pl end end
	return nil
end
-- target が from からの申し込みを受け付けるか
local function accepts(target, from)
	local tp = profiles[target]
	if not tp then return false end
	local mode = tp.tradeMode or "all"
	if mode == "off" then return false end
	if mode == "friends" then
		local ok, yes = pcall(function() return target:IsFriendsWith(from.UserId) end)
		return ok and yes == true
	end
	return true
end
local function tradeView(t, pl)
	local other = (t.a == pl) and t.b or t.a
	return { id = t.id, with = pname(other), mine = t.offer[pl], theirs = t.offer[other], okMine = t.ok[pl] == true, okTheirs = t.ok[other] == true,
		state = t.state, confirm = C.TRADE_CONFIRM }
end
local function pushTrade(t)
	for _, pl in ipairs({ t.a, t.b }) do tradeEvt:FireClient(pl, "trade", tradeView(t, pl)) end
end
local function closeTrade(t, why)
	if t.state == "closed" or t.state == "done" then return end
	t.state = "closed"
	for _, pl in ipairs({ t.a, t.b }) do
		if tradeOf[pl] == t then tradeOf[pl] = nil end
		pcall(function() tradeEvt:FireClient(pl, "closed", why) end) -- 抜けた人には送れなくてもよい
	end
end
local function finishTrade(t, ver)
	if t.state ~= "confirm" or t.ver ~= ver then return end
	local pa, pb = profiles[t.a], profiles[t.b]
	if not pa or not pb then return closeTrade(t, "相手がいなくなりました") end
	local ga, gb = t.offer[t.a], t.offer[t.b]
	if C.tradeCheck(D, pa.cards, ga) or C.tradeCheck(D, pb.cards, gb) then return closeTrade(t, "カードが変わったので、トレードを取り消しました") end
	if tradesLeft(pa) <= 0 or tradesLeft(pb) <= 0 then return closeTrade(t, "今日のトレード回数を使い切りました") end
	t.state = "done"
	for id, n in pairs(ga) do pa.cards[id] = pa.cards[id] - n; pb.cards[id] = (pb.cards[id] or 0) + n end
	for id, n in pairs(gb) do pb.cards[id] = pb.cards[id] - n; pa.cards[id] = (pa.cards[id] or 0) + n end
	local now = os.time()
	for _, e in ipairs({ { t.a, pa, ga, gb, t.b }, { t.b, pb, gb, ga, t.a } }) do
		local pl, p, give, get, other = e[1], e[2], e[3], e[4], e[5]
		p.daily.trades = (p.daily.trades or 0) + 1
		p.stats.trades = (p.stats.trades or 0) + 1
		table.insert(p.tradeLog, 1, { t = now, with = pname(other), give = give, get = get })
		while #p.tradeLog > 20 do table.remove(p.tradeLog) end
		tradeOf[pl] = nil
		dirty[pl] = true
		tradeEvt:FireClient(pl, "done", { give = give, get = get, with = pname(other), profile = view(p) })
	end
	-- 2人ともすぐ保存（片方だけ保存されてカードが増える・消えるのをふせぐ）
	task.spawn(save, t.a); task.spawn(save, t.b)
end

function actions.tradeList(player, p)
	local list = {}
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl ~= player and profiles[pl] then
			table.insert(list, { uid = pl.UserId, name = pname(pl), open = accepts(pl, player), busy = tradeOf[pl] ~= nil or battles[pl] ~= nil })
		end
	end
	return { players = list, left = tradesLeft(p), log = p.tradeLog }
end
function actions.tradeMode(player, p, mode)
	if mode ~= "all" and mode ~= "friends" and mode ~= "off" then return { err = "?" } end
	p.tradeMode = mode
	dirty[player] = true
	return {}
end
function actions.tradeRequest(player, p, uid)
	local target = findPlayer(tonumber(uid))
	if not target or target == player or not profiles[target] then return { err = "その人は見つかりません" } end
	if tradeOf[player] then return { err = "トレード中です" } end
	if tradesLeft(p) <= 0 then return { err = "今日のトレードは" .. C.TRADE_PER_DAY .. "回までです" } end
	if not accepts(target, player) then return { err = "その人はいまトレードを受け付けていません" } end
	if tradeOf[target] or battles[target] then return { err = "その人はいまいそがしいようです" } end
	if tradesLeft(profiles[target]) <= 0 then return { err = "その人は今日のトレード回数を使い切っています" } end
	requests[target] = { from = player, t = os.clock() }
	tradeEvt:FireClient(target, "request", { uid = player.UserId, name = pname(player) })
	return { ok = true }
end
function actions.tradeAnswer(player, p, uid, yes)
	local r = requests[player]
	requests[player] = nil
	if not r or r.from.UserId ~= tonumber(uid) or os.clock() - r.t > 60 then return { err = "申し込みの時間が切れました" } end
	local from = r.from
	if not yes then tradeEvt:FireClient(from, "declined", pname(player)); return {} end
	local fp = profiles[from]
	if not fp or tradeOf[from] or tradeOf[player] or battles[from] or battles[player] then return { err = "トレードを始められませんでした" } end
	if tradesLeft(p) <= 0 or tradesLeft(fp) <= 0 then return { err = "今日のトレード回数を使い切りました" } end
	tradeSeq = tradeSeq + 1
	local t = { id = tradeSeq, a = from, b = player, offer = { [from] = {}, [player] = {} }, ok = {}, state = "open", ver = 0 }
	tradeOf[from] = t; tradeOf[player] = t
	pushTrade(t)
	return {}
end
function actions.tradeSet(player, p, offer)
	local t = tradeOf[player]
	if not t or (t.state ~= "open" and t.state ~= "confirm") then return { err = "?" } end
	local clean = {}
	if type(offer) ~= "table" then return { err = "?" } end
	for id, n in pairs(offer) do clean[id] = tonumber(n) end
	local why = C.tradeCheck(D, p.cards, clean)
	if why then return { err = why } end
	t.offer[player] = clean
	t.ok = {}; t.state = "open"; t.ver = t.ver + 1 -- 変えたらOKはやり直し
	pushTrade(t)
	return {}
end
function actions.tradeOk(player, p)
	local t = tradeOf[player]
	if not t or t.state ~= "open" then return { err = "?" } end
	if C.tradeCount(t.offer[t.a]) + C.tradeCount(t.offer[t.b]) == 0 then return { err = "カードをえらんでね" } end
	t.ok[player] = true
	if t.ok[t.a] and t.ok[t.b] then
		t.state = "confirm"
		local ver = t.ver
		task.delay(C.TRADE_CONFIRM, function() finishTrade(t, ver) end)
	end
	pushTrade(t)
	return {}
end
function actions.tradeCancel(player, p)
	local t = tradeOf[player]
	if t then closeTrade(t, pname(player) .. "がトレードをやめました") end
	return {}
end

api.OnServerInvoke = function(player, action, arg1, arg2)
	local p = profiles[player]
	local t0 = os.clock()
	while not p and os.clock() - t0 < 15 do task.wait(0.2); p = profiles[player] end
	if not p then return { err = "データを読みこめませんでした" } end
	local f = actions[action]
	if type(f) ~= "function" then return { err = "?" } end
	local ok, res = pcall(f, player, p, arg1, arg2)
	if not ok then warn("[genju] " .. tostring(res)); res = { err = "エラーが起きました" } end
	res = res or {}
	res.profile = view(p)
	return res
end

Players.PlayerAdded:Connect(function(player)
	profiles[player] = load(player)
end)
for _, pl in ipairs(Players:GetPlayers()) do
	task.spawn(function() profiles[pl] = load(pl) end)
end
Players.PlayerRemoving:Connect(function(player)
	save(player)
	if tradeOf[player] then closeTrade(tradeOf[player], "相手がいなくなりました") end
	requests[player] = nil
	profiles[player] = nil; dirty[player] = nil; battles[player] = nil
end)
game:BindToClose(function()
	for _, pl in ipairs(Players:GetPlayers()) do task.spawn(save, pl) end
	task.wait(3)
end)
task.spawn(function()
	while true do
		task.wait(60)
		for pl in pairs(dirty) do save(pl) end
	end
end)
