-- 幻獣覚醒：ゲームの設定と、サーバー・クライアント共通の計算
-- （Lua 5.1 でも動く書き方にしてあります。テスト用）
local C = {}

C.PACK_INTERVAL = 12 * 3600 -- 無料パックの回復時間（秒）
C.CPU_MISS = { easy = 0.2, mid = 0.05, hard = 0, legend = 0 } -- CPUの「うっかり」（エネルギーをちがう幻獣につける・弱い技を使う）
C.PACK_MAX = 2              -- 無料パックは最大2つまでたまる
C.START_COINS = 300         -- はじめてのプレゼント
-- ログインボーナス：ログインした日ごとに1マス進む（休んでもリセットしない）。7日目はプレミアム券
C.LOGIN_BONUS = { { c = 100 }, { c = 150 }, { c = 200 }, { c = 250 }, { c = 300 }, { c = 400 }, { prem = 1 } }
C.PRICE = { normal = 100, premium = 300 }
C.RT_MAX = 1 -- 交代に使うエネルギーの上限
C.MAX_TURNS = 60 -- これをこえたら引き分け（技でエネルギーを使うので長めに）
C.COIN_WIN = { easy = 30, mid = 50, hard = 80, legend = 150 }
-- 中級〜伝説級のCPUの力：ときどき、エネルギーを1ターンに2つつけられる（勝率のめやす：初級80%台・中級50%・上級30%台・伝説級10%）
C.CPU_EXTRA_EN = { mid = 0.15, hard = 0.4, legend = 0.3 } -- エネルギーをもう1つつける確率
C.COIN_FIRST_WIN = 50       -- その日はじめての勝利ボーナス
C.COIN_LOSE = 10
C.DECK_SIZE = 20
-- テストプレイ用：この名前のプレイヤーが次に入ったとき、1回だけコインをあげる
C.GRANTS = {
	{ id = "kaito_coin_1", name = "kaito_170307", coins = 3000 },
	{ id = "kaito_coin_2", name = "kaito_170307", coins = 50000 },
}
-- テストプレイ用：コインがいつも最大で、使っても減らない人
C.MAX_COINS = 9999999

-- ---------- コード（あいことば） ----------
-- 入れた人に1回だけ、自動でプレゼント。code は大文字。from / to は日時（os.time、なければいつでも）
C.CODES = {
	{ code = "GENJU", r = { c = 300 } },
	{ code = "THANKYOU", r = { prem = 1 } },
	{ code = "MERRYXMAS", r = { prem = 2 }, from = 1797260400, to = 1799247600 }, -- 12/15〜1/6（クリスマス）
}
function C.normCode(s) return (tostring(s or ""):upper():gsub("[%s%-_]", "")) end
-- 使えるコードなら そのコード、だめなら nil と理由
function C.findCode(s, t)
	local key = C.normCode(s)
	if key == "" then return nil, "コードを入れてね" end
	for _, k in ipairs(C.CODES) do
		if C.normCode(k.code) == key then
			if k.from and t < k.from then return nil, "このコードは、まだ使えません" end
			if k.to and t >= k.to then return nil, "このコードは、期限が切れています" end
			return k
		end
	end
	return nil, "コードがちがいます"
end

-- ---------- バッジ（Roblox のバッジ） ----------
-- id は Creator Hub で作ったバッジの番号。0 のあいだは配らない（自動でスキップ）
C.BADGES = {
	{ key = "pack1", id = 0, n = "はじめてのパック", test = function(p) return (p.stats.packs or 0) >= 1 end },
	{ key = "win1", id = 0, n = "はじめての勝利", test = function(p) return (p.stats.wins or 0) >= 1 end },
	{ key = "awaken1", id = 0, n = "覚醒の力", test = function(p) return (p.stats.awakens or 0) >= 1 end },
	{ key = "ssr", id = 0, n = "SSRゲット", test = function(p, D)
		for id, n in pairs(p.cards or {}) do if n > 0 and D.cards[id] and D.cards[id].r == "SSR" then return true end end
		return false
	end },
	{ key = "legend", id = 0, n = "伝説を超えた者", test = function(p) return ((p.stats.dw or {}).legend or 0) >= 1 end },
}
C.INFINITE_COINS = { "kaito_170307" }
-- テストプレイ用：ミニゲームの報酬が1日何回でももらえる人
C.MINIGAME_NOLIMIT = { "kaito_170307" }
-- テストプレイ用：期間限定パックを、始まる前から開けられる人（終わる日はみんなと同じ）
C.EARLY_ACCESS = { "kaito_170307" }
-- プレゼント：パックを開けたとき、かならず とくべつなパックが出る（上から順に1回ずつ）
-- force = "god"（キラキラパック）／"legend"（伝説のSSRパック）、premiumOnly = プレミアムパックのときだけ
C.LEGEND_GIFTS = {
	{ id = "kaito_god_3", name = "kaito_170307", force = "god" },
	{ id = "kaito_legend_5", name = "kaito_170307", force = "legend" },
	{ id = "kaito_god_2", name = "kaito_170307", force = "god" },
	{ id = "kaito_legend_4", name = "kaito_170307", force = "legend" },
	{ id = "kaito_god_1", name = "kaito_170307", force = "god" },
	{ id = "kaito_legend_3", name = "kaito_170307", force = "legend" },
	{ id = "kaito_legend_1", name = "kaito_170307", force = "legend", premiumOnly = true },
	{ id = "kaito_legend_2", name = "kaito_170307", force = "legend", premiumOnly = true },
}
C.DECK_MIN_MON = 8 -- 幻獣カード（どうぐ・場所いがい）は8枚以上

