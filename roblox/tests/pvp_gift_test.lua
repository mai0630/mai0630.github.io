-- lua5.1 roblox/tests/pvp_gift_test.lua  （roblox フォルダの親で実行）
-- フレンドへのプレゼントと、対人戦。2人目はサーバーを直接よんで動かす
local M = dofile("roblox/tests/mock_roblox.lua")
math.randomseed(tonumber(arg and arg[1]) or 5)
local function fail(msg) print("FAIL: " .. msg); for _, e in ipairs(M.errors) do print("  err: " .. e) end os.exit(1) end
local function check(c, msg) if not c then fail(msg) end end
local function noErr(where) if #M.errors > 0 then fail("errors at " .. where) end end

_G.GENJU_TEST = {}
M.store.data.u_1 = { cards = { fire_fox = 3, panda = 2, leaf_dragon = 1 }, coins = 500, stats = { packs = 3, battles = 10 } }
M.store.data.u_2 = { cards = { white_dragon = 2, star_owl = 20, panda = 1 }, coins = 500, stats = { packs = 3 } }
M.store.data.m_1 = { { from = "Away", id = "moon_cat", t = 0 } } -- オフラインのあいだに届いていたプレゼント
M.friendList[1] = { { Id = 2, Username = "Friend", DisplayName = "Friend", IsOnline = true }, { Id = 9, Username = "Away", DisplayName = "Away", IsOnline = false } }
M.friendList[2] = { { Id = 1, Username = "Tester", DisplayName = "Tester", IsOnline = true } }
local p2 = M.newPlayer("Friend", 2)
M.players = { M.player, p2 }
dofile("roblox/src/server/Main.server.lua")
local Players = game:GetService("Players")
Players.PlayerAdded:Fire(M.player)
Players.PlayerAdded:Fire(p2)
dofile("roblox/src/client/UI.client.lua")
noErr("start")
local RS = game:GetService("ReplicatedStorage")
local api = RS:FindFirstChild("Api")
local act = RS:FindFirstChild("BattleAct")
local function as2(action, a1, a2, a3) return api.OnServerInvoke(p2, action, a1, a2, a3) end
local gui = M.player:FindFirstChild("PlayerGui"):FindFirstChild("Genju")
local function has(text) for _, t in ipairs(M.texts(gui)) do if t:find(text, 1, true) then return true end end return false end
local function btn(p) return M.button(gui, p) end
local function nav(text) M.click(M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text == text end)[1]) end

