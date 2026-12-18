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

-- 連打・ずる対策：1秒あたりの回数に上限
local callCount = {}
local function tooFast(player, kind, max)
	local now = math.floor(os.clock())
	local c = callCount[player]
	if not c or c.t ~= now then c = { t = now }; callCount[player] = c end
	c[kind] = (c[kind] or 0) + 1
	return c[kind] > max
end
Players.PlayerRemoving:Connect(function(player) callCount[player] = nil end)

local store
local okStore = pcall(function() store = DataStoreService:GetDataStore("GenjuSave_v1") end)
if not okStore then store = nil end

local profiles = {}  -- [player] = データ
local dirty = {}
local battles = {}   -- [player] = { B, diff, t, running, rewarded }
local tradeOf = {}   -- [player] = いま開いているトレード
local requests = {}  -- [申し込まれた人] = { from, t, kind, deck }
local function pnameOf(pl) if pl.DisplayName and pl.DisplayName ~= pl.Name then return pl.DisplayName .. "(@" .. pl.Name .. ")" end return pl.Name end
local rand = Random.new()
local function rng(n) if n then return rand:NextInteger(1, n) end return rand:NextNumber() end

local function fresh()
	return {
		cards = {}, coins = C.START_COINS,
		packBase = os.time() - C.PACK_INTERVAL * C.PACK_MAX,
		stats = { wins = 0, battles = 0, packs = 0, kos = 0, loginDays = 0, awakens = 0, items = 0, dw = { easy = 0, mid = 0, hard = 0, legend = 0 } },
		daily = { date = "", wins = 0, battles = 0, packs = 0, kos = 0, trades = 0, gifts = 0, pvp = 0, claimed = {} },
		pity = { sr = 0, ssr = 0 },
		tickets = { prem = 0 },
		claimed = {},
		kira = {}, -- [カードID] = キラ版の枚数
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
	p.kira = p.kira or {}
	-- テスト用のコインのプレゼント（C.GRANTS、1人1回だけ）
	p.grants = p.grants or {}
	p.infCoins = nil
	for _, n in ipairs(C.INFINITE_COINS or {}) do
		if string.lower(player.Name) == string.lower(n) then p.infCoins = true end
	end
	p.noLimit, p.early = nil, nil
	for _, n in ipairs(C.MINIGAME_NOLIMIT or {}) do if string.lower(player.Name) == string.lower(n) then p.noLimit = true end end
	for _, n in ipairs(C.EARLY_ACCESS or {}) do if string.lower(player.Name) == string.lower(n) then p.early = true end end
	for _, g in ipairs(C.GRANTS or {}) do
		if not p.grants[g.id] and string.lower(player.Name) == string.lower(g.name) then
			p.grants[g.id] = true
			p.coins = (p.coins or 0) + (g.coins or 0)
		end
	end
	return p
end

-- ランキング（勝利数・図鑑の種類）
local rankStores = {}
pcall(function()
	rankStores.wins = DataStoreService:GetOrderedDataStore("GenjuRank_wins_v1")
	rankStores.kinds = DataStoreService:GetOrderedDataStore("GenjuRank_kinds_v1")
end)
local badgeStore -- パスのしるし（ランキングで、いない人の名前にもつけるため）
pcall(function() badgeStore = DataStoreService:GetDataStore("GenjuBadges_v1") end)
local rankSent = {} -- [player] = { wins = n, kinds = n }（同じ数は送らない）
local function kindsOf(p)
	local n = 0
	for id, k in pairs(p.cards) do if k > 0 and D.cards[id] then n = n + 1 end end
	return n
end
local function kirasOf(p)
	local n = 0
	for id in pairs(p.kira or {}) do if D.cards[id] and C.kiraOf(p, id) > 0 then n = n + 1 end end
	return n
end
local function rankValues(p) return { wins = (p.stats and p.stats.wins) or 0, kinds = kindsOf(p) } end
local function pushRank(player, p)
	local sent = rankSent[player] or {}
	rankSent[player] = sent
	for k, v in pairs(rankValues(p)) do
		if rankStores[k] and sent[k] ~= v and v > 0 then
			local ok = pcall(function() rankStores[k]:SetAsync(tostring(player.UserId), v) end)
			if ok then sent[k] = v end
		end
	end
end

local function save(player)
	local p = profiles[player]
	if not p or not store then return end
	local ok = pcall(function() store:SetAsync("u_" .. player.UserId, p) end)
	if ok then dirty[player] = nil end
	pcall(pushRank, player, p)
end

local function charges(p)
	return math.min(C.PACK_MAX, math.floor((os.time() - p.packBase) / C.PACK_INTERVAL))
end

-- クライアントに渡す情報
local passOf = setmetatable({}, { __mode = "k" }) -- [プロフィール] = { kira = true, ... }（保存しない。入るたびに確かめる）
-- マイデッキは3つまで保存できる（キーは "s1"〜"s3"。すきまのある配列はRobloxで送るとこわれるので文字のキー）
local function decksOf(p)
	if type(p.decks) ~= "table" then p.decks = {} end
	if p.deck and not p.decks.s1 then p.decks.s1 = p.deck end -- 前のデータ（1つだけ）を1番に
	p.deck = nil
	return p.decks
end
local function view(p)
	if p.infCoins then p.coins = C.MAX_COINS end -- テストプレイ用：いつも最大（使っても、画面にもどるたびに満タン）
	local c = charges(p)
	local nextIn = 0
	if c < C.PACK_MAX then nextIn = C.PACK_INTERVAL - ((os.time() - p.packBase) % C.PACK_INTERVAL) end
	local packNow, packNext, packLeft, lim = C.packAt(D, os.time(), p.early)
	local exIds, exSlot, exLeft = C.exchangeAt(D, os.time())
	local bought = (type(p.exch) == "table" and p.exch.slot == exSlot) and p.exch.bought or {}
	return { exch = { ids = exIds, left = exLeft, bought = bought }, packLimited = lim and lim.till or nil, events = C.eventsAt(), lb = { n = (p.lb and p.lb.n) or 0, ready = not (p.lb and p.lb.last == C.today()) }, noLimit = p.noLimit, packNow = packNow, packNext = packNext, packLeft = packLeft, cards = p.cards, coins = p.coins, charges = c, nextIn = nextIn, stats = p.stats, now = os.time(), pity = p.pity,
		daily = p.daily, claimed = p.claimed, tickets = p.tickets, decks = decksOf(p), tradeMode = p.tradeMode, passes = passOf[p] or {}, kira = p.kira, fav = p.fav, snd = p.snd }
end

-- 日がかわったらデイリーをリセットし、ログイン日数を数える
local function dailyCheck(p)
	local t = C.today()
	if p.daily.date ~= t then
		p.daily = { date = t, wins = 0, battles = 0, packs = 0, kos = 0, trades = 0, gifts = 0, pvp = 0, claimed = {} }
		p.stats.loginDays = (p.stats.loginDays or 0) + 1
	end
end

local function addCards(p, ids, kiras)
	local isNew, isKira = {}, {}
	for i, id in ipairs(ids) do
		isNew[i] = (p.cards[id] or 0) == 0
		p.cards[id] = (p.cards[id] or 0) + 1
		isKira[i] = (kiras and kiras[i]) and true or false
		if isKira[i] then
			isNew[i] = isNew[i] or C.kiraOf(p, id) == 0
			p.kira[id] = C.kiraOf(p, id) + 1
		end
	end
	return isNew, isKira
end

local function openPack(player, p, kind)
	local pack = C.packAt(D, os.time(), p.early) -- いま並んでいるパックだけ開けられる（時間交代制）
	local force
	for _, g in ipairs(C.LEGEND_GIFTS or {}) do
		if not p.grants[g.id] and string.lower(player.Name) == string.lower(g.name) and (kind == "premium" or not g.premiumOnly) then
			p.grants[g.id] = true; force = g.force or "legend"; break
		end
	end
	local ids, info = C.openPack(D, rng, kind, p.pity, pack, force)
	local isNew, isKira = addCards(p, ids, info.kira)
	p.stats.packs = (p.stats.packs or 0) + 1
	p.daily.packs = (p.daily.packs or 0) + 1
	dirty[player] = true
	return { ids = ids, isNew = isNew, kira = isKira, kind = kind, pack = pack, god = info.god, legend = info.legend, pity = info.pity }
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

function actions.ticketPack(player, p, pack)
	if (p.tickets.prem or 0) < 1 then return { err = "プレミアムパック券がありません" } end
	p.tickets.prem = p.tickets.prem - 1
	return openPack(player, p, "premium")
end

function actions.saveDeck(player, p, deck, slot)
	if type(deck) ~= "table" then return { err = "?" } end
	slot = tonumber(slot) or 1
	if slot ~= 1 and slot ~= 2 and slot ~= 3 then return { err = "?" } end
	local clean = { cards = {}, types = {} }
	if type(deck.cards) == "table" then for id, k in pairs(deck.cards) do if type(id) == "string" then clean.cards[id] = k end end end
	if type(deck.types) == "table" then for i = 1, math.min(2, #deck.types) do clean.types[i] = deck.types[i] end end
	local why = C.deckProblem(D, clean, p.cards)
	if why then return { err = why } end
	clean.saved = true
	decksOf(p)["s" .. slot] = clean
	dirty[player] = true
	return { ok = true }
end

function actions.freePack(player, p, pack)
	local c = charges(p)
	if c < 1 then return { err = "パックはまだ回復中です" } end
	if c >= C.PACK_MAX then p.packBase = os.time() - C.PACK_INTERVAL * (C.PACK_MAX - 1)
	else p.packBase = p.packBase + C.PACK_INTERVAL end
	return openPack(player, p, "normal")
end

function actions.buyPack(player, p, kind, pack)
	local price = C.PRICE[kind]
	if not price then return { err = "?" } end
	if p.coins < price then return { err = "コインが足りません" } end
	p.coins = p.coins - price
	return openPack(player, p, kind)
end

function actions.buyPack10(player, p, kind)
	local price = C.PRICE[kind]
	if not price then return { err = "?" } end
	if p.coins < price * 10 then return { err = "コインが足りません（10パックで💰" .. price * 10 .. "）" } end
	p.coins = p.coins - price * 10
	local packs = {}
	for i = 1, 10 do packs[i] = openPack(player, p, kind) end
	return { packs = packs }
end

function actions.sellDupes(player, p)
	local list, total = C.dupes(D, p.cards, p.kira)
	if total <= 0 then return { err = "売れるダブりはありません（2枚とキラ版は残ります）" } end
	for _, e in ipairs(list) do p.cards[e[1]] = p.cards[e[1]] - e[2] end
	p.coins = p.coins + total
	dirty[player] = true
	return { gained = total }
end

function actions.exchange(player, p, id)
	local c = D.cards[id]
	if type(id) ~= "string" or not c then return { err = "?" } end
	local ids, slot = C.exchangeAt(D, os.time())
	if not table.find(ids, id) then return { err = "このカードはいま交換所に出ていません（入れ替わりました）" } end
	if type(p.exch) ~= "table" or p.exch.slot ~= slot then p.exch = { slot = slot, bought = {} } end
	if p.exch.bought[id] then return { err = "このカードは、今回はもう交換しました" } end
	local price = C.EXCH[c.r]
	if p.coins < price then return { err = "コインが足りません" } end
	p.coins = p.coins - price
	p.exch.bought[id] = true
	p.cards[id] = (p.cards[id] or 0) + 1
	dirty[player] = true
	return { id = id }
end

-- ---------- ログインボーナス ----------
-- コード（あいことば）：1人1回、自動でプレゼント
function actions.redeemCode(player, p, s)
	if tooFast(player, "code", 1) then return { err = "ちょっと待ってね" } end
	local k, why = C.findCode(s, os.time())
	if not k then return { err = why } end
	p.codes = type(p.codes) == "table" and p.codes or {}
	local key = C.normCode(k.code)
	if p.codes[key] then return { err = "このコードは、もう使いました" } end
	p.codes[key] = true
	p.coins = math.min(C.MAX_COINS, p.coins + (k.r.c or 0))
	p.tickets.prem = (p.tickets.prem or 0) + (k.r.prem or 0)
	dirty[player] = true
	return { reward = k.r }
end

function actions.loginBonus(player, p)
	dailyCheck(p)
	p.lb = type(p.lb) == "table" and p.lb or { n = 0 }
	local today = C.today()
	if p.lb.last == today then return { err = "今日のログインボーナスは受け取り済みです" } end
	local day = (p.lb.n or 0) % #C.LOGIN_BONUS + 1
	local r = C.LOGIN_BONUS[day]
	p.lb.n = (p.lb.n or 0) + 1
	p.lb.last = today
	p.coins = math.min(C.MAX_COINS, p.coins + (r.c or 0))
	p.tickets.prem = (p.tickets.prem or 0) + (r.prem or 0)
	dirty[player] = true
	return { day = day, reward = r }
end

-- ---------- ミニゲーム：幻獣ズームクイズ ----------
-- 今日あと何回報酬がもらえるか（上限なしの人は -1）
local function gameLeft(p, key, per) if p.noLimit then return -1 end return math.max(0, per - (p.daily[key] or 0)) end
local quizOf = {}
function actions.quizStart(player, p)
	dailyCheck(p)
	local qs = C.makeQuiz(D, rng)
	quizOf[player] = { qs = qs, t0 = os.clock() }
	return { qs = qs, left = gameLeft(p, "quiz", C.QUIZ.PER_DAY) }
end
function actions.quizEnd(player, p, answers)
	local q = quizOf[player]
	quizOf[player] = nil
	if not q or type(answers) ~= "table" then return { err = "?" } end
	dailyCheck(p)
	local n = 0
	for i, x in ipairs(q.qs) do if answers[i] == x.id then n = n + 1 end end
	local total = #q.qs
	local coin = 0
	local fast = os.clock() - q.t0 < total * C.QUIZ.MIN_SEC -- 速すぎる（ずる）ときは報酬なし
	if (p.noLimit or (p.daily.quiz or 0) < C.QUIZ.PER_DAY) and not fast then
		p.daily.quiz = (p.daily.quiz or 0) + 1
		coin = C.boostCoin(C.quizCoins(n, total))
		p.coins = math.min(C.MAX_COINS, p.coins + coin)
	end
	p.stats.quizBest = math.max(p.stats.quizBest or 0, n)
	p.stats.quizPlays = (p.stats.quizPlays or 0) + 1
	dirty[player] = true
	return { correct = n, total = total, coin = coin, left = gameLeft(p, "quiz", C.QUIZ.PER_DAY), best = p.stats.quizBest }
end

-- ---------- ミニゲーム：プレゼントキャッチ ----------
local catchOf = {}
function actions.catchStart(player, p)
	dailyCheck(p)
	local list = C.makeCatch(rng)
	catchOf[player] = { list = list, t0 = os.clock() }
	return { drops = list, dur = C.CATCH.DUR, left = gameLeft(p, "catch", C.CATCH.PER_DAY) }
end
function actions.catchEnd(player, p, caught)
	local g = catchOf[player]
	catchOf[player] = nil
	if not g then return { err = "?" } end
	dailyCheck(p)
	local score = C.catchScore(g.list, caught)
	local coin = 0
	local fast = os.clock() - g.t0 < C.CATCH.MIN_SEC -- 早すぎる（ずる）ときは報酬なし
	if (p.noLimit or (p.daily.catch or 0) < C.CATCH.PER_DAY) and not fast then
		p.daily.catch = (p.daily.catch or 0) + 1
		coin = C.boostCoin(C.catchCoins(score))
		p.coins = math.min(C.MAX_COINS, p.coins + coin)
	end
	p.stats.catchBest = math.max(p.stats.catchBest or 0, score)
	dirty[player] = true
	return { score = score, coin = coin, left = gameLeft(p, "catch", C.CATCH.PER_DAY), best = p.stats.catchBest }
end

-- ---------- ミニゲーム：神経衰弱（並びはサーバーだけが知っている） ----------
local memOf = {}
if _G.GENJU_TEST then _G.GENJU_TEST.memOf = memOf end
function actions.memStart(player, p)
	dailyCheck(p)
	local _, _, _, lim = C.packAt(D, os.time(), p.early)
	local lay = C.makeMem(D, rng, lim and lim.id or nil)
	memOf[player] = { lay = lay, got = {}, moves = 0, pairs = 0, t0 = os.clock() }
	return { n = #lay, theme = lim and lim.id or nil, left = gameLeft(p, "mem", C.MEM.PER_DAY) }
end
function actions.memFlip(player, p, i)
	local g = memOf[player]
	i = tonumber(i)
	if not g or not i or not g.lay[i] or g.got[i] or g.first == i then return { err = "?" } end
	if not g.first then g.first = i; return { i = i, id = g.lay[i] } end
	local a = g.first
	g.first = nil
	g.moves = g.moves + 1
	local match = g.lay[a] == g.lay[i]
	local res = { i = i, id = g.lay[i], a = a, match = match, moves = g.moves }
	if match then
		g.got[a] = true; g.got[i] = true; g.pairs = g.pairs + 1
		if g.pairs * 2 >= #g.lay then
			memOf[player] = nil
			dailyCheck(p)
			res.done = true; res.coin = 0
			if (p.noLimit or (p.daily.mem or 0) < C.MEM.PER_DAY) and os.clock() - g.t0 >= C.MEM.MIN_SEC then
				p.daily.mem = (p.daily.mem or 0) + 1
				res.coin = C.boostCoin(C.memCoins(g.moves))
				p.coins = math.min(C.MAX_COINS, p.coins + res.coin)
			end
			p.stats.memBest = math.min(p.stats.memBest or 999, g.moves)
			res.best = p.stats.memBest
			res.left = gameLeft(p, "mem", C.MEM.PER_DAY)
			dirty[player] = true
		end
	end
	return res
end

-- 画面に送る盤面（山札・相手の手札の中身は送らない）
local function monSnap(m)
	if not m then return nil end
	return { uid = m.uid, id = m.id, hp = m.hp, en = table.clone(m.en), placed = m.placed }
end
local function zeros(n) local o = {} for i = 1, n do o[i] = 0 end return o end
-- キラ版を持っているカード（バトルでキラ版で出す）
local function kiraSet(p)
	local t = {}
	for id in pairs(p.kira or {}) do if C.kiraOf(p, id) > 0 then t[id] = true end end
	return t
end
local function sideSnap(s, showHand)
	local bench = {}
	for i, m in ipairs(s.bench) do bench[i] = monSnap(m) end
	return { name = s.name, points = s.points, energy = s.energy, retreated = s.retreated, boost = s.boost, guard = s.guard,
		freeRt = s.freeRt, types = table.clone(s.types), active = monSnap(s.active), bench = bench,
		deck = zeros(#s.deck), hand = showHand and table.clone(s.hand) or zeros(#s.hand) }
end
-- viewer = "p1" / "p2"（CPU戦はいつも p1）
local function snapshot(B, viewer)
	viewer = viewer or "p1"
	local flipped = (B.view or "p1") ~= viewer
	local me, op, cur, result, kos = B.me, B.cpu, B.cur, B.result, B.kos
	if flipped then me, op = op, me; cur = Battle.flipW(cur); result = result and (Battle.RFLIP[result] or result); kos = B.kosO end
	local mode = B.mode
	if B.pvp and cur ~= "me" then mode = nil end -- 相手が選んでいる最中
	local log = B.log
	if B.pvp and B.phase ~= "setup" and (B.logBy or "p1") ~= viewer then log = Battle.otherLog(log) end
	local ko = {}
	for uid in pairs(B.koUids or {}) do table.insert(ko, uid) end
	local pops = {}
	for i, p in ipairs(B.pops) do pops[i] = { uid = p.uid, text = p.text, heal = p.heal } end
	local cutin = B.cutin and { id = B.cutin.id, n = B.cutin.n, who = flipped and Battle.flipW(B.cutin.who) or B.cutin.who }
	return { d = B.d, pvp = B.pvp, field = B.field, cutin = cutin, turn = B.turn, cur = cur, phase = B.phase, mode = mode, busy = B.busy, log = log,
		result = result, pops = pops, ko = ko, attacker = B.attacker, flash = B.flash, kos = kos,
		readyMe = B.ready and B.ready[viewer] or nil, readyOpp = B.ready and B.ready[Battle.otherView(viewer)] or nil,
		me = sideSnap(me, true), cpu = sideSnap(op, false),
		kiraMe = B.kiraSets and B.kiraSets[viewer] or {}, kiraOpp = B.kiraSets and B.kiraSets[Battle.otherView(viewer)] or {} }
end
local function viewOf(b, pl) return (b.p2 == pl) and "p2" or "p1" end
local function membersOf(b) if b.pvp then return { b.p1, b.p2 } end return { b.p1 } end
local function broadcast(b, extraFor)
	local B = b.B
	for _, pl in ipairs(membersOf(b)) do
		local snap = snapshot(B, viewOf(b, pl))
		if b.pvp then snap.timeLeft = math.max(0, math.floor((b.deadline or 0) - os.clock())) end
		local extra = extraFor and extraFor[pl]
		if extra then for k, v in pairs(extra) do snap[k] = v end end
		if battles[pl] == b or extra then pcall(function() battleState:FireClient(pl, snap) end) end
	end
	B.pops = {}; B.flash = nil
end

-- バトルのごほうび（サーバーが見ていた結果だけで決める）
local function battleReward(player, p, b, res, kos, awakens, items)
	dailyCheck(p)
	local coin, first = 0, false
	local long = os.clock() - b.t >= 20 -- あまりに早い終了にはコインなし
	if b.pvp then
		-- 対人戦：別アカウントでのかせぎ防止に、ごほうびは1日3回まで
		if long and (p.daily.pvp or 0) < C.PVP_PER_DAY then
			p.daily.pvp = (p.daily.pvp or 0) + 1
			if res == "win" then coin = C.COIN_PVP_WIN; p.stats.wins = (p.stats.wins or 0) + 1; p.stats.pvpWins = (p.stats.pvpWins or 0) + 1
			elseif res == "lose" or res == "draw" then coin = C.COIN_LOSE end
		end
	elseif res == "win" and long then
		first = p.daily.wins == 0
		coin = C.COIN_WIN[b.diff] + (first and C.COIN_FIRST_WIN or 0)
		p.daily.wins = p.daily.wins + 1
		p.stats.wins = (p.stats.wins or 0) + 1
		p.stats.dw[b.diff] = (p.stats.dw[b.diff] or 0) + 1
	elseif (res == "lose" or res == "draw") and long then
		coin = C.COIN_LOSE
	end
	p.stats.kos = (p.stats.kos or 0) + (kos or 0)
	p.daily.kos = (p.daily.kos or 0) + (kos or 0)
	p.stats.awakens = (p.stats.awakens or 0) + (awakens or 0)
	p.stats.items = (p.stats.items or 0) + (items or 0)
	coin = C.boostCoin(coin)
	p.coins = math.min(C.MAX_COINS, p.coins + coin)
	dirty[player] = true
	return { coin = coin, mult = C.coinMult(), first = first, pvpLeft = b.pvp and math.max(0, C.PVP_PER_DAY - (p.daily.pvp or 0)) or nil }
end

-- デッキはサーバーが持っているデータから決める。deckKey = "my"（マイデッキ）か レンタルデッキの名前
local function resolveDeck(p, deckKey)
	local slot = (deckKey == "my") and 1 or tonumber(tostring(deckKey):match("^my(%d)$"))
	if slot then
		local d = decksOf(p)["s" .. slot]
		if d and C.deckProblem(D, d, p.cards) == nil then return d end
		if slot == 1 then return C.autoDeck(D, p.cards) end
		return nil
	end
	local r = D.rental[deckKey] or D.rental.blaze
	return { cards = r.cards, types = r.types }
end
local function countBattle(player, p)
	dailyCheck(p)
	p.stats.battles = (p.stats.battles or 0) + 1
	p.daily.battles = (p.daily.battles or 0) + 1
	dirty[player] = true
end
local function stepFor(b)
	return function(B, sec)
		if battles[b.p1] ~= b then error("battle closed") end
		broadcast(b)
		if sec and sec > 0 then task.wait(sec / (b.speed or 1)) end
	end
end

function actions.battleStart(player, p, diff, deckKey)
	if not D.diffs[diff] then return { err = "?" } end
	if diff == "legend" and ((p.stats.dw or {}).hard or 0) < 1 then return { err = "伝説級は、上級に1回勝つと遊べます" } end
	if tradeOf[player] then return { err = "トレード中はバトルできません" } end
	if battles[player] and battles[player].pvp then return { err = "対戦中です" } end
	local deck = resolveDeck(p, deckKey)
	if not deck then return { err = "マイデッキが作れません" } end
	countBattle(player, p)
	local b = { diff = diff, t = os.clock(), running = false, rewarded = false, p1 = player }
	b.B = Battle.new({ myCards = deck.cards, myTypes = deck.types, diff = diff, rng = rng, step = stepFor(b) })
	b.B.kiraSets = { p1 = kiraSet(p) }
	battles[player] = b
	return { ok = true, snap = snapshot(b.B) }
end

local function findMine(B, uid)
	if B.me.active and B.me.active.uid == uid then return B.me.active end
	for _, m in ipairs(B.me.bench) do if m.uid == uid then return m end end
	return nil
end

-- 操作（B はいつも操作する人が me の向き）
local acts = {}
acts.ready = function(B, _, _, v)
	if not B.pvp then return Battle.beginPlay(B) end
	if B.phase ~= "setup" or not B.me.active then return end
	B.ready[v] = true
	if B.ready.p1 and B.ready.p2 then Battle.beginPlay(B) end
end
acts.play = function(B, i, _, v) if not (B.pvp and B.phase == "setup" and B.ready[v]) then Battle.playBasic(B, i) end end
acts.energy = function(B, uid)
	local m = findMine(B, uid)
	if m then Battle.attachEnergy(B, m) end
end
acts.retreat = function(B, i) if Battle.myTurn(B) and not B.mode then Battle.retreatTo(B, i) end end
acts.replace = function(B, i) if B.cur == "me" then Battle.replaceWith(B, i) end end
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
acts.field = function(B, i)
	local id = B.me.hand[i]
	if id and D.cards[id].field then Battle.playField(B, i) end
end
acts.surrender = function(B, _, _, v) Battle.surrender(B); B.quitBy = v end

-- pl の向きにして fn を動かす（対人戦の2人目は盤面を入れかえる）
local function runAs(b, pl, fn, a1, a2)
	local B = b.B
	local v = viewOf(b, pl)
	if B.pvp and B.view ~= v then Battle.mirror(B) end
	b.running = true
	local ok, err = pcall(fn, B, a1, a2, v)
	b.running = false
	if B.pvp and B.view ~= "p1" then Battle.mirror(B) end
	if not ok and not tostring(err):find("battle closed", 1, true) then warn("[genju] battle " .. tostring(err)) end
	if b.pvp then b.deadline = os.clock() + C.PVP_TURN_SEC end
end

local function afterAct(b)
	local B = b.B
	if b.quit and B.phase ~= "over" then local q = b.quit; b.quit = nil; runAs(b, q, acts.surrender) end
	if B.phase == "over" and not b.rewarded then
		b.rewarded = true
		local extra = {}
		for _, pl in ipairs(membersOf(b)) do
			local p = profiles[pl]
			local v = viewOf(b, pl)
			local res, kos, aw, it = B.result, B.kos, B.awakens, B.items
			if v == "p2" then res = Battle.RFLIP[res] or res; kos, aw, it = B.kosO, B.awakensO, B.itemsO end
			if (B.quitBy == v) or (not b.pvp and B.surrendered) then res = "surrender" end
			local rw = p and battleReward(pl, p, b, res, kos, aw, it) or { coin = 0 }
			rw.profile = p and view(p)
			extra[pl] = { reward = rw }
			if battles[pl] == b then battles[pl] = nil end
		end
		broadcast(b, extra)
	else
		broadcast(b)
	end
end

battleAct.OnServerEvent:Connect(function(player, action, a1, a2)
	if tooFast(player, "battle", 20) then return end
	local b = battles[player]
	if not b or type(action) ~= "string" then return end
	if action == "surrender" and b.running then b.quit = player; return end
	-- 早送り（コンピューター戦だけ・1〜3倍）。相手の番の途中でも変えられる
	if action == "speed" then
		if not b.pvp then b.speed = math.clamp(math.floor(tonumber(a1) or 1), 1, 3) end
		return
	end
	if b.running then return end -- 相手のターン中など。盤面はそのうち届く
	local f = acts[action]
	if not f or b.B.phase == "over" then return broadcast(b) end
	runAs(b, player, f, tonumber(a1), tonumber(a2))
	if battles[player] ~= b and not b.pvp then return end
	afterAct(b)
end)

-- 対人戦：時間切れ（準備は自動、番はターン終了、入れかえはベンチの1体目）
local function pvpTimeout(b)
	local B = b.B
	if B.phase == "setup" then
		for _, pl in ipairs({ b.p1, b.p2 }) do
			runAs(b, pl, function(B, _, _, v)
				if B.ready[v] then return end
				if not B.me.active then
					for i, id in ipairs(B.me.hand) do if C.isBasic(D, id) then Battle.playBasic(B, i); break end end
				end
				acts.ready(B, nil, nil, v)
			end)
		end
	elseif B.phase == "play" then
		local pl = (B.cur == "me") and b.p1 or b.p2
		runAs(b, pl, function(B)
			if B.mode == "replace" then Battle.replaceWith(B, 1) else B.mode = nil; Battle.endTurn(B) end
		end)
	end
	afterAct(b)
end
local function pvpTick()
	local seen = {}
	for _, b in pairs(battles) do
		if b.pvp and not seen[b] then
			seen[b] = true
			if not b.running and b.B.phase ~= "over" and os.clock() > (b.deadline or 0) then pvpTimeout(b) end
		end
	end
end
task.spawn(function() while true do task.wait(1); pcall(pvpTick) end end)
if _G.GENJU_TEST then _G.GENJU_TEST.pvpTick = pvpTick; _G.GENJU_TEST.profiles = profiles end

local function startPvp(a, b2, deckA, deckB)
	local pa, pb = profiles[a], profiles[b2]
	local da, db = resolveDeck(pa, deckA), resolveDeck(pb, deckB)
	if not da or not db then return "デッキが作れません" end
	countBattle(a, pa); countBattle(b2, pb)
	local b = { pvp = true, p1 = a, p2 = b2, t = os.clock(), running = false, rewarded = false, deadline = os.clock() + C.PVP_TURN_SEC }
	b.B = Battle.newPvp({ cards1 = da.cards, types1 = da.types, name1 = pnameOf(a), cards2 = db.cards, types2 = db.types, name2 = pnameOf(b2), rng = rng, step = stepFor(b) })
	b.B.kiraSets = { p1 = kiraSet(pa), p2 = kiraSet(pb) }
	battles[a] = b; battles[b2] = b
	broadcast(b)
	return nil
end
-- 対戦中に抜けたら、のこった人の勝ち
local function leaveBattle(player)
	local b = battles[player]
	if not b then return end
	if b.pvp and b.B.phase ~= "over" then
		b.quit = player
		if b.running then return end -- 動いている処理が終わったところで降参あつかい
		afterAct(b)
	end
	battles[player] = nil
end

-- ---------- トレード（同じサーバーの人と） ----------
local tradeSeq = 0
local pname = pnameOf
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
	if C.tradeCheck(D, pa.cards, ga, pa.kira) or C.tradeCheck(D, pb.cards, gb, pb.kira) then return closeTrade(t, "カードが変わったので、トレードを取り消しました") end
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
			local q = profiles[pl]
			local medals = 0
			for _, qq in ipairs(C.QUESTS) do if qq.src == "pack" and C.questProgress(D, qq, q) >= qq.g then medals = medals + 1 end end
			table.insert(list, { uid = pl.UserId, name = pname(pl), marks = C.passMarks(passOf[q]) .. string.rep("🏅", medals), fav = q.fav, favKira = q.fav and C.kiraOf(q, q.fav) > 0 or false, kinds = kindsOf(q), kiras = kirasOf(q), open = accepts(pl, player), busy = tradeOf[pl] ~= nil or battles[pl] ~= nil })
		end
	end
	return { players = list, left = tradesLeft(p), log = p.tradeLog }
end
-- お気に入りカード（「みんな」で名前のとなりに飾る）
function actions.setFav(player, p, id)
	if type(id) ~= "string" or not D.cards[id] or (p.cards[id] or 0) < 1 then return { err = "?" } end
	p.fav = id
	dirty[player] = true
	return { ok = true }
end

-- 作った人だけ：テスト用に無料パックを満タンにする
function actions.devRefill(player, p)
	if game.CreatorType ~= Enum.CreatorType.User or player.UserId ~= game.CreatorId then return { err = "?" } end
	p.packBase = os.time() - C.PACK_INTERVAL * C.PACK_MAX
	dirty[player] = true
	return { ok = true }
end

-- 音の設定（BGM・効果音のON/OFFと音量 0〜10）
function actions.setSound(player, p, v)
	if type(v) ~= "table" then return { err = "?" } end
	local function lv(x) x = tonumber(x); if not x or x ~= x then return 7 end return math.max(0, math.min(10, math.floor(x))) end
	p.snd = { bgm = lv(v.bgm), se = lv(v.se), bgmOn = v.bgmOn ~= false, seOn = v.seOn ~= false, lang = (v.lang == "en" or v.lang == "ja") and v.lang or nil }
	dirty[player] = true
	return { ok = true }
end

-- 同じサーバーの人の図鑑を見る
function actions.peekBook(player, p, uid)
	local target = findPlayer(tonumber(uid))
	if not target or not profiles[target] then return { err = "その人は見つかりません" } end
	local cards = {}
	for id, k in pairs(profiles[target].cards) do if k > 0 and D.cards[id] then cards[id] = k end end
	local kira = {}
	for id in pairs(cards) do if C.kiraOf(profiles[target], id) > 0 then kira[id] = true end end
	return { name = pname(target), cards = cards, kira = kira, fav = profiles[target].fav }
end

-- ランキング（上位10人）。DataStore を使いすぎないよう60秒ためておく
local rankCache, nameCache = {}, {}
local function nameOf(uid)
	if nameCache[uid] then return nameCache[uid] end
	local pl = findPlayer(uid)
	local n = pl and pname(pl)
	if not n then
		local ok, r = pcall(function() return Players:GetNameFromUserIdAsync(uid) end)
		n = ok and r or "？？？"
	end
	if pl and profiles[pl] then
		n = n .. C.passMarks(passOf[profiles[pl]])
	elseif badgeStore then
		local ok, b = pcall(function() return badgeStore:GetAsync("b_" .. uid) end)
		if ok and type(b) == "table" then n = n .. C.passMarks(b) end
	end
	nameCache[uid] = n
	return n
end
function actions.ranking(player, p, kind)
	if not rankStores[kind] then return { err = "?" } end
	pcall(pushRank, player, p)
	local c = rankCache[kind]
	if not c or os.clock() - c.t > 60 then
		local ok, page = pcall(function() return rankStores[kind]:GetSortedAsync(false, 10):GetCurrentPage() end)
		if not ok then return { err = "ランキングを読み込めませんでした" } end
		local list = {}
		for i, e in ipairs(page) do
			local uid = tonumber(e.key)
			list[i] = { name = uid and nameOf(uid) or "？？？", v = e.value, uid = uid }
		end
		c = { t = os.clock(), list = list }
		rankCache[kind] = c
	end
	local list = {}
	for i, e in ipairs(c.list) do list[i] = { name = e.name, v = e.v, me = e.uid == player.UserId } end
	return { list = list, mine = rankValues(p)[kind] }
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
	requests[target] = { from = player, t = os.clock(), kind = "trade" }
	tradeEvt:FireClient(target, "request", { uid = player.UserId, name = pname(player), kind = "trade" })
	return { ok = true }
end
function actions.tradeAnswer(player, p, uid, yes)
	local r = requests[player]
	requests[player] = nil
	if not r or r.kind ~= "trade" or r.from.UserId ~= tonumber(uid) or os.clock() - r.t > 60 then return { err = "申し込みの時間が切れました" } end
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
	local why = C.tradeCheck(D, p.cards, clean, p.kira)
	if why then return { err = why } end
	t.offer[player] = clean
	t.ok = {}; t.state = "open"; t.ver = t.ver + 1 -- 変えたらOKはやり直し
	pushTrade(t)
	return {}
end
function actions.tradeOk(player, p)
	local t = tradeOf[player]
	if not t or t.state ~= "open" then return { err = "?" } end
	if C.tradeCount(t.offer[t.a]) + C.tradeCount(t.offer[t.b]) == 0 then return { err = "カードを選んでね" } end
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

-- ---------- 対戦の申し込み（同じサーバーの人と） ----------
local DECK_KEYS = { my = true, my1 = true, my2 = true, my3 = true, blaze = true, storm = true, night = true }
function actions.pvpRequest(player, p, uid, deckKey)
	local target = findPlayer(tonumber(uid))
	if not target or target == player or not profiles[target] then return { err = "その人は見つかりません" } end
	if battles[player] and battles[player].pvp then return { err = "対戦中です" } end
	if tradeOf[player] then return { err = "トレード中です" } end
	if not accepts(target, player) then return { err = "その人はいま申し込みを受け付けていません" } end
	if tradeOf[target] or battles[target] then return { err = "その人はいまいそがしいようです" } end
	if not resolveDeck(p, DECK_KEYS[deckKey] and deckKey or "blaze") then return { err = "デッキが作れません" } end
	requests[target] = { from = player, t = os.clock(), kind = "battle", deck = DECK_KEYS[deckKey] and deckKey or "blaze" }
	tradeEvt:FireClient(target, "request", { uid = player.UserId, name = pname(player), kind = "battle" })
	return { ok = true }
end
function actions.pvpAnswer(player, p, uid, yes, deckKey)
	local r = requests[player]
	requests[player] = nil
	if not r or r.kind ~= "battle" or r.from.UserId ~= tonumber(uid) or os.clock() - r.t > 60 then return { err = "申し込みの時間が切れました" } end
	local from = r.from
	if not yes then tradeEvt:FireClient(from, "declined", pname(player)); return {} end
	if not profiles[from] or battles[from] or battles[player] or tradeOf[from] or tradeOf[player] then return { err = "対戦を始められませんでした" } end
	local why = startPvp(from, player, r.deck, DECK_KEYS[deckKey] and deckKey or "blaze")
	if why then return { err = why } end
	return { ok = true }
end

-- ---------- フレンドへのプレゼント（1日1枚・ダブりだけ） ----------
-- 相手がオフラインでも届くよう、プレゼントは「ポスト」用の DataStore に入れておく
local mail
pcall(function() mail = DataStoreService:GetDataStore("GenjuMail_v1") end)
local friendCache = {} -- [player] = { t, list }
local function friendsOf(player)
	local c = friendCache[player]
	if c and os.clock() - c.t < 60 then return c.list end
	local list = {}
	local ok = pcall(function()
		local pages = Players:GetFriendsAsync(player.UserId)
		for _ = 1, 4 do
			for _, f in ipairs(pages:GetCurrentPage()) do
				table.insert(list, { uid = f.Id, name = (f.DisplayName and f.DisplayName ~= f.Username) and (f.DisplayName .. "(@" .. f.Username .. ")") or f.Username, online = f.IsOnline })
			end
			if pages.IsFinished then break end
			pages:AdvanceToNextPageAsync()
		end
	end)
	if not ok then return c and c.list or {} end
	friendCache[player] = { t = os.clock(), list = list }
	return list
end
local function giftLog(p, e)
	p.giftLog = p.giftLog or {}
	table.insert(p.giftLog, 1, e)
	while #p.giftLog > 20 do table.remove(p.giftLog) end
end
local function receiveGifts(player, list)
	local p = profiles[player]
	if not p or #list == 0 then return end
	for _, g in ipairs(list) do
		if D.cards[g.id] then
			p.cards[g.id] = (p.cards[g.id] or 0) + 1
			giftLog(p, { t = g.t, from = g.from, id = g.id })
		end
	end
	p.stats.giftsGot = (p.stats.giftsGot or 0) + #list
	dirty[player] = true
	task.spawn(save, player)
	tradeEvt:FireClient(player, "gifts", { list = list, profile = view(p) })
end
-- ポストからプレゼントを取り出す（取り出したら空にする）
local function checkMail(player)
	if not mail or not profiles[player] then return end
	local got = {}
	pcall(function()
		mail:UpdateAsync("m_" .. player.UserId, function(old)
			got = type(old) == "table" and old or {}
			return {}
		end)
	end)
	receiveGifts(player, got)
end
function actions.friends(player, p)
	dailyCheck(p)
	-- 同じサーバーにいるフレンドだけ（全員だと多すぎて探せない）
	local here = {}
	for _, f in ipairs(friendsOf(player)) do if findPlayer(f.uid) then table.insert(here, f) end end
	return { friends = here, left = C.GIFT_PER_DAY - (p.daily.gifts or 0), log = p.giftLog or {} }
end
function actions.gift(player, p, uid, id)
	uid = tonumber(uid)
	dailyCheck(p)
	if (p.daily.gifts or 0) >= C.GIFT_PER_DAY then return { err = "プレゼントは1日" .. C.GIFT_PER_DAY .. "回までです" } end
	if type(id) ~= "string" or not D.cards[id] then return { err = "?" } end
	if (p.cards[id] or 0) < C.GIFT_MIN_OWN then return { err = "プレゼントできるのは3枚以上持っているカードだけです" } end
	if (p.cards[id] or 0) - C.kiraOf(p, id) < 1 then return { err = "キラ版はプレゼントできません" } end
	local friend
	for _, f in ipairs(friendsOf(player)) do if f.uid == uid then friend = f end end
	if not friend then return { err = "フレンドにだけプレゼントできます" } end
	if not findPlayer(uid) then return { err = "同じサーバーにいるフレンドにだけプレゼントできます" } end
	p.cards[id] = p.cards[id] - 1
	p.daily.gifts = (p.daily.gifts or 0) + 1
	local g = { from = pname(player), id = id, t = os.time() }
	local target = findPlayer(uid)
	if target and profiles[target] then
		receiveGifts(target, { g })
	else
		local ok, full = false, false
		if mail then
			ok = pcall(function()
				mail:UpdateAsync("m_" .. uid, function(old)
					old = type(old) == "table" and old or {}
					if #old >= 30 then full = true; return nil end
					table.insert(old, g)
					return old
				end)
			end)
		end
		if not ok or full then
			p.cards[id] = p.cards[id] + 1; p.daily.gifts = p.daily.gifts - 1 -- とどけられなかったので返す
			return { err = full and "相手のポストがいっぱいです" or "送れませんでした。あとで試してね" }
		end
	end
	giftLog(p, { t = g.t, to = friend.name, id = id })
	p.stats.giftsSent = (p.stats.giftsSent or 0) + 1
	dirty[player] = true
	task.spawn(save, player)
	return { ok = true, to = friend.name }
end
task.spawn(function()
	while true do
		task.wait(60)
		for _, pl in ipairs(Players:GetPlayers()) do task.spawn(checkMail, pl) end
	end
end)

-- Roblox のバッジ：条件を満たしたら自動で配る（id が 0 のバッジはとばす）
local BadgeService = game:GetService("BadgeService")
local badgeTried = setmetatable({}, { __mode = "k" }) -- [player] = { key = true }（1回の参加で1回だけためす）
local function checkBadges(player, p)
	if not p or not p.stats then return end
	p.rb = type(p.rb) == "table" and p.rb or {}
	local tried = badgeTried[player] or {}
	badgeTried[player] = tried
	for _, b in ipairs(C.BADGES) do
		if (b.id or 0) > 0 and not p.rb[b.key] and not tried[b.key] then
			local ok, met = pcall(b.test, p, D)
			if ok and met then
				tried[b.key] = true
				task.spawn(function()
					local okA, got = pcall(function() return BadgeService:AwardBadge(player.UserId, b.id) end)
					if okA and got then p.rb[b.key] = true; dirty[player] = true end
				end)
			end
		end
	end
end
if _G.GENJU_TEST then _G.GENJU_TEST.checkBadges = checkBadges end

api.OnServerInvoke = function(player, action, arg1, arg2)
	if tooFast(player, "api", 8) then return { err = "ちょっと待ってね" } end
	local p = profiles[player]
	local t0 = os.clock()
	while not p and os.clock() - t0 < 15 do task.wait(0.2); p = profiles[player] end
	if not p then return { err = "データを読み込めませんでした" } end
	local f = actions[action]
	if type(f) ~= "function" then return { err = "?" } end
	local ok, res = pcall(f, player, p, arg1, arg2)
	if not ok then warn("[genju] " .. tostring(res)); res = { err = "エラーが起きました" } end
	res = res or {}
	pcall(checkBadges, player, p)
	-- 季節のイベントのプレゼント（1年に1回、自動）
	local evs, year = C.eventsAt()
	for _, e in ipairs(evs) do
		if e.gift then
			p.evGift = type(p.evGift) == "table" and p.evGift or {}
			local k = e.key .. year
			if not p.evGift[k] then
				p.evGift[k] = true
				p.coins = math.min(C.MAX_COINS, p.coins + (e.gift.c or 0))
				p.tickets.prem = (p.tickets.prem or 0) + (e.gift.prem or 0)
				dirty[player] = true
				res.evGift = { n = e.n, icon = e.icon, r = e.gift }
			end
		end
	end
	res.profile = view(p)
	return res
end

-- ---------- ゲームパス ----------
local MarketplaceService = game:GetService("MarketplaceService")
local function passKey(id) for _, ps in ipairs(C.PASSES) do if ps.id == id and id > 0 then return ps.key end end end
local function saveBadges(player, t)
	if not badgeStore then return end
	pcall(function() badgeStore:SetAsync("b_" .. player.UserId, t) end)
end
local function checkPasses(player)
	local p = profiles[player]
	if not p then return end
	local t = {}
	for _, ps in ipairs(C.PASSES) do
		if ps.id > 0 then
			local ok, own = pcall(function() return MarketplaceService:UserOwnsGamePassAsync(player.UserId, ps.id) end)
			if ok and own then t[ps.key] = true end
		end
	end
	passOf[p] = t
	if next(t) then saveBadges(player, t) end
	nameCache[player.UserId] = nil
end
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, id, bought)
	local key = passKey(id)
	local p = profiles[player]
	if not (bought and key and p) then return end
	passOf[p] = passOf[p] or {}
	passOf[p][key] = true
	saveBadges(player, passOf[p])
	nameCache[player.UserId] = nil
end)
function actions.passes(player, p)
	checkPasses(player)
	return {}
end

Players.PlayerAdded:Connect(function(player)
	profiles[player] = load(player)
	task.spawn(checkPasses, player)
	task.delay(5, checkMail, player) -- 画面の準備ができたころにプレゼントを確認
end)
for _, pl in ipairs(Players:GetPlayers()) do
	task.spawn(function() profiles[pl] = load(pl) end)
end
Players.PlayerRemoving:Connect(function(player)
	pcall(leaveBattle, player)
	save(player)
	if tradeOf[player] then closeTrade(tradeOf[player], "相手がいなくなりました") end
	requests[player] = nil; quizOf[player] = nil; catchOf[player] = nil; memOf[player] = nil
	profiles[player] = nil; dirty[player] = nil; battles[player] = nil; rankSent[player] = nil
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
