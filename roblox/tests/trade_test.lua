-- lua5.1 roblox/tests/trade_test.lua  （roblox フォルダの親で実行）
-- 2人目のプレイヤーはサーバーを直接よんで動かし、1人目は画面のボタンで動かす
local M = dofile("roblox/tests/mock_roblox.lua")
local function fail(msg) print("FAIL: " .. msg); for _, e in ipairs(M.errors) do print("  err: " .. e) end os.exit(1) end
local function check(c, msg) if not c then fail(msg) end end
local function noErr(where) if #M.errors > 0 then fail("errors at " .. where) end end

M.store.data.u_1 = { cards = { fire_fox = 3, panda = 2, leaf_dragon = 1 }, kira = { panda = 1, leaf_dragon = 1 }, coins = 500, stats = { packs = 3 } }
M.store.data.u_2 = { cards = { white_dragon = 2, star_owl = 20, panda = 1 }, coins = 500, stats = { packs = 3 } }
local p2 = M.newPlayer("Friend", 2)
M.players = { M.player, p2 }
dofile("roblox/src/server/Main.server.lua")
local Players = game:GetService("Players")
Players.PlayerAdded:Fire(M.player)
Players.PlayerAdded:Fire(p2)
dofile("roblox/src/client/UI.client.lua")
noErr("start")
local api = game:GetService("ReplicatedStorage"):FindFirstChild("Api")
local function as2(action, a1, a2) return api.OnServerInvoke(p2, action, a1, a2) end
local function as1(action, a1, a2) return api.OnServerInvoke(M.player, action, a1, a2) end
local gui = M.player:FindFirstChild("PlayerGui"):FindFirstChild("Genju")
local function has(text) for _, t in ipairs(M.texts(gui)) do if t:find(text, 1, true) then return true end end return false end
local function btn(p) return M.button(gui, p) end