-- ===== プレゼント =====
if has("受け取る！") then M.click(btn("受け取る！")); M.click(btn("閉じる")) end -- ログインボーナスを先に閉じる
M.runDelayed(); noErr("mail")
check(has("プレゼントが届いた") and has("Away から"), "offline gift arrived")
-- 連打の上限
local realClock = os.clock
local fc = 99999.0
os.clock = function() fc = fc + 0.001; return fc end
local blocked = 0
for _ = 1, 12 do local r = api.OnServerInvoke(M.player, "get"); if (r.err or "") == "ちょっと待ってね" then blocked = blocked + 1 end end
os.clock = realClock
check(blocked == 4, "rate limit " .. blocked)
check(api.OnServerInvoke(M.player, "get").err == nil, "ok after a second")
check(M.store.data.m_1 and #M.store.data.m_1 == 0, "mailbox emptied")
M.click(btn("ありがとう")); noErr("thanks")

nav("🤝 トレード"); noErr("page")
M.click(btn("🎁 フレンドにプレゼント")); noErr("gift modal")
check(has("だれにプレゼントする"), "friend list")
check(not btn("Away") and btn("Friend"), "only friends in this server")
check(api.OnServerInvoke(M.player, "gift", 9, "fire_fox").err, "offline friend refused")
M.click(btn("Friend")); noErr("pick friend")
check(has("Friend におくるカード"), "card pick")
local D = dofile("roblox/src/shared/CardData.lua")
local function cardBtn(name) return M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text == "" and M.visible(c) and #M.find(c, function(x) return x.Text == name end) > 0 end)[1] end
check(cardBtn(D.cards.leaf_dragon.name) == nil, "single card not offered")
check(cardBtn(D.cards.panda.name) == nil, "2 copies not offered")
M.click(cardBtn(D.cards.fire_fox.name)); M.click(btn("おくる")); noErr("send gift")
check(not M.store.data.m_9, "no mail to offline friend")
check(M.store.data.u_1.cards.fire_fox == 2, "card removed and saved")
M.click(btn("🎁 フレンドにプレゼント"))
check(has("今日のプレゼントはもう送りました"), "one per day")
M.click(btn("閉じる"))
-- 2人目から（同じサーバーにいるのですぐ届く）
check(as2("gift", 3, "star_owl").err, "not a friend")
check(as2("gift", 1, "panda").err, "not a dupe")
check(as2("gift", 1, "white_dragon").err, "2 copies cannot be gifted")
check(as2("gift", 1, "star_owl").ok, "p2 gift")
check(has("プレゼントが届いた"), "online gift arrived")
M.click(btn("ありがとう"))
check(as2("gift", 1, "star_owl").err, "p2 once per day")
print("gift ok")

-- ===== 対人戦 =====
local function arena()
	local a; for _, f in ipairs(M.find(gui, function(c) return c.Name == "Arena" end)) do a = f end
	return a
end
local function strokeOf(b) return b:FindFirstChildOfClass("UIStroke") end
local function handCards()
	local ar = arena()
	local out = M.find(ar, function(c) return c.ClassName == "TextButton" and c.Parent == ar and (c.ZIndex or 0) > 22 and c:FindFirstChildOfClass("UIStroke") end)
	table.sort(out, function(a, b) return a.ZIndex < b.ZIndex end)
	return out
end
local function startPvp()
	nav("🤝 トレード")
	M.click(btn("⚔️ 対戦")); noErr("request")
	check(as2("pvpAnswer", 1, true, "storm").ok, "p2 accepts")
	check(arena().Visible, "arena shown")
	-- 準備
	for _ = 1, 3 do for _, h in ipairs(handCards()) do local st = strokeOf(h); if st and st.Thickness == 3.5 then M.click(h); if not h._destroyed and h.Parent then M.click(h) end; if btn("出す！") then M.click(btn("出す！")) end break end end end
	M.click(btn("準備完了")); noErr("ready")
	check(has("相手の準備を待っています"), "waiting for p2")
	M.advance(100); _G.GENJU_TEST.pvpTick(); noErr("auto ready") -- 2人目は時間切れで自動準備
end
local function playPvp()
	local steps = 0
	while not (has("VICTORY") or has("DEFEAT") or has("DRAW")) do
		M.runDelayed(); noErr("pvp loop " .. steps)
		if has("VICTORY") or has("DEFEAT") or has("DRAW") then break end
		steps = steps + 1
		if steps > 2000 then fail("pvp did not finish") end
		if has("相手の番") then
			act.OnServerEvent:Fire(p2, "replace", 1)
			act.OnServerEvent:Fire(p2, "end")
		else
			local a = arena()
			local did = false
			local pk = M.find(a, function(c) local st = c.ClassName == "TextButton" and strokeOf(c); return st and st.Thickness == 4 end)
			if #pk > 0 then M.click(pk[1]); did = true end
			if not did then
				local en = M.find(a, function(c) return c.ClassName == "TextButton" and #c.Activated.fns > 0 and c.Text and c.Text:len() <= 4 and c.Text ~= "" end)[1]
				if en then M.click(en); did = #M.find(a, function(c) local st = c.ClassName == "TextButton" and strokeOf(c); return st and st.Thickness == 4 end) > 0 end
			end
			if not did then
				local atks = M.find(a, function(c) return c.ClassName == "TextButton" and c:GetAttribute("color") and c:GetAttribute("color").r == 112 and not c:GetAttribute("off") end)
				if #atks > 0 then M.click(atks[#atks]); did = true end
			end
			if not did and btn("ターン終了") then M.click(btn("ターン終了")); M.click(btn("はい、終わる")); did = true end
			if not did and btn("キャンセル") then M.click(btn("キャンセル")) end
			if not did then M.advance(100); _G.GENJU_TEST.pvpTick() end
		end
	end
	M.runDelayed(); noErr("pvp end")
	return has("VICTORY") and "win" or (has("DEFEAT") and "lose" or "draw"), steps
end
local function coinsNow() for _, t in ipairs(M.texts(gui)) do local n = t:match("^💰 (%d+)") if n then return tonumber(n) end end end

startPvp()
local r1, st = playPvp()
print("pvp1", r1, st)
check(not btn("もう一度"), "no rematch button in pvp")
M.click(btn("戻る")); noErr("back")


-- 2人目が降参
startPvp()
act.OnServerEvent:Fire(p2, "surrender"); M.runDelayed()
check(has("VICTORY"), "p2 surrender -> win")
M.click(btn("戻る"))

-- 2人目が抜ける
startPvp()

Players.PlayerRemoving:Fire(p2); M.runDelayed(); noErr("leave")
check(has("VICTORY"), "p2 left -> win")
M.click(btn("戻る"))
print("coins after", coinsNow())
Players.PlayerRemoving:Fire(M.player)
local u1 = M.store.data.u_1
print("saved battles", u1.stats.battles, "pvp today", u1.daily.pvp, "wins", u1.stats.wins)
check(u1.stats.battles == 13, "3 pvp battles counted")
check(u1.daily.pvp == 3, "pvp reward count")
noErr("end")
print("pvp/gift OK")