C.RATES = {
	normal = { { "N", 60 }, { "R", 27 }, { "SR", 10 }, { "SSR", 3 } },
	premium = { { "N", 49 }, { "R", 25 }, { "SR", 20 }, { "SSR", 6 } },
}
C.RORDER = { N = 0, R = 1, SR = 2, SSR = 3 }
C.ELEMENTS = { "fire", "water", "grass", "thunder", "light", "dark" }
C.EL = {
	fire = { n = "火", color = { 255, 112, 67 } },
	water = { n = "水", color = { 66, 165, 245 } },
	grass = { n = "草", color = { 102, 187, 106 } },
	thunder = { n = "雷", color = { 255, 213, 79 } },
	light = { n = "光", color = { 255, 241, 200 } },
	dark = { n = "闇", color = { 149, 117, 205 } },
	any = { n = "無", color = { 220, 220, 220 } },
}
-- a が b に強い（b の弱点が a）
C.ADV = { fire = "grass", grass = "thunder", thunder = "water", water = "fire", light = "dark", dark = "light" }
function C.weakOf(el)
	for k, v in pairs(C.ADV) do
		if v == el then return k end
	end
end

C.FX = {
	heal = "自分のHPを%d回復",
	healAll = "自分の幻獣全員のHPを%d回復",
	draw = "山札からカードを%d枚引く",
	coin = "コインを投げてオモテならダメージ+%d",
	snipe = "相手のベンチ全員にも%dダメージ",
}

