-- 幻獣覚醒：サーバー（セーブ・パック・コイン）
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local D = require(Shared:WaitForChild("CardData"))
local C = require(Shared:WaitForChild("Config"))

local api = Instance.new("RemoteFunction")
api.Name = "Api"
api.Parent = ReplicatedStorage

local store
local okStore = pcall(function() store = DataStoreService:GetDataStore("GenjuSave_v1") end)
if not okStore then store = nil end

local profiles = {}  -- [player] = データ
local dirty = {}
local battles = {}   -- [player] = { diff, t }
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

function actions.battleStart(player, p, diff)
	if not D.diffs[diff] then return { err = "?" } end
	dailyCheck(p)
	battles[player] = { diff = diff, t = os.clock() }
	p.stats.battles = (p.stats.battles or 0) + 1
	p.daily.battles = (p.daily.battles or 0) + 1
	dirty[player] = true
	return {}
end

-- 結果：win / lose / draw / surrender
function actions.battleEnd(player, p, res, info)
	local b = battles[player]
	battles[player] = nil
	if not b then return { coin = 0 } end
	dailyCheck(p)
	local coin, first = 0, false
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
	-- バトル中の記録（画面から送られてくるので、ありえる範囲におさめる）
	local function num(k, mx) local v = type(info) == "table" and tonumber(info[k]) or 0; return math.clamp(math.floor(v or 0), 0, mx) end
	local kos = num("kos", 20)
	p.stats.kos = (p.stats.kos or 0) + kos
	p.daily.kos = (p.daily.kos or 0) + kos
	p.stats.awakens = (p.stats.awakens or 0) + num("awakens", 10)
	p.stats.items = (p.stats.items or 0) + num("items", 20)
	p.coins = p.coins + coin
	dirty[player] = true
	return { coin = coin, first = first }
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
