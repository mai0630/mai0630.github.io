-- 勝率のめやすを調べる：lua5.1 roblox/tools/winrate_sim.lua 60（リポジトリのいちばん上で実行。数字は1組あたりの試合数）
-- 強いプレイヤー（オートと同じ考え方）で、難しさごとの勝率を見る
local root = "roblox/src/shared/"
local D = dofile(root .. "CardData.lua")
local C = dofile(root .. "Config.lua")
local Bt = dofile(root .. "Battle.lua")
Bt.init(D, C)
local function noop() end
-- プレイヤーはオートと同じ作戦（Battle.autoPick）で動く
local function run(B, a, x, y)
	if a == "play" then return Bt.playBasic(B, x)
	elseif a == "awaken" then for _, m in ipairs({ B.me.active, unpack(B.me.bench) }) do if m and m.uid == y then return Bt.awaken(B, "me", m, x) end end
	elseif a == "item" then return Bt.useItem(B, x)
	elseif a == "swap" then local ok = Bt.useItem(B, x); if ok and B.mode == "swapOpp" then return Bt.swapOpp(B, y) end return ok
	elseif a == "field" then return Bt.playField(B, x)
	elseif a == "energy" then for _, m in ipairs({ B.me.active, unpack(B.me.bench) }) do if m and m.uid == x then return Bt.attachEnergy(B, m) end end
	elseif a == "retreat" then return Bt.retreatTo(B, x)
	elseif a == "replace" then return Bt.replaceWith(B, x)
	elseif a == "attack" then return Bt.attack(B, x)
	elseif a == "end" then return Bt.endTurn(B)
	elseif a == "ready" then return Bt.beginPlay(B) end
end
local OLD = os.getenv("OLD")
local function play(myCards, diff)
	local B = Bt.new({ myCards = myCards, diff = diff, step = noop })
	local g, last = 0, nil
	while B.phase ~= "over" do
		g = g + 1; if g > 3000 then return "stuck" end
		local a, x, y = Bt.autoPick(B)
		if not a then return "stuck:none" end
		local sig = B.turn .. a .. tostring(x) .. tostring(y) .. #B.me.hand
		if sig == last then a = "end" end
		last = sig
		if a == "end" and B.phase == "setup" then a = "ready" end
		run(B, a, x, y)
	end
	return B.result
end
local decks = {
	hardDeck = D.diffs.hard.deck,
	thunder = { thunder_wolf = 2, a_thunder_wolf = 2, raiju = 2, a_raiju = 2, thunder_dragon = 2, qilin = 2, i_crystal = 2, i_potion = 2, f_thundercloud = 1, drum_turtle = 2, sky_griffin = 1 },
	water = { ice_knight = 2, a_ice_knight = 2, snow_emperor = 2, crystal_wolf = 2, aqua_serpent = 2, snow_leopard = 2, a_snow_leopard = 2, i_crystal = 2, i_potion = 2, i_crown = 2 },
}
local N = tonumber(arg[1]) or 300
for k, r in pairs(D.rental) do decks["rental_" .. k] = r.cards end
local names = {}; for k in pairs(decks) do table.insert(names, k) end; table.sort(names)
print(string.format("%-14s %6s %6s %6s %6s", "deck", "easy", "mid", "hard", "legend"))
for _, name in ipairs(names) do
	local row = {}
	for _, diff in ipairs({ "easy", "mid", "hard", "legend" }) do
		local w = 0
		for g = 1, N do math.randomseed(g * 7 + 1); local r = play(decks[name], diff); if r == "win" then w = w + 1 elseif r == "draw" then DR = (DR or 0) + 1 end end
		table.insert(row, string.format("%5.0f%%", 100 * w / N))
	end
	print(string.format("%-14s %s  draws=%d", name, table.concat(row, " "), DR or 0)); DR = 0
end