-- rng(n) は 1..n の整数、rng() は 0..1 の小数を返す関数
local function pick(rng, list) return list[rng(#list)] end

function C.rollRarity(rng, kind)
	local x = rng() * 100
	for _, rp in ipairs(C.RATES[kind]) do
		x = x - rp[2]
		if x < 0 then return rp[1] end
	end
	return "N"
end

-- パックに入るカードをレア度ごとに分ける（プレミアムはどのパックのカードも出る）
function C.packPool(D, kind, pack)
	local byR = {}
	for _, c in ipairs(D.list) do
		if not pack or c.pk == pack then
			byR[c.r] = byR[c.r] or {}
			table.insert(byR[c.r], c.id)
		end
	end
	return byR
end

function C.validPack(D, pack)
	for _, k in ipairs(D.packs) do if k.id == pack then return true end end
	return false
end

-- パックは時間交代制：D.packs の順に ROTATE_SEC ずつ交代してくり返す
-- 返り値：いまのパックID, つぎのパックID, 交代までののこり秒
C.ROTATE_SEC = 3 * 3600
-- 期間限定のパック（limited）は交代に入らない。期間中は、ずっとそのパックが並ぶ
function C.limitedAt(D, t)
	for _, k in ipairs(D.packs) do
		if k.limited and t >= k.from and t < k.to then return k end
	end
end
function C.rotation(D)
	local r = {}
	for _, k in ipairs(D.packs) do if not k.limited then table.insert(r, k) end end
	return r
end
function C.packAt(D, t, early)
	local r = C.rotation(D)
	local n = #r
	local i = math.floor(t / C.ROTATE_SEC) % n + 1
	local lim = C.limitedAt(D, t)
	if not lim and early then -- 先行テストの人：これから始まる限定パックを先に出す
		for _, k in ipairs(D.packs) do if k.limited and t < k.to then lim = k; break end end
	end
	if lim then
		local j = math.floor(lim.to / C.ROTATE_SEC) % n + 1 -- 期間が終わったあとに並ぶパック
		return lim.id, r[j].id, lim.to - t, lim
	end
	return r[i].id, r[i % n + 1].id, C.ROTATE_SEC - (t % C.ROTATE_SEC)
end
-- 限定パックのカードか（期間外は交換所にも出さない）
function C.isLimitedCard(D, c)
	for _, k in ipairs(D.packs) do if k.limited and k.id == c.pk then return true end end
	return false
end

function C.drawPack(D, rng, kind, pack)
	local byR = C.packPool(D, kind, pack)
	local out = {}
	for i = 1, 5 do
		local r = C.rollRarity(rng, kind)
		if i == 5 and kind == "normal" and r == "N" then r = "R" end -- 5枚目はR以上
		out[i] = pick(rng, byR[r])
	end
	return out
end

-- 天井：SR以上が出ないまま10パック目ならSR確定、SSRが出ないまま50パック目ならSSR確定
C.PITY_SR = 10
C.PITY_SSR = 50
C.KIRA_RATE = { normal = 0.05, premium = 0.10 } -- キラ版が出る確率（1枚ごと）
C.GOD_RATE = 0.001 -- 5枚すべてSR以上の「キラキラパック」
C.SSR_PACK_RATE = 0.0001 -- 5枚すべてSSRの「伝説のSSRパック」（1万パックに1回）
C.SELL = { N = 5, R = 15, SR = 40, SSR = 100 }      -- ダブり（3枚目から）をコインに
C.EXCH = { N = 60, R = 150, SR = 500, SSR = 2000 }  -- カード交換所（SSRは高め）
-- 交換所は時間交代制：EXCH_SEC ごとに6枚が入れかわる（みんな同じ6枚）。1枚ずつ、その回に1回だけ交換できる
-- 8枚：1・2枚目 N、3〜5枚目 R、6枚目 SR（たまにR）、7枚目 SR、8枚目 SR（ときどきSSR！）
C.EXCH_SEC = 3 * 3600
C.EXCH_SLOTS = { { N = 1 }, { N = 1 }, { R = 1 }, { R = 1 }, { R = 1 }, { SR = 0.8, R = 0.2 }, { SR = 1 }, { SSR = 0.25, SR = 0.75 } }
function C.exchangeAt(D, t)
	local slot = math.floor(t / C.EXCH_SEC)
	local seed = (slot * 7919 + 104729) % 2147483647
	local function rnd() seed = (seed * 16807) % 2147483647; return seed / 2147483647 end
	for _ = 1, 4 do rnd() end
	local byR = {}
	for _, c in ipairs(D.list) do if not C.isLimitedCard(D, c) then byR[c.r] = byR[c.r] or {}; table.insert(byR[c.r], c.id) end end
	local ids, used = {}, {}
	for _, w in ipairs(C.EXCH_SLOTS) do
		local u, r = rnd(), nil
		for _, rr in ipairs({ "SSR", "SR", "R", "N" }) do
			if w[rr] then
				if u < w[rr] then r = rr; break end
				u = u - w[rr]
			end
		end
		r = r or "N"
		local pool = byR[r] or {}
		local id
		for _ = 1, 20 do id = pool[math.floor(rnd() * #pool) + 1]; if not used[id] then break end end
		used[id] = true
		table.insert(ids, id)
	end
	return ids, slot, C.EXCH_SEC - (t % C.EXCH_SEC)
end

-- pity = { sr = SR以上が出ていないパック数, ssr = SSRが出ていないパック数 }（書きかえる）
-- 返り値：カードIDの配列, 情報 { god = true / pity = "SR" / "SSR" }
function C.openPack(D, rng, kind, pity, pack, force)
	local byR = C.packPool(D, kind, pack)
	local info = {}
	local ids
	local roll = rng()
	if force == "legend" then roll = 0 end -- プレゼント：かならず伝説のSSRパック
	if force == "god" then roll = C.SSR_PACK_RATE end -- プレゼント：かならずキラキラパック
	if roll < C.SSR_PACK_RATE then
		ids = {}
		for i = 1, 5 do ids[i] = pick(rng, byR.SSR) end
		info.god = true; info.legend = true
	elseif roll < C.SSR_PACK_RATE + C.GOD_RATE then
		ids = {}
		for i = 1, 5 do ids[i] = pick(rng, (rng() < 0.2) and byR.SSR or byR.SR) end
		-- SSRが1枚もなければ、1枚はSSRにする（SSR1枚以上確定）
		local hasSSR = false
		for _, id in ipairs(ids) do if D.cards[id].r == "SSR" then hasSSR = true end end
		if not hasSSR then ids[math.floor(rng() * 5) + 1] = pick(rng, byR.SSR) end
		info.god = true
	else
		ids = C.drawPack(D, rng, kind, pack)
	end
	local best = 0
	for _, id in ipairs(ids) do best = math.max(best, C.RORDER[D.cards[id].r]) end
	if best < 3 and (pity.ssr or 0) + 1 >= C.PITY_SSR then
		ids[5] = pick(rng, byR.SSR); best = 3; info.pity = "SSR"
	elseif best < 2 and (pity.sr or 0) + 1 >= C.PITY_SR then
		ids[5] = pick(rng, byR.SR); best = 2; info.pity = "SR"
	end
	-- キラ版：1枚ごとに抽選（強さは同じで、見た目だけ特別）
	info.kira = {}
	for i = 1, #ids do info.kira[i] = rng() < (C.KIRA_RATE[kind] or 0) end
	pity.sr = (best >= 2) and 0 or ((pity.sr or 0) + 1)
	pity.ssr = (best >= 3) and 0 or ((pity.ssr or 0) + 1)
	return ids, info
end

-- 3枚目からのダブり：{ {id, 枚数}, ... }, 合計コイン
-- キラ版の枚数（持っている枚数より多くはならない）
function C.kiraOf(p, id) return math.min((p.kira and p.kira[id]) or 0, (p.cards and p.cards[id]) or 0) end

-- キラ版は売らない：2枚とキラ版は残す
function C.dupes(D, owned, kira)
	kira = kira or {}
	local list, total = {}, 0
	for _, c in ipairs(D.list) do
		local k = (owned[c.id] or 0) - math.max(2, kira[c.id] or 0)
		if k > 0 then table.insert(list, { c.id, k }); total = total + k * C.SELL[c.r] end
	end
	return list, total
end

function C.isBasic(D, id) local c = D.cards[id]; return c and not c.item and not c.field and not c.from end
function C.isMon(D, id) local c = D.cards[id]; return c and not c.item and not c.field end

-- デッキに多い属性を2つまで
function C.suggestTypes(D, cards)
	local cnt = {}
	for id, n in pairs(cards) do
		local c = D.cards[id]
		if c and c.el and not c.field then cnt[c.el] = (cnt[c.el] or 0) + n end
	end
	local arr = {}
	for el, n in pairs(cnt) do table.insert(arr, { el, n }) end
	table.sort(arr, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
	local t = {}
	for i = 1, math.min(2, #arr) do t[i] = arr[i][1] end
	return t
end

-- 持っているカードから20枚のおまかせデッキを作る。作れなければ nil
-- 2つの属性（＋どうぐ）だけで組み、いちばん強くなる属性の組み合わせを選ぶ
local function buildAuto(D, owned, ok)
	local pool = {}
	for _, c in ipairs(D.list) do
		if (owned[c.id] or 0) > 0 and ok(c) then table.insert(pool, c) end
	end
	local function score(c) return C.RORDER[c.r] * 1000 + (c.hp or 0) end
	table.sort(pool, function(a, b) return score(a) > score(b) end)
	local cards, n, mons, total = {}, 0, 0, 0
	local function add(c, limit)
		local have = cards[c.id] or 0
		local k = math.min(2, owned[c.id]) - have
		k = math.min(k, limit - n)
		if k > 0 then
			cards[c.id] = have + k; n = n + k
			if not c.item and not c.field then mons = mons + k; total = total + score(c) * k end
		end
	end
	for _, c in ipairs(pool) do if C.isBasic(D, c.id) then add(c, 14) end end
	if n == 0 then return nil end
	for _, c in ipairs(pool) do if c.from and cards[c.from] then add(c, 18) end end
	for _, c in ipairs(pool) do if c.item or c.field then add(c, 20) end end
	for _, c in ipairs(pool) do if C.isBasic(D, c.id) then add(c, 20) end end
	if n < C.DECK_SIZE or mons < C.DECK_MIN_MON then return nil end
	return { cards = cards, types = C.suggestTypes(D, cards) }, total
end

function C.autoDeck(D, owned)
	local els = {}
	for e in pairs(C.EL) do if e ~= "any" then table.insert(els, e) end end
	table.sort(els)
	local best, bestScore
	for i = 1, #els do
		for j = i, #els do
			local e1, e2 = els[i], els[j]
			local deck, sc = buildAuto(D, owned, function(c)
				if c.item then return true end
				return c.el == e1 or c.el == e2
			end)
			if deck and (not bestScore or sc > bestScore) then best, bestScore = deck, sc end
		end
	end
	if best then return best end
	-- カードが少ないうちは、属性をまぜてでも作る
	return (buildAuto(D, owned, function() return true end))
end

-- ---------- クエスト ----------
-- src: daily（その日の数）/ stats（ずっとの数）/ dw（難易度別の勝利）/ kinds（図鑑の種類）/ ssr（SSRの種類）/ deck（マイデッキ完成）
-- r: c = コイン、prem = プレミアムパック券
C.QUESTS = {
	{ id = "d_login",  cat = "daily",  i = "📅", t = "今日ログインする",             src = "daily", key = "login",   g = 1, r = { c = 20 } },
	{ id = "d_pack",   cat = "daily",  i = "🎴", t = "パックを1回開ける",            src = "daily", key = "packs",   g = 1, r = { c = 30 } },
	{ id = "d_battle", cat = "daily",  i = "⚔️", t = "バトルに1回挑戦する",          src = "daily", key = "battles", g = 1, r = { c = 30 } },
	{ id = "d_ko",     cat = "daily",  i = "💥", t = "相手の幻獣を3体倒す",        src = "daily", key = "kos",     g = 3, r = { c = 30 } },
	{ id = "d_win",    cat = "daily",  i = "🏆", t = "バトルで2回勝つ",              src = "daily", key = "wins",    g = 2, r = { c = 60 } },
	{ id = "q_win1",   cat = "normal", i = "🏆", t = "初めてバトルに勝つ",          src = "stats", key = "wins",    g = 1, r = { prem = 1 } },
	{ id = "q_win5",   cat = "normal", i = "⚔️", t = "バトルで5回勝つ",              src = "stats", key = "wins",    g = 5, r = { c = 200 } },
	{ id = "q_win20",  cat = "normal", i = "⚔️", t = "バトルで20回勝つ",             src = "stats", key = "wins",    g = 20, r = { prem = 2 } },
	{ id = "q_mid",    cat = "normal", i = "🦉", t = "中級のCPUに勝つ",              src = "dw",    key = "mid",     g = 1, r = { prem = 1 } },
	{ id = "q_hard",   cat = "normal", i = "🐉", t = "上級のCPUに勝つ",              src = "dw",    key = "hard",    g = 1, r = { prem = 2 } },
	{ id = "q_legend", cat = "normal", i = "👑", t = "伝説級のCPUに勝つ",            src = "dw",    key = "legend",  g = 1, r = { prem = 5 } },
	{ id = "q_deck",   cat = "normal", i = "🃏", t = "マイデッキを作って保存する",    src = "deck",  key = "deck",    g = 1, r = { c = 100 } },
	{ id = "q_awake",  cat = "normal", i = "✨", t = "バトルで幻獣を覚醒させる",      src = "stats", key = "awakens", g = 1, r = { c = 100 } },
	{ id = "q_item",   cat = "normal", i = "🎒", t = "どうぐカードを5回使う",        src = "stats", key = "items",   g = 5, r = { c = 100 } },
	{ id = "q_ssr",    cat = "normal", i = "💎", t = "SSRカードを手に入れる",        src = "ssr",   key = "ssr",     g = 1, r = { c = 100 } },
	{ id = "q_kind20", cat = "normal", i = "📖", t = "図鑑を20種類うめる",           src = "kinds", key = "kinds",   g = 20, r = { c = 150 } },
	{ id = "q_kind40", cat = "normal", i = "📖", t = "図鑑を40種類うめる",           src = "kinds", key = "kinds",   g = 40, r = { prem = 1 } },
	{ id = "q_kindHalf", cat = "normal", i = "📖", t = "図鑑を半分（51種類）うめる",  src = "kinds", key = "kinds",   g = 51, r = { prem = 1 } },
	{ id = "q_kind75", cat = "normal", i = "📖", t = "図鑑を77種類うめる",            src = "kinds", key = "kinds",   g = 77, r = { prem = 2 } },
	{ id = "q_kindAll", cat = "normal", i = "👑", t = "図鑑をコンプリートする",       src = "kinds", key = "kinds",   g = 138, r = { prem = 3 } },
	{ id = "q_pk_base", cat = "normal", i = "🏅", t = "はじまりのパックを全部集める", src = "pack", key = "base",   g = 74, r = { prem = 2 } },
	{ id = "q_pk_tsuki", cat = "normal", i = "🏅", t = "月影と雷鳴パックを全部集める", src = "pack", key = "tsuki", g = 28, r = { prem = 2 } },
	{ id = "q_pk_yuki", cat = "normal", i = "🏅", t = "氷と雪の王国パックを全部集める", src = "pack", key = "yuki", g = 20, r = { prem = 2 } },
	{ id = "q_pk_xmas", cat = "normal", i = "🎄", t = "聖夜のプレゼントパックを全部集める", src = "pack", key = "xmas", g = 16, r = { prem = 2 } },
	{ id = "q_kira1",  cat = "normal", i = "🌈", t = "キラ版のカードを手に入れる",     src = "kiras", key = "kiras",  g = 1, r = { c = 100 } },
	{ id = "q_kira10", cat = "normal", i = "🌈", t = "キラ版を10種類集める",          src = "kiras", key = "kiras",  g = 10, r = { prem = 1 } },
	{ id = "q_kira30", cat = "normal", i = "🌈", t = "キラ版を30種類集める",          src = "kiras", key = "kiras",  g = 30, r = { prem = 2 } },
	{ id = "q_kiraAll", cat = "normal", i = "👑", t = "キラ図鑑をコンプリートする",    src = "kiras", key = "kiras",  g = 138, r = { prem = 5 } },
	{ id = "q_login3", cat = "normal", i = "📅", t = "3日ログインする",              src = "stats", key = "loginDays", g = 3, r = { c = 100 } },
	{ id = "q_login7", cat = "normal", i = "📅", t = "7日ログインする",              src = "stats", key = "loginDays", g = 7, r = { prem = 1 } },
}

function C.questProgress(D, q, p)
	if q.src == "daily" then
		if q.key == "login" then return 1 end
		return (p.daily and p.daily[q.key]) or 0
	elseif q.src == "stats" then return (p.stats and p.stats[q.key]) or 0
	elseif q.src == "dw" then return (p.stats and p.stats.dw and p.stats.dw[q.key]) or 0
	elseif q.src == "deck" then return (p.deck and p.deck.saved) and 1 or 0
	else
		local n = 0
		for _, c in ipairs(D.list) do
			local have = (p.cards[c.id] or 0) > 0
			if q.src == "kiras" then have = C.kiraOf(p, c.id) > 0
			elseif q.src == "pack" then have = have and c.pk == q.key
			elseif q.src == "ssr" then have = have and c.r == "SSR" end
			if have then n = n + 1 end
		end
		return n
	end
end

function C.questClaimed(q, p)
	if q.cat == "daily" then return (p.daily and p.daily.claimed and p.daily.claimed[q.id]) and true or false end
	return (p.claimed and p.claimed[q.id]) and true or false
end

function C.questState(D, q, p)
	if C.questClaimed(q, p) then return "claimed" end
	if C.questProgress(D, q, p) >= q.g then return "ready" end
	return "doing"
end

function C.rewardText(r)
	local t = {}
	if r.c then table.insert(t, "💰" .. r.c) end
	if r.prem then table.insert(t, "👑プレミアムパック券×" .. r.prem) end
	return table.concat(t, "・")
end

-- ---------- デッキ ----------
-- 正しいデッキなら nil、だめなら理由
function C.deckProblem(D, deck, owned)
	if type(deck) ~= "table" or type(deck.cards) ~= "table" then return "デッキがありません" end
	local n, basic, mons = 0, false, 0
	for id, k in pairs(deck.cards) do
		local c = D.cards[id]
		if not c or type(k) ~= "number" or k < 1 or k ~= math.floor(k) then return "おかしなカードがあります" end
		if k > 2 then return c.name .. "は2枚までです" end
		if k > (owned[id] or 0) then return c.name .. "が足りません" end
		if C.isBasic(D, id) then basic = true end
		if not c.item and not c.field then mons = mons + k end
		n = n + k
	end
	if n ~= C.DECK_SIZE then return "デッキは" .. C.DECK_SIZE .. "枚にしてね（いま" .. n .. "枚）" end
	if not basic then return "覚醒前の幻獣を1枚以上入れてね" end
	if mons < C.DECK_MIN_MON then return "幻獣カードは" .. C.DECK_MIN_MON .. "枚以上入れてね（いま" .. mons .. "枚）" end
	if type(deck.types) ~= "table" or #deck.types < 1 or #deck.types > 2 then return "エネルギーのタイプを1〜2つ選んでね" end
	for _, t in ipairs(deck.types) do if not C.EL[t] or t == "any" then return "エネルギーのタイプがおかしいです" end end
	return nil
end

function C.today(t)
	return os.date("!%Y-%m-%d", (t or os.time()) + 9 * 3600) -- 日本時間の日付
end

-- ---------- 自動イベント（毎年・毎週、日付が来たら自動で始まって終わる） ----------
-- md：毎年の日付（"月-日"、日本時間。to の日の終わりまで）、week：毎週の曜日（1=日 … 7=土）
-- mult：バトルとミニゲームのコインが何倍か。gift：期間中に1回だけもらえるプレゼント
C.EVENTS = {
	{ key = "newyear", icon = "🎍", n = "お正月イベント", md = { "01-01", "01-07" }, mult = 2, gift = { prem = 1 } },
	{ key = "valentine", icon = "💝", n = "バレンタインイベント", md = { "02-10", "02-14" }, mult = 2, gift = { c = 300 } },
	{ key = "spring", icon = "🌸", n = "春のお花見イベント", md = { "03-25", "04-07" }, mult = 1.5, gift = { c = 300 } },
	{ key = "gw", icon = "🎏", n = "ゴールデンウィークイベント", md = { "04-29", "05-05" }, mult = 2, gift = { prem = 1 } },
	{ key = "summer", icon = "🌻", n = "夏休みイベント", md = { "07-20", "08-31" }, mult = 1.5, gift = { prem = 1 } },
	{ key = "halloween", icon = "🎃", n = "ハロウィンイベント", md = { "10-25", "10-31" }, mult = 2, gift = { c = 300 } },
	{ key = "xmas", icon = "🎄", n = "クリスマスイベント", md = { "12-20", "12-25" }, mult = 2, gift = { prem = 1 } },
	{ key = "yearend", icon = "🔔", n = "年末イベント", md = { "12-28", "12-31" }, mult = 2, gift = { c = 300 } },
	{ key = "weekend", icon = "🎉", n = "週末ボーナス", week = { 7, 1 }, mult = 2 },
}
-- いま開いているイベント（日本時間）
function C.eventsAt(t)
	local d = os.date("!*t", (t or os.time()) + 9 * 3600)
	local md = string.format("%02d-%02d", d.month, d.day)
	local out = {}
	for _, e in ipairs(C.EVENTS) do
		local on = false
		if e.md then
			if e.md[1] <= e.md[2] then on = md >= e.md[1] and md <= e.md[2] else on = md >= e.md[1] or md <= e.md[2] end
		elseif e.week then
			for _, w in ipairs(e.week) do if d.wday == w then on = true end end
		end
		if on then table.insert(out, e) end
	end
	return out, d.year
end
-- コインの倍率（いちばん大きいもの）
function C.coinMult(t)
	local m = 1
	for _, e in ipairs(C.eventsAt(t)) do m = math.max(m, e.mult or 1) end
	return m
end
function C.boostCoin(coin, t) return math.floor((coin or 0) * C.coinMult(t) + 0.5) end

-- ---------- 対人戦・プレゼント ----------
C.PVP_PER_DAY = 3       -- 対人戦でコインがもらえるのは1日3回まで
C.COIN_PVP_WIN = 40
C.PVP_TURN_SEC = 60     -- 1回の操作の持ち時間（すぎると自動でターン終了）
-- ミニゲーム「幻獣ズームクイズ」：絵の一部を大きく見せて、だれか4択で当てる
C.QUIZ = { Q = 10, COIN = 10, PERFECT = 50, PER_DAY = 3, MIN_SEC = 0.8 }
C.QUIZ_ZOOM = { 2.5, 2.5, 2.5, 2.5, 3.2, 3.2, 3.2, 4, 4, 4 } -- 後の問題ほど大きく（むずかしく）
-- クイズの問題を作る（覚醒前の幻獣だけ。答えと同じ名前の選択肢は出さない）
function C.makeQuiz(D, rng)
	local pool = {}
	for _, c in ipairs(D.list) do if not c.item and not c.field and not c.from then table.insert(pool, c.id) end end
	local qs, used = {}, {}
	for i = 1, math.min(C.QUIZ.Q, #pool) do
		local id
		repeat id = pool[rng(#pool)] until not used[id]
		used[id] = true
		local ch, seen = { id }, { [id] = true }
		while #ch < 4 do
			local o = pool[rng(#pool)]
			if not seen[o] then seen[o] = true; table.insert(ch, o) end
		end
		for k = #ch, 2, -1 do local j = rng(k); ch[k], ch[j] = ch[j], ch[k] end
		qs[i] = { id = id, ch = ch, z = C.QUIZ_ZOOM[i] or 3, cx = 0.3 + rng() * 0.4, cy = 0.25 + rng() * 0.45 }
	end
	return qs
end
-- ミニゲーム「プレゼントキャッチ」：落ちてくるプレゼントを受け止める（💣は点が減る）
C.CATCH = { DUR = 30, N = 46, PTS = { p = 10, g = 50, b = -20 }, PER_DAY = 3, DIV = 4, MAX_COIN = 150, MIN_SEC = 24 }
-- 落ちてくる物の予定表（サーバーが作るので、とれる点の最大が決まる）
function C.makeCatch(rng)
	local list, D = {}, C.CATCH
	for i = 1, D.N do
		local u = rng()
		local kind = (u < 0.08) and "g" or (u < 0.3) and "b" or "p"
		local t = 1 + (i - 1) * (D.DUR - 4) / D.N + rng() * 0.3
		list[i] = { t = t, x = 0.08 + rng() * 0.84, k = kind, f = 2.4 - 0.9 * (t / D.DUR) } -- f：落ちるのにかかる秒（後ほど速い）
	end
	return list
end
-- とった物の番号から点を出す（同じ番号は1回だけ）
function C.catchScore(list, caught)
	local score, seen = 0, {}
	if type(caught) ~= "table" then return 0 end
	for _, i in ipairs(caught) do
		local d = (type(i) == "number") and list[i] or nil
		if d and not seen[i] then seen[i] = true; score = score + C.CATCH.PTS[d.k] end
	end
	return math.max(0, score)
end
function C.catchCoins(score) return math.min(C.CATCH.MAX_COIN, math.floor(score / C.CATCH.DIV)) end
-- ミニゲーム「神経衰弱」：16枚（8ペア）をめくって、同じ幻獣をそろえる
C.MEM = { PAIRS = 8, PER_DAY = 3, MIN_SEC = 8, BASE = 160, STEP = 5, MIN_COIN = 30, MAX_COIN = 120 }
-- めくった回数（2枚で1回）からもらえるコイン。いちばん少ない8回で💰120
function C.memCoins(moves) return math.max(C.MEM.MIN_COIN, math.min(C.MEM.MAX_COIN, C.MEM.BASE - moves * C.MEM.STEP)) end
-- 並べ方を作る（限定パックの期間は、そのパックのカードで遊ぶ）
function C.makeMem(D, rng, pack)
	local pool = {}
	for _, c in ipairs(D.list) do
		if pack then
			if c.pk == pack then table.insert(pool, c.id) end
		elseif not c.item and not c.field and not c.from and not C.isLimitedCard(D, c) then table.insert(pool, c.id) end
	end
	local pick, used = {}, {}
	while #pick < math.min(C.MEM.PAIRS, #pool) do
		local id = pool[rng(#pool)]
		if not used[id] then used[id] = true; table.insert(pick, id) end
	end
	local lay = {}
	for _, id in ipairs(pick) do table.insert(lay, id); table.insert(lay, id) end
	for k = #lay, 2, -1 do local j = rng(k); lay[k], lay[j] = lay[j], lay[k] end
	return lay
end
-- 正解の数からもらえるコイン
function C.quizCoins(n, total) return n * C.QUIZ.COIN + ((n == total and total > 0) and C.QUIZ.PERFECT or 0) end
C.GIFT_PER_DAY = 1      -- フレンドへのプレゼントは1日1枚
C.GIFT_MIN_OWN = 3      -- 3枚以上持っているカードだけ（デッキ用に2枚は残る）

-- ---------- ゲームパス（Robux。見た目だけで、強さは変わらない） ----------
-- id は Roblox で作ったパスの番号（0 のあいだは「準備中」）
C.PASSES = {
	{ key = "gold", id = 2108481621, n = "ゴールドフレームパス", i = "✨", t = "自分のカード（キラ版以外）の枠が、金色に光る特別な枠になります。\nランキングや「みんな」の名前に✨がつきます。" },
	{ key = "ouen", id = 2110249916, n = "応援パス", i = "💖", t = "ゲームを応援してくれた人のしるし。\nランキングや「みんな」の名前に💖がつきます。" },
}
function C.passMarks(passes)
	local s = ""
	if passes then for _, ps in ipairs(C.PASSES) do if passes[ps.key] then s = s .. ps.i end end end
	return s
end

-- ---------- トレード ----------
C.TRADE_MAX_CARDS = 5   -- 1回に出せる枚数
C.TRADE_PER_DAY = 5     -- 1日の回数
C.TRADE_CONFIRM = 3     -- 両方OKのあと成立までの秒数
C.TRADE_VAL = { N = 1, R = 3, SR = 10, SSR = 30 } -- 損得の目安
function C.tradeValue(D, offer)
	local v = 0
	for id, n in pairs(offer or {}) do local c = D.cards[id]; if c then v = v + C.TRADE_VAL[c.r] * n end end
	return v
end
function C.tradeCount(offer) local n = 0 for _, k in pairs(offer or {}) do n = n + k end return n end
-- 出せるかどうか。だめなら理由を返す（最後の1枚は出せない）
function C.tradeCheck(D, owned, offer, kira)
	kira = kira or {}
	if type(offer) ~= "table" then return "?" end
	local total = 0
	for id, n in pairs(offer) do
		if type(id) ~= "string" or not D.cards[id] then return "?" end
		if type(n) ~= "number" or n < 1 or n ~= math.floor(n) then return "?" end
		if (owned[id] or 0) - n < 1 then return D.cards[id].name .. "は最後の1枚なので出せません" end
		if (owned[id] or 0) - n < (kira[id] or 0) then return D.cards[id].name .. "のキラ版は出せません" end
		total = total + n
	end
	if total > C.TRADE_MAX_CARDS then return "1回に出せるのは" .. C.TRADE_MAX_CARDS .. "枚までです" end
	return nil
end
-- もらう価値が出す価値の半分より少ないと「損かも」
function C.tradeUnfair(D, give, get)
	local g = C.tradeValue(D, give)
	return g > 0 and C.tradeValue(D, get) * 2 < g
end

return C
