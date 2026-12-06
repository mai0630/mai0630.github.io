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

local store
local okStore = pcall(function() store = DataStoreService:GetDataStore("GenjuSave_v1") end)
if not okStore then store = nil end

local profiles = {}  -- [player] = データ
local dirty = {}
local battles = {}   -- [player] = { B, diff, t, running, rewarded }
local rand = Random.new()
local function rng(n) if n then return rand:NextInteger(1, n) end return rand:NextNumber() end

local function fresh()
	return {
		cards = {}, coins = C.START_COINS,
		packBase = os.time() - C.PACK_INTERVAL * C.PACK_MAX,
		stats = { wins = 0, battles = 0, packs = 0, kos = 0, loginDays = 0, awakens = 0, items = 0, dw = { easy = 0, mid = 0, hard = 0 } },
		daily = { date = "", wins = 0, battles = 0, packs = 0, kos = 0, claimed = {} },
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
		daily = p.daily, claimed = p.claimed, tickets = p.tickets, deck = p.deck }
end

-- 日がかわったらデイリーをリセットし、ログイン日数を数える
local function dailyCheck(p)
	local t = C.today()
	if p.daily.date ~= t then
		p.daily = { date = t, wins = 0, battles = 0, packs = 0, kos = 0, claimed = {} }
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