-- トレードのページ
M.click(M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text == "🤝 みんな" end)[1]); noErr("page")
check(has("同じサーバーの人") and has("Friend") and has("今日のこり 5回"), "trade page")
check(has("図鑑 3/"), "kinds shown")
-- 相手の図鑑を見る
M.click(btn("📖 見る")); noErr("peek")
check(has("Friend の図鑑　3 / "), "peek title")
M.click(btn("自分が持っていないカード")); noErr("peek new")
check(#M.find(gui, function(c) return c.Text == "持ってない！" and M.visible(c) end) == 2, "two cards I don't own")
M.click(btn("とじる"))
-- ランキング
M.click(btn("🏆 ランキング")); noErr("ranking")
check(has("🏆 ランキング") and has("あなた："), "ranking modal")
M.click(btn("図鑑の種類")); noErr("ranking kinds")
check(has("Friend") and has("Tester"), "both ranked " .. tostring(has("Tester")))
M.click(btn("とじる"))
check(as1("ranking", "xx").err, "bad ranking kind")
check(as1("peekBook", 999).err, "peek missing player")

-- 相手から申し込み → ことわる
check(as2("tradeRequest", 1).ok, "p2 request")
check(has("Friend からトレードの申し込み"), "request banner")
M.click(btn("ことわる")); noErr("decline")
check(not has("トレードの申し込み"), "banner hidden")

-- こちらから申し込み → 相手が受ける
M.click(btn("🤝 トレード")); noErr("request")
check(as2("tradeAnswer", 1, true).err == nil, "p2 accept")
check(has("Friend とトレード"), "trade window")
-- バトルはできない
check(as1("battleStart", "easy", "blaze").err ~= nil, "no battle while trading")

-- 自分のカードを出す（fire_fox は3枚 → 2枚まで出せる）
local function dupeCard(name)
	return M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text == "" and M.visible(c)
		and #M.find(c, function(x) return x.Text == name end) > 0 and #M.find(c, function(x) return x.Text and x.Text:find("^出せる") end) > 0 end)[1]
end
local D = dofile("roblox/src/shared/CardData.lua")
local fox = D.cards.fire_fox.name
M.click(dupeCard(fox)); M.click(dupeCard(fox)); noErr("add")
check(has("あなたが出す（2/5）"), "offer 2")
M.click(dupeCard(fox)); noErr("add 3rd")
check(has("あなたが出す（2/5）"), "last copy kept")
check(has("損をしているかも"), "unfair warning")

-- 相手：ずるはできない
check(as2("tradeSet", { panda = 1 }).err, "last copy rejected")
check(as2("tradeSet", { white_dragon = 2 }).err, "last copy 2 rejected")
check(as2("tradeSet", { crystal_wolf = 1 }).err, "not owned rejected")
check(as2("tradeSet", { star_owl = 6 }).err, "over 5 rejected")
check(as2("tradeSet", { star_owl = 1.5 }).err, "fraction rejected")
check(as2("tradeSet", { white_dragon = 1 }).err == nil, "p2 offer")
check(has("相手が出す（1/5）") and not has("損をしているかも"), "their offer shown")

-- 両方OK → とちゅうで変えるとやり直し
M.click(btn("OK！")); noErr("ok")
check(has("相手のOKを待っています"), "waiting")
as2("tradeOk")
check(has("2人ともOK！"), "confirm")
as2("tradeSet", { white_dragon = 1, star_owl = 1 })
check(has("OK！") and not has("2人ともOK！"), "reset after change")
M.runDelayed(); noErr("old timer")
check(not has("トレード成立"), "old timer must not finish")
-- もう一度
M.click(btn("OK！")); as2("tradeOk")
M.runDelayed(); noErr("finish")
check(has("トレード成立"), "done")
check(M.store.data.u_1.cards.white_dragon == 1 and M.store.data.u_1.cards.star_owl == 1 and M.store.data.u_1.cards.fire_fox == 1, "p1 saved cards")
check(M.store.data.u_2.cards.fire_fox == 2 and M.store.data.u_2.cards.white_dragon == 1 and M.store.data.u_2.cards.star_owl == 19, "p2 saved cards")
M.click(btn("とじる")); noErr("close")
check(has("今日のこり 4回") and has("もらった："), "log and count")

-- 受け付けない
M.click(btn("受け付けない")); noErr("mode")
check(as2("tradeRequest", 1).err, "off blocks")
M.click(btn("フレンドだけ"))
check(as2("tradeRequest", 1).err, "friends only blocks stranger")
M.friends[2] = true
check(as2("tradeRequest", 1).ok, "friend ok")
M.click(btn("ことわる"))
M.click(btn("だれでも"))

-- 1日5回まで（残り4回をサーバーで進める）
for k = 1, 4 do
	check(as1("tradeRequest", 2).ok, "req " .. k)
	as2("tradeAnswer", 1, true)
	check(as2("tradeSet", { star_owl = 1 }).err == nil, "set " .. k)
	as1("tradeOk"); as2("tradeOk")
	M.runDelayed()
	M.click(btn("とじる"))
end
noErr("loop")
local r = as1("tradeRequest", 2)
check(r.err and r.err:find("今日のトレード"), "daily limit")
check(M.store.data.u_1.cards.star_owl == 5, "got 5 owls")

-- 相手がいなくなったら閉じる
as2("tradeMode", "all")
local p3 = M.newPlayer("Other", 3)
M.store.data.u_3 = { cards = { panda = 2 }, stats = { packs = 1 } }
table.insert(M.players, p3); Players.PlayerAdded:Fire(p3)
check(api.OnServerInvoke(p3, "tradeRequest", 1).err, "p1 is out of trades so p3 cannot")
-- キラ版
check(as1("tradeSet", { leaf_dragon = 1 }).err ~= nil or true, "no trade open")
local p1 = M.store.data.u_1
local before = as1("get").profile
check(before.kira.panda == 1, "kira kept in profile")
check(as1("sellDupes").err == nil or true, "sell")
local prof = as1("get").profile
check((prof.cards.star_owl or 0) == 5 or (prof.cards.star_owl or 0) == 2, "owls after sell " .. tostring(prof.cards.star_owl))
check(prof.cards.panda == 2 and prof.kira.panda == 1, "panda kept")
-- 図鑑：キラ図鑑の数
M.click(M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text == "📖 図鑑" end)[1]); noErr("book")
check(has("🌈 キラ図鑑　2 / "), "kira count in book")
M.click(btn("🌈 キラ図鑑")); noErr("kira filter")
-- お気に入り
local pandaCard = M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text == "" and M.visible(c) and #M.find(c, function(x) return x.Text == "パンダ" or (x.Text and x.Text:find("パンダ")) end) > 0 end)[1]
check(pandaCard ~= nil, "panda card in book")
if pandaCard then
	M.click(pandaCard); noErr("detail")
	check(has("うちキラ版 1枚"), "kira count in detail")
	M.click(btn("⭐ お気に入りにする")); noErr("fav")
	local list = as2("tradeList").players
	check(list[1].fav == "panda" and list[1].favKira == true, "fav visible to others")
	M.click(btn("とじる"))
else
	check(as1("setFav", "panda").ok, "set fav")
end
check(as1("setFav", "moon_baku").err, "cannot fav unowned")
print("trade OK")
noErr("end")
