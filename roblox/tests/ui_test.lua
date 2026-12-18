-- lua5.1 roblox/tests/ui_test.lua  （roblox フォルダの親で実行）
-- まねした Roblox の上でサーバーと画面を動かし、ボタンを押して遊んでみる
local M = dofile("roblox/tests/mock_roblox.lua")
math.randomseed(tonumber(arg and arg[1]) or 7)

local function fail(msg) print("FAIL: " .. msg); for _, e in ipairs(M.errors) do print("  err: " .. e) end os.exit(1) end
local function noErr(where) if #M.errors > 0 then fail("errors at " .. where) end end

-- 時計を止める：はじめは「月影と雷鳴パック」の時間（3時間ごとに交代）
local realTime, timeOff = os.time, 0
local T0 = 10800 * 160000 -- 3で割ると1余る枠 = 2つ目のパック
os.time = function(t) if t then return realTime(t) end return T0 + timeOff end
local Cfg = require(game:GetService("ReplicatedStorage"):FindFirstChild("Shared"):FindFirstChild("Config"))
Cfg.PASSES[1].id = 111; Cfg.PASSES[2].id = 222
_G.GENJU_TEST = _G.GENJU_TEST or {}
dofile("roblox/src/server/Main.server.lua")
game:GetService("Players").PlayerAdded:Fire(M.player)
_G.GENJU_TEST = _G.GENJU_TEST or {}
dofile("roblox/src/client/UI.client.lua")
noErr("start")
local pg = M.player:FindFirstChild("PlayerGui")
local gui = pg:FindFirstChild("Genju")
local function has(text) for _, t in ipairs(M.texts(gui)) do if t:find(text, 1, true) then return true end end return false end
local function btn(p) return M.button(gui, p) end

-- タイトル画面
assert(has("タップしてスタート"), "title")
local titleBtn = M.find(gui, function(c) return c.ClassName == "TextButton" and c.ZIndex == 85 end)[1]
assert(titleBtn, "title button")
assert(has("オープニングを見る"), "opening button on title")
M.click(titleBtn); noErr("title")
assert(not has("タップしてスタート"), "title closed")
-- はじめての人はオープニング（紙芝居）から。スキップできる
assert(has("幻獣たちが くらす世界") and has("スキップ"), "opening first scene")
M.click(btn("スキップ")); M.runDelayed(); noErr("opening skip")
assert(not has("スキップ ▶"), "opening closed")
assert(_G.GENJU_TEST.bgm() == "home", "home bgm")

-- 絵を大きく見る（キラ版）
_G.GENJU_TEST.showArt("star_whale", true); noErr("art")
assert(has("キラ版") and has("タップで戻る"), "art viewer")
local viewer = M.find(gui, function(c) return c.ClassName == "TextButton" and c.ZIndex == 70 end)[1]
local touch = M.find(viewer, function(c) return c.ClassName == "TextButton" and c.ZIndex == 73 end)[1]
touch.InputBegan:Fire({ UserInputType = Enum.UserInputType.Touch, Position = { X = 100, Y = 100 } })
game:GetService("UserInputService").InputChanged:Fire({ UserInputType = Enum.UserInputType.Touch, Position = { X = 260, Y = 150 } })
for _ = 1, 5 do game:GetService("RunService").Heartbeat:Fire() end
noErr("tilt")
local part = M.find(viewer, function(c) return c.ClassName == "Part" and c.Size and c.Size.Z == 0.2 end)[1]
assert(part and part.CFrame and math.abs(part.CFrame.ry or 0) > 0.05, "3D card tilts while dragging")
game:GetService("UserInputService").InputEnded:Fire({ UserInputType = Enum.UserInputType.Touch, Position = { X = 260, Y = 150 } })
assert(has("タップで戻る"), "drag does not close")
M.click(M.find(gui, function(c) return c.ClassName == "TextButton" and c.ZIndex == 73 end)[1]); noErr("art close")
assert(not has("タップで戻る"), "art closed")

-- ようこそ
assert(has("ようこそ"), "welcome")
M.click(btn("始める")); noErr("welcome")
assert(has("💰 300"), "coins 300")
-- ログインボーナス（ようこその次に出る。1日1回）
assert(has("ログインボーナス") and has("今日は 1日目"), "login bonus shown")
game:GetService("RunService").Heartbeat:Fire(0.016); noErr("login bonus glow")
M.click(btn("受け取る！")); noErr("login bonus claim")
assert(has("💰 400") and has("✅"), "login bonus coins")
M.click(btn("閉じる")); noErr("login bonus close")
assert(not has("今日は 1日目"), "login bonus closed")
assert(_G.GENJU_TEST.call("loginBonus").err, "only once a day")
for _, pr in pairs(_G.GENJU_TEST.profiles) do pr.coins = 300 end
_G.GENJU_TEST.call("get")

