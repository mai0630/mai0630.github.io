-- lua5.1 roblox/tests/trade_test.lua  （roblox フォルダの親で実行）
-- 2人目のプレイヤーはサーバーを直接よんで動かし、1人目は画面のボタンで動かす
local M = dofile("roblox/tests/mock_roblox.lua")
local function fail(msg) print("FAIL: " .. msg); for _, e in ipairs(M.errors) do print("  err: " .. e) end os.exit(1) end
local function check(c, msg) if not c then fail(msg) end end
local function noErr(where) if #M.errors > 0 then fail("errors at " .. where) end end

M.store.data.u_1 = { cards = { fire_fox = 3, panda = 2, leaf_dragon = 1 }, coins = 500, stats = { packs = 3 } }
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
print("trade OK")
noErr("end")