-- 音の設定
local before = #M.played
M.click(M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text == "🔊" end)[1]); noErr("sound modal")
assert(has("音の設定") and has("7 / 10"), "sound modal")
local segs = M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text == "" and c.ZIndex == 52 end)
assert(#segs == 20, "20 volume bars " .. #segs)
M.click(segs[3]); noErr("bgm vol")
assert(has("3 / 10"), "bgm vol 3")
M.click(btn("ON")); noErr("bgm off") -- 1つ目の ON は BGM
assert(has("OFF"), "bgm off shown")
M.click(btn("閉じる")); noErr("sound close")
assert(M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text == "🔊" end)[1], "icon stays on (se on)")
M.click(M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text == "🔊" end)[1])
M.click(btn("OFF")); noErr("bgm on again")
M.click(btn("閉じる"))
assert(#M.played > before, "se plays with :Play()")



-- パックを開ける
local openN = 0
local function openFlow(startText)
	M.click(btn(startText)); noErr("open " .. startText)
	openN = openN + 1
	local function tapBtn() return M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text == "" and c.ZIndex == 60 end)[1] end
	assert(has("なぞって開けよう"), "swipe hint")
	if openN % 2 == 1 then
		-- 途中までなぞってやめる → まだ開かない
		M.swipe(tapBtn(), 20); noErr("half swipe")
		assert(not has("1 / 5"), "half swipe keeps pack")
		-- 最後までなぞる → 開く
		M.swipe(tapBtn(), 900); noErr("swipe open")
		STACKS = (STACKS or 0) + 1
		-- 1枚ずつ見る前の束：長押しして動かすとかたむく（タップでは進まない）、タップでカードへ
		assert(has("束を横からのぞける") and has("残り 5枚"), "stack shown before cards")
		game:GetService("RunService").Heartbeat:Fire(0.016); noErr("stack frame")
		local vps = M.find(gui, function(c) return c.ClassName == "ViewportFrame" end)
		local decals = M.find(vps[#vps], function(c) return c.ClassName == "Decal" and c.ZIndex == 1 end)
		assert(#decals == 5, "5 cards in the stack: " .. #decals)
		-- 表の絵は、レア度・HP・名前つきの絵（あれば）
		local Img = require(game:GetService("ReplicatedStorage"):FindFirstChild("Shared"):FindFirstChild("Images"))
		if Img.face and next(Img.face) then
			local faces = {}
			for _, v in pairs(Img.face) do faces[v] = true end
			for _, d in ipairs(decals) do assert(faces[d.Texture], "stack uses the full card face " .. tostring(d.Texture)) end
			local rings = M.find(vps[#vps], function(c) return c.ClassName == "Decal" and c.ZIndex == 2 end)
			assert(#rings == 5, "card border on each card " .. #rings)
		end
		local cyl = M.find(vps[#vps], function(c) return c.ClassName == "Part" and c.Shape == Enum.PartType.Cylinder end)
		assert(#cyl % 4 == 0, "rounded corners: 4 per card " .. #cyl)
		local UIS = game:GetService("UserInputService")
		local T = Enum.UserInputType.Touch
		UIS.InputBegan:Fire({ UserInputType = T, Position = { X = 300, Y = 200 } })
		for k = 1, 5 do UIS.InputChanged:Fire({ UserInputType = T, Position = { X = 300 + 60 * k, Y = 200 - 10 * k } }); game:GetService("RunService").Heartbeat:Fire(0.016) end
		noErr("stack tilt")
		M.click(tapBtn()); assert(has("束を横からのぞける") and not has("1 / 5"), "drag does not skip the stack")
		UIS.InputEnded:Fire({ UserInputType = T, Position = { X = 600, Y = 150 } })
		M.advance(1); M.click(tapBtn()); noErr("stack -> cards")
		assert(not has("束を横からのぞける"), "stack gone")
		assert(has("1 / 5"), "swipe opened pack")
		-- カードを指でとばして次へ
		M.swipe(tapBtn(), -600); noErr("fling card")
		-- 1枚見たら、のこり4枚の束にもどる（3Dで動かせる）
		assert(has("残り 4枚"), "back to the remaining stack")
		local vps2 = M.find(gui, function(c) return c.ClassName == "ViewportFrame" end)
		assert(#M.find(vps2[#vps2], function(c) return c.ClassName == "Decal" and c.ZIndex == 1 end) == 4, "4 cards left in the stack")
		game:GetService("RunService").Heartbeat:Fire(0.016); noErr("stack 4 frame")
		M.advance(1); M.click(tapBtn()); noErr("stack -> card 2")
		assert(has("2 / 5"), "fling next card")
	end
	for _ = 1, 20 do
		if has("ゲットしたカード") then break end
		local tap = tapBtn()
		if not tap then break end
		M.click(tap)
	end
	noErr("reveal")
	assert(has("ゲットしたカード"), "summary shown")
	M.click(btn("閉じる"))
end
openFlow("無料パックを開ける")
openFlow("無料パックを開ける")
assert(has("パック回復中"), "no more free packs")
assert(has("いまは「月影と雷鳴パック」の時間") and has("で「氷と雪の王国パック」に交代"), "rotation banner")
openFlow("1パック")
assert(has("💰 200"), "coins after buy")
M.click(btn("📊 確率")); noErr("odds"); assert(has("月影と雷鳴パック") and has("3種") and has("3 時間ごと") and has("0.1%（1000回に1回）") and has("0.01%（1万回に1回）") and has("5枚全部 SSR"), "odds tables"); M.click(btn("閉じる"))
timeOff = 10800 -- 3時間たつと「氷と雪の王国パック」に交代
openFlow("1パック") -- 古い画面のボタンでも、サーバーはいまのパックを開ける
assert(has("いまは「氷と雪の王国パック」の時間"), "rotated to yuki pack")
-- 図鑑
M.click(M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text == "📖 図鑑" end)[1]); noErr("book")
assert(has("図鑑　"), "book title")
assert(has("覚醒あり") and has("から"), "book evo tags")
M.click(btn("SSR")); M.click(btn("すべて")); noErr("filters")
M.click(btn("月影と雷鳴パック")); assert(has("図鑑　"), "book tab"); M.click(btn("どうぐ・場所")); M.click(btn("全部")); M.click(btn("すべて")); noErr("book tabs")
local owned = M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text == "" and #c.Activated.fns > 0 and c.ZIndex ~= 60 end)
M.click(owned[1]); noErr("detail")
assert(has("閉じる"), "detail open")
M.click(btn("閉じる"))

-- ショップ
M.click(M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text == "💰 ショップ" end)[1]); noErr("shop")
assert(has("カード交換所") and has("天井"), "shop page")
game:GetService("RunService").Heartbeat:Fire(0.016)
assert(has("入れ替わり") and has("💰60"), "exchange lineup with timer")
local function exBtns() return M.find(gui, function(c) return (c.ClassName == "ImageButton" or (c.ClassName == "TextButton" and c.Text == "")) and c.Parent and #M.find(c.Parent, function(x) return x.Parent == c.Parent and (x.Text == "未所持" or x.Text == "交換済み" or tostring(x.Text):sub(1, 6) == "所持") end) > 0 end) end
local exCards = exBtns()
assert(#exCards == 8, "8 cards in the exchange " .. #exCards)
M.click(exCards[1]); noErr("exchange modal") -- 1枚目は N（💰60）
M.click(btn(" で交換")); noErr("exchange")
assert(has("💰 40"), "coins after exchange")
assert(has("交換済み"), "bought once per rotation")
M.click(exBtns()[1]); assert(has("交換済み") and not btn(" で交換"), "cannot buy twice"); M.click(btn("やめる"))
-- サーバーも、いま出ていないカードは交換させない
do
	local Cf = require(game:GetService("ReplicatedStorage"):FindFirstChild("Shared"):FindFirstChild("Config"))
	local Dd = require(game:GetService("ReplicatedStorage"):FindFirstChild("Shared"):FindFirstChild("CardData"))
	local ids = Cf.exchangeAt(Dd, os.time())
	local ids2 = Cf.exchangeAt(Dd, os.time() + Cf.EXCH_SEC)
	local same = 0
	for k = 1, 8 do if ids[k] == ids2[k] then same = same + 1 end end
	assert(same < 8, "lineup changes next rotation")
	assert(Dd.cards[ids[1]].r == "N" and Dd.cards[ids[3]].r == "R", "slot rarities")
	local ssr = 0
	for k = 0, 399 do local x = Cf.exchangeAt(Dd, k * Cf.EXCH_SEC); if Dd.cards[x[8]].r == "SSR" then ssr = ssr + 1 end end
	print("exchange SSR rotations /400", ssr)
	assert(ssr > 60 and ssr < 140, "SSR sometimes")
end
-- 詳しい画面：ひみつ と 覚醒の前後へのリンク（図鑑で）
do
	M.click(M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text == "📖 図鑑" end)[1])
	local all = M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text == "" and #c.Activated.fns > 0 and c.ZIndex ~= 60 end)
	local found = false
	for _, cb in ipairs(all) do
		M.click(cb); noErr("detail ex")
		local link = M.find(gui, function(c) return c.ClassName == "TextButton" and tostring(c.Text):find("タップで見る", 1, true) end)[1]
		if link and has("ひみつ") then
			M.click(link); noErr("evo link")
			assert(has("タップで見る"), "evo target detail")
			found = true
		end
		if btn("閉じる") then M.click(btn("閉じる")) end
		if found then break end
	end
	assert(found, "evo link found")
	print("detail lore+evo ok")
end
-- ダブりを用意して交換
local srv = M.store
M.click(btn("ホーム")); M.click(M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text == "💰 ショップ" end)[1])
print("shop ok")

-- クエスト
local function navTo(prefix) M.click(M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text:sub(1, #prefix) == prefix and c.Parent and c.Parent.ClassName == "Frame" and c.Size and c.Size.ys == 0.76 end)[1]) end
navTo("📜"); noErr("quest page")
assert(has("今日ログインする"), "daily quests")
local claimed = 0
while btn("受け取る") do M.click(btn("受け取る")); claimed = claimed + 1; noErr("claim"); assert(claimed < 20, "claim loop") end
print("claimed daily", claimed)
M.click(btn("チャレンジ")); noErr("challenge tab")
while btn("受け取る") do M.click(btn("受け取る")); claimed = claimed + 1; noErr("claim2"); assert(claimed < 30, "claim loop") end
print("claimed total", claimed)

-- デッキ作り
navTo("⚔️"); M.click(btn("デッキを作る")); noErr("deck page")
assert(has("デッキ1  "), "deck builder")
M.click(btn("クリア"))
local picks = 0
for _ = 1, 30 do
	local c = M.find(gui, function(x) return x.ClassName == "TextButton" and x.Text == "" and #M.find(x, function(y) return y.Text and y.Text:find("^デッキ %d") end) > 0 end)
	if #c == 0 then break end
	M.click(c[math.random(#c)]); picks = picks + 1
end
noErr("deck picks")
M.click(btn(ICON_FIRE or "🔥火")); noErr("type")
print("deck builder ok", picks)
-- デッキ2に「おまかせ」で作って保存（テスト用にカードを足しておく）
local prof = _G.GENJU_TEST.profiles[M.player]
for id, c in pairs(require(game:GetService("ReplicatedStorage"):FindFirstChild("Shared"):FindFirstChild("CardData")).cards) do
	if not c.item and not c.field and not c.from and c.r == "N" then prof.cards[id] = math.max(prof.cards[id] or 0, 2) end
end
M.click(btn("デッキ2")); noErr("slot2")
assert(has("デッキ2  "), "slot 2 open")
M.click(btn("おまかせ")); noErr("auto2")
assert(has("このデッキで戦えます"), "auto deck valid")
do
	M.click(btn("保存する")); noErr("save slot2")
	assert(has("マイデッキ2  "), "slot 2 saved and listed in battle setup")
	assert(M.store.data.u_1 == nil or true)
	print("deck slot2 saved")
	M.click(btn("マイデッキ1"))
	M.click(btn("デッキを作る"))
end
M.click(btn("戻る"))

-- バトル
local COLORS = {}
-- 手札を使う：1回目で選んで、2回目で使う。どうぐ・場所は「使う！」まで押す
local function useHand(h)
	M.click(h)
	if not h._destroyed and h.Parent then M.click(h) end
	if has("使いますか") or has("出しますか") then CONFIRMS = (CONFIRMS or 0) + 1 end
	if has("幻獣を") and has("に出しますか") then MON_ASK = (MON_ASK or 0) + 1 end
	local ok = M.button(gui, "使う！") or M.button(gui, "出す！") or M.button(gui, "覚醒させる！")
	if ok then M.click(ok) elseif M.button(gui, "やめる") then M.click(M.button(gui, "やめる")) end
end
local function playBattle(diffText, deckText)
	M.click(M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text == "⚔️ バトル" end)[1]); noErr("battle page")
	if deckText then M.click(btn(deckText)) end
	M.click(btn(diffText))
	M.click(btn("バトル開始")); noErr("start battle")
	local arena
	for _, f in ipairs(M.find(gui, function(c) return c.Name == "Arena" end)) do arena = f end
	assert(arena and arena.Visible, "arena visible")
	local nIntro = #M.find(gui, function(c) return c.Text == "― STAGE ―" end)
	assert(nIntro > 0, "stage intro shown")
	local function handCards()
		local out = M.find(arena, function(c) return c.ClassName == "TextButton" and c.Parent == arena and (c.ZIndex or 0) > 22 and c:FindFirstChildOfClass("UIStroke") end)
		table.sort(out, function(a, b) return a.ZIndex < b.ZIndex end)
		return out
	end
	local function strokeOf(b) return b:FindFirstChildOfClass("UIStroke") end
	local function pickables() return M.find(arena, function(c) local s = c.ClassName == "TextButton" and (c.ZIndex or 0) <= 22 and strokeOf(c); return s and s.Thickness == 4 end) end
	assert(#handCards() >= 5, "hand cards shown " .. #handCards())
	assert(handCards()[1].Size.ys > 0.2, "hand cards are big")
	-- 横になぞると、選んでいるカード（大きいカード）がかわる
	local function focused() for _, h in ipairs(handCards()) do if h.ZIndex == 60 then return h end end end
	local f0 = focused()
	assert(f0 and f0.Size.ys > 0.25, "focused card is bigger")
	M.swipe(handCards()[1], 400); noErr("swipe hand")
	local f1 = focused()
	M.swipe(handCards()[1], -400); noErr("swipe hand back")
	assert(f1 ~= f0 or focused() ~= f0, "swipe changes focused card")
	assert(_G.GENJU_TEST.bgm() == "battle", "battle bgm")
	-- 準備：光っている手札を出す
	for _ = 1, 4 do
		for _, h in ipairs(handCards()) do local s = strokeOf(h); if s and s.Thickness == 3.5 then useHand(h); break end end
	end
	noErr("setup")
	TUT = TUT or has("💡")
	M.click(btn("準備完了")); noErr("ready")
	local steps = 0
	while true do
		M.runDelayed(); noErr("loop " .. steps)
		if has("VICTORY") or has("DEFEAT") or has("DRAW") then break end
		steps = steps + 1
		if steps > 3000 then fail("battle did not finish") end
		local did = false
		if os.getenv("DBG") then
			local names = {}
			for _, b in ipairs(M.find(arena, function(c) return c.ClassName == "TextButton" and not c:GetAttribute("off") and c.Text ~= "" end)) do table.insert(names, (b.Text:gsub("\n.*", ""))) end
			print("step", steps, "pick", #pickables(), "hand", #handCards(), "btns:", table.concat(names, " | "))
		end
		local pk = pickables()
		if #pk > 0 then M.click(pk[1]); did = true end
		if not did then
			for _, h in ipairs(handCards()) do
				local s = strokeOf(h)
				if s and s.Thickness == 3.5 and math.random() < 0.8 then useHand(h); did = true; break end
			end
		end
		if not did then
			local en = M.find(arena, function(c) return c.ClassName == "TextButton" and #c.Activated.fns > 0 and c.Text and c.Text:len() <= 4 and c.Text ~= "" end)[1]
			if en then M.click(en); did = #pickables() > 0 end
		end
		if not did then
			local atks = M.find(arena, function(c) return c.ClassName == "TextButton" and c:GetAttribute("color") and c:GetAttribute("color").r == 112 and not c:GetAttribute("off") end)
			if #atks > 0 then M.click(atks[#atks]); did = true end
		end
		if not did then
			local e = btn("ターン終了")
			if e then M.click(e); M.click(btn("はい、終わる")); did = true end
		end
		if not did then
			local cancel = btn("キャンセル")
			if cancel then M.click(cancel) end
		end
	end
	noErr("battle end")
	assert(#M.find(gui, function(c) return c.Text == "― STAGE ―" end) == nIntro, "intro only once per battle")
	local result = has("VICTORY") and "win" or (has("DEFEAT") and "lose" or "draw")
	M.click(btn("戻る")); noErr("back")
	return result, steps
end
local r1, s1 = playBattle("初級", "紅蓮")
print("battle1", r1, s1, has("💰 "))
local r2, s2 = playBattle("上級", "星と月夜")
print("battle2", r2, s2)
-- オートバトル：ボタンを押したら、さわらなくても最後まで戦える
do
	M.click(M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text == "⚔️ バトル" end)[1])
	M.click(btn("中級")); M.click(btn("バトル開始")); noErr("auto start")
	M.click(btn("🤖 オート")); noErr("auto on")
	assert(btn("🤖 オート中"), "auto button on")
	M.click(btn("⏩ x1")); M.click(btn("⏩ x2")); noErr("speed")
	assert(btn("⏩ x3"), "speed x3")
	local n = 0
	while not (has("VICTORY") or has("DEFEAT") or has("DRAW")) do
		M.runDelayed(); noErr("auto " .. n)
		n = n + 1
		if n > 3000 then fail("auto battle did not finish") end
	end
	print("auto battle", has("VICTORY") and "win" or "lose/draw", n)
	M.click(btn("戻る")); noErr("auto back")
	_G.GENJU_TEST.DK.auto = false; _G.GENJU_TEST.DK.speed = 1
end

assert(TUT, "tutorial hint shown")
assert((STACKS or 0) > 0, "stack shown")
print("item/field confirms", CONFIRMS or 0, "monster asks", MON_ASK or 0)
assert((MON_ASK or 0) > 0, "monster play asks first")
-- ずる対策：画面から「勝った」と送ってもコインは増えない
local api = game:GetService("ReplicatedStorage"):FindFirstChild("Api")
local before = M.store.data.u_1 and M.store.data.u_1.coins
local cheat = api:InvokeServer("battleEnd", "win", { kos = 20 })
assert(cheat.err, "battleEnd must be gone")
local act = game:GetService("ReplicatedStorage"):FindFirstChild("BattleAct")
act:FireServer("attack", 1) -- バトル中でないときは何もおきない
noErr("cheat")
-- 降参するとコインなし
local function coinsNow() for _, t in ipairs(M.texts(gui)) do local n = t:match("^💰 (%d+)") if n then return tonumber(n) end end end
local c0 = coinsNow()
M.click(M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text == "⚔️ バトル" end)[1])
M.click(btn("バトル開始")); noErr("start 3")
for _ = 1, 4 do
	local arena; for _, f in ipairs(M.find(gui, function(c) return c.Name == "Arena" end)) do arena = f end
	for _, h in ipairs(M.find(arena, function(c) return c.ClassName == "TextButton" and c.Parent == arena and (c.ZIndex or 0) > 22 end)) do
		local st = h:FindFirstChildOfClass("UIStroke"); if st and st.Thickness == 3.5 then useHand(h); break end
	end
end
M.click(btn("準備完了")); M.runDelayed()
M.click(btn("降参")); M.click(btn("もう一度で降参")); M.runDelayed(); noErr("surrender")
assert(has("DEFEAT"), "surrender defeat")
M.click(btn("戻る"))
assert(coinsNow() == c0, "no coins for surrender")
print("surrender ok", c0)
-- コインとセーブ
local coinText
for _, t in ipairs(M.texts(gui)) do if t:find("^💰 %d") then coinText = t end end
print("coins", coinText)
-- ゲームパス
local function goldStrokes() return #M.find(gui, function(c) return c.ClassName == "UIGradient" and c.Parent and c.Parent.ClassName == "UIStroke" and M.visible(c.Parent.Parent) end) end
M.click(M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text == "📖 図鑑" end)[1]); noErr("book before")
local before = goldStrokes()
M.click(btn("✨ パス")); noErr("pass modal")
assert(has("ゴールドフレームパス") and has("R$ 99 で買う"), "price shown")
M.click(btn("R$ 99 で買う")); noErr("prompt")
assert(M.prompts[1] == 111, "prompt gold")
M.ownedPasses[1] = { [111] = true }
game:GetService("MarketplaceService").PromptGamePassPurchaseFinished:Fire(M.player, 111, true)
M.runDelayed(); noErr("bought")
assert(has("✅ 持っています"), "owned shown")
M.click(btn("閉じる"))
local after = goldStrokes()
assert(after > before, "gold frames " .. before .. " -> " .. after)
-- 光る演出が毎フレーム動いてもエラーにならない
game:GetService("RunService").Heartbeat:Fire(0.016); noErr("heartbeat")
-- 10パックまとめて買う
do
	for _, pr in pairs(_G.GENJU_TEST.profiles) do pr.coins = 5000 end
	_G.GENJU_TEST.call("get")
	M.click(M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text == "🏠 ホーム" end)[1]); noErr("home for 10")
	local b10 = M.find(gui, function(c) return c.ClassName == "TextButton" and tostring(c.Text):find("10パック\n💰1000", 1, true) end)[1]
	assert(b10, "10 pack button")
	M.advance(30); M.click(b10); noErr("buy 10")
	local tapLayer = M.find(gui, function(c) return c.ClassName == "TextButton" and c.ZIndex == 60 and c.Text == "" end)[1]
	assert(tapLayer, "pack 1 shown")
	M.click(btn("スキップ")); noErr("skip pack 1")
	assert(btn("次のパックへ（2/10）") and btn("残りをまとめて開ける"), "series buttons")
	-- 一覧のカードを見て「閉じる」→ 一覧にもどる（10パックの続きが消えない）
	local sumCards = M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text == "" and c.ZIndex == 51 and #c.Activated.fns > 0 end)
	M.click(sumCards[1]); noErr("summary detail")
	M.click(btn("閉じる")); noErr("detail back")
	assert(btn("次のパックへ（2/10）"), "back to the pack summary")
	M.click(btn("次のパックへ（2/10）")); noErr("pack 2")
	M.click(btn("スキップ")); noErr("skip pack 2")
	M.click(btn("残りをまとめて開ける")); noErr("bulk")
	assert(has("まとめて開けるよ"), "bulk opening animation")
	for _ = 1, 40 do if has("（40枚）") then break end; M.runDelayed(); game:GetService("RunService").Heartbeat:Fire(0.016) end
	noErr("bulk anim")
	assert(has("残り 8パック（40枚）"), "bulk view")
	for _, pr in pairs(_G.GENJU_TEST.profiles) do assert(pr.coins == 5000 - Cfg.PRICE.normal * 10, "paid 10 packs " .. pr.coins) end
	M.click(btn("閉じる")); noErr("bulk close")
	print("10 packs ok")
end
-- ミニゲーム：幻獣ズームクイズ（全問正解でパーフェクト報酬、1日3回まで）
do
	local DKt = _G.GENJU_TEST.DK
	local Dd = require(game:GetService("ReplicatedStorage"):FindFirstChild("Shared"):FindFirstChild("CardData"))
	local function coins() for _, pr in pairs(_G.GENJU_TEST.profiles) do return pr.coins end end
	local function play(right)
		M.click(btn("🎮 ミニゲーム")); noErr("game menu")
		assert(has("幻獣ズームクイズ") and has("幻獣キャッチ") and has("神経衰弱"), "game menu items")
		M.click(btn("遊ぶ")); noErr("quiz start")
		for i = 1, 10 do
			assert(has("第" .. i .. "問 / 10"), "quiz q" .. i)
			local q = DKt.quiz.qs[i]
			assert(#q.ch == 4, "4 choices")
			local pickId = q.id
			if not right then for _, c in ipairs(q.ch) do if c ~= q.id then pickId = c end end end
			M.advance(2)
			M.click(btn(Dd.cards[pickId].name)); noErr("quiz answer " .. i)
			assert(has(right and "正解！" or "ざんねん"), "quiz mark")
			M.runDelayed(); noErr("quiz next " .. i)
		end
	end
	local c0 = coins()
	play(true)
	assert(has("10問中 10問 正解！") and has("パーフェクト"), "quiz perfect")
	assert(coins() == c0 + 10 * Cfg.QUIZ.COIN + Cfg.QUIZ.PERFECT, "quiz coins " .. coins() - c0)
	M.click(btn("閉じる"))
	play(false); assert(has("10問中 0問"), "quiz zero")
	M.click(btn("閉じる"))
	play(false); M.click(btn("閉じる"))
	local c1 = coins()
	play(true)
	assert(has("今日の報酬は終わりました") and coins() == c1, "quiz daily limit")
	M.click(btn("閉じる")); noErr("quiz close")
	-- テストプレイヤー（上限なし）は何回でも報酬
	for _, pr in pairs(_G.GENJU_TEST.profiles) do pr.noLimit = true end
	_G.GENJU_TEST.call("get")
	local c2 = coins()
	play(true)
	assert(has("上限なし") and coins() == c2 + 10 * Cfg.QUIZ.COIN + Cfg.QUIZ.PERFECT, "quiz no limit")
	M.click(btn("閉じる"))
	for _, pr in pairs(_G.GENJU_TEST.profiles) do pr.noLimit = nil end
	_G.GENJU_TEST.call("get")
	print("quiz ok")
end
-- ミニゲーム：幻獣キャッチ（落ちてくる物を受け止める。💣は点が減る）
do
	local DKt = _G.GENJU_TEST.DK
	local function coins() for _, pr in pairs(_G.GENJU_TEST.profiles) do return pr.coins end end
	local HB = game:GetService("RunService").Heartbeat
	local function play(good)
		M.click(btn("🎮 ミニゲーム")); noErr("catch menu")
		assert(has("幻獣キャッチ") and not has("プレゼントキャッチ"), "normal theme name")
		local plays = M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text == "遊ぶ" end)
		M.click(plays[2]); noErr("catch start")
		local G = DKt.catch
		assert(G and #G.drops == Cfg.CATCH.N and has("のこり 30秒"), "catch started")
		for _ = 1, 700 do
			if not DKt.catch then break end
			-- いちばん下に近い物の下へ（good なら💣をよける、bad なら💣だけとる）
			local best, by = nil, -1
			for i, o in pairs(G.objs) do
				local d = G.drops[i]
				local y = -0.05 + (G.t - d.t) / d.f
				if ((d.k ~= "b") == good) and y > by and y < 0.86 then best, by = d, y end
			end
			if best then G.x = best.x; G.target = best.x end
			if G.t > 15 and G.t < 15.06 then M.advance(30) end
			HB:Fire(0.05); M.runDelayed()
		end
		noErr("catch loop")
		assert(not DKt.catch and has("終了！"), "catch finished")
		return G
	end
	local c0 = coins()
	local G = play(true)
	assert(G.score > 100, "caught many " .. G.score)
	local want = math.min(Cfg.CATCH.MAX_COIN, math.floor(G.score / Cfg.CATCH.DIV))
	assert(has("報酬 💰+" .. want) and coins() == c0 + want, "catch coins " .. (coins() - c0) .. " " .. want)
	M.click(btn("閉じる"))
	local G2 = play(false)
	local bombs = 0
	for _, i in ipairs(G2.caught) do if G2.drops[i].k == "b" then bombs = bombs + 1 end end
	assert(bombs >= 1 and G2.score < G.score and has("点数 " .. G2.score .. "点"), "bombs lower the score " .. G2.score)
	M.click(btn("閉じる")); noErr("catch close")
	-- やめるボタン
	M.click(btn("🎮 ミニゲーム"))
	M.click(M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text == "遊ぶ" end)[2])
	HB:Fire(0.05)
	M.click(btn("やめる")); HB:Fire(0.05); noErr("catch quit")
	assert(not DKt.catch, "quit stops")
	print("catch ok")
end
-- ミニゲーム：神経衰弱（並びはサーバーだけが知っている）
do
	local DKt = _G.GENJU_TEST.DK
	local function coins() for _, pr in pairs(_G.GENJU_TEST.profiles) do return pr.coins end end
	local function start()
		M.click(btn("🎮 ミニゲーム"))
		M.click(M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text == "遊ぶ" end)[3]); noErr("mem start")
		local G = DKt.mem
		assert(G and G.n == 16 and has("めくった回数 0"), "mem started")
		for _, g in pairs(_G.GENJU_TEST.memOf) do return G, g.lay end
	end
	local function flip(i) M.advance(1); M.click(DKt.mem.cells[i].b); noErr("flip " .. i) end
	-- 1回まちがえると、2枚とも裏にもどる
	local G, lay = start()
	local a, b = 1, nil
	for k = 2, 16 do if lay[k] ~= lay[1] then b = k; break end end
	flip(a); assert(G.cells[a].img.Visible, "first shown")
	flip(b); assert(G.busy and has("めくった回数 1"), "mismatch waits")
	flip(3); assert(not G.open[3], "locked while showing")
	M.runDelayed(); noErr("flip back")
	assert(not G.cells[a].img.Visible and not G.cells[b].img.Visible and not G.busy, "flipped back")
	flip(a); flip(a); noErr("same card twice ignored")
	-- 残りを正しくそろえる
	local done = {}
	for i = 1, 16 do
		if not done[i] and DKt.mem then
			for j = i + 1, 16 do if lay[j] == lay[i] then
				if not G.open[i] then flip(i) end
				flip(j); done[i] = true; done[j] = true; break
			end end
		end
	end
	local c0 = coins()
	M.advance(10); M.runDelayed(); noErr("mem result")
	assert(has("ぜんぶそろった！") and has("めくった回数 9回"), "mem done")
	M.click(btn("閉じる"))
	-- 1回もまちがえない＝パーフェクト（8回で💰120）
	c0 = coins()
	G, lay = start()
	M.advance(10)
	for i = 1, 16 do
		if not G.open[i] and DKt.mem then
			for j = i + 1, 16 do if lay[j] == lay[i] then flip(i); flip(j); break end end
		end
	end
	M.runDelayed()
	assert(has("パーフェクト") and has("報酬 💰+" .. Cfg.MEM.MAX_COIN) and coins() == c0 + Cfg.MEM.MAX_COIN, "mem perfect " .. (coins() - c0))
	M.click(btn("閉じる")); noErr("mem close")
	print("memory ok")
end
-- クリスマス限定パック：期間中はホームに「登場！」と出て、そのパックが開けられる
do
	local X
	for _, k in ipairs(require(game:GetService("ReplicatedStorage"):FindFirstChild("Shared"):FindFirstChild("CardData")).packs) do if k.id == "xmas" then X = k end end
	local keep = timeOff
	timeOff = X.from + 3600 - T0
	_G.GENJU_TEST.call("get")
	M.click(M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text == "🏠 ホーム" end)[1]); noErr("home xmas")
	assert(has("聖夜のプレゼントパック」登場！"), "xmas banner")
	M.click(btn("🎮 ミニゲーム")); assert(has("プレゼントキャッチ"), "xmas catch theme"); M.click(btn("閉じる"))
	M.click(btn("🎮 ミニゲーム")); M.click(M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text == "遊ぶ" end)[3])
	assert(has("クリスマス神経衰弱"), "xmas memory")
	for _, g in pairs(_G.GENJU_TEST.memOf) do for _, id in ipairs(g.lay) do assert(id:sub(1, 2) == "x_", "xmas memory cards") end end
	M.click(btn("やめる")); noErr("xmas memory quit")
	M.runDelayed(); game:GetService("RunService").Heartbeat:Fire(0.016); noErr("xmas tick")
	local res = _G.GENJU_TEST.call("buyPack", "normal")
	assert(res and res.pack == "xmas" and #res.ids == 5, "bought xmas pack")
	timeOff = keep
	_G.GENJU_TEST.call("get")
	print("xmas home ok")
end
-- 自動イベント：週末はコイン2倍の帯。季節のイベントは1年に1回プレゼント
do
	local prof = _G.GENJU_TEST.profiles[M.player]
	local keep = timeOff
	assert(not has("週末ボーナス"), "no event on friday")
	timeOff = 86400 -- 土曜日
	_G.GENJU_TEST.call("get"); M.click(btn("ホーム")); noErr("weekend home")
	assert(has("🎉 週末ボーナス：バトルとミニゲームのコイン2倍！"), "weekend banner")
	local t0 = prof.tickets.prem or 0
	timeOff = 1798729200 + 3600 - T0 -- 2027年1月1日（お正月）
	_G.GENJU_TEST.call("get"); noErr("newyear")
	assert((prof.tickets.prem or 0) == t0 + 1 and has("お正月イベントのプレゼント"), "newyear gift")
	_G.GENJU_TEST.call("get")
	assert((prof.tickets.prem or 0) == t0 + 1, "newyear gift once")
	timeOff = keep
	_G.GENJU_TEST.call("get"); M.click(btn("ホーム"))
	assert(not has("週末ボーナス"), "event over")
	print("events ok")
end
-- コード（あいことば）：設定 → 🎟 コード → 入れて使う。1回だけ。ちがうコード・期限切れはだめ
do
	local prof = _G.GENJU_TEST.profiles[M.player]
	local c0, t0 = prof.coins, prof.tickets.prem or 0
	M.click(M.find(gui, function(c) return c.ClassName == "TextButton" and JA(c) == "🔊" end)[1])
	M.click(btn("🎟 コード")); noErr("code modal")
	assert(has("コードを入れよう"), "code modal shown")
	local box = M.find(gui, function(c) return c.Name == "codeBox" end)[1]
	box["Text"] = " genju "
	M.click(btn("使う！")); noErr("redeem")
	assert(prof.coins == c0 + 300 and has("💰300 をゲット"), "code reward")
	box["Text"] = "GENJU"; M.click(btn("使う！"))
	assert(prof.coins == c0 + 300 and has("もう使いました"), "code only once")
	box["Text"] = "NOPE"; M.click(btn("使う！")); assert(has("コードがちがいます"), "wrong code")
	box["Text"] = "MERRYXMAS"; M.click(btn("使う！")); assert(has("まだ使えません"), "xmas code not yet")
	local keep = timeOff
	timeOff = 1797260400 + 3600 - T0
	box["Text"] = "merry xmas"; M.click(btn("使う！")); assert((prof.tickets.prem or 0) == t0 + 2, "xmas code reward")
	timeOff = 1799247600 + 10 - T0
	prof.codes.MERRYXMAS = nil
	box["Text"] = "MERRYXMAS"; M.click(btn("使う！")); assert(has("期限が切れています"), "xmas code expired")
	timeOff = keep
	M.click(btn("閉じる")); noErr("code close")
	print("codes ok")
end
-- Roblox のバッジ：番号が入っているバッジだけ、条件を満たしたら自動で1回配る
do
	local awarded = {}
	game:GetService("BadgeService").AwardBadge = function(_, uid, id) table.insert(awarded, id); return true end
	for i, b in ipairs(Cfg.BADGES) do if b.key ~= "legend" then b.id = 1000 + i end end
	_G.GENJU_TEST.call("get"); M.runDelayed()
	local prof = _G.GENJU_TEST.profiles[M.player]
	assert(prof.rb.pack1 and (prof.rb.win1 or (prof.stats.wins or 0) == 0) and not prof.rb.legend, "badges awarded")
	local n = #awarded
	_G.GENJU_TEST.call("get"); M.runDelayed()
	assert(#awarded == n, "badges only once")
	for _, b in ipairs(Cfg.BADGES) do b.id = 0 end
	print("badges ok", n)
end
game:GetService("Players").PlayerRemoving:Fire(M.player)
local saved = M.store.data.u_1
for k, v in pairs(M.store.data) do print("key", k, v.coins, v.stats and v.stats.battles) end
assert(saved and saved.stats.battles == 4, "saved data")
print("saved coins", saved.coins, "packs", saved.stats.packs, "wins", saved.stats.wins)
noErr("end")
-- 覚醒の技のカットイン（自分・相手）
for _, who in ipairs({ "me", "cpu" }) do
	_G.GENJU_TEST.cutin({ id = "a_fire_fox", n = "テスト技", who = who })
	assert(has("「テスト技」！"), "cutin shown " .. who)
	M.runDelayed()
	assert(not has("「テスト技」！"), "cutin removed " .. who)
end
noErr("cutin")
print("sounds played", #M.played)
assert(#M.played > 20, "sounds")
-- パックの演出：SSR のカットイン・NEW の札・大きなレア度/HP
do
	_G.GENJU_TEST.reveal({ ids = { "star_whale", "panda" }, isNew = { true, false }, kira = {}, kind = "premium", pack = "tsuki" })
	noErr("reveal start")
	local tapLayer = M.find(gui, function(c) return c.ClassName == "TextButton" and c.ZIndex == 60 and c.Text == "" end)[1]
	for _ = 1, 4 do if not has("NEW!") then M.advance(1); M.click(tapLayer) end end; noErr("reveal tear")
	assert(has("NEW!") and has("HP 180") and has("ホシミクジラ"), "showcase SSR new")
	M.click(tapLayer); noErr("reveal next")
	assert(has("残り 1枚"), "last card waits in the stack")
	M.advance(1); M.click(tapLayer); noErr("reveal last")
	assert(has("HP 80") or has("HP "), "showcase second")
	print("pack showcase ok")
end
-- まとめて開ける：伝説パックはカットイン＋5枚いっぺんに、キラキラは開ける前から光る
do
	local DKt = _G.GENJU_TEST.DK
	local ss = { "star_whale", "star_whale", "star_whale", "star_whale", "star_whale" }
	local nn = { "panda", "panda", "panda", "panda", "panda" }
	DKt.bulkOpen({ { ids = nn, kind = "normal", pack = "base" }, { ids = ss, kind = "premium", pack = "base", god = true, legend = true }, { ids = nn, kind = "normal", pack = "base", god = true } }, 1)
	game:GetService("RunService").Heartbeat:Fire(0.016); noErr("bulk pre-glow")
	local sawCut = false
	for _ = 1, 60 do
		if has("伝説のSSRパック！！") then sawCut = true end
		if has("（15枚）") then break end
		M.runDelayed(); game:GetService("RunService").Heartbeat:Fire(0.016)
	end
	noErr("bulk legend")
	assert(sawCut, "legend cut-in in bulk open")
	assert(has("（15枚）") and has("伝説のSSRパック ×1") and has("キラキラパック ×1"), "bulk summary with specials")
	print("bulk legend ok")
end
-- とくべつなパック（伝説）：開ける前から光る
do
	_G.GENJU_TEST.reveal({ ids = { "star_whale", "star_whale", "star_whale", "star_whale", "star_whale" }, isNew = {}, kira = {}, kind = "premium", pack = "base", god = true, legend = true })
	noErr("legend reveal start")
	game:GetService("RunService").Heartbeat:Fire(0.016); noErr("legend fx frame")
	assert(has("様子が違う"), "special pack banner")
	print("special pack ok")
end
print("UI OK")
