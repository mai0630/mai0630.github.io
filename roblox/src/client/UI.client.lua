-- 幻獣覚醒：画面（クライアント）
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local StarterGui = game:GetService("StarterGui")
local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")
local MarketplaceService = game:GetService("MarketplaceService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local D = require(Shared:WaitForChild("CardData"))
local C = require(Shared:WaitForChild("Config"))
local Battle = require(Shared:WaitForChild("Battle"))
local Images = require(Shared:WaitForChild("Images"))
D.lore = require(Shared:WaitForChild("Lore")) -- 幻獣の「ひみつ」
local api = ReplicatedStorage:WaitForChild("Api")
local battleAct = ReplicatedStorage:WaitForChild("BattleAct")
local battleState = ReplicatedStorage:WaitForChild("BattleState")
local tradeEvt = ReplicatedStorage:WaitForChild("TradeEvt")
Battle.init(D, C)

pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false) end)
pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false) end)
pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false) end)

-- ---------- 効果音とBGM ----------
-- 音量は 0〜10（7 がふつう）。BGM と効果音は別々に ON/OFF できる
local snd = { bgm = 7, se = 7, bgmOn = true, seOn = true }
local VOL = { click = 0.25, flip = 0.35, rare = 0.45, ssr = 0.5, tear = 0.3, win = 0.4, lose = 0.4, hit = 0.4, heal = 0.35, get = 0.4, energy = 0.35, start = 0.6, bighit = 0.55, special = 0.6 }
local soundObjs = {}
local function seVol(name) return (VOL[name] or 0.4) * snd.se / 7 end
local function sfxObj(name)
	local id = Images.sounds and Images.sounds[name]
	if not id then return nil end
	local o = soundObjs[name]
	if not o then
		o = Instance.new("Sound")
		o.SoundId = id; o.Volume = seVol(name); o.Parent = SoundService
		soundObjs[name] = o
	end
	return o
end
local function sfx(name)
	if not snd.seOn or snd.se <= 0 then return end
	local o = sfxObj(name)
	if not o then return end
	o.Volume = seVol(name)
	pcall(function() o.TimePosition = 0; o:Play() end)
end

-- BGM（ホームとバトルで切りかえ、ずっとループ）
local BGMVOL = { home = 0.5, battle = 0.45 }
local bgmObjs, bgmNow = {}, nil
local function bgmObj(k)
	if not bgmObjs[k] then
		local id = Images.sounds and Images.sounds["bgm_" .. k]
		if not id then return nil end
		local o = Instance.new("Sound")
		o.SoundId = id; o.Looped = true; o.Volume = 0; o.Parent = SoundService
		bgmObjs[k] = o
	end
	return bgmObjs[k]
end
local function bgmTarget(k) return (k == bgmNow and snd.bgmOn) and BGMVOL[k] * snd.bgm / 7 or 0 end
local function setBgm(name)
	bgmNow = name
	if name then bgmObj(name) end
	for k, o in pairs(bgmObjs) do
		local v = bgmTarget(k)
		if v > 0 and not o.IsPlaying then pcall(function() o:Play() end) end
		TweenService:Create(o, TweenInfo.new(v > 0 and 1.2 or 0.6), { Volume = v }):Play()
	end
end
-- 音を先に読みこんでおく（はじめの音が鳴らないのを防ぐ）
task.spawn(function()
	local list = {}
	for name in pairs(VOL) do local o = sfxObj(name); if o then table.insert(list, o) end end
	for _, k in ipairs({ "home", "battle" }) do local o = bgmObj(k); if o then table.insert(list, o) end end
	pcall(function() game:GetService("ContentProvider"):PreloadAsync(list) end)
end)

-- ---------- 見た目の基本 ----------
local FONT = Enum.Font.GothamBold
local WHITE = Color3.fromRGB(255, 255, 255)
local MUTED = Color3.fromRGB(196, 186, 236)
local GOLD = Color3.fromRGB(255, 214, 107)
local PANEL = Color3.fromRGB(38, 25, 86)
local LINE = Color3.fromRGB(110, 86, 190)
local PURPLE = Color3.fromRGB(112, 70, 214)
local RED = Color3.fromRGB(222, 56, 98)
local GRAY = Color3.fromRGB(90, 84, 120)
local RCOLOR = { N = Color3.fromRGB(150, 170, 200), R = Color3.fromRGB(90, 170, 255), SR = Color3.fromRGB(196, 120, 255), SSR = Color3.fromRGB(255, 205, 80) }
local ICON = { fire = "🔥", water = "💧", grass = "🌿", thunder = "⚡", light = "✨", dark = "🌙", any = "⚪" }
local function elColor(el) local c = C.EL[el or "any"].color; return Color3.fromRGB(c[1], c[2], c[3]) end
local function S(x, y, w, h) return UDim2.fromScale(x, y), UDim2.fromScale(w, h) end
local ASPECT = 16 / 9
local function cardW(h) return h / ASPECT * 0.72 end -- 舞台の高さ比 h のカードの幅（比）

local function make(class, props, parent)
	local o = Instance.new(class)
	if props then for k, v in pairs(props) do o[k] = v end end
	if parent then o.Parent = parent end
	return o
end
local function place(o, x, y, w, h) o.Position, o.Size = S(x, y, w, h); return o end
local function corner(o, r) make("UICorner", { CornerRadius = UDim.new(r or 0.12, 0) }, o); return o end
local function stroke(o, color, th) return make("UIStroke", { Color = color or LINE, Thickness = th or 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o) end
local function maxText(o, n) make("UITextSizeConstraint", { MaxTextSize = n or 28, MinTextSize = 6 }, o); return o end
local function label(parent, text, props, max)
	local l = make("TextLabel", { BackgroundTransparency = 1, Text = text, TextColor3 = WHITE, Font = FONT, TextScaled = true,
		TextWrapped = true, Size = UDim2.fromScale(1, 1) }, parent)
	if props then for k, v in pairs(props) do l[k] = v end end
	maxText(l, max or 26)
	return l
end
local function panel(parent, x, y, w, h)
	local f = place(make("Frame", { BackgroundColor3 = PANEL, BackgroundTransparency = 0.1 }, parent), x, y, w, h)
	corner(f, 0.06); stroke(f)
	return f
end
local function setEnabled(b, on)
	b:SetAttribute("off", not on)
	b.AutoButtonColor = on
	b.BackgroundColor3 = on and (b:GetAttribute("color") or PURPLE) or GRAY
	b.TextTransparency = on and 0 or 0.35
end
local function button(parent, text, color, onClick, max)
	local b = make("TextButton", { Text = text, Font = FONT, TextScaled = true, TextColor3 = (color == GOLD) and Color3.fromRGB(58, 35, 0) or WHITE,
		BackgroundColor3 = color or PURPLE, AutoButtonColor = true, TextWrapped = true }, parent)
	b:SetAttribute("color", color or PURPLE)
	corner(b, 0.25); maxText(b, max or 24)
	make("UIPadding", { PaddingLeft = UDim.new(0.04, 0), PaddingRight = UDim.new(0.04, 0), PaddingTop = UDim.new(0.12, 0), PaddingBottom = UDim.new(0.12, 0) }, b)
	b.Activated:Connect(function() if not b:GetAttribute("off") and onClick then sfx("click"); onClick() end end)
	return b
end
local function clear(f) for _, ch in ipairs(f:GetChildren()) do if not ch:IsA("UIBase") then ch:Destroy() end end end
local function costText(cost) local t = {} for _, e in ipairs(cost) do table.insert(t, ICON[e]) end return table.concat(t) end

-- ---------- 画面の土台 ----------
local gui = make("ScreenGui", { Name = "Genju", IgnoreGuiInset = true, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))
local bg = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(18, 11, 46), BorderSizePixel = 0 }, gui)
make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(40, 22, 92), Color3.fromRGB(12, 8, 32)) }, bg)
local stage = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, gui)
make("UIAspectRatioConstraint", { AspectRatio = ASPECT, AspectType = Enum.AspectType.FitWithinMaxSize }, stage)

local topbar = place(make("Frame", { BackgroundTransparency = 1 }, stage), 0, 0, 1, 0.1)
local title = place(label(topbar, "幻獣覚醒", { TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left }, 40), 0.02, 0.15, 0.3, 0.7)
local coinChip = place(label(topbar, "💰 0", { BackgroundTransparency = 0.2, BackgroundColor3 = PANEL }, 26), 0.77, 0.2, 0.16, 0.6)
corner(coinChip, 0.5); stroke(coinChip, GOLD)
-- 無料パックの数はホームのボタンに出ているので、上の札は出さない
local packChip = place(label(topbar, "🎁 無料 0", { BackgroundTransparency = 0.2, BackgroundColor3 = PANEL, Visible = false }, 26), 0.82, 0.2, 0.12, 0.6)
corner(packChip, 0.5); stroke(packChip)
local soundBtn = place(make("TextButton", { Text = "🔊", TextScaled = true, Font = FONT, BackgroundTransparency = 1, TextColor3 = WHITE }, topbar), 0.95, 0.2, 0.04, 0.6)
local soundModal -- 音の設定（下で中身を入れる）
local function soundIcon() soundBtn.Text = (snd.bgmOn and snd.bgm > 0 or snd.seOn and snd.se > 0) and "🔊" or "🔇" end
soundBtn.Activated:Connect(function() sfx("click"); soundModal() end)
local passBtn = place(make("TextButton", { Text = "✨ パス", TextScaled = true, Font = FONT, BackgroundColor3 = Color3.fromRGB(120, 80, 20), TextColor3 = WHITE }, topbar), 0.63, 0.2, 0.12, 0.6)

local content = place(make("Frame", { BackgroundTransparency = 1 }, stage), 0.02, 0.11, 0.96, 0.76)
local nav = place(make("Frame", { BackgroundColor3 = PANEL }, stage), 0.15, 0.89, 0.7, 0.1)
corner(nav, 0.3); stroke(nav)
local pages, navButtons = {}, {}
local function newPage(name) local f = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, content); pages[name] = f; return f end
local homePage, bookPage, battlePage, shopPage = newPage("home"), newPage("book"), newPage("battle"), newPage("shop")
local questPage, deckPage, tradePage = newPage("quest"), newPage("deck"), newPage("trade")
local overlay = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(8, 4, 22), BackgroundTransparency = 0.15, Visible = false, ZIndex = 50, Active = true }, stage)
local arena = make("Frame", { Name = "Arena", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 20 }, stage)
local flashF = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 1, ZIndex = 90, Active = false }, gui)

local function flash(gold)
	flashF.BackgroundColor3 = gold and GOLD or WHITE
	flashF.BackgroundTransparency = 0.1
	TweenService:Create(flashF, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
end

local toastL = place(label(stage, "", { BackgroundColor3 = PURPLE, BackgroundTransparency = 0.05, Visible = false, ZIndex = 95 }, 24), 0.25, 0.12, 0.5, 0.08)
corner(toastL, 0.4); stroke(toastL, GOLD)
local toastN = 0
local function toast(msg)
	if not msg or msg == "" then return end
	toastN = toastN + 1
	local n = toastN
	toastL.Text = msg; toastL.Visible = true
	task.delay(2.2, function() if n == toastN then toastL.Visible = false end end)
end

-- ---------- カード ----------
local P -- プロフィール（下で中身を入れる）
local myPasses = {} -- 持っているゲームパス（サーバーから届く）
-- ---------- カードの光（ホロ） ----------
-- 動く飾りは fxReg に登録して、毎フレームまとめて動かす
local fxReg = setmetatable({}, { __mode = "k" })
RunService.Heartbeat:Connect(function()
	local t = os.clock()
	for obj, fn in pairs(fxReg) do
		if obj.Parent then fn(t) else fxReg[obj] = nil end
	end
end)

-- 指（マウス）でなぞる操作。btn を押したところから動かした量を cb.move(dx, dy) に渡す
-- 戻り値の recent() は「いまのタップはなぞった後だった」（Activated で無視するため）
local DK = { slot = 1 } -- デッキ画面で作っている番号など
-- ---------- ことば（英語） ----------
-- 画面の文字は日本語で作り、出るときに英語へ置きかえる（Lang.lua）
DK.Lang = require(Shared:WaitForChild("Lang"))
gui.AutoLocalize = false
function DK.trObj(o)
	if not (o:IsA("TextLabel") or o:IsA("TextButton")) then return end
	local t = o.Text
	if type(t) ~= "string" or t == "" or o:GetAttribute("enTx") == t then return end
	local en = DK.Lang.t(t)
	if en ~= t then o:SetAttribute("jaTx", t); o:SetAttribute("enTx", en); o.Text = en
	else o:SetAttribute("jaTx", nil); o:SetAttribute("enTx", nil) end
end
function DK.hookText(o)
	if not (o:IsA("TextLabel") or o:IsA("TextButton")) then return end
	DK.trObj(o)
	if not o:GetAttribute("trHook") then
		o:SetAttribute("trHook", true)
		o:GetPropertyChangedSignal("Text"):Connect(function() DK.trObj(o) end)
	end
end
gui.DescendantAdded:Connect(function(o) DK.hookText(o) end)
function DK.setLang(lang)
	DK.Lang.set(lang)
	for _, o in ipairs(gui:GetDescendants()) do
		if o:IsA("TextLabel") or o:IsA("TextButton") then
			local ja, en = o:GetAttribute("jaTx"), o:GetAttribute("enTx")
			if ja and en and o.Text == en then o:SetAttribute("enTx", nil); o.Text = ja end
			DK.hookText(o)
		end
	end
end
-- 最初の言葉：保存したもの → なければ Roblox の言語設定（日本語以外は英語）
function DK.defaultLang()
	local loc = ""
	pcall(function() loc = tostring(player.LocaleId or "") end)
	return (loc == "" or loc:lower():sub(1, 2) == "ja") and "ja" or "en"
end
local function dragOn(btn, cb)
	local st = { down = false, moved = false, endAt = -1 }
	local sx, sy = 0, 0
	local conns = {}
	local function alive()
		if btn.Parent then return true end
		for _, c in ipairs(conns) do c:Disconnect() end
		return false
	end
	local function isPress(i) return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch end
	local function isMove(i) return i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch end
	btn.InputBegan:Connect(function(i)
		if not isPress(i) or st.down then return end
		st.down, st.moved = true, false
		sx, sy = i.Position.X, i.Position.Y
		if cb.start then cb.start() end
	end)
	table.insert(conns, UserInputService.InputChanged:Connect(function(i)
		if not alive() or not st.down or not isMove(i) then return end
		local dx, dy = i.Position.X - sx, i.Position.Y - sy
		if math.abs(dx) + math.abs(dy) > 12 then st.moved = true end
		if cb.move then cb.move(dx, dy) end
	end))
	table.insert(conns, UserInputService.InputEnded:Connect(function(i)
		if not alive() or not st.down or not isPress(i) then return end
		st.down = false
		if st.moved then st.endAt = os.clock() end
		if cb.stop then cb.stop(i.Position.X - sx, i.Position.Y - sy, st.moved) end
	end))
	function st.recent() return st.moved and (st.down or os.clock() - st.endAt < 0.4) end
	return st
end
local function nseq(pts)
	local kp = {}
	for i, p in ipairs(pts) do kp[i] = NumberSequenceKeypoint.new(p[1], p[2]) end
	return NumberSequence.new(kp)
end
local function cseq(cols)
	local kp = {}
	for i, c in ipairs(cols) do kp[i] = ColorSequenceKeypoint.new((i - 1) / (#cols - 1), c) end
	return ColorSequence.new(kp)
end
local RAINBOW = cseq({ Color3.fromRGB(255, 90, 120), Color3.fromRGB(255, 190, 80), Color3.fromRGB(255, 250, 120), Color3.fromRGB(110, 240, 150),
	Color3.fromRGB(90, 220, 255), Color3.fromRGB(130, 140, 255), Color3.fromRGB(230, 120, 255), Color3.fromRGB(255, 90, 120) })
local GOLDSEQ = cseq({ Color3.fromRGB(255, 190, 60), Color3.fromRGB(255, 250, 215), Color3.fromRGB(255, 205, 90), Color3.fromRGB(255, 250, 215), Color3.fromRGB(255, 170, 40) })
local SILVERSEQ = cseq({ Color3.fromRGB(220, 240, 255), Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 225, 250), Color3.fromRGB(225, 255, 240) })

local function fxLayer(f)
	local o = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, f)
	corner(o, 0.07)
	return o
end
-- 光の帯が、ななめにスッと走る（period 秒ごと）
local function shineBand(f, colors, width, period, alpha)
	local o = fxLayer(f)
	local g = make("UIGradient", { Color = colors, Rotation = 28,
		Transparency = nseq({ { 0, 1 }, { 0.5 - width, 1 }, { 0.5 - width * 0.35, alpha + 0.25 }, { 0.5, alpha }, { 0.5 + width * 0.35, alpha + 0.25 }, { 0.5 + width, 1 }, { 1, 1 } }) }, o)
	local phase = math.random() * period
	fxReg[g] = function(t)
		local u = ((t + phase) % period) / 1.2
		g.Offset = Vector2.new((u < 1) and (-1.1 + 2.2 * u) or 1.2, 0)
	end
	return o
end
-- 虹色のホログラム（ゆっくり色が流れる）
local function holoLayer(f)
	local o = fxLayer(f)
	local g = make("UIGradient", { Color = RAINBOW, Rotation = 45,
		Transparency = nseq({ { 0, 0.7 }, { 0.2, 0.86 }, { 0.4, 0.66 }, { 0.6, 0.88 }, { 0.8, 0.68 }, { 1, 0.85 } }) }, o)
	local phase = math.random() * 10
	fxReg[g] = function(t) g.Offset = Vector2.new(math.sin((t + phase) * 0.7) * 0.45, math.cos((t + phase) * 0.5) * 0.25) end
	return o
end
-- 枠の色がくるくる回る
local function spinStroke(st, colors, speed)
	st.Color = WHITE
	local g = make("UIGradient", { Color = colors }, st)
	local phase = math.random() * 360
	fxReg[g] = function(t) g.Rotation = (t * speed + phase) % 360 end
end
-- 星がまたたく
local function sparkles(f, n, color)
	for k = 1, n do
		local sz = 0.1 + math.random() * 0.1
		local l = make("TextLabel", { BackgroundTransparency = 1, Text = "✨", TextScaled = true, Font = FONT, TextColor3 = color,
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.12 + math.random() * 0.76, 0.1 + math.random() * 0.62),
			Size = UDim2.fromScale(sz, sz * 0.72), TextTransparency = 1 }, f)
		local phase, sp = math.random() * 6, 1.6 + math.random() * 1.4
		fxReg[l] = function(t)
			local v = math.sin((t + phase) * sp)
			l.TextTransparency = (v > 0.2) and (1 - (v - 0.2) * 1.2) or 1
			l.Rotation = ((t + phase) * 40) % 360
		end
	end
end
-- レア度とキラ版で光り方を変える
local function applyShine(f, st, c, kira, gold)
	if kira then
		holoLayer(f)
		shineBand(f, SILVERSEQ, 0.14, 2.6, 0.3)
		sparkles(f, 5, WHITE)
		spinStroke(st, RAINBOW, 140); st.Thickness = math.max(st.Thickness, 3)
	elseif c.r == "SSR" then
		shineBand(f, GOLDSEQ, 0.14, 3.0, 0.3)
		sparkles(f, 3, Color3.fromRGB(255, 235, 150))
		spinStroke(st, GOLDSEQ, 90); st.Thickness = math.max(st.Thickness, 3)
	elseif c.r == "SR" then
		shineBand(f, SILVERSEQ, 0.12, 3.6, 0.4)
	end
	if gold and not kira and c.r ~= "SSR" then spinStroke(st, GOLDSEQ, 90); st.Thickness = math.max(st.Thickness, 3) end
end

local function cardFrame(parent, id, opts)
	opts = opts or {}
	local c = D.cards[id]
	local locked = opts.locked
	local f = make(opts.button and "TextButton" or "Frame", { BackgroundColor3 = Color3.fromRGB(24, 16, 56), BorderSizePixel = 0, ClipsDescendants = true }, parent)
	if opts.button then f.Text = ""; f.AutoButtonColor = false end
	corner(f, 0.07)
	local st = stroke(f, locked and GRAY or RCOLOR[c.r], c.r == "SSR" and 3 or 2)
	local img = Images.cards[id]
	if img then
		corner(make("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = img, ScaleType = Enum.ScaleType.Crop,
			ImageColor3 = locked and Color3.fromRGB(0, 0, 0) or WHITE, ImageTransparency = locked and 0.3 or 0 }, f), 0.07)
	else
		f.BackgroundColor3 = locked and Color3.fromRGB(30, 26, 50) or elColor(c.el or "any"):Lerp(Color3.fromRGB(20, 12, 50), 0.55)
		place(label(f, locked and "？" or (c.item and "🎒" or (c.field and "🏞️") or ICON[c.el]), nil, 60), 0, 0.18, 1, 0.45)
	end
	if not locked and not opts.plain then
		local kira = opts.kira
		if kira == nil then kira = opts.mine and P and P.kira and (P.kira[id] or 0) > 0 and (P.cards[id] or 0) > 0 end
		applyShine(f, st, c, kira, opts.mine and myPasses.gold)
	end
	if not opts.noText then
		if not opts.noName then
			local nb = place(make("Frame", { BackgroundColor3 = Color3.fromRGB(0, 0, 0), BackgroundTransparency = 0.35, BorderSizePixel = 0 }, f), 0, 0.8, 1, 0.2)
			corner(nb, 0.3)
			place(label(nb, locked and "？？？" or c.name, { TextWrapped = false }, 18), 0.04, 0.05, 0.92, 0.9)
		end
		do
			-- N・Rは表示しない（フィルターで分けられる）。必殺技の演出があるSR・SSRだけ金色のバッジ
			if c.r == "SR" or c.r == "SSR" then
				local rb = place(label(f, "✨" .. c.r, { BackgroundColor3 = Color3.fromRGB(20, 12, 40), BackgroundTransparency = 0.2, TextColor3 = GOLD,
					TextStrokeColor3 = Color3.fromRGB(60, 30, 0), TextStrokeTransparency = 0, ZIndex = 8 }, 16), 0.03, 0.03, 0.44, 0.11)
				corner(rb, 0.4)
				make("UIStroke", { Color = GOLD, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, rb)
			end
		end
		if c.from and not locked then
			local ab = place(label(f, "覚醒", { BackgroundColor3 = GOLD, TextColor3 = Color3.fromRGB(58, 35, 0) }, 14), 0.04, 0.155, 0.3, 0.08)
			corner(ab, 0.4)
		end
		if c.field and not locked then
			local fb = place(label(f, "場所", { BackgroundColor3 = Color3.fromRGB(70, 170, 110), TextColor3 = WHITE }, 14), 0.04, 0.155, 0.3, 0.08)
			corner(fb, 0.4)
		end
		if not c.item and not c.field and not opts.noHp then
			place(label(f, "HP" .. c.hp, { TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0.3 }, 14), 0.5, 0.03, 0.46, 0.09)
		end
	end
	return f, st
end

-- ---------- モーダル ----------
local function closeOverlay() DK.detailBack = nil; clear(overlay); overlay.Visible = false end
local function openOverlay() clear(overlay); overlay.Visible = true; return overlay end

local call -- サーバーをよぶ（下で中身を入れる）

-- ---------- 音の設定 ----------
soundModal = function()
	local ov = openOverlay()
	local pnl = panel(ov, 0.25, 0.12, 0.5, 0.76); pnl.ZIndex = 51
	place(label(pnl, "🔊 音の設定", { TextColor3 = GOLD, ZIndex = 52 }, 34), 0.05, 0.03, 0.5, 0.1)
	-- ことばの切りかえ（日本語 / English）
	for i, lg in ipairs({ { "ja", "日本語" }, { "en", "English" } }) do
		local on = DK.Lang.lang == lg[1]
		local lb = place(button(pnl, lg[2], on and GOLD or GRAY, function()
			if DK.Lang.lang == lg[1] then return end
			DK.setLang(lg[1]); snd.lang = lg[1]
			call("setSound", snd)
			soundModal()
		end, 20), 0.56 + (i - 1) * 0.21, 0.035, 0.19, 0.08)
		lb.Name = "lang_" .. lg[1]; lb.ZIndex = 52
	end
	local function row(y, title, key, onKey, test)
		place(label(pnl, title, { TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52 }, 26), 0.06, y, 0.5, 0.08)
		local on = snd[onKey]
		local tb = place(button(pnl, on and "ON" or "OFF", on and Color3.fromRGB(70, 170, 110) or GRAY, function()
			snd[onKey] = not snd[onKey]
			setBgm(bgmNow); soundIcon(); test(); soundModal()
		end, 22), 0.72, y, 0.22, 0.08)
		tb.ZIndex = 52
		local lv = snd[key]
		for i = 1, 10 do
			local seg = make("TextButton", { Text = "", AutoButtonColor = false, BorderSizePixel = 0, ZIndex = 52,
				BackgroundColor3 = (on and i <= lv) and Color3.fromRGB(255, 205, 80):Lerp(Color3.fromRGB(255, 120, 200), i / 12) or Color3.fromRGB(60, 50, 100) }, pnl)
			place(seg, 0.06 + (i - 1) * 0.076, y + 0.2 - 0.012 * i, 0.062, 0.03 + 0.012 * i)
			corner(seg, 0.25)
			seg.Activated:Connect(function()
				snd[key] = i; snd[onKey] = true
				setBgm(bgmNow); soundIcon(); test(); soundModal()
			end)
		end
		place(label(pnl, on and (lv .. " / 10") or "OFF", { TextColor3 = MUTED, ZIndex = 52 }, 18), 0.82, y + 0.13, 0.14, 0.06)
	end
	row(0.15, "🎵 BGM（音楽）", "bgm", "bgmOn", function() end)
	row(0.47, "🔔 効果音", "se", "seOn", function() sfx("get") end)
	place(label(pnl, "バーをタップすると音の大きさが変わります", { TextColor3 = MUTED, ZIndex = 52 }, 18), 0.05, 0.73, 0.9, 0.05)
	-- 音のチェック（音のデータが読みこめているか）
	local ok, total = 0, 0
	local function chk(o) total = total + 1; local good = false; pcall(function() good = o.IsLoaded or o.TimeLength > 0 end); if good then ok = ok + 1 end end
	for _, o in pairs(soundObjs) do chk(o) end
	for _, o in pairs(bgmObjs) do chk(o) end
	local playing = (bgmNow and bgmObjs[bgmNow] and bgmObjs[bgmNow].IsPlaying) and "再生中" or "停止"
	local tb2 = place(button(pnl, "▶ テスト音", PURPLE, function()
		-- Roblox に最初から入っている音（これが鳴って、ほかが鳴らないなら音のデータの問題）
		local o = Instance.new("Sound"); o.SoundId = "rbxasset://sounds/electronicpingshort.wav"; o.Volume = 0.6; o.Parent = SoundService
		pcall(function() o:Play() end)
		task.delay(3, function() o:Destroy() end)
		task.delay(0.3, function() sfx("get") end)
	end, 16), 0.05, 0.85, 0.25, 0.1)
	tb2.ZIndex = 52
	place(label(pnl, "音のチェック：読み込み " .. ok .. " / " .. total .. "　BGM " .. playing, { TextColor3 = (ok == total and total > 0) and Color3.fromRGB(120, 230, 150) or Color3.fromRGB(255, 140, 140), ZIndex = 52 }, 16), 0.05, 0.785, 0.9, 0.045)
	local codeB = place(button(pnl, "🎟 コード", RED, function() call("setSound", snd); DK.codeModal() end, 20), 0.33, 0.85, 0.24, 0.1)
	codeB.ZIndex = 52
	local cb = place(button(pnl, "閉じる", GOLD, function()
		closeOverlay()
		call("setSound", snd)
	end, 26), 0.6, 0.85, 0.3, 0.11)
	cb.ZIndex = 52
end
-- ---------- カードを大きく見る（3Dのカード。指でなぞると本物のようにかたむいて光る） ----------
local function showArt(id, kira)
	local c = D.cards[id]
	local img = Images.cards[id]
	if not img then return end
	sfx("click")
	-- カードの形：作り直した横長の絵はカードと同じ形、それ以外は元の絵の形
	local fitted = Images.full and Images.full[id] and Images.full[id] ~= img
	local aspect = fitted and 0.72 or ((Images.aspect and Images.aspect[id]) or 0.72)
	local v = make("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(4, 2, 12), BackgroundTransparency = 0.04, ZIndex = 70 }, overlay)
	local glow = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.46), Size = UDim2.fromScale(0.6, 0.9), BackgroundColor3 = kira and Color3.fromRGB(200, 170, 255) or RCOLOR[c.r], BackgroundTransparency = 0.8, ZIndex = 70 }, v)
	corner(glow, 0.5)
	make("UIGradient", { Transparency = nseq({ { 0, 1 }, { 0.5, 0.3 }, { 1, 1 } }) }, glow)
	-- 3D の世界
	local vp = make("ViewportFrame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 0.88), Position = UDim2.fromScale(0, 0.02), ZIndex = 71,
		Ambient = Color3.fromRGB(205, 205, 215), LightColor = Color3.fromRGB(255, 255, 255), LightDirection = Vector3.new(-0.35, -0.55, 1) }, v)
	local cam = make("Camera", { FieldOfView = 30 }, vp)
	vp.CurrentCamera = cam
	local H = 10
	local W = H * aspect
	cam.CFrame = CFrame.new(Vector3.new(0, 0, -(H / 2 + 0.9) / math.tan(math.rad(15))), Vector3.new(0, 0, 0))
	local edge = kira and Color3.fromRGB(235, 225, 255) or RCOLOR[c.r]
	local back = make("Part", { Anchored = true, Size = Vector3.new(W + 0.45, H + 0.45, 0.12), Color = edge, Material = Enum.Material.SmoothPlastic }, vp)
	local card = make("Part", { Anchored = true, Size = Vector3.new(W, H, 0.2), Color = Color3.fromRGB(20, 14, 40), Material = Enum.Material.SmoothPlastic }, vp)
	make("Decal", { Face = Enum.NormalId.Front, Texture = img, ZIndex = 1 }, card)
	local fx = Images.fx or {}
	local holo, glare
	if fx.holo and (kira or c.r == "SSR") then
		holo = make("Texture", { Face = Enum.NormalId.Front, Texture = fx.holo, ZIndex = 2, StudsPerTileU = W * 1.6, StudsPerTileV = W * 1.6,
			Transparency = kira and 0.5 or 0.82, Color3 = kira and WHITE or Color3.fromRGB(255, 215, 120) }, card)
	end
	if fx.glare then
		glare = make("Texture", { Face = Enum.NormalId.Front, Texture = fx.glare, ZIndex = 3, StudsPerTileU = W * 3, StudsPerTileV = W * 3,
			Transparency = kira and 0.2 or ((c.r == "SSR" or c.r == "SR") and 0.35 or 0.5) }, card)
	end
	-- キラ・SSR は前に星がまたたく
	if kira or c.r == "SSR" then
		local sp = make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.46), Size = UDim2.fromScale(0.45, 0.8), ZIndex = 72 }, v)
		sparkles(sp, kira and 12 or 6, kira and WHITE or Color3.fromRGB(255, 235, 150))
	end
	-- かたむき（なぞった方へ、カードの奥がしずむ）
	local tx, ty, cx, cy, holding = 0, 0, 0, 0, false
	local zoom = 0.85
	local touch = make("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 73 }, v)
	local drag = dragOn(touch, {
		start = function() holding = true end,
		move = function(dx, dy)
			local w = math.max(200, v.AbsoluteSize.X * 0.25)
			tx = math.max(-1, math.min(1, dx / w)); ty = math.max(-1, math.min(1, dy / w))
		end,
		stop = function() holding = false; tx, ty = 0, 0 end,
	})
	fxReg[card] = function(t)
		local gx, gy = tx, ty
		if not holding then gx, gy = math.sin(t * 0.8) * 0.16, math.cos(t * 0.6) * 0.1 end -- さわっていない時はゆらゆら
		cx = cx + (gx - cx) * 0.15; cy = cy + (gy - cy) * 0.15
		zoom = zoom + (1 - zoom) * 0.12
		local cf = CFrame.new(Vector3.new(0, 0, (1 - zoom) * 30)) * CFrame.Angles(-cy * 0.5, cx * 0.6, 0)
		card.CFrame = cf
		back.CFrame = cf * CFrame.new(Vector3.new(0, 0, 0.1))
		if kira then back.Color = Color3.fromHSV((t * 0.15 + cx * 0.3) % 1, 0.35, 1) end
		if glare then glare.OffsetStudsU = W * 0.2 + cx * W * 1.3; glare.OffsetStudsV = cy * W * 1.1 end
		if holo then
			holo.OffsetStudsU = cx * W * 0.9 + t * 0.25; holo.OffsetStudsV = cy * W * 0.7
			if kira then holo.Transparency = 0.55 - 0.3 * math.min(1, math.abs(cx) + math.abs(cy)) end
		end
	end
	place(label(v, (kira and "🌈 " or "") .. c.name .. "  [" .. c.r .. "]" .. (kira and "  キラ版" or ""), { TextColor3 = kira and Color3.fromRGB(235, 220, 255) or GOLD, TextStrokeTransparency = 0.2, ZIndex = 72 }, 30), 0.1, 0.895, 0.8, 0.055)
	place(label(v, "👆 指でなぞると 傾くよ ・ タップで戻る", { TextColor3 = MUTED, ZIndex = 72 }, 16), 0.2, 0.95, 0.6, 0.035)
	touch.Activated:Connect(function()
		if drag.recent() then return end
		sfx("click"); v:Destroy()
	end)
end

-- extra(pnl) を渡すと、下の段（持っている数・お気に入り・とじる）のかわりに好きなボタンを置ける（交換所など）
local function showDetail(id, kira, others, extra)
	local c = D.cards[id]
	local ov = openOverlay()
	local pnl = panel(ov, 0.06, 0.05, 0.88, 0.9); pnl.ZIndex = 51
	if kira == nil and not others then kira = P and C.kiraOf(P, id) > 0 end
	local ch = 0.8
	local cw = cardW(ch * 0.9) / 0.88
	local cf = place(cardFrame(pnl, id, { kira = kira and true or false, mine = not others, noText = true }), 0.03, 0.04, cw, ch)
	if Images.cards[id] then
		local chip = place(label(cf, "🔍 大きく見る", { BackgroundColor3 = Color3.fromRGB(0, 0, 0), BackgroundTransparency = 0.3, ZIndex = 53 }, 16), 0.46, 0.89, 0.5, 0.08)
		corner(chip, 0.4)
		local zb = make("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 53 }, cf)
		zb.Activated:Connect(function() showArt(id, kira) end)
	end
	local tx0 = 0.05 + cw
	local tx = place(make("Frame", { BackgroundTransparency = 1 }, pnl), tx0, 0.04, 0.97 - tx0, 0.8)
	make("UIListLayout", { Padding = UDim.new(0.012, 0), SortOrder = Enum.SortOrder.LayoutOrder }, tx)
	local function line(text, h, color, max)
		local l = label(tx, text, { Size = UDim2.fromScale(1, h), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = color or WHITE }, max or 22)
		l.LayoutOrder = #tx:GetChildren()
		return l
	end
	-- 覚醒の前・後のカードへ飛べるボタン
	local function evoLink(text, to)
		local b = button(tx, text, Color3.fromRGB(70, 50, 120), function() showDetail(to, nil, others, extra and function(p2) extra(p2, to) end or nil) end, 18)
		b.Size = UDim2.fromScale(1, 0.07); b.LayoutOrder = #tx:GetChildren(); b.ZIndex = 52
		b.TextXAlignment = Enum.TextXAlignment.Left
		return b
	end
	line(c.name .. "  [" .. c.r .. "]", 0.09, GOLD, 30)
	if c.item then
		line("どうぐカード", 0.055, MUTED)
		line("🎒 " .. (c.itemText or ""), 0.16)
		line("自分の番に手札から使えます。使ったらなくなります。", 0.1, MUTED)
	elseif c.field then
		line("場所カード", 0.055, MUTED)
		line("🏞️ " .. (c.itemText or ""), 0.16)
		line("自分の番に手札から出せます。場所は1つだけで、新しい場所を出すと入れ替わります。", 0.12, MUTED)
	else
		line(ICON[c.el] .. C.EL[c.el].n .. "属性 ・ HP " .. c.hp .. (c.from and " ・ 覚醒した幻獣" or " ・ 覚醒前の幻獣"), 0.055, MUTED)
		if c.from then
			evoLink("  ⬅ 覚醒前：" .. D.cards[c.from].name .. "（タップで見る）", c.from)
			line("　" .. D.cards[c.from].name .. "に重ねて覚醒。ダメージとエネルギーは引きつぐ", 0.05, MUTED, 16)
		else
			for _, o in ipairs(D.list) do
				if o.from == id then evoLink("  ✨ 覚醒すると：" .. o.name .. "（タップで見る）", o.id) end
			end
		end
		for _, a in ipairs(c.atks) do
			line(costText(a.cost) .. "  " .. a.n .. "   " .. (a.d > 0 and a.d or ""), 0.075, WHITE, 24)
			if a.fx then line("　" .. string.format(C.FX[a.fx], a.v), 0.05, MUTED, 18) end
		end
		local anyCost = false
		for _, a in ipairs(c.atks) do for _, e in ipairs(a.cost) do if e == "any" then anyCost = true end end end
		if anyCost then line("⚪ は、どの属性のエネルギーでもOK（" .. ICON[c.el] .. " は" .. C.EL[c.el].n .. "エネルギーだけ）", 0.045, MUTED, 16) end
		local w = C.weakOf(c.el)
		line("弱点 " .. ICON[w] .. "+20 ・ 交代 " .. (c.rt > 0 and string.rep("⚪", math.min(C.RT_MAX or 1, c.rt)) or "なし"), 0.055, MUTED)
	end
	line("「" .. (c.fl or "") .. "」", 0.07, MUTED, 17)
	if D.lore[id] then line("🤫 ひみつ：" .. D.lore[id], 0.09, Color3.fromRGB(255, 200, 230), 17) end
	if extra then extra(pnl, id); return end
	if not others and P and (P.cards[id] or 0) > 0 then
		local k = C.kiraOf(P, id)
		place(label(pnl, "持っている数 " .. P.cards[id] .. "枚" .. (k > 0 and ("（うちキラ版 " .. k .. "枚）") or ""), { TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52 }, 18), tx0, 0.85, 0.25, 0.05)
		local isFav = P.fav == id
		local fb = place(button(pnl, isFav and "⭐ お気に入り中" or "⭐ お気に入り", isFav and GRAY or PURPLE, function()
			if isFav then return end
			local r = call("setFav", id)
			if r and r.ok then sfx("get"); toast("⭐ " .. c.name .. " をお気に入りにしました（「トレード」で名前のとなりに飾られます）"); showDetail(id) end
		end, 18), tx0 + 0.26, 0.86, 0.18, 0.1)
		fb.ZIndex = 52
	end
	-- パックを開けたあとの一覧から見たときは、閉じると一覧にもどる（10パックの続きもそのまま）
	local close = place(button(pnl, "閉じる", GOLD, function()
		local back = DK.detailBack
		DK.detailBack = nil
		if back then back() else closeOverlay() end
	end), 0.79, 0.86, 0.18, 0.1)
	close.ZIndex = 52
end

-- ---------- データ ----------
P = { cards = {}, coins = 0, charges = 0, nextIn = 0, stats = {}, daily = { claimed = {} }, claimed = {}, tickets = { prem = 0 } }
local gotAt = os.clock()
local renderHome, renderBook, renderBattleSetup, renderShop, renderQuests, renderDeck, renderTrade
local current = "home"

call = function(action, a1, a2)
	local ok, res = pcall(function() return api:InvokeServer(action, a1, a2) end)
	if not ok or type(res) ~= "table" then toast("通信エラー。もう一度試してね"); return nil end
	if res.profile then P = res.profile; myPasses = P.passes or {}; gotAt = os.clock() end
	if res.err then toast(res.err) end
	if res.evGift then DK.showEvGift(res.evGift) end
	return res
end
local function owned(id) return P.cards[id] or 0 end
local function myKira(id) return C.kiraOf(P, id) end
local function kinds() local n = 0 for _, c in ipairs(D.list) do if owned(c.id) > 0 then n = n + 1 end end return n end

local function readyQuests()
	local n = 0
	for _, q in ipairs(C.QUESTS) do if C.questState(D, q, P) == "ready" then n = n + 1 end end
	return n
end
local function refreshTop()
	coinChip.Text = "💰 " .. P.coins
	packChip.Text = "🎁 無料 " .. P.charges
	if navButtons.quest then
		local n = readyQuests()
		navButtons.quest.Text = (n > 0) and ("📜 クエスト❗") or "📜 クエスト"
	end
end

local function go(name)
	current = name
	for n, f in pairs(pages) do f.Visible = n == name end
	for n, b in pairs(navButtons) do b.BackgroundColor3 = (n == name) and PURPLE or PANEL end
	if name == "home" then renderHome() elseif name == "book" then renderBook() elseif name == "shop" then renderShop() elseif name == "quest" then renderQuests() elseif name == "deck" then renderDeck() elseif name == "trade" then renderTrade() else renderBattleSetup() end
end
local NAV = { { "home", "🏠 ホーム" }, { "shop", "💰 ショップ" }, { "book", "📖 図鑑" }, { "battle", "⚔️ バトル" }, { "quest", "📜 クエスト" }, { "trade", "🤝 トレード" } }
for i, nb in ipairs(NAV) do
	local b = place(button(nav, nb[2], PANEL, function() go(nb[1]) end, 20), 0.01 + (i - 1) * 0.1645, 0.12, 0.155, 0.76)
	navButtons[nb[1]] = b
end

-- ---------- パック開封 ----------
local openPackFlow
local PACK_IMG = { base = "pack", tsuki = "pack3", yuki = "pack5", xmas = "pack7" }
local PREM_IMG = { base = "pack2", tsuki = "pack4", yuki = "pack6", xmas = "pack8" } -- プレミアムパックの絵（パックごと）
local PACK_ASPECT = { pack = 0.743, pack2 = 0.667, pack3 = 0.679, pack4 = 0.667, pack5 = 0.667, pack6 = 0.667, pack7 = 0.667, pack8 = 0.667 } -- パックの絵の よこ÷たて
local function packName(pack)
	for _, k in ipairs(D.packs) do if k.id == pack then return k.n end end
	return "幻獣覚醒パック"
end
-- プレミアムパックの後光：うしろで回る光の筋と、ぼんやり光る輪とキラキラ
-- parent の中の (x, y, w, h) のパックのうしろに置く
function PREM_IMG.halo(parent, x, y, w, h, z)
	local root = make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x + w / 2, y + h / 2), Size = UDim2.fromScale(w * 1.9, h * 1.5), ZIndex = z or 1 }, parent)
	make("UIAspectRatioConstraint", { AspectRatio = 1 }, root)
	-- やわらかい光の輪（外ほどうすく）
	for k = 1, 4 do
		local r = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.35 + k * 0.15, 0.35 + k * 0.15),
			BackgroundColor3 = Color3.fromRGB(255, 220, 120), BackgroundTransparency = 0.6 + k * 0.08, BorderSizePixel = 0, ZIndex = z or 1 }, root)
		corner(r, 1)
	end
	-- 回る光の筋
	local spin = make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = z or 1 }, root)
	for k = 0, 11 do
		local ray = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.07, 1), Rotation = k * 15,
			BackgroundColor3 = Color3.fromRGB(255, 236, 170), BorderSizePixel = 0, ZIndex = z or 1 }, spin)
		make("UIGradient", { Rotation = 90, Transparency = nseq({ { 0, 1 }, { 0.3, 0.55 }, { 0.5, 0.25 }, { 0.7, 0.55 }, { 1, 1 } }) }, ray)
	end
	fxReg[spin] = function(t) spin.Rotation = (t * 12) % 360 end
	-- キラキラ
	for k = 1, 8 do
		local sp = make("TextLabel", { BackgroundTransparency = 1, Text = "✨", TextScaled = true, Font = FONT, TextColor3 = Color3.fromRGB(255, 245, 200), AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromScale(0.06, 0.06), ZIndex = z or 1 }, root)
		local a, rr, ph = k * 0.785, 0.32 + (k % 3) * 0.05, k * 0.9
		sp.Position = UDim2.fromScale(0.5 + rr * math.cos(a), 0.5 + rr * math.sin(a))
		fxReg[sp] = function(t) sp.TextTransparency = 0.2 + 0.8 * math.abs(math.sin(t * 1.7 + ph)) end
	end
	return root
end
local function packImage(parent, kind, pack)
	local pid = Images[PREM_IMG[pack or "base"] or "pack2"]
	local id = (kind == "premium") and pid or Images[PACK_IMG[pack or "base"] or "pack"]
	if kind == "premium" and not id then id = Images[PACK_IMG[pack or "base"] or "pack"] end
	if id then
		local im = make("ImageLabel", { BackgroundTransparency = 1, Image = id, ScaleType = Enum.ScaleType.Fit }, parent)
		if kind == "premium" and not pid then
			-- プレミアム用の絵がまだないパック：通常の絵に金のリボンをつける
			local rb = make("TextLabel", { Text = "👑 PREMIUM", TextScaled = true, Font = FONT, TextColor3 = Color3.fromRGB(70, 40, 0), BackgroundColor3 = GOLD,
				Size = UDim2.fromScale(0.9, 0.11), Position = UDim2.fromScale(0.05, 0.03), ZIndex = (im.ZIndex or 1) + 1 }, im)
			corner(rb, 0.3); make("UIGradient", { Color = GOLDSEQ, Rotation = 90 }, rb)
		end
		return im
	end
	local f = make("Frame", { BackgroundColor3 = (kind == "premium") and Color3.fromRGB(160, 40, 90) or PURPLE }, parent)
	corner(f, 0.08); stroke(f, GOLD, 3)
	place(label(f, (kind == "premium") and "👑\nプレミアム\nパック" or "🎴\n" .. packName(pack), nil, 40), 0.05, 0.1, 0.9, 0.8)
	return f
end

-- キラ版が出たとき：虹色のフラッシュ、回る光の筋、飛び散る星
local function kiraBurst(parent, cx, cy)
	local root = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 51 }, parent)
	local fl = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0.05, BorderSizePixel = 0, ZIndex = 51 }, root)
	make("UIGradient", { Color = RAINBOW, Rotation = 30 }, fl)
	TweenService:Create(fl, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
	-- 回る光の筋（カードのうしろ）
	local rays = make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(cx, cy), Size = UDim2.fromScale(0.9, 1.6), ZIndex = 51 }, root)
	make("UIAspectRatioConstraint", { AspectRatio = 1 }, rays)
	for k = 1, 12 do
		local r = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.035, 1), Rotation = k * 15,
			BackgroundColor3 = WHITE, BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = 51 }, rays)
		make("UIGradient", { Color = RAINBOW, Rotation = 90, Transparency = nseq({ { 0, 1 }, { 0.3, 0.55 }, { 0.5, 0.15 }, { 0.7, 0.55 }, { 1, 1 } }) }, r)
	end
	rays.Size = UDim2.fromScale(0.2, 0.36)
	TweenService:Create(rays, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromScale(0.9, 1.6) }):Play()
	fxReg[rays] = function(t) rays.Rotation = (t * 25) % 360 end
	-- 飛び散る星
	for k = 1, 18 do
		local a = math.random() * math.pi * 2
		local d = 0.18 + math.random() * 0.3
		local sz = 0.025 + math.random() * 0.03
		local st = make("TextLabel", { BackgroundTransparency = 1, Text = "✨", TextScaled = true, Font = FONT, AnchorPoint = Vector2.new(0.5, 0.5),
			TextColor3 = Color3.fromHSV(math.random(), 0.35, 1), Position = UDim2.fromScale(cx, cy), Size = UDim2.fromScale(sz, sz * ASPECT), ZIndex = 53 }, root)
		TweenService:Create(st, TweenInfo.new(0.8 + math.random() * 0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Position = UDim2.fromScale(cx + math.cos(a) * d, cy + math.sin(a) * d * ASPECT * 0.6), TextTransparency = 1, Rotation = math.random(-180, 180) }):Play()
	end
	return root
end

DK.specialPack = function(ov, pk, res, hint)
	if not (res.legend or res.god) then return nil end
	local legend = res.legend
	local root = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 50 }, ov)
	-- うしろの光の筋（ぐるぐる回る）
	local rays = make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(1.1, 1.1), ZIndex = 50 }, root)
	make("UIAspectRatioConstraint", { AspectRatio = 1 }, rays)
	for k = 0, 11 do
		local bar = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.07, 1), Rotation = k * 15,
			BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 50 }, rays)
		make("UIGradient", { Rotation = 90, Color = legend and RAINBOW or GOLDSEQ, Transparency = nseq({ { 0, 1 }, { 0.3, 0.35 }, { 0.5, 1 }, { 0.7, 0.35 }, { 1, 1 } }) }, bar)
	end
	local glow = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.42, 0.8), BackgroundColor3 = legend and WHITE or GOLD,
		BackgroundTransparency = 0.5, BorderSizePixel = 0, ZIndex = 50 }, root)
	corner(glow, 0.5)
	make("UIGradient", { Color = legend and RAINBOW or GOLDSEQ, Transparency = nseq({ { 0, 1 }, { 0.5, 0.2 }, { 1, 1 } }) }, glow)
	local sp = make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.5, 0.85), ZIndex = 56 }, root)
	sparkles(sp, legend and 16 or 10, legend and WHITE or Color3.fromRGB(255, 235, 150))
	-- 上の文字
	-- 開ける前は、まだ何のパックかは言わない（「いつもと様子が違う…？」だけ）
	local msg = legend and "🌈 …!? いつもと様子が違う…!? 🌈" or "✨ …あれ？ いつもと様子が違うようだ…？ ✨"
	local banner = place(label(root, msg, { TextColor3 = legend and WHITE or GOLD, TextStrokeTransparency = 0, ZIndex = 57 }, 34), 0.05, 0.02, 0.9, 0.08)
	local bg = legend and make("UIGradient", { Color = RAINBOW }, banner) or nil
	local px = pk.Position
	fxReg[root] = function(t)
		rays.Rotation = (t * (legend and 40 or 25)) % 360
		glow.BackgroundTransparency = 0.45 + 0.2 * math.sin(t * 5)
		if bg then bg.Offset = Vector2.new(math.sin(t * 1.5) * 0.5, 0) end
		banner.TextTransparency = 0.1 * math.sin(t * 6)
		if pk.Parent and root.Parent then -- パックが小きざみにふるえる（ドキドキ）
			local shake = legend and 0.007 or ((t % 1.6 < 0.5) and 0.003 or 0)
			pk.Position = px + UDim2.fromScale(math.sin(t * 60) * shake, math.cos(t * 47) * shake * 0.5)
		end
		if legend then rays.Size = UDim2.fromScale(1.1 + 0.08 * math.sin(t * 3), 1.1 + 0.08 * math.sin(t * 3)) end
	end
	-- 画面が暗くなり、光の輪が広がり、星がふってくる（伝説は虹色で、もっと多く・強く）
	do
		local SEQ = legend and RAINBOW or GOLDSEQ
		local dark = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(0, 0, 0), BackgroundTransparency = legend and 0.35 or 0.5, BorderSizePixel = 0, ZIndex = 49 }, root)
		local tint = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0.85, BorderSizePixel = 0, ZIndex = 49 }, root)
		local tg = make("UIGradient", { Color = SEQ, Rotation = 30 }, tint)
		-- 虹色の衝撃波（輪が広がる）
		local rings = {}
		for k = 1, legend and 3 or 2 do
			local ring = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.1, 0.1), BackgroundTransparency = 1, ZIndex = 50 }, root)
			make("UIAspectRatioConstraint", { AspectRatio = 1 }, ring)
			corner(ring, 0.5)
			local st = make("UIStroke", { Thickness = 6, Color = WHITE }, ring)
			make("UIGradient", { Color = SEQ }, st)
			rings[k] = { f = ring, st = st }
		end
		-- 王冠と星がふってくる
		local falls = {}
		for k = 1, legend and 10 or 6 do
			local f = make("TextLabel", { BackgroundTransparency = 1, Text = (legend and k % 3 == 0) and "👑" or "✨", TextScaled = true, Font = FONT, Size = UDim2.fromScale(0.04, 0.07), ZIndex = 56 }, root)
			falls[k] = { f = f, x = (k - 0.5) / (legend and 10 or 6), sp = 0.15 + (k % 4) * 0.05, off = k * 0.37 }
		end
		fxReg[dark] = function(t)
			tg.Offset = Vector2.new(math.sin(t * 1.2) * 0.5, 0)
			tint.BackgroundTransparency = 0.82 + 0.08 * math.sin(t * 4)
			for k, r in ipairs(rings) do
				local u = ((t * 0.9) + k / 3) % 1
				r.f.Size = UDim2.fromScale(0.1 + u * 1.2, 0.1 + u * 1.2)
				r.st.Transparency = u
			end
			for _, fl in ipairs(falls) do
				local y = ((t * fl.sp + fl.off) % 1.2) - 0.1
				fl.f.Position = UDim2.fromScale(fl.x, y)
				fl.f.Rotation = math.sin(t * 2 + fl.off) * 20
			end
		end
	end
	flash(true); sfx(legend and "ssr" or "rare")
	if legend then task.delay(0.4, function() if root.Parent then sfx("special") end end) end
	if hint then hint.Text = "👉 …なにかが起きそう!? 線をなぞって開けよう！" end
	return function() if root.Parent then root:Destroy() end; pk.Position = px end
end

local function revealPack(res, again)
	local ov = openOverlay()
	local ids, isNew, isKira = res.ids, res.isNew, res.kira or {}
	-- 1) パックの上のラインを指でなぞって開ける
	local imgKey = PACK_IMG[res.pack or "base"] or "pack"
	if res.kind == "premium" and Images[PREM_IMG[res.pack or "base"] or "pack2"] then imgKey = PREM_IMG[res.pack or "base"] end
	local TOP = 0.12 -- 切り取る部分（上 12%）
	local pk = make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.1), Size = UDim2.fromScale(0.3, 0.64), ZIndex = 51 }, ov)
	make("UIAspectRatioConstraint", { AspectRatio = PACK_ASPECT[imgKey] or 0.8, AspectType = Enum.AspectType.FitWithinMaxSize }, pk)
	local halo = (res.kind == "premium") and PREM_IMG.halo(ov, 0.35, 0.1, 0.3, 0.64, 50) or nil
	local function part(y0, y1)
		-- CanvasGroup は回転しても はみ出した部分をきちんと切る（Frame だと回転中に絵ぜんぶが見えてしまう）
		local clip = make("CanvasGroup", { BackgroundTransparency = 1, ClipsDescendants = true, Position = UDim2.fromScale(0, y0), Size = UDim2.fromScale(1, y1 - y0), ZIndex = 51 }, pk)
		local im = packImage(clip, res.kind, res.pack)
		im.Position = UDim2.fromScale(0, -y0 / (y1 - y0)); im.Size = UDim2.fromScale(1, 1 / (y1 - y0)); im.ZIndex = 51
		return clip
	end
	local bottom, top = part(TOP, 1), part(0, TOP)
	-- 切り取り線（点線）と、なぞった光
	local guide = make("Frame", { BackgroundTransparency = 1, Position = UDim2.fromScale(0.02, TOP - 0.006), Size = UDim2.fromScale(0.96, 0.012), ZIndex = 53 }, pk)
	for k = 0, 15 do
		make("Frame", { BackgroundColor3 = WHITE, BackgroundTransparency = 0.25, BorderSizePixel = 0, Position = UDim2.fromScale(k / 16, 0), Size = UDim2.fromScale(0.035, 1), ZIndex = 53 }, guide)
	end
	local cut = make("Frame", { BackgroundColor3 = WHITE, BorderSizePixel = 0, Position = UDim2.fromScale(0, TOP - 0.012), Size = UDim2.fromScale(0, 0.024), ZIndex = 54 }, pk)
	make("UIGradient", { Color = GOLDSEQ, Transparency = nseq({ { 0, 0.6 }, { 0.85, 0 }, { 1, 0 } }) }, cut)
	corner(cut, 0.5)
	local tip = make("TextLabel", { BackgroundTransparency = 1, Text = "✨", TextScaled = true, Font = FONT, TextColor3 = Color3.fromRGB(255, 245, 200), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, TOP), Size = UDim2.fromScale(0.16, 0.1), TextTransparency = 1, ZIndex = 55 }, pk)
	local finger = make("TextLabel", { BackgroundTransparency = 1, Text = "👆", TextScaled = true, Font = FONT, AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.1, TOP + 0.02), Size = UDim2.fromScale(0.2, 0.12), ZIndex = 55 }, pk)
	fxReg[finger] = function(t)
		local u = (t % 1.8) / 1.4
		finger.Position = UDim2.fromScale(0.08 + 0.84 * math.min(1, u), TOP + 0.02)
		finger.TextTransparency = (u > 1) and 1 or 0.1
	end
	fxReg[tip] = function(t) tip.Rotation = (t * 200) % 360 end
	local hint = place(label(ov, "👉 パックの上の線を、指でなぞって開けよう！", { ZIndex = 52, TextStrokeTransparency = 0.3 }, 28), 0.2, 0.78, 0.6, 0.08)
	-- とくべつなパック（キラキラ・伝説）：開ける前から、パックのうしろで光がまわり、パックがふるえる
	local special = DK.specialPack(ov, pk, res, hint)
	local tap = make("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 60 }, ov)
	local idx, phase = 0, "pack"
	local bestR = 0
	for _, id in ipairs(ids) do bestR = math.max(bestR, C.RORDER[D.cards[id].r]) end
	local shown, stackView
	local ssrCutin, ssrSeen = nil, {} -- SSR は、はじめて見えた瞬間（束の一番上に来たとき）にカットイン
	-- まだ見ていないカード（idx から後ろ）を束にして出す
	local useStack = true
	for _, id in ipairs(ids) do if not Images.cards[id] then useStack = false end end
	local function openStack()
		if stackView then stackView.destroy() end
		local rest, restK = {}, {}
		for k = idx, #ids do table.insert(rest, ids[k]); table.insert(restK, isKira[k] or false) end
		phase = "stack"
		hint.Text = ""
		stackView = DK.packStack(ov, rest, restK)
		local c = D.cards[ids[idx]]
		if c and c.r == "SSR" and not ssrSeen[idx] then
			ssrSeen[idx] = true
			phase = "flying"
			ssrCutin(c)
			if phase == "flying" then phase = "stack" end
		end
	end
	local function summary()
		if stackView then stackView.destroy(); stackView = nil end
		phase = "done"
		clear(ov)
		place(label(ov, "ゲットしたカード", { ZIndex = 51, TextColor3 = GOLD }, 34), 0.3, 0.06, 0.4, 0.08)
		local h = 0.5
		local w = cardW(h)
		local x0 = 0.5 - (w * 5 + 0.015 * 4) / 2
		do
			for i, id in ipairs(ids) do
				local cf = place(cardFrame(ov, id, { button = true, mine = true, kira = isKira[i] and true or false }), x0 + (i - 1) * (w + 0.015), 0.18, w, h)
				cf.ZIndex = 51
				cf.Activated:Connect(function() DK.detailBack = summary; showDetail(id) end)
				if isNew[i] then
					local nl = place(label(ov, "NEW", { BackgroundColor3 = RED, ZIndex = 53 }, 16), x0 + (i - 1) * (w + 0.015) + w * 0.6, 0.16, w * 0.4, 0.05)
					corner(nl, 0.4)
				end
			end
		end
		local b1 = place(button(ov, "閉じる", GOLD, function() closeOverlay(); go(current) end), 0.52, 0.85, 0.16, 0.1); b1.ZIndex = 51
		if again then
			local b2 = place(button(ov, again.text, PURPLE, function() closeOverlay(); again.fn() end), 0.3, 0.85, 0.2, 0.1); b2.ZIndex = 51
			if again.alt then
				local b3 = place(button(ov, again.alt.text, RED, function() closeOverlay(); again.alt.fn() end, 18), 0.7, 0.85, 0.22, 0.1); b3.ZIndex = 51
			end
		end
	end
	local burst
	-- SSR が出たとき：必殺技のようなカットイン
	ssrCutin = function(c)
		local col = elColor(c.el or "any")
		local root = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(0, 0, 0), BackgroundTransparency = 0.15, ZIndex = 70, ClipsDescendants = true }, ov)
		local band = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(1.6, 0.5), Position = UDim2.fromScale(-0.8, 0.5), Rotation = -8,
			BackgroundColor3 = col, BorderSizePixel = 0, ZIndex = 71 }, root)
		stroke(band, GOLD, 4)
		make("UIGradient", { Color = ColorSequence.new(col:Lerp(Color3.fromRGB(0, 0, 0), 0.55), col:Lerp(WHITE, 0.3)) }, band)
		TweenService:Create(band, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5, 0.5) }):Play()
		for k = 1, 12 do
			local y = 0.25 + (k - 1) * 0.045
			local ln = make("Frame", { Size = UDim2.fromScale(0.25 + math.random() * 0.3, 0.006), Position = UDim2.fromScale(1.1, y),
				BackgroundColor3 = WHITE, BackgroundTransparency = 0.2, BorderSizePixel = 0, ZIndex = 72 }, root)
			TweenService:Create(ln, TweenInfo.new(0.3 + math.random() * 0.3, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 4), { Position = UDim2.fromScale(-0.6, y) }):Play()
		end
		-- 幻獣の絵（横から飛びこんで、少しずつ近づく）
		local img = Images.cards[c.id]
		local art
		if img then
			art = make("ImageLabel", { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Image = img, ScaleType = Enum.ScaleType.Crop, ZIndex = 73 }, root)
			corner(art, 0.05)
		else
			art = label(root, ICON[c.el] or "✨", { AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 73 }, 200)
		end
		art.Size = UDim2.fromScale(0.36, 0.86)
		art.Position = UDim2.fromScale(1.3, 0.5)
		stroke(art, GOLD, 4)
		TweenService:Create(art, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.27, 0.5) }):Play()
		task.delay(0.3, function()
			if art.Parent then TweenService:Create(art, TweenInfo.new(1.3, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(0.4, 0.95) }):Play() end
		end)
		local big = place(label(root, "SSR", { ZIndex = 74, TextColor3 = GOLD, TextStrokeTransparency = 0, TextTransparency = 1 }, 160), 0.48, 0.22, 0.5, 0.34)
		make("UIGradient", { Color = GOLDSEQ, Rotation = 90 }, big)
		local sc = make("UIScale", { Scale = 3 }, big)
		-- 「○○が現れた！」は大きく、うしろの帯と同じ角度でななめに
		local sub = place(label(root, "✨ " .. c.name .. " が 現れた！", { TextWrapped = false, ZIndex = 74, TextStrokeTransparency = 0, TextStrokeColor3 = Color3.fromRGB(40, 20, 0), TextTransparency = 1, Rotation = -8 }, 72), 0.43, 0.55, 0.56, 0.17)
		sfx("special")
		task.wait(0.25)
		big.TextTransparency = 0
		TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		task.spawn(function()
			for k = 1, 8 do root.Position = UDim2.fromScale((k % 2 == 0) and 0.01 or -0.01, (k % 3 == 0) and 0.008 or -0.006); task.wait(0.03) end
			root.Position = UDim2.fromScale(0, 0)
		end)
		task.wait(0.35)
		sub.TextTransparency = 0
		task.wait(0.9)
		flash(true)
		root:Destroy()
	end
	-- パックから出たカードを見栄えよく：大きなレア度・HP・名前の帯
	local function showcase(id, kira, new)
		local c = D.cards[id]
		local h = 0.7
		local holder = place(make("Frame", { BackgroundTransparency = 1, ZIndex = 52 }, ov), 0.5 - cardW(h) / 2, 0.08, cardW(h), h)
		local cf = cardFrame(holder, id, { mine = true, kira = kira, noText = true })
		cf.Size = UDim2.fromScale(1, 1); cf.ZIndex = 52
		-- レア度（左上）
		-- 黒い字は見えにくいので、暗い帯に金色（SR・SSR）／白（N・R）の太い字
		local shinyR = c.r == "SSR" or c.r == "SR"
		local rb = place(label(cf, c.r, { BackgroundColor3 = Color3.fromRGB(20, 12, 40), BackgroundTransparency = 0.2, TextColor3 = shinyR and GOLD or WHITE,
			TextStrokeColor3 = Color3.fromRGB(60, 30, 0), TextStrokeTransparency = 0, ZIndex = 55 }, 40), 0.04, 0.03, (#c.r >= 3) and 0.3 or 0.22, 0.09)
		corner(rb, 0.35); make("UIStroke", { Color = shinyR and GOLD or WHITE, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, rb)
		-- HP（右上）
		if not c.item and not c.field then
			local hp = place(label(cf, "HP " .. c.hp, { BackgroundColor3 = Color3.fromRGB(0, 0, 0), BackgroundTransparency = 0.35, TextStrokeTransparency = 0.4, ZIndex = 55 }, 36), 0.6, 0.03, 0.36, 0.09)
			corner(hp, 0.35)
		end
		-- 名前の帯（下）
		local plate = place(make("Frame", { BackgroundColor3 = Color3.fromRGB(10, 6, 30), BorderSizePixel = 0, ZIndex = 54 }, cf), 0, 0.74, 1, 0.26)
		make("UIGradient", { Rotation = 90, Transparency = nseq({ { 0, 1 }, { 0.35, 0.25 }, { 1, 0.05 } }) }, plate)
		local accent = place(make("Frame", { BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 55 }, plate), 0.08, 0.3, 0.84, 0.025)
		make("UIGradient", { Color = ColorSequence.new(elColor(c.el or "any"), GOLD), Transparency = nseq({ { 0, 1 }, { 0.5, 0 }, { 1, 1 } }) }, accent)
		place(label(plate, c.name, { TextWrapped = false, ZIndex = 56, TextStrokeTransparency = 0.2, TextColor3 = (c.r == "SSR") and Color3.fromRGB(255, 236, 160) or WHITE }, 44), 0.05, 0.36, 0.9, 0.36)
		local kind = c.item and "🎒 どうぐカード" or (c.field and "🏞️ 場所カード") or (ICON[c.el] .. " " .. C.EL[c.el].n .. "属性" .. (c.from and "・覚醒" or ""))
		place(label(plate, kind, { ZIndex = 56, TextColor3 = MUTED }, 22), 0.05, 0.74, 0.9, 0.2)
		-- NEW：光の筋がカードの上をすべり、NEW! の札がはずむ
		if new then
			local sweep = make("Frame", { BackgroundColor3 = WHITE, BorderSizePixel = 0, Size = UDim2.fromScale(0.35, 1.6), AnchorPoint = Vector2.new(0.5, 0.5), Rotation = 20, ZIndex = 57 }, cf)
			make("UIGradient", { Transparency = nseq({ { 0, 1 }, { 0.5, 0.45 }, { 1, 1 } }) }, sweep)
			fxReg[sweep] = function(t) local u = (t % 2.2) / 1.1; sweep.Position = UDim2.fromScale(-0.4 + 1.8 * math.min(u, 1), 0.5); sweep.Visible = u <= 1 end
			local nb = make("TextLabel", { Text = "NEW!", TextScaled = true, Font = FONT, TextColor3 = WHITE, TextStrokeTransparency = 0.2, BackgroundColor3 = RED,
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.92, 0.0), Size = UDim2.fromScale(0.34, 0.09), Rotation = 12, ZIndex = 60 }, holder)
			corner(nb, 0.4); make("UIStroke", { Color = GOLD, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, nb)
			make("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(255, 120, 120), Color3.fromRGB(220, 30, 60)), Rotation = 90 }, nb)
			local ns = make("UIScale", { Scale = 1 }, nb)
			fxReg[ns] = function(t) ns.Scale = 1 + 0.08 * math.sin(t * 6) end
			-- まわりの光
			local glow = make("Frame", { BackgroundColor3 = GOLD, BackgroundTransparency = 0.6, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.08, 1.06), ZIndex = 51 }, holder)
			corner(glow, 0.09)
			make("UIGradient", { Color = RAINBOW, Rotation = 0 }, glow)
			fxReg[glow] = function(t) glow.BackgroundTransparency = 0.55 + 0.25 * math.sin(t * 4) end
		end
		return holder
	end
	local function showCard()
		if shown then shown:Destroy() end
		if burst then burst:Destroy(); burst = nil end
		local id = ids[idx]
		local c = D.cards[id]
		local h = 0.7
		local kira = isKira[idx] and true or false
		if c.r == "SSR" and not ssrSeen[idx] then
			ssrSeen[idx] = true
			phase = "flying"
			ssrCutin(c)
			phase = "cards"
		elseif c.r == "SSR" then flash(true) end
		if kira then burst = kiraBurst(ov, 0.5, 0.08 + h / 2) end
		shown = showcase(id, kira, isNew[idx])
		hint.Text = idx .. " / " .. #ids .. "　なぞるかタップで次へ"
		if kira then sfx("ssr"); task.delay(0.25, function() sfx("rare") end)
		elseif c.r == "SSR" then sfx("ssr")
		elseif c.r == "SR" then flash(false); sfx("rare")
		else sfx(isNew[idx] and "get" or "flip") end
		shown.Size = UDim2.fromScale(cardW(h) * 0.85, h * 0.85)
		TweenService:Create(shown, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromScale(cardW(h), h) }):Play()
	end
	-- パックを開ける（線を最後までなぞったとき）
	local progress = 0
	local function setProgress(u)
		progress = u
		cut.Size = UDim2.fromScale(u, 0.024)
		tip.Position = UDim2.fromScale(u, TOP)
		tip.TextTransparency = (u > 0.01) and 0 or 1
		pk.Rotation = math.sin(u * 30) * u * 1.5
	end
	local function tear(dir)
		if phase ~= "pack" and phase ~= "swipe" then return end
		phase = "opening"
		fxReg[finger] = nil; finger:Destroy(); guide:Destroy(); tip:Destroy()
		if special then special(); special = nil end
		setProgress(1); pk.Rotation = 0
		flash(bestR >= 3)
		sfx("tear"); if bestR >= 2 then sfx("rare") end
		-- 切れた上の部分がとんでいく
		TweenService:Create(top, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Position = UDim2.fromScale(0.45 * dir, -0.35), Rotation = 35 * dir }):Play()
		TweenService:Create(top, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { GroupTransparency = 1 }):Play()
		TweenService:Create(cut, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
		-- 中から光があふれる
		local light = make("Frame", { BackgroundColor3 = Color3.fromRGB(255, 245, 210), BorderSizePixel = 0, Position = UDim2.fromScale(0.05, TOP - 0.02), Size = UDim2.fromScale(0.9, 0.05), ZIndex = 52 }, pk)
		make("UIGradient", { Rotation = 90, Transparency = nseq({ { 0, 1 }, { 0.5, 0 }, { 1, 1 } }) }, light)
		TweenService:Create(light, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromScale(0.9, 0.35), Position = UDim2.fromScale(0.05, TOP - 0.17) }):Play()
		task.wait(0.45)
		TweenService:Create(pk, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromScale(0.5, 1.1) }):Play()
		task.wait(0.3)
		if res.pity and not res.god then toast("天井！ " .. res.pity .. "確定！") end
		pk:Destroy(); if halo then halo:Destroy() end
		-- 開けてはじめて、何のパックかがわかる：大きなカットイン
		if res.legend or res.god then
			DK.specialCut(ov, res.legend)
			task.wait(1.6)
		end
		-- 1枚ずつ見る前に、5枚の束でドキドキ：横からのぞくと、キラ・SSRのふちが虹色に光る
		idx = 1
		if useStack then openStack() else phase = "cards"; showCard() end
	end
	-- 次のカードへ（なぞった方向にカードがとんでいく）
	local function nextCard(dir)
		if phase ~= "cards" then return end
		local old = shown
		shown = nil
		if old then
			phase = "flying"
			TweenService:Create(old, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ Position = old.Position + UDim2.fromScale(0.7 * dir, 0.05), Rotation = 25 * dir }):Play()
			task.delay(0.22, function() if old then old:Destroy() end end)
			phase = "cards"
		end
		idx = idx + 1
		if idx > #ids then tap:Destroy(); summary()
		elseif useStack then openStack() -- 1枚見たら、のこりの束にもどる（最後までドキドキ）
		else showCard() end
	end
	local cardBase
	local drag = dragOn(tap, {
		start = function()
			if phase == "cards" and shown then cardBase = shown.Position end
		end,
		move = function(dx, dy)
			if phase == "pack" or phase == "swipe" then
				local w = math.max(60, pk.AbsoluteSize.X * 0.9)
				local u = math.min(1, math.max(progress, math.abs(dx) / w))
				if u > progress + 0.08 then sfx("click") end
				phase = "swipe"
				setProgress(u)
				if u >= 0.85 then tear(dx >= 0 and 1 or -1) end
			elseif phase == "cards" and shown and cardBase then
				shown.Position = cardBase + UDim2.fromOffset(dx, dy * 0.25)
				shown.Rotation = dx / 25
			end
		end,
		stop = function(dx)
			if phase == "swipe" then
				phase = "pack"
				local from = progress
				task.spawn(function() -- 途中でやめたら線がもどる
					for k = 1, 8 do if phase ~= "pack" then return end setProgress(from * (1 - k / 8)); task.wait(0.02) end
				end)
			elseif phase == "cards" and shown and cardBase then
				if math.abs(dx) > math.max(60, ov.AbsoluteSize.X * 0.12) then nextCard(dx >= 0 and 1 or -1)
				else
					TweenService:Create(shown, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Position = cardBase, Rotation = 0 }):Play()
				end
				cardBase = nil
			end
		end,
	})
	local taps = 0
	tap.Activated:Connect(function()
		if drag.recent() then return end
		if phase == "pack" then
			-- なぞるのがむずかしい人のために：3回タップでも開く
			taps = taps + 1
			if taps >= 3 then tear(1) return end
			hint.Text = "👉 線を、左から右へ指でスーッとなぞってね！（3回タップでも開くよ）"
			local p0 = pk.Position
			for k = 1, 6 do pk.Position = p0 + UDim2.fromScale((k % 2 == 0) and 0.006 or -0.006, 0); task.wait(0.04) end
			pk.Position = p0
		elseif phase == "cards" then
			nextCard(-1)
		elseif phase == "stack" and stackView and not stackView.recent() then
			stackView.destroy(); stackView = nil
			sfx("flip")
			phase = "cards"; showCard() -- 束の一番上（idx 枚目）を見る
		end
	end)
	local skip = place(button(ov, "スキップ", GRAY, function() if phase ~= "done" then tap:Destroy(); summary() end end, 18), 0.86, 0.04, 0.11, 0.07)
	skip.ZIndex = 61
end

-- 10パックまとめて：1パックずつ開けるか、のこりをまとめて見る
DK.bulkView = function(list, from)
	local ov = openOverlay()
	local n, god, legend = 0, 0, 0
	for i = from, #list do n = n + #list[i].ids; if list[i].legend then legend = legend + 1 elseif list[i].god then god = god + 1 end end
	place(label(ov, "📦 残り " .. (#list - from + 1) .. "パック（" .. n .. "枚）", { ZIndex = 51, TextColor3 = GOLD }, 30), 0.2, 0.02, 0.6, 0.07)
	if legend + god > 0 then
		place(label(ov, (legend > 0 and ("👑 伝説のSSRパック ×" .. legend .. "　") or "") .. (god > 0 and ("✨ キラキラパック ×" .. god) or ""), { ZIndex = 51, TextColor3 = WHITE, TextStrokeTransparency = 0.2 }, 22), 0.2, 0.09, 0.6, 0.05)
		flash(true); sfx("ssr")
	end
	local sf = place(make("ScrollingFrame", { BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(0, 0, 0, 0), ScrollingDirection = Enum.ScrollingDirection.Y, ZIndex = 51 }, ov), 0.04, 0.15, 0.92, 0.68)
	local grid = make("UIGridLayout", { SortOrder = Enum.SortOrder.LayoutOrder, CellPadding = UDim2.fromOffset(8, 8) }, sf)
	local function fit()
		local w = sf.AbsoluteSize.X - 14
		local cw = math.floor((w - 8 * 9) / 10)
		grid.CellSize = UDim2.fromOffset(cw, math.floor(cw / 0.72))
	end
	fit()
	sf:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	local k = 0
	for i = from, #list do
		local r = list[i]
		for j, id in ipairs(r.ids) do
			k = k + 1
			local kira = (r.kira or {})[j] and true or false
			local cf = cardFrame(sf, id, { mine = true, kira = kira })
			cf.ZIndex = 51
			-- SSR・SR・キラを前に
			cf.LayoutOrder = (3 - C.RORDER[D.cards[id].r]) * 1000 + (kira and 0 or 500) + k
			if r.isNew and r.isNew[j] then
				local nl = place(label(cf, "NEW", { BackgroundColor3 = RED, ZIndex = 60 }, 14), 0.55, 0.02, 0.42, 0.1)
				corner(nl, 0.4)
			end
		end
	end
	sfx("get")
	local b = place(button(ov, "閉じる", GOLD, function() closeOverlay(); go(current) end), 0.42, 0.86, 0.16, 0.1); b.ZIndex = 51
end
-- 残りのパックを、ぜんぶ自動で開ける演出（1つずつ順番にパックがはじけて、いちばんレアなカードが出てくる）→ そのあと一覧
-- まとめて開けるときの、伝説パックの短いカットイン（虹色の帯と大きな文字）
-- とくべつなパックのカットイン（伝説：虹色、キラキラ：金色）
DK.specialCut = function(ov, legend)
	local SEQ = legend and RAINBOW or GOLDSEQ
	local root = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(0, 0, 0), BackgroundTransparency = 0.25, ZIndex = 70, ClipsDescendants = true }, ov)
	local band = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(1.6, 0.36), Position = UDim2.fromScale(-0.8, 0.5), Rotation = -6,
		BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 71 }, root)
	make("UIGradient", { Color = SEQ }, band)
	stroke(band, legend and GOLD or WHITE, 4)
	TweenService:Create(band, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5, 0.5) }):Play()
	for k = 1, 10 do -- 横に走る光の線
		local y = 0.33 + (k - 1) * 0.035
		local ln = make("Frame", { Size = UDim2.fromScale(0.2 + (k % 3) * 0.1, 0.006), Position = UDim2.fromScale(1.1, y), BackgroundColor3 = WHITE, BackgroundTransparency = 0.2, BorderSizePixel = 0, ZIndex = 72 }, root)
		TweenService:Create(ln, TweenInfo.new(0.35 + (k % 4) * 0.08, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 3), { Position = UDim2.fromScale(-0.6, y) }):Play()
	end
	local text = legend and "👑 伝説のSSRパック！！ 👑" or "✨ キラキラパック！！ ✨"
	local big = place(label(root, text, { ZIndex = 73, TextColor3 = WHITE, TextStrokeTransparency = 0, TextStrokeColor3 = legend and Color3.fromRGB(80, 30, 120) or Color3.fromRGB(110, 60, 0) }, 90), 0.05, 0.38, 0.9, 0.24)
	local sc = make("UIScale", { Scale = 2.5 }, big)
	TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	local sub = place(label(root, legend and "5枚全部 SSR！" or "5枚全部 SR以上！ SSRも1枚以上確定！", { ZIndex = 73, TextColor3 = GOLD, TextStrokeTransparency = 0 }, 40), 0.15, 0.63, 0.7, 0.09)
	local sp = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 72 }, root)
	sparkles(sp, legend and 16 or 12, legend and WHITE or Color3.fromRGB(255, 235, 150))
	flash(true)
	if legend then sfx("special"); task.delay(0.3, function() sfx("ssr") end) else sfx("ssr"); task.delay(0.3, function() sfx("rare") end) end
	fxReg[root] = function(t)
		sub.Rotation = math.sin(t * 8) * 3
		root.Position = (t % 0.5 < 0.15) and UDim2.fromScale(math.sin(t * 70) * 0.006, 0) or UDim2.fromScale(0, 0)
	end
	task.delay(1.5, function() if root.Parent then root:Destroy() end end)
end
DK.legendCut = function(ov) return DK.specialCut(ov, true) end
DK.bulkOpen = function(list, from)
	local ov = openOverlay()
	local m = #list - from + 1
	place(label(ov, "📦 残り " .. m .. "パックを、まとめて開けるよ！", { ZIndex = 51, TextColor3 = GOLD, TextStrokeTransparency = 0.3 }, 30), 0.15, 0.03, 0.7, 0.08)
	local cols = (m <= 5) and m or math.ceil(m / 2)
	local rows = (m <= 5) and 1 or 2
	local ch = (rows == 1) and 0.5 or 0.36
	local cw = cardW(ch)
	local gap = 0.02
	local x0 = 0.5 - (cols * cw + (cols - 1) * gap) / 2
	local y0 = (rows == 1) and 0.22 or 0.13
	local done = false
	local slots = {}
	local function finish()
		if done then return end
		done = true
		if slots[1] and slots[1].slot.Parent then DK.bulkView(list, from) end
	end
	local skip = place(button(ov, "スキップ", GRAY, finish, 18), 0.86, 0.04, 0.11, 0.07); skip.ZIndex = 52
	for k = 1, m do
		local r = list[from + k - 1]
		local cx = x0 + ((k - 1) % cols) * (cw + gap)
		local cy = y0 + math.floor((k - 1) / cols) * (ch + 0.05)
		local slot = place(make("Frame", { BackgroundTransparency = 1, ZIndex = 51 }, ov), cx, cy, cw, ch)
		local pk = packImage(slot, r.kind, r.pack)
		pk.Size = UDim2.fromScale(1, 1); pk.ZIndex = 52
		slots[k] = { slot = slot, pk = pk, r = r }
		-- とくべつなパックは、開ける前から光ってふるえている（あれ、1つだけ光ってる…!?）
		if r.legend or r.god then
			local pre = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.35, 1.2),
				BackgroundColor3 = WHITE, BackgroundTransparency = 0.3, BorderSizePixel = 0, ZIndex = 51 }, slot)
			corner(pre, 0.5)
			local g = make("UIGradient", { Color = r.legend and RAINBOW or GOLDSEQ, Transparency = nseq({ { 0, 1 }, { 0.5, 0.1 }, { 1, 1 } }) }, pre)
			local sp = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 54 }, slot)
			sparkles(sp, r.legend and 6 or 4, r.legend and WHITE or Color3.fromRGB(255, 235, 150))
			slots[k].pre, slots[k].sp = pre, sp
			fxReg[pre] = function(t)
				g.Rotation = (t * 90) % 360
				pre.BackgroundTransparency = 0.25 + 0.2 * math.sin(t * 5)
				if pk.Parent and not slots[k].opened then
					local a = (t % 1.2 < 0.4) and (r.legend and 4 or 2.5) or 0
					pk.Rotation = math.sin(t * 50) * a
				end
			end
		end
	end
	local function openOne(k)
		if done or not ov.Parent then return end
		if k > m then task.delay(1.2, finish); return end
		local s0 = slots[k]
		local r = s0.r
		-- いちばんレアなカード（同じならキラを先に）
		local best, bi = -1, 1
		for j, id in ipairs(r.ids) do
			local sc = C.RORDER[D.cards[id].r] * 2 + (((r.kira or {})[j]) and 1 or 0)
			if sc > best then best, bi = sc, j end
		end
		local bid = r.ids[bi]
		local c = D.cards[bid]
		-- 伝説パックの番：いったん止まって、短いカットイン
		if (r.legend or r.god) and not s0.cut then
			s0.cut = true
			DK.specialCut(ov, r.legend)
			task.delay(1.6, function() openOne(k) end)
			return
		end
		s0.opened = true
		-- パックがふるえて、はじける
		TweenService:Create(s0.pk, TweenInfo.new(0.06, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, 3, true), { Rotation = 6 }):Play()
		sfx("tear")
		task.delay(0.28, function()
			if done or not s0.slot.Parent then return end
			TweenService:Create(s0.pk, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0, -0.4), ImageTransparency = 1 }):Play()
			local special = r.legend or r.god
			local col = r.legend and WHITE or (special and GOLD) or ((c.r == "SSR") and GOLD) or RCOLOR[c.r]
			if special or C.RORDER[c.r] >= 2 then
				local glow = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.3, 1.2),
					BackgroundColor3 = col, BackgroundTransparency = 0.45, BorderSizePixel = 0, ZIndex = 51 }, s0.slot)
				corner(glow, 0.5)
				make("UIGradient", { Color = r.legend and RAINBOW or ColorSequence.new(col), Transparency = nseq({ { 0, 1 }, { 0.5, 0.15 }, { 1, 1 } }) }, glow)
				fxReg[glow] = function(t) glow.Rotation = (t * 60) % 360 end
			end
			if s0.sp then s0.sp:Destroy() end
			if r.legend then
				-- 伝説パック：5枚のSSRが、いっぺんに扇のように飛び出す
				local nC = #r.ids
				for j, id in ipairs(r.ids) do
					local u = (j - (nC + 1) / 2)
					local cf = cardFrame(s0.slot, id, { mine = true, kira = ((r.kira or {})[j]) and true or false })
					cf.AnchorPoint = Vector2.new(0.5, 0.9); cf.Position = UDim2.fromScale(0.5, 0.9); cf.Size = UDim2.fromScale(0.2, 0.2); cf.ZIndex = 53 + j
					TweenService:Create(cf, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
						{ Size = UDim2.fromScale(0.75, 0.75), Position = UDim2.fromScale(0.5 + u * 0.22, 0.9 - math.abs(u) * 0.04), Rotation = u * 12 }):Play()
				end
			else
				local cf = cardFrame(s0.slot, bid, { mine = true, kira = ((r.kira or {})[bi]) and true or false })
				cf.AnchorPoint = Vector2.new(0.5, 0.5); cf.Position = UDim2.fromScale(0.5, 0.5); cf.Size = UDim2.fromScale(0.3, 0.3); cf.ZIndex = 53
				TweenService:Create(cf, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromScale(1, 1) }):Play()
			end
			local tagText = r.legend and "👑伝説パック！" or (r.god and "✨キラキラ！") or ((c.r == "SSR") and "SSR!") or nil
			if tagText then
				local tg = place(label(s0.slot, tagText, { BackgroundColor3 = Color3.fromRGB(20, 12, 40), BackgroundTransparency = 0.15, TextColor3 = GOLD, ZIndex = 56 }, 16), -0.05, -0.08, 1.1, 0.12)
				corner(tg, 0.4)
			end
			if special then flash(true); sfx("ssr") elseif c.r == "SSR" then flash(true); sfx("ssr") elseif c.r == "SR" then sfx("rare") else sfx("flip") end
			task.delay(r.legend and 1.4 or ((special or c.r == "SSR") and 0.7 or 0.3), function() openOne(k + 1) end)
		end)
	end
	task.delay(0.5, function() openOne(1) end)
end
DK.packSeries = function(list, i, kind)
	local again
	if i < #list then
		again = { text = "次のパックへ（" .. (i + 1) .. "/" .. #list .. "）", fn = function() DK.packSeries(list, i + 1, kind) end,
			alt = { text = "残りをまとめて開ける", fn = function() DK.bulkOpen(list, i + 1) end } }
	elseif P.coins >= C.PRICE[kind] * 10 then
		again = { text = "もう10パック買う（💰" .. C.PRICE[kind] * 10 .. "）", fn = function() openPackFlow("buyPack10", kind) end }
	end
	revealPack(list[i], again)
end

openPackFlow = function(action, kind)
	if action == "buyPack10" then
		local r10 = call("buyPack10", kind)
		if not r10 or not r10.packs then return end
		refreshTop()
		DK.packSeries(r10.packs, 1, kind)
		return
	end
	local res
	if action == "buyPack" then res = call(action, kind) else res = call(action) end
	if not res or not res.ids then return end
	refreshTop()
	local again
	if action == "freePack" and P.charges > 0 then again = { text = "もう1パック開ける", fn = function() openPackFlow("freePack") end }
	elseif action == "ticketPack" and (P.tickets.prem or 0) > 0 then again = { text = "もう1パック開ける（👑" .. P.tickets.prem .. "）", fn = function() openPackFlow("ticketPack", "premium") end }
	elseif action == "buyPack" and P.coins >= C.PRICE[kind] then again = { text = "もう1パック買う（💰" .. C.PRICE[kind] .. "）", fn = function() openPackFlow("buyPack", kind) end } end
	revealPack(res, again)
end

-- ---------- ゲームパス ----------
local passModal
passModal = function()
	local ov = openOverlay()
	local pnl = panel(ov, 0.12, 0.06, 0.76, 0.88); pnl.ZIndex = 51
	place(label(pnl, "✨ パス（Robux）", { TextColor3 = GOLD, ZIndex = 52 }, 32), 0.04, 0.02, 0.92, 0.08)
	place(label(pnl, "見た目が変わるだけで、バトルの強さやカードの出やすさは変わりません。\n買うときは、おうちの人に聞いてからにしてね。", { TextColor3 = MUTED, ZIndex = 52 }, 18), 0.04, 0.1, 0.92, 0.1)
	for i, ps in ipairs(C.PASSES) do
		local x = 0.04 + (i - 1) * 0.47
		local card = panel(pnl, x, 0.22, 0.45, 0.62); card.ZIndex = 52
		place(label(card, ps.i .. " " .. ps.n, { TextColor3 = GOLD, ZIndex = 53 }, 30), 0.05, 0.04, 0.9, 0.14)
		place(label(card, ps.t, { ZIndex = 53, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top }, 20), 0.07, 0.22, 0.86, 0.45)
		local owned = myPasses[ps.key]
		local text
		if owned then text = "✅ 持っています"
		elseif ps.id <= 0 then text = "じゅんび中"
		else
			text = "買う"
			local ok, info = pcall(function() return MarketplaceService:GetProductInfo(ps.id, Enum.InfoType.GamePass) end)
			if ok and info and info.PriceInRobux then text = "R$ " .. info.PriceInRobux .. " で買う" end
		end
		local b = place(button(card, text, owned and GRAY or GOLD, function()
			if owned or ps.id <= 0 then return end
			pcall(function() MarketplaceService:PromptGamePassPurchase(player, ps.id) end)
		end, 24), 0.1, 0.74, 0.8, 0.18)
		b.ZIndex = 53
		setEnabled(b, not owned and ps.id > 0)
	end
	local x = place(button(pnl, "閉じる", GOLD, closeOverlay, 22), 0.38, 0.88, 0.24, 0.09); x.ZIndex = 52
end
corner(passBtn, 0.3)
passBtn.Activated:Connect(function() sfx("click"); passModal() end)

-- ---------- ログインボーナス（7日で1周。休んでも進んだマスはそのまま） ----------
function DK.lbText(r) if r.prem then return "👑\nプレミアム券" .. r.prem .. "枚" end return "💰\n" .. r.c end
function DK.loginBonus()
	if not (P and P.lb and P.lb.ready) then return end
	local ov = openOverlay()
	local pnl = panel(ov, 0.1, 0.12, 0.8, 0.76); pnl.ZIndex = 51; stroke(pnl, GOLD, 3)
	local n = #C.LOGIN_BONUS
	local today = (P.lb.n or 0) % n + 1
	place(label(pnl, "📅 ログインボーナス", { TextColor3 = GOLD, ZIndex = 52 }, 40), 0.05, 0.04, 0.9, 0.13)
	place(label(pnl, "今日は " .. today .. "日目！　毎日ログインして、7日目にはプレミアム券！", { ZIndex = 52, TextColor3 = MUTED }, 22), 0.05, 0.18, 0.9, 0.08)
	local cells = {}
	for d = 1, n do
		local x = 0.04 + (d - 1) * (0.92 / n)
		local cell = place(make("Frame", { BackgroundColor3 = (d == n) and Color3.fromRGB(120, 40, 70) or Color3.fromRGB(20, 12, 48), ZIndex = 52 }, pnl), x, 0.3, 0.92 / n - 0.012, 0.42)
		corner(cell, 0.1)
		local st = stroke(cell, (d == today) and GOLD or LINE, (d == today) and 4 or 1.5)
		place(label(cell, d .. "日目", { ZIndex = 53, TextColor3 = (d == today) and GOLD or WHITE }, 20), 0, 0.03, 1, 0.2)
		place(label(cell, DK.lbText(C.LOGIN_BONUS[d]), { ZIndex = 53 }, 26), 0.05, 0.25, 0.9, 0.5)
		local mark = place(label(cell, (d < today) and "✅" or "", { ZIndex = 54 }, 40), 0, 0.72, 1, 0.26)
		cells[d] = { f = cell, mark = mark, st = st }
		if d == today then
			fxReg[cell] = function(t) if st.Parent then st.Transparency = 0.5 + 0.5 * math.sin(t * 5) end end
		end
	end
	local b
	b = place(button(pnl, "受け取る！", GOLD, function()
		if b:GetAttribute("got") then closeOverlay(); return end
		local r = call("loginBonus")
		if not r or r.err then closeOverlay(); return end
		sfx(r.reward.prem and "ssr" or "get"); flash(r.reward.prem ~= nil)
		cells[today].mark.Text = "✅"; fxReg[cells[today].f] = nil
		toast("ログインボーナス：" .. (r.reward.prem and ("プレミアム券" .. r.reward.prem .. "枚") or ("💰" .. r.reward.c)) .. " もらった！")
		b:SetAttribute("got", true); b.Text = "閉じる"
		refreshTop()
	end, 32), 0.34, 0.78, 0.32, 0.14)
	b.ZIndex = 52
end

-- ---------- 自動イベント ----------
-- いちばんコインが多いイベントの文（なければ nil）
function DK.eventText()
	local best
	for _, e in ipairs(P.events or {}) do if not best or (e.mult or 1) > (best.mult or 1) then best = e end end
	if not best or (best.mult or 1) <= 1 then return nil end
	local m = (best.mult == math.floor(best.mult)) and tostring(math.floor(best.mult)) or tostring(best.mult)
	return best.icon .. " " .. best.n .. "：バトルとミニゲームのコイン" .. m .. "倍！"
end
function DK.showEvGift(g)
	if DK.titleUp then DK.pendingGift = g; return end
	sfx(g.r.prem and "ssr" or "get"); flash(g.r.prem ~= nil)
	toast(g.icon .. " " .. g.n .. "のプレゼント：" .. C.rewardText(g.r) .. " をゲット！")
end

-- ---------- コード（あいことば） ----------
function DK.codeModal()
	local ov = openOverlay()
	local pnl = panel(ov, 0.25, 0.2, 0.5, 0.6); pnl.ZIndex = 51; stroke(pnl, GOLD, 3)
	place(label(pnl, "🎟 コードを入れよう", { TextColor3 = GOLD, ZIndex = 52 }, 36), 0.05, 0.05, 0.9, 0.15)
	place(label(pnl, "ゲームのお知らせで発表されたコードを入れると、プレゼントがもらえるよ（1つのコードは1回だけ）", { TextColor3 = MUTED, ZIndex = 52 }, 18), 0.06, 0.22, 0.88, 0.14)
	local box = make("TextBox", { Text = "", PlaceholderText = DK.Lang.t("ここにコードを入力"), ClearTextOnFocus = false, Font = FONT, TextScaled = true,
		TextColor3 = WHITE, BackgroundColor3 = Color3.fromRGB(20, 12, 48), ZIndex = 52 }, pnl)
	box.Name = "codeBox"
	place(box, 0.1, 0.4, 0.8, 0.16); corner(box, 0.2); maxText(box, 30); stroke(box, LINE, 2)
	local msg = place(label(pnl, "", { TextColor3 = MUTED, ZIndex = 52 }, 20), 0.06, 0.58, 0.88, 0.1)
	local use = place(button(pnl, "使う！", GOLD, function()
		local r = call("redeemCode", box.Text)
		if r and r.reward then
			sfx(r.reward.prem and "ssr" or "get"); flash(r.reward.prem ~= nil)
			msg.TextColor3 = GOLD; msg.Text = "🎁 " .. C.rewardText(r.reward) .. " をゲット！"
			box.Text = ""; refreshTop()
		elseif r and r.err then msg.TextColor3 = Color3.fromRGB(255, 160, 160); msg.Text = r.err end
	end, 28), 0.12, 0.74, 0.36, 0.17)
	use.ZIndex = 52
	local cl = place(button(pnl, "閉じる", GRAY, closeOverlay, 26), 0.52, 0.74, 0.36, 0.17)
	cl.ZIndex = 52
end

-- ---------- ミニゲーム ----------
DK.gameBtn = place(make("TextButton", { Text = "🎮 ミニゲーム", TextScaled = true, Font = FONT, BackgroundColor3 = Color3.fromRGB(30, 120, 96), TextColor3 = WHITE }, topbar), 0.48, 0.2, 0.13, 0.6)
corner(DK.gameBtn, 0.3); maxText(DK.gameBtn, 22)
-- 今日あと何回報酬がもらえるか（-1 は上限なし）
function DK.leftTxt(n) n = tonumber(n) or 0; return (n < 0) and "上限なし" or ("あと " .. n .. "回") end
function DK.leftOf(key, per) if P.noLimit then return -1 end return math.max(0, per - ((P.daily and P.daily[key]) or 0)) end
-- ミニゲームをえらぶ画面
function DK.gameMenu()
	local ov = openOverlay()
	local pnl = panel(ov, 0.2, 0.1, 0.6, 0.8); pnl.ZIndex = 51
	place(label(pnl, "🎮 ミニゲーム", { TextColor3 = GOLD, ZIndex = 52 }, 36), 0.05, 0.03, 0.9, 0.11)
	local games = {
		{ "🔍 幻獣ズームクイズ", "絵の一部を見て、どの幻獣か当てよう！\n今日の報酬：" .. DK.leftTxt(DK.leftOf("quiz", C.QUIZ.PER_DAY)), function() DK.quizStart() end },
		{ DK.catchTheme().name, "落ちてくる" .. DK.catchTheme().what .. "を受け止めよう！💣に注意\n今日の報酬：" .. DK.leftTxt(DK.leftOf("catch", C.CATCH.PER_DAY)), function() DK.catchStart() end },
		{ "🃏 神経衰弱", "めくって同じ幻獣を2枚そろえよう！\n今日の報酬：" .. DK.leftTxt(DK.leftOf("mem", C.MEM.PER_DAY)), function() DK.memStart() end },
	}
	for i, g in ipairs(games) do
		local y = 0.17 + (i - 1) * 0.22
		local row = place(make("Frame", { BackgroundColor3 = Color3.fromRGB(20, 12, 48), ZIndex = 52 }, pnl), 0.05, y, 0.9, 0.19)
		corner(row, 0.15); stroke(row, g[3] and GOLD or LINE)
		place(label(row, g[1], { TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 53, TextColor3 = g[3] and WHITE or MUTED }, 26), 0.04, 0.08, 0.6, 0.45)
		place(label(row, g[2], { TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 53, TextColor3 = MUTED }, 16), 0.04, 0.52, 0.62, 0.42)
		local b = place(button(row, g[3] and "遊ぶ" or "準備中", g[3] and GOLD or GRAY, g[3], 24), 0.7, 0.2, 0.26, 0.6)
		b.ZIndex = 53
		if not g[3] then setEnabled(b, false) end
	end
	local cl = place(button(pnl, "閉じる", PURPLE, closeOverlay, 24), 0.35, 0.86, 0.3, 0.1); cl.ZIndex = 52
end
DK.gameBtn.Activated:Connect(function() sfx("click"); DK.gameMenu() end)

-- 幻獣ズームクイズ
function DK.quizStart()
	local res = call("quizStart")
	if not res or res.err or type(res.qs) ~= "table" then return end
	DK.quiz = { qs = res.qs, i = 0, answers = {}, ok = 0, left = res.left }
	DK.quizNext()
end
function DK.quizNext()
	local Q = DK.quiz
	if not Q then return end
	Q.i = Q.i + 1
	local q = Q.qs[Q.i]
	if not q then return DK.quizResult() end
	local ov = openOverlay()
	local pnl = panel(ov, 0.12, 0.03, 0.76, 0.94); pnl.ZIndex = 51
	place(label(pnl, "🔍 この幻獣はだれ？", { TextColor3 = GOLD, ZIndex = 52 }, 32), 0.04, 0.02, 0.6, 0.09)
	place(label(pnl, "第" .. Q.i .. "問 / " .. #Q.qs .. "　⭕ " .. Q.ok, { ZIndex = 52, TextXAlignment = Enum.TextXAlignment.Right }, 24), 0.6, 0.02, 0.36, 0.09)
	-- 絵：わくの中で大きくして、一部だけ見せる
	local box = place(make("Frame", { BackgroundColor3 = Color3.fromRGB(10, 6, 28), ClipsDescendants = true, ZIndex = 52 }, pnl), 0.06, 0.13, 0.42, 0.82)
	make("UIAspectRatioConstraint", { AspectRatio = 0.72 }, box)
	corner(box, 0.05); stroke(box, GOLD, 3)
	local z = q.z or 3
	local img = make("ImageLabel", { BackgroundTransparency = 1, Image = Images.cards[q.id] or "", ScaleType = Enum.ScaleType.Crop, ZIndex = 52,
		Size = UDim2.fromScale(z, z), Position = UDim2.fromScale(0.5 - q.cx * z, 0.5 - q.cy * z) }, box)
	local ansL = place(label(box, "", { ZIndex = 54, BackgroundColor3 = Color3.fromRGB(0, 0, 0), BackgroundTransparency = 0.35, Visible = false }, 26), 0, 0.86, 1, 0.14)
	local btns = {}
	local done = false
	local function pick(id)
		if done then return end
		done = true
		Q.answers[Q.i] = id
		local good = id == q.id
		if good then Q.ok = Q.ok + 1 end
		sfx(good and "get" or "hit")
		for cid, b in pairs(btns) do
			b.AutoButtonColor = false
			if cid == q.id then b.BackgroundColor3 = Color3.fromRGB(46, 170, 90)
			elseif cid == id then b.BackgroundColor3 = RED
			else b.BackgroundColor3 = GRAY end
		end
		-- 正解の発表：ズームが元にもどって、全体が見える
		TweenService:Create(img, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromScale(1, 1), Position = UDim2.fromScale(0, 0) }):Play()
		local c = D.cards[q.id]
		ansL.Text = c and c.name or ""; ansL.Visible = true
		local mark = place(label(pnl, good and "⭕ 正解！" or "❌ ざんねん…", { ZIndex = 56, TextColor3 = good and GOLD or RED, TextStrokeTransparency = 0.2 }, 60), 0.5, 0.8, 0.48, 0.16)
		mark.Rotation = -6
		task.delay(1.8, function() if DK.quiz == Q then DK.quizNext() end end)
	end
	for k, cid in ipairs(q.ch) do
		local c = D.cards[cid]
		local b = place(button(pnl, c and c.name or cid, PURPLE, function() pick(cid) end, 26), 0.54, 0.14 + (k - 1) * 0.16, 0.42, 0.13)
		b.ZIndex = 53; b.TextWrapped = false
		btns[cid] = b
	end
	local quit = place(button(pnl, "やめる", GRAY, function() DK.quiz = nil; closeOverlay() end, 18), 0.82, 0.9, 0.14, 0.07); quit.ZIndex = 53
end
function DK.quizResult()
	local Q = DK.quiz
	DK.quiz = nil
	local res = call("quizEnd", Q.answers)
	if not res or res.err then closeOverlay(); return end
	refreshTop()
	local ov = openOverlay()
	local pnl = panel(ov, 0.25, 0.12, 0.5, 0.76); pnl.ZIndex = 51
	local perfect = res.correct == res.total
	place(label(pnl, perfect and "🏆 パーフェクト！" or "🔍 クイズ終了！", { TextColor3 = GOLD, ZIndex = 52 }, 40), 0.05, 0.05, 0.9, 0.14)
	place(label(pnl, res.total .. "問中 " .. res.correct .. "問 正解！", { ZIndex = 52 }, 36), 0.05, 0.24, 0.9, 0.14)
	local rw
	if (res.coin or 0) > 0 then rw = "報酬 💰+" .. res.coin .. (perfect and "（パーフェクトボーナス込み）" or "")
	elseif res.left == 0 then rw = "今日の報酬は終わりました（また明日！）"
	else rw = "報酬なし" end
	place(label(pnl, rw, { TextColor3 = (res.coin or 0) > 0 and GOLD or MUTED, ZIndex = 52 }, 24), 0.05, 0.42, 0.9, 0.1)
	place(label(pnl, "今日の報酬：" .. DK.leftTxt(res.left) .. "　／　最高記録 " .. (res.best or 0) .. "問", { TextColor3 = MUTED, ZIndex = 52 }, 18), 0.05, 0.54, 0.9, 0.08)
	if perfect then sfx("ssr"); flash(true) elseif (res.coin or 0) > 0 then sfx("get") end
	local again = place(button(pnl, "もう一度", GOLD, function() DK.quizStart() end, 26), 0.08, 0.78, 0.4, 0.13); again.ZIndex = 52
	local cl = place(button(pnl, "閉じる", PURPLE, closeOverlay, 26), 0.52, 0.78, 0.4, 0.13); cl.ZIndex = 52
end

-- プレゼントキャッチ：左右に動いて、落ちてくるプレゼントを受け止める
-- 見た目は季節で切りかえる：いつもは「幻獣キャッチ」、クリスマスの期間は「プレゼントキャッチ」
function DK.catchTheme()
	if P and P.packNow == "xmas" then
		return { name = "🎁 プレゼントキャッチ", what = "プレゼント", icon = { p = "🎁", g = "🌟", b = "💣" }, char = "x_fire_fox",
			bg = { Color3.fromRGB(30, 40, 110), Color3.fromRGB(10, 12, 40) }, ground = Color3.fromRGB(235, 240, 255) }
	end
	local fav = P and P.fav and D.cards[P.fav] and (P.cards[P.fav] or 0) > 0 and P.fav or "fire_fox"
	return { name = "✨ 幻獣キャッチ", what = "エネルギーの玉", icon = { p = "🔮", g = "⭐", b = "💣" }, char = fav,
		bg = { Color3.fromRGB(70, 40, 140), Color3.fromRGB(16, 10, 44) }, ground = Color3.fromRGB(80, 160, 90) }
end
function DK.catchStart()
	local res = call("catchStart")
	if not res or res.err or type(res.drops) ~= "table" then return end
	local ov = openOverlay()
	local pnl = panel(ov, 0.12, 0.02, 0.76, 0.96); pnl.ZIndex = 51
	local TH = DK.catchTheme()
	local G = { th = TH, drops = res.drops, dur = res.dur or 30, t = 0, x = 0.5, dir = 0, target = nil, score = 0, got = {}, caught = {}, objs = {}, done = false }
	G.pnl = pnl
	DK.catch = G
	place(label(pnl, TH.name, { TextColor3 = GOLD, ZIndex = 52, TextXAlignment = Enum.TextXAlignment.Left }, 28), 0.03, 0.01, 0.45, 0.07)
	G.scoreL = place(label(pnl, "点数 0", { ZIndex = 52 }, 26), 0.48, 0.01, 0.24, 0.07)
	G.timeL = place(label(pnl, "のこり " .. G.dur .. "秒", { ZIndex = 52, TextColor3 = MUTED }, 22), 0.72, 0.01, 0.25, 0.07)
	place(label(pnl, TH.icon.p .. "+" .. C.CATCH.PTS.p .. "　" .. TH.icon.g .. "+" .. C.CATCH.PTS.g .. "　" .. TH.icon.b .. C.CATCH.PTS.b, { ZIndex = 52, TextColor3 = MUTED }, 16), 0.03, 0.075, 0.94, 0.04)
	-- 遊ぶ場所：雪の夜
	local area = place(make("Frame", { BackgroundColor3 = Color3.fromRGB(16, 22, 60), ClipsDescendants = true, ZIndex = 52 }, pnl), 0.03, 0.12, 0.94, 0.72)
	corner(area, 0.03); stroke(area, GOLD, 2)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(TH.bg[1], TH.bg[2]) }, area)
	place(make("Frame", { BackgroundColor3 = TH.ground, BorderSizePixel = 0, ZIndex = 52 }, area), 0, 0.95, 1, 0.05) -- 地面（冬は雪）
	G.area = area
	-- 受け止める幻獣（いつもはお気に入り、冬はサンタホムラギツネ）とかご
	local pl = make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.96), Size = UDim2.fromScale(0.13, 0.22), ZIndex = 54 }, area)
	local face = (Images.round and Images.round[TH.char]) or Images.cards[TH.char] or Images.cards.fire_fox
	local im = make("ImageLabel", { BackgroundTransparency = 1, Image = face or "", ScaleType = Enum.ScaleType.Fit, Position = UDim2.fromScale(0, 0.25), Size = UDim2.fromScale(1, 0.75), ZIndex = 54 }, pl)
	place(label(pl, "🧺", { ZIndex = 55 }, 60), 0, -0.05, 1, 0.4)
	G.pl = pl; G.im = im
	G.popL = place(label(area, "", { ZIndex = 56, TextColor3 = GOLD, TextStrokeTransparency = 0.2, Visible = false }, 40), 0.3, 0.55, 0.4, 0.12)
	-- 動かし方：◀▶ボタンを押しっぱなし／画面をなぞる／キーボードの ← →（A D）
	local function holdBtn(text, x, d)
		local b = place(button(pnl, text, PURPLE, nil, 34), x, 0.86, 0.22, 0.11); b.ZIndex = 53
		b.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then G.dir = d; G.target = nil end
		end)
		return b
	end
	holdBtn("◀", 0.03, -1); holdBtn("▶", 0.75, 1)
	local quit = place(button(pnl, "やめる", GRAY, function() DK.catchStop(); closeOverlay() end, 18), 0.4, 0.88, 0.2, 0.07); quit.ZIndex = 53
	local conns = {}
	G.conns = conns
	table.insert(conns, UserInputService.InputBegan:Connect(function(i)
		if i.KeyCode == Enum.KeyCode.Left or i.KeyCode == Enum.KeyCode.A then G.dir = -1; G.target = nil
		elseif i.KeyCode == Enum.KeyCode.Right or i.KeyCode == Enum.KeyCode.D then G.dir = 1; G.target = nil end
	end))
	table.insert(conns, UserInputService.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
			or i.KeyCode == Enum.KeyCode.Left or i.KeyCode == Enum.KeyCode.Right or i.KeyCode == Enum.KeyCode.A or i.KeyCode == Enum.KeyCode.D then G.dir = 0 end
	end))
	table.insert(conns, UserInputService.InputChanged:Connect(function(i)
		if i.UserInputType ~= Enum.UserInputType.Touch then return end -- 指でなぞると、その場所へ動く
		local ax, aw = area.AbsolutePosition.X, area.AbsoluteSize.X
		if aw > 0 and i.Position then G.target = math.clamp((i.Position.X - ax) / aw, 0.06, 0.94) end
	end))
	table.insert(conns, RunService.Heartbeat:Connect(function(dt) DK.catchStep(math.min(tonumber(dt) or 0.016, 0.1)) end))
end
function DK.catchStop()
	local G = DK.catch
	if not G then return end
	G.done = true
	for _, c in ipairs(G.conns or {}) do c:Disconnect() end
	DK.catch = nil
end
function DK.catchStep(dt)
	local G = DK.catch
	if not G or G.done then return end
	if not G.pnl.Parent then DK.catchStop(); return end
	G.t = G.t + dt
	-- 幻獣を動かす
	local sp = 0.9
	if G.target then
		local d = G.target - G.x
		G.x = G.x + math.clamp(d, -sp * dt * 1.4, sp * dt * 1.4)
	else
		G.x = G.x + G.dir * sp * dt
	end
	G.x = math.clamp(G.x, 0.06, 0.94)
	G.pl.Position = UDim2.fromScale(G.x, 0.96)
	-- 落ちてくる物
	for i, d in ipairs(G.drops) do
		local o = G.objs[i]
		if G.t >= d.t and not o and not G.got[i] and not d.gone then
			o = place(label(G.area, G.th.icon[d.k] or "🔮", { ZIndex = 53, AnchorPoint = Vector2.new(0.5, 0.5) }, 60), d.x, -0.05, 0.09, 0.13)
			G.objs[i] = o
		end
		if o then
			local y = -0.05 + (G.t - d.t) / d.f
			o.Position = UDim2.fromScale(d.x, y)
			o.Rotation = math.sin((G.t - d.t) * 4 + i) * 12
			if y > 0.72 and y < 0.86 and math.abs(d.x - G.x) < 0.085 then
				G.got[i] = true; table.insert(G.caught, i)
				local pts = C.CATCH.PTS[d.k]
				G.raw = (G.raw or 0) + pts; G.score = math.max(0, G.raw) -- サーバーと同じ数え方（最後に0未満なら0）
				sfx(d.k == "b" and "hit" or d.k == "g" and "rare" or "get")
				G.popL.Text = (pts > 0 and "+" or "") .. pts; G.popL.TextColor3 = (pts > 0) and GOLD or RED
				G.popL.Position = UDim2.fromScale(math.clamp(G.x - 0.2, 0, 0.6), 0.55); G.popL.Visible = true
				local n = #G.caught
				task.delay(0.5, function() if G.popL.Parent and #G.caught == n then G.popL.Visible = false end end)
				o:Destroy(); G.objs[i] = nil; d.gone = true
			elseif y > 1.05 then
				o:Destroy(); G.objs[i] = nil; d.gone = true
			end
		end
	end
	G.scoreL.Text = "点数 " .. G.score
	G.timeL.Text = "のこり " .. math.max(0, math.ceil(G.dur - G.t)) .. "秒"
	if G.t >= G.dur then
		local list = {}
		for _, i in ipairs(G.caught) do table.insert(list, i) end
		DK.catchStop()
		DK.catchResult(list)
	end
end
function DK.catchResult(list)
	local res = call("catchEnd", list)
	if not res or res.err then closeOverlay(); return end
	refreshTop()
	local ov = openOverlay()
	local pnl = panel(ov, 0.25, 0.12, 0.5, 0.76); pnl.ZIndex = 51
	place(label(pnl, (DK.catchTheme().name:match("^(%S+)") or "🎁") .. " 終了！", { TextColor3 = GOLD, ZIndex = 52 }, 40), 0.05, 0.05, 0.9, 0.14)
	place(label(pnl, "点数 " .. res.score .. "点", { ZIndex = 52 }, 40), 0.05, 0.24, 0.9, 0.14)
	local rw
	if (res.coin or 0) > 0 then rw = "報酬 💰+" .. res.coin
	elseif res.left == 0 then rw = "今日の報酬は終わりました（また明日！）"
	else rw = "報酬なし" end
	place(label(pnl, rw, { TextColor3 = (res.coin or 0) > 0 and GOLD or MUTED, ZIndex = 52 }, 24), 0.05, 0.42, 0.9, 0.1)
	place(label(pnl, "今日の報酬：" .. DK.leftTxt(res.left) .. "　／　最高記録 " .. (res.best or 0) .. "点", { TextColor3 = MUTED, ZIndex = 52 }, 18), 0.05, 0.54, 0.9, 0.08)
	if (res.coin or 0) > 0 then sfx("get") end
	local again = place(button(pnl, "もう一度", GOLD, function() DK.catchStart() end, 26), 0.08, 0.78, 0.4, 0.13); again.ZIndex = 52
	local cl = place(button(pnl, "閉じる", PURPLE, closeOverlay, 26), 0.52, 0.78, 0.4, 0.13); cl.ZIndex = 52
end

-- 神経衰弱：めくって同じ幻獣を2枚そろえる（めくるたびにサーバーにきく）
function DK.memStart()
	local res = call("memStart")
	if not res or res.err or not res.n then return end
	local ov = openOverlay()
	local pnl = panel(ov, 0.1, 0.02, 0.8, 0.96); pnl.ZIndex = 51
	local xmas = res.theme == "xmas"
	local M = { n = res.n, busy = false, moves = 0, pnl = pnl, cells = {}, open = {} }
	DK.mem = M
	place(label(pnl, xmas and "🎄 クリスマス神経衰弱" or "🃏 神経衰弱", { TextColor3 = GOLD, ZIndex = 52, TextXAlignment = Enum.TextXAlignment.Left }, 30), 0.03, 0.02, 0.4, 0.08)
	M.movesL = place(label(pnl, "めくった回数 0", { ZIndex = 52 }, 24), 0.03, 0.12, 0.25, 0.07)
	place(label(pnl, "同じ幻獣を2枚そろえよう！\n少ない回数でそろえると、報酬が多くなります（8回で💰" .. C.MEM.MAX_COIN .. "）\n今日の報酬：" .. DK.leftTxt(res.left), { ZIndex = 52, TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top }, 16), 0.03, 0.21, 0.25, 0.3)
	local quit = place(button(pnl, "やめる", GRAY, function() DK.mem = nil; closeOverlay() end, 18), 0.05, 0.86, 0.2, 0.08); quit.ZIndex = 53
	-- 4×4 の札
	local cols = 4
	local rows = math.ceil(res.n / cols)
	local grid = place(make("Frame", { BackgroundTransparency = 1, ZIndex = 52 }, pnl), 0.3, 0.03, 0.68, 0.94)
	make("UIAspectRatioConstraint", { AspectRatio = cols * 0.72 / rows }, grid)
	local function back(cell)
		cell.img.Visible = false; cell.b.Text = xmas and "🎁" or "✨"; cell.b.BackgroundColor3 = xmas and Color3.fromRGB(150, 30, 50) or PURPLE
	end
	local function show(cell, id)
		cell.img.Image = Images.cards[id] or ""; cell.img.Visible = true; cell.b.Text = ""
		local c = D.cards[id]
		cell.b.BackgroundColor3 = c and RCOLOR[c.r] or WHITE
	end
	for i = 1, res.n do
		local c0, r0 = (i - 1) % cols, math.floor((i - 1) / cols)
		local b = make("TextButton", { Text = "", Font = FONT, TextScaled = true, TextColor3 = WHITE, AutoButtonColor = true, ZIndex = 53,
			Position = UDim2.fromScale(c0 / cols + 0.008, r0 / rows + 0.008), Size = UDim2.fromScale(1 / cols - 0.016, 1 / rows - 0.016) }, grid)
		corner(b, 0.08); stroke(b, GOLD, 2)
		local img = make("ImageLabel", { BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Crop, Visible = false, ZIndex = 54, Position = UDim2.fromScale(0.04, 0.03), Size = UDim2.fromScale(0.92, 0.94) }, b)
		corner(img, 0.06)
		local cell = { b = b, img = img, i = i }
		M.cells[i] = cell
		back(cell)
		b.Activated:Connect(function() DK.memFlip(i) end)
	end
	M.back, M.show = back, show
end
function DK.memFlip(i)
	local M = DK.mem
	if not M or M.busy or M.open[i] or M.done then return end
	M.busy = true
	local r = call("memFlip", i)
	if DK.mem ~= M then return end
	M.busy = false
	if not r or r.err or not r.id then return end
	sfx("flip")
	M.show(M.cells[i], r.id)
	M.open[i] = true
	if not r.a then return end -- 1枚目
	M.moves = r.moves or (M.moves + 1)
	M.movesL.Text = "めくった回数 " .. M.moves
	if r.match then
		sfx("get")
		for _, k in ipairs({ r.a, i }) do stroke(M.cells[k].b, WHITE, 4) end
		if r.done then
			M.done = true
			task.delay(0.8, function() if DK.mem == M then DK.memResult(r) end end)
		end
	else
		M.busy = true
		local a = r.a
		task.delay(0.9, function()
			if DK.mem ~= M then return end
			M.back(M.cells[a]); M.back(M.cells[i]); M.open[a] = nil; M.open[i] = nil
			M.busy = false
		end)
	end
end
function DK.memResult(r)
	DK.mem = nil
	refreshTop()
	local ov = openOverlay()
	local pnl = panel(ov, 0.25, 0.12, 0.5, 0.76); pnl.ZIndex = 51
	local perfect = r.moves <= C.MEM.PAIRS
	place(label(pnl, perfect and "🏆 パーフェクト！" or "🃏 ぜんぶそろった！", { TextColor3 = GOLD, ZIndex = 52 }, 40), 0.05, 0.05, 0.9, 0.14)
	place(label(pnl, "めくった回数 " .. r.moves .. "回", { ZIndex = 52 }, 36), 0.05, 0.24, 0.9, 0.14)
	local rw
	if (r.coin or 0) > 0 then rw = "報酬 💰+" .. r.coin
	elseif r.left == 0 then rw = "今日の報酬は終わりました（また明日！）"
	else rw = "報酬なし" end
	place(label(pnl, rw, { TextColor3 = (r.coin or 0) > 0 and GOLD or MUTED, ZIndex = 52 }, 24), 0.05, 0.42, 0.9, 0.1)
	place(label(pnl, "今日の報酬：" .. DK.leftTxt(r.left) .. "　／　最高記録 " .. (r.best or r.moves) .. "回", { TextColor3 = MUTED, ZIndex = 52 }, 18), 0.05, 0.54, 0.9, 0.08)
	if perfect then sfx("ssr"); flash(true) elseif (r.coin or 0) > 0 then sfx("get") end
	local again = place(button(pnl, "もう一度", GOLD, function() DK.memStart() end, 26), 0.08, 0.78, 0.4, 0.13); again.ZIndex = 52
	local cl = place(button(pnl, "閉じる", PURPLE, closeOverlay, 26), 0.52, 0.78, 0.4, 0.13); cl.ZIndex = 52
end
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(pl, id, bought)
	if pl ~= player or not bought then return end
	task.wait(1)
	call("passes")
	for _, ps in ipairs(C.PASSES) do
		if ps.id == id then flash(true); sfx("ssr"); toast(ps.i .. " " .. ps.n .. " を手に入れました！ ありがとう！") end
	end
	local wasOpen = overlay.Visible
	go(current)
	if wasOpen then passModal() end
end)

-- ---------- 確率の表示 ----------
local function oddsModal()
	local ov = openOverlay()
	local pnl = panel(ov, 0.1, 0.04, 0.8, 0.92); pnl.ZIndex = 51
	place(label(pnl, "📊 パックの確率", { TextColor3 = GOLD, ZIndex = 52 }, 32), 0.04, 0.015, 0.92, 0.07)
	local sf = place(make("ScrollingFrame", { BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(0, 0, 0, 0), ScrollingDirection = Enum.ScrollingDirection.Y, ZIndex = 52 }, pnl), 0.03, 0.095, 0.94, 0.775)
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, sf)
	local order = 0
	local function nextOrder() order = order + 1; return order end
	local function title(text)
		local l = label(sf, text, { Size = UDim2.new(1, -10, 0, 34), TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 53 }, 22)
		l.LayoutOrder = nextOrder()
	end
	local function note(text)
		local l = label(sf, text, { Size = UDim2.new(1, -10, 0, 26), TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 53 }, 16)
		l.LayoutOrder = nextOrder()
	end
	-- 表：rows の1行目が見出し。widths は列の幅（合計1）。color(r, c) で字の色を変えられる
	local function tbl(rows, widths, color)
		local rh = 34
		local f = make("Frame", { Size = UDim2.new(1, -10, 0, rh * #rows), BackgroundColor3 = Color3.fromRGB(20, 12, 48), BorderSizePixel = 0, ZIndex = 53 }, sf)
		f.LayoutOrder = nextOrder()
		corner(f, 0.06); stroke(f, LINE, 1)
		for r, row in ipairs(rows) do
			local y = (r - 1) / #rows
			if r == 1 then
				local hd = place(make("Frame", { BackgroundColor3 = PURPLE, BorderSizePixel = 0, ZIndex = 53 }, f), 0, 0, 1, 1 / #rows)
				corner(hd, 0.3)
			elseif r % 2 == 1 then
				place(make("Frame", { BackgroundColor3 = Color3.fromRGB(40, 28, 90), BackgroundTransparency = 0.3, BorderSizePixel = 0, ZIndex = 53 }, f), 0, y, 1, 1 / #rows)
			end
			local x = 0
			for c, text in ipairs(row) do
				local col = (r == 1) and WHITE or (color and color(r, c, text)) or WHITE
				place(label(f, tostring(text), { TextColor3 = col, ZIndex = 54, TextStrokeTransparency = (r == 1) and 0.5 or 1 }, 18), x + 0.01, y + 0.1 / #rows, widths[c] - 0.02, 0.8 / #rows)
				x = x + widths[c]
			end
		end
	end
	local RC = { N = WHITE, R = RCOLOR.R, SR = RCOLOR.SR, SSR = GOLD }
	local function rcol(_, c, text) if c == 1 then return RC[text] or WHITE end end
	-- 1. レア度の確率
	title("① 1枚ごとのレア度の確率")
	local nr, pr = {}, {}
	for _, rp in ipairs(C.RATES.normal) do nr[rp[1]] = rp[2] end
	for _, rp in ipairs(C.RATES.premium) do pr[rp[1]] = rp[2] end
	local rows = { { "レア度", "通常パック", "プレミアムパック" } }
	for _, rr in ipairs({ "SSR", "SR", "R", "N" }) do table.insert(rows, { rr, nr[rr] .. "%", pr[rr] .. "%" }) end
	table.insert(rows, { "キラ版", math.floor(C.KIRA_RATE.normal * 100) .. "%", math.floor(C.KIRA_RATE.premium * 100) .. "%" })
	tbl(rows, { 0.3, 0.35, 0.35 }, function(r, c, text) if c == 1 then return RC[text] or Color3.fromRGB(235, 220, 255) end end)
	note("・通常パックの5枚目は、R以上が必ず出ます（Nのときは R になります）")
	note("・キラ版は見た目だけ特別で、強さは同じです")
	-- 2. 特別なパック
	title("② とくべつなパック（パック1つごと）")
	tbl({
		{ "パック", "確率", "中身" },
		{ "✨ キラキラパック", string.format("%.1f%%（1000回に1回）", C.GOD_RATE * 100), "5枚全部 SR以上" },
		{ "👑 伝説のSSRパック", string.format("%.2f%%（1万回に1回）", C.SSR_PACK_RATE * 100), "5枚全部 SSR" },
	}, { 0.34, 0.36, 0.3 }, function(r, c) if c == 1 then return r == 3 and GOLD or RCOLOR.SR end end)
	note("・通常パックでもプレミアムパックでも出ます")
	-- 3. 天井
	title("③ 天井（出ないときのお守り）")
	tbl({
		{ "出ないまま", "その次のパックで" },
		{ "SR以上が " .. (C.PITY_SR - 1) .. "パック", C.PITY_SR .. "パック目は SR 確定" },
		{ "SSRが " .. (C.PITY_SSR - 1) .. "パック", C.PITY_SSR .. "パック目は SSR 確定" },
	}, { 0.45, 0.55 })
	-- 4. パックごとのカードの種類
	title("④ パックごとのカードの種類")
	local rows4 = { { "パック", "SSR", "SR", "R", "N" } }
	for _, k in ipairs(D.packs) do
		local cnt = { N = 0, R = 0, SR = 0, SSR = 0 }
		for _, c in ipairs(D.list) do if c.pk == k.id then cnt[c.r] = cnt[c.r] + 1 end end
		table.insert(rows4, { k.n, cnt.SSR .. "種", cnt.SR .. "種", cnt.R .. "種", cnt.N .. "種" })
	end
	tbl(rows4, { 0.4, 0.15, 0.15, 0.15, 0.15 })
	note("・同じレア度の中では、どのカードも同じ確率です。いま並んでいるパックのカードだけが出ます")
	note(string.format("・パックは %d 時間ごとに %s の順で交代します", C.ROTATE_SEC / 3600, (function() local t = {} for _, k in ipairs(C.rotation(D)) do table.insert(t, k.n) end return table.concat(t, " → ") end)()))
	for _, k in ipairs(D.packs) do if k.limited then note("・「" .. k.n .. "」は期間限定です（" .. k.till .. "まで）。期間中は、このパックだけが並びます") end end
	note("・パックはコインと無料パックだけで開けます。Robux（お金）では売っていません")
	local close = place(button(pnl, "閉じる", GOLD, closeOverlay), 0.38, 0.885, 0.24, 0.09)
	close.ZIndex = 52
end

-- パックを開けた直後、1枚ずつ見る前の「束」：5枚が1つのかたまりで、正面からは一番上の1枚だけ見える
-- 長押しして指を動かすと束ごとかたむいて、横・上・下からのぞける。キラ・SSRのカードだけ、ふちが虹色のホロに光る
-- 返り値：{ destroy = 消す, recent = いま指でなぞった後か }（タップで次へ進むのは revealPack 側）
DK.packStack = function(ov, ids, isKira)
	local area = place(make("Frame", { BackgroundTransparency = 1, ZIndex = 51 }, ov), 0.1, 0.01, 0.8, 0.79)
	local fx = Images.fx or {}
	local H = 10
	local W = H * 0.72
	local T, GAP = 0.14, 0.05 -- 1枚の厚みとすきま（横から見ると5枚のふちが見える）
	local n = #ids
	local nK, nS = 0, 0
	for i, id in ipairs(ids) do
		if isKira[i] then nK = nK + 1 end
		if D.cards[id].r == "SSR" then nS = nS + 1 end
	end
	local vp = make("ViewportFrame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 52,
		Ambient = Color3.fromRGB(190, 190, 205), LightColor = Color3.fromRGB(255, 255, 255), LightDirection = Vector3.new(-0.35, -0.55, 1) }, area)
	local cam = make("Camera", { FieldOfView = 30 }, vp)
	vp.CurrentCamera = cam
	local layers = {}
	-- 1枚のカード＝角の丸い板：まん中の板・上下の板・四すみの円柱を組み合わせる
	-- 正面の絵は、角の丸い透明つきの絵（Images.round）を、うすい見えない板にはる
	local R = W * 0.07 -- 角の丸さ（画面のカードと同じ）
	local function piece(vp0, size, col, shape)
		local p = make("Part", { Anchored = true, Size = size, Color = col, Material = Enum.Material.SmoothPlastic }, vp0)
		if shape then p.Shape = shape end
		return p
	end
	for i, id in ipairs(ids) do
		local c = D.cards[id]
		local kira = isKira[i] and true or false
		local shiny = kira or c.r == "SSR"
		local edge = shiny and WHITE or Color3.fromRGB(232, 234, 242) -- ふつうのカードは白っぽい銀のふち
		-- 表の絵：レア度・HP・名前つきの絵（1枚ずつ見るときと同じ見た目）。なければ角の丸い絵だけ
		local rimg = (Images.face and Images.face[id]) or (Images.round and Images.round[id])
		local L = { shiny = shiny, kira = kira, ssr = c.r == "SSR", z = (i - 1) * (T + GAP), i = i, pieces = {}, sides = {} }
		local function side(part, faces)
			if not (shiny and fx.holo) then return end
			for _, face in ipairs(faces) do
				table.insert(L.sides, make("Texture", { Face = face, Texture = fx.holo, ZIndex = 1, StudsPerTileU = 2.2, StudsPerTileV = 2.2, Transparency = 0.05 }, part))
			end
		end
		if rimg then
			local mid = piece(vp, Vector3.new(W, H - 2 * R, T), edge)
			side(mid, { Enum.NormalId.Left, Enum.NormalId.Right })
			table.insert(L.pieces, { p = mid, off = CFrame.new() })
			for _, sy in ipairs({ 1, -1 }) do
				local band = piece(vp, Vector3.new(W - 2 * R, R, T), edge)
				side(band, { sy > 0 and Enum.NormalId.Top or Enum.NormalId.Bottom })
				table.insert(L.pieces, { p = band, off = CFrame.new(0, sy * (H / 2 - R / 2), 0) })
				for _, sx in ipairs({ 1, -1 }) do
					-- 円柱は長さが X 方向なので、Y のまわりに 90° 回して Z（厚み）方向にする
					local cyl = piece(vp, Vector3.new(T, 2 * R, 2 * R), edge, Enum.PartType.Cylinder)
					table.insert(L.pieces, { p = cyl, off = CFrame.new(sx * (W / 2 - R), sy * (H / 2 - R), 0) * CFrame.Angles(0, math.pi / 2, 0) })
				end
			end
			local face = make("Part", { Anchored = true, Size = Vector3.new(W, H, 0.02), Transparency = 1, CanCollide = false }, vp)
			make("Decal", { Face = Enum.NormalId.Front, Texture = rimg, ZIndex = 1 }, face)
			if Images.face and Images.face[id] and fx.ring then
				-- ふち：1枚ずつ見るときと同じ色（キラは虹色・SSRやゴールドパスは金・ほかはレア度の色）
				L.ring = make("Decal", { Face = Enum.NormalId.Front, Texture = fx.ring, ZIndex = 2,
					Color3 = (c.r == "SSR" or myPasses.gold) and GOLD or RCOLOR[c.r] }, face)
			end
			table.insert(L.pieces, { p = face, off = CFrame.new(0, 0, -(T / 2 + 0.012)), face = true })
		else
			-- 角の丸い絵がまだないときは、四角い板
			local card = piece(vp, Vector3.new(W, H, T), edge)
			make("Decal", { Face = Enum.NormalId.Front, Texture = Images.cards[id], ZIndex = 1 }, card)
			side(card, { Enum.NormalId.Left, Enum.NormalId.Right, Enum.NormalId.Top, Enum.NormalId.Bottom })
			table.insert(L.pieces, { p = card, off = CFrame.new() })
		end
		layers[i] = L
	end
	local order = {} for i = 1, n do order[i] = i end -- order[1] が一番上（カメラに一番近い）
	-- かたむき
	local tx, ty, cx, cy, holding = 0, 0, 0, 0, false
	-- 指の動きは画面全体から直接とる（ボタンの重なりに左右されないように）
	-- 画面のどこかを押したら追いかけはじめて、指をはなすまで、動かした量だけかたむく
	local sx, sy, moved, upAt = 0, 0, false, -1
	local conns = {}
	local function isPress(i) return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch end
	local function alive()
		if area.Parent then return true end
		for _, c in ipairs(conns) do c:Disconnect() end
		return false
	end
	table.insert(conns, UserInputService.InputBegan:Connect(function(i)
		if not alive() or not isPress(i) or holding then return end -- 画面のどこを押してもOK
		holding, moved = true, false
		sx, sy = i.Position.X, i.Position.Y
	end))
	table.insert(conns, UserInputService.InputChanged:Connect(function(i)
		if not alive() or not holding then return end
		if i.UserInputType ~= Enum.UserInputType.MouseMovement and i.UserInputType ~= Enum.UserInputType.Touch then return end
		local dx, dy = i.Position.X - sx, i.Position.Y - sy
		if math.abs(dx) + math.abs(dy) > 12 then moved = true end
		local wpx = math.max(160, area.AbsoluteSize.X * 0.4)
		tx = math.max(-1, math.min(1, dx / wpx)); ty = math.max(-1, math.min(1, dy / wpx))
	end))
	table.insert(conns, UserInputService.InputEnded:Connect(function(i)
		if not alive() or not holding or not isPress(i) then return end
		holding = false; tx, ty = 0, 0
		if moved then upAt = os.clock() end
	end))
	local drag = { recent = function() return moved and (holding or os.clock() - upAt < 0.4) end }
	local tan15 = math.tan(math.rad(15))
	fxReg[area] = function(t) -- area は関数の中で使うので、弱い表から消えない（vp だと消えて止まっていた）
		local asz = area.AbsoluteSize
		local aspect = (asz.Y > 0) and (asz.X / asz.Y) or 0.8
		local dist = math.max((H / 2 + 0.9) / tan15, (W / 2 + 0.9) / (tan15 * aspect)) -- 束を大きく（かたむいても切れないくらいの余白）
		cam.CFrame = CFrame.new(Vector3.new(0, 0, -dist), Vector3.new(0, 0, 0))
		local gx, gy = tx, ty
		if not holding then gx, gy = math.sin(t * 0.7) * 0.3, math.cos(t * 0.5) * 0.15 end -- さわっていない時もゆらゆら
		cx = cx + (gx - cx) * 0.15; cy = cy + (gy - cy) * 0.15
		-- 束ぜんたいをまとめて回す（束のまん中を中心に）
		local depth = (n - 1) * (T + GAP)
		local rot = CFrame.Angles(-cy * 0.65, cx * 0.8, 0)
		for k, i in ipairs(order) do
			local L = layers[i]
			L.z = L.z + (((k - 1) * (T + GAP)) - L.z) * 0.25 -- めくったときは、すっと動く
			local cf = rot * CFrame.new(Vector3.new(0, 0, L.z - depth / 2))
			local col = L.shiny and Color3.fromHSV((t * 0.2 + cx * 0.6 + cy * 0.4 + i * 0.17) % 1, 0.35, 1) -- ふちの虹色が、かたむきに合わせて流れる
			for _, pc in ipairs(L.pieces) do
				pc.p.CFrame = cf * pc.off
				if col and not pc.face then pc.p.Color = col end
			end
			if L.ring and L.kira then L.ring.Color3 = Color3.fromHSV((t * 0.25 + i * 0.17) % 1, 0.45, 1) end
			for _, tex in ipairs(L.sides) do tex.OffsetStudsU = cx * 3 + t * 0.4; tex.OffsetStudsV = cy * 3 end
		end
	end
	local hint = place(label(ov, "👆 長押しして指を動かすと、束を横からのぞけるよ。キラやSSRが入っていると、ふちが虹色に光る！", { ZIndex = 52, TextStrokeTransparency = 0.3 }, 22), 0.1, 0.8, 0.8, 0.06)
	local hint2 = place(label(ov, "残り " .. n .. "枚 ・ タップでカードを見る ▶", { ZIndex = 52, TextColor3 = GOLD }, 24), 0.25, 0.87, 0.5, 0.05)
	return {
		destroy = function() area:Destroy(); hint:Destroy(); hint2:Destroy() end,
		recent = function() return drag.recent() end,
	}
end

-- ---------- ホーム ----------
local timerL, freeBtn, tickTimer, rotL
renderHome = function()
	clear(homePage)
	local selPack = P.packNow or D.packs[1].id
	local left = panel(homePage, 0, 0, 0.42, 1)
	local ban = panel(left, 0.03, 0.02, 0.94, 0.09); ban.BackgroundColor3 = PURPLE; stroke(ban, GOLD, 2)
	place(label(ban, P.packLimited and ("🎄 「" .. packName(selPack) .. "」登場！") or ("⏰ いまは「" .. packName(selPack) .. "」の時間！"), { TextColor3 = GOLD }, 20), 0.02, 0.02, 0.96, 0.52)
	rotL = place(label(ban, "", { TextColor3 = WHITE }, 15), 0.02, 0.52, 0.96, 0.44)
	local pk = place(packImage(left, "normal", selPack), 0.27, 0.12, 0.46, 0.52)
	timerL = place(label(left, "", { TextColor3 = MUTED }, 22), 0.05, 0.66, 0.9, 0.08)
	freeBtn = place(button(left, "", GOLD, function() openPackFlow("freePack") end, 28), 0.15, 0.77, 0.7, 0.16)
	local ev = DK.eventText()
	if ev then place(label(left, ev, { TextColor3 = GOLD, BackgroundTransparency = 0.2, BackgroundColor3 = RED }, 16), 0.03, 0.935, 0.94, 0.055).Name = "eventL" end
	if player.UserId == game.CreatorId then -- 作った人だけ：テスト用にパックを回復
		local db = place(button(left, "🛠 テスト：回復", GRAY, function()
			local r = call("devRefill")
			if r and r.ok then toast("🛠 無料パックを満タンにしました（作った人だけのボタン）"); go("home") end
		end, 14), 0.02, 0.13, 0.22, 0.06)
		db.ZIndex = 5
	end
	local right = panel(homePage, 0.44, 0, 0.56, 1)
	place(label(right, "ショップ", { TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left }, 30), 0.04, 0.02, 0.3, 0.08)
	local ob = place(button(right, "📊 確率", PANEL, oddsModal, 18), 0.36, 0.02, 0.2, 0.07)
	stroke(ob)
	place(packImage(right, "normal", selPack), 0.15, 0.1, 0.22, 0.38)
	PREM_IMG.halo(right, 0.63, 0.1, 0.22, 0.38, 1)
	local pim = place(packImage(right, "premium", selPack), 0.63, 0.1, 0.22, 0.38); pim.ZIndex = 2
	-- 1パック と 10パック を左右にならべる（押しやすい大きさ）
	local b1 = place(button(right, "1パック\n💰" .. C.PRICE.normal, PURPLE, function() openPackFlow("buyPack", "normal") end, 20), 0.04, 0.49, 0.215, 0.13)
	local b3 = place(button(right, "10パック\n💰" .. C.PRICE.normal * 10, PURPLE, function() openPackFlow("buyPack10", "normal") end, 20), 0.265, 0.49, 0.215, 0.13)
	local b2 = place(button(right, "プレミアム 1パック\n💰" .. C.PRICE.premium, RED, function() openPackFlow("buyPack", "premium") end, 20), 0.52, 0.49, 0.215, 0.13)
	local b4 = place(button(right, "プレミアム 10パック\n💰" .. C.PRICE.premium * 10, RED, function() openPackFlow("buyPack10", "premium") end, 20), 0.745, 0.49, 0.215, 0.13)
	stroke(b3, GOLD, 2); stroke(b4, GOLD, 2)
	setEnabled(b1, P.coins >= C.PRICE.normal); setEnabled(b2, P.coins >= C.PRICE.premium)
	setEnabled(b3, P.coins >= C.PRICE.normal * 10); setEnabled(b4, P.coins >= C.PRICE.premium * 10)
	if (P.tickets and P.tickets.prem or 0) > 0 then
		place(button(right, "👑 券で開ける（" .. P.tickets.prem .. "）", RED, function() openPackFlow("ticketPack", "premium") end, 18), 0.6, 0.02, 0.36, 0.07)
	end
	local pt = P.pity or {}
	place(label(right, string.format("天井：SR以上確定まであと%dパック ・ SSR確定まであと%dパック", C.PITY_SR - (pt.sr or 0), C.PITY_SSR - (pt.ssr or 0)), { TextColor3 = GOLD }, 18), 0.04, 0.645, 0.92, 0.06)
	local st = P.stats or {}
	place(label(right, string.format("図鑑 %d/%d ・ バトル勝利 %d ・ 開けたパック %d", kinds(), #D.list, st.wins or 0, st.packs or 0), nil, 20), 0.04, 0.71, 0.92, 0.07)
	place(label(right, "パックは3時間ごとに交代します（待てばまた回ってきます）。プレミアムパックは、いまのパックのカードがSR以上出やすくなります。無料パックは12時間ごとに1つ（最大2つ）。バトルで勝つとコイン（初級30・中級50・上級80、その日初めての勝利は+50）。カードが20枚そろうと「おまかせデッキ」で戦えます", { TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top }, 16), 0.04, 0.8, 0.92, 0.18)
	refreshTop()
	tickTimer()
end
tickTimer = function()
	if not timerL or not timerL.Parent then return end
	local pl = math.max(0, math.floor((P.packLeft or 0) - (os.clock() - gotAt)))
	if rotL and P.packLimited then
		rotL.Text = "🎄 期間限定！ " .. P.packLimited .. "まで"
	elseif rotL and P.packNext then
		rotL.Text = string.format("あと %d:%02d:%02d で「%s」に交代", math.floor(pl / 3600), math.floor(pl % 3600 / 60), pl % 60, packName(P.packNext))
	end
	if P.packLeft and pl <= 0 and os.clock() - gotAt > 5 then
		task.spawn(function() call("get"); refreshTop(); if timerL and timerL.Parent then renderHome() end end)
		return
	end
	local left = math.max(0, math.floor(P.nextIn - (os.clock() - gotAt)))
	if P.charges >= C.PACK_MAX then timerL.Text = "無料パックが満タンです！"
	else timerL.Text = string.format("次の無料パックまで %d:%02d:%02d", math.floor(left / 3600), math.floor(left % 3600 / 60), left % 60) end
	freeBtn.Text = (P.charges > 0) and ("無料パックを開ける（" .. P.charges .. "）") or "パック回復中…"
	setEnabled(freeBtn, P.charges > 0)
	if P.charges < C.PACK_MAX and left <= 0 and os.clock() - gotAt > 5 then
		task.spawn(function() call("get"); refreshTop() end)
	end
end

-- ---------- 図鑑 ----------
local bookFilter, bookPack, bookKira = "all", "all", false
local FILTERS = { { "all", "すべて" }, { "SSR", "SSR" }, { "SR", "SR" }, { "R", "R" }, { "N", "N" }, { "awk", "覚醒" }, { "item", "どうぐ・場所" } }
renderBook = function()
	clear(bookPage)
	local have, total, kiras = 0, 0, 0
	for _, c in ipairs(D.list) do
		if bookPack == "all" or c.pk == bookPack then
			total = total + 1
			if owned(c.id) > 0 then have = have + 1 end
			if myKira(c.id) > 0 then kiras = kiras + 1 end
		end
	end
	place(label(bookPage, string.format("図鑑　%d / %d", have, total), { TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GOLD }, 30), 0, 0, 0.3, 0.09)
	local kb = place(button(bookPage, string.format("🌈 キラ図鑑　%d / %d", kiras, total), bookKira and PURPLE or PANEL, function() bookKira = not bookKira; renderBook() end, 18), 0.62, 0.1, 0.38, 0.07)
	stroke(kb, bookKira and GOLD or LINE, 2)
	local tabs = { { "all", "全部" } }
	for _, k in ipairs(D.packs) do table.insert(tabs, { k.id, k.n }) end
	for i, t in ipairs(tabs) do
		local b = place(button(bookPage, t[2], (bookPack == t[1]) and GOLD or PANEL, function() bookPack = t[1]; renderBook() end, 16), (i - 1) * (0.612 / #tabs), 0.1, 0.612 / #tabs - 0.006, 0.07)
		stroke(b)
	end
	for i, f in ipairs(FILTERS) do
		local b = place(button(bookPage, f[2], (bookFilter == f[1]) and PURPLE or PANEL, function() bookFilter = f[1]; renderBook() end, 18), 0.32 + (i - 1) * 0.097, 0.005, 0.09, 0.08)
		stroke(b)
	end
	local sf = place(make("ScrollingFrame", { BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(0, 0, 0, 0), ScrollingDirection = Enum.ScrollingDirection.Y }, bookPage), 0, 0.19, 1, 0.81)
	local grid = make("UIGridLayout", { SortOrder = Enum.SortOrder.LayoutOrder, CellPadding = UDim2.fromOffset(8, 8) }, sf)
	local function fit()
		local w = sf.AbsoluteSize.X - 14
		local cw = math.floor((w - 8 * 9) / 10)
		grid.CellSize = UDim2.fromOffset(cw, math.floor(cw / 0.72))
	end
	fit()
	sf:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	for _, c in ipairs(D.list) do
		local f = bookFilter
		local ok = (f == "all" or c.r == f or (f == "awk" and c.from) or (f == "item" and (c.item or c.field))) and (bookPack == "all" or c.pk == bookPack)
		if ok then
			local locked = owned(c.id) == 0 or (bookKira and myKira(c.id) == 0)
			local cf = cardFrame(sf, c.id, { button = true, locked = locked, mine = true })
			-- 覚醒した幻獣は、覚醒前の幻獣のすぐ後ろにならべる
			cf.LayoutOrder = c.from and (D.cards[c.from].order * 2 + 1) or (c.order * 2)
			-- 覚醒の前・後がわかる小さな札
			local evo
			if c.from then
				evo = "⬅ " .. ((owned(c.from) > 0) and D.cards[c.from].name or "？？？") .. "から"
			else
				for _, o in ipairs(D.list) do if o.from == c.id then evo = "✨ 覚醒あり ➡"; break end end
			end
			if evo then
				local tag = place(label(cf, evo, { BackgroundColor3 = c.from and GOLD or PURPLE, TextColor3 = c.from and Color3.fromRGB(58, 35, 0) or WHITE, ZIndex = 6 }, 13), 0.04, 0.68, 0.6, 0.1)
				corner(tag, 0.4)
			end
			if not locked then
				local cnt = place(label(cf, "×" .. owned(c.id), { BackgroundColor3 = Color3.fromRGB(0, 0, 0), BackgroundTransparency = 0.3 }, 14), 0.66, 0.68, 0.3, 0.1)
				corner(cnt, 0.4)
				cf.Activated:Connect(function() showDetail(c.id) end)
			end
		end
	end
end

-- ---------- ショップ（ダブり・交換所） ----------
local sellArmed = 0
local function exchangeModal(id0)
	showDetail(id0, false, true, function(pnl, id)
		local c = D.cards[id]
		local price = C.EXCH[c.r]
		local tx0 = 0.05 + cardW(0.8 * 0.9) / 0.88
		place(label(pnl, "持っている数：" .. owned(id) .. "枚　💰" .. P.coins .. (owned(id) >= 2 and "\n※もう2枚持っています（デッキは2枚まで）" or ""), { ZIndex = 52, TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left }, 18), tx0, 0.85, math.max(0.1, 0.57 - tx0), 0.1)
		local b = place(button(pnl, "💰" .. price .. " で交換", PURPLE, function()
			local res = call("exchange", id)
			if res and res.id then
				if P.exch then P.exch.bought = P.exch.bought or {}; P.exch.bought[id] = true end
				closeOverlay(); refreshTop()
				flash(c.r == "SSR"); sfx(c.r == "SSR" and "ssr" or "get"); toast(c.name .. " を手に入れた！")
				renderShop()
			end
		end, 22), 0.59, 0.86, 0.2, 0.1); b.ZIndex = 52 -- 右はしからならべる（画面の形で重ならないように）
		local done = P.exch and P.exch.bought and P.exch.bought[id]
		if done then b.Text = "交換済み" end
		setEnabled(b, P.coins >= price and not done)
		local x = place(button(pnl, "やめる", GOLD, closeOverlay, 22), 0.81, 0.86, 0.16, 0.1); x.ZIndex = 52
	end)
end
renderShop = function()
	clear(shopPage)
	refreshTop()
	-- ダブり
	local l = panel(shopPage, 0, 0, 0.34, 1)
	place(label(l, "ダブりをコインに", { TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left }, 28), 0.06, 0.03, 0.9, 0.09)
	place(label(l, "3枚目からのカードをコインに変えます（デッキ用の2枚とキラ版は残ります）\nN 5 ・ R 15 ・ SR 40 ・ SSR 100", { TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left }, 16), 0.06, 0.13, 0.9, 0.12)
	local list, total = C.dupes(D, P.cards, P.kira)
	local n = 0
	for _, e in ipairs(list) do n = n + e[2] end
	if n > 0 then
		local names = {}
		for i, e in ipairs(list) do if i <= 6 then table.insert(names, D.cards[e[1]].name .. "×" .. e[2]) end end
		place(label(l, table.concat(names, "　") .. ((#list > 6) and "　ほか" or ""), { TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top }, 18), 0.06, 0.27, 0.9, 0.2)
		place(button(l, (os.clock() - sellArmed < 4) and "もう一度押すと交換" or (n .. "枚を 💰" .. total .. " にする"), PURPLE, function()
			if os.clock() - sellArmed > 4 then sellArmed = os.clock(); renderShop(); return end
			sellArmed = 0
			local res = call("sellDupes")
			if res and res.gained then sfx("get"); toast("💰" .. res.gained .. " コインになりました！") end
			renderShop()
		end, 22), 0.06, 0.49, 0.88, 0.13)
	else
		place(label(l, "3枚以上持っているカードはありません", { TextColor3 = MUTED }, 18), 0.06, 0.3, 0.88, 0.1)
	end
	local pt = P.pity or {}
	place(label(l, string.format("天井\nSR以上が出ないまま%dパック目は SR 確定（あと%d）\nSSRが出ないまま%dパック目は SSR 確定（あと%d）\nまれに5枚全部SR以上の「キラキラパック」も！",
		C.PITY_SR, C.PITY_SR - (pt.sr or 0), C.PITY_SSR, C.PITY_SSR - (pt.ssr or 0)), { TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top }, 17), 0.06, 0.66, 0.9, 0.32)
	-- 交換所：時間で6枚が入れかわる（ほしいカードが出るかは運しだい）
	local r = panel(shopPage, 0.36, 0, 0.64, 1)
	place(label(r, "カード交換所", { TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left }, 28), 0.03, 0.03, 0.4, 0.09)
	local ex = P.exch or { ids = {}, left = 0, bought = {} }
	local tl = place(label(r, "", { TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Right }, 20), 0.45, 0.04, 0.52, 0.07)
	local refreshing = false
	fxReg[tl] = function()
		local left = math.max(0, math.floor((ex.left or 0) - (os.clock() - gotAt)))
		tl.Text = string.format("⏰ あと %d:%02d:%02d で入れ替わり", math.floor(left / 3600), math.floor(left % 3600 / 60), left % 60)
		if left <= 0 and not refreshing and os.clock() - gotAt > 5 then
			refreshing = true
			task.spawn(function() call("get"); if tl.Parent and current == "shop" then renderShop() end end)
		end
	end
	place(label(r, "3時間ごとに8枚が入れ替わるよ。欲しいカードが出るかは運次第！ 8枚目には、ときどきSSRが出ることも…（1枚ずつ、1回だけ交換できます）",
		{ TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true }, 16), 0.03, 0.12, 0.94, 0.1)
	-- 4列×2行。カードの形（0.72）をくずさない。表はレア度・HP・名前つきの「カードの表」の絵
	local n = #ex.ids
	local grid = place(make("Frame", { BackgroundTransparency = 1 }, r), 0.03, 0.23, 0.94, 0.76)
	for i, id in ipairs(ex.ids) do
		local c = D.cards[id]
		local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
		local cell = place(make("Frame", { BackgroundTransparency = 1 }, grid), col / 4, row / 2, 1 / 4, 0.5)
		-- カードと、その下の「未所持・ねだん」を同じ幅の箱に入れる（カードからはみ出さない）
		local box = make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.96, 0.98) }, cell)
		make("UIAspectRatioConstraint", { AspectRatio = 0.72 * 0.82 }, box)
		local done = ex.bought and ex.bought[id]
		local face = Images.face and Images.face[id]
		local cf
		if face then
			cf = make("ImageButton", { Image = face, BackgroundTransparency = 1, AutoButtonColor = false, ScaleType = Enum.ScaleType.Fit,
				Position = UDim2.fromScale(0, 0), Size = UDim2.fromScale(1, 0.82),
				ImageTransparency = done and 0.5 or 0 }, box)
			local fr = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, cf)
			corner(fr, 0.07)
			local st = stroke(fr, (c.r == "SSR" or myPasses.gold) and GOLD or RCOLOR[c.r], 3)
			if c.r == "SSR" then spinStroke(st, GOLDSEQ, 90) end
		else
			cf = cardFrame(box, id, { button = true })
			cf.Position = UDim2.fromScale(0, 0); cf.Size = UDim2.fromScale(1, 0.82)
		end
		local tagT = done and "交換済み" or ((owned(id) > 0) and ("所持" .. owned(id)) or "未所持")
		local tag = place(label(box, tagT, { BackgroundColor3 = done and GRAY or ((owned(id) > 0) and Color3.fromRGB(0, 0, 0) or RED), BackgroundTransparency = 0.15, ZIndex = 3 }, 14), 0, 0.85, 0.46, 0.13)
		corner(tag, 0.4)
		local pr = place(label(box, "💰" .. C.EXCH[c.r], { TextColor3 = (c.r == "SSR" or c.r == "SR") and GOLD or WHITE }, 20), 0.5, 0.85, 0.5, 0.13)
		pr.TextStrokeTransparency = 0.4
		if c.r == "SSR" then
			local hot = place(label(box, "✨SSR出現中！", { BackgroundColor3 = Color3.fromRGB(20, 12, 40), BackgroundTransparency = 0.2, TextColor3 = GOLD, TextStrokeTransparency = 0.2, ZIndex = 4 }, 16), 0.05, -0.05, 0.9, 0.08)
			corner(hot, 0.4)
			fxReg[hot] = function(t) hot.TextTransparency = 0.25 + 0.25 * math.sin(t * 5) end
		end
		cf.Activated:Connect(function() exchangeModal(id) end)
	end
	if n == 0 then place(label(r, "読み込み中…", { TextColor3 = MUTED }, 20), 0.03, 0.4, 0.94, 0.1) end
end

-- ---------- クエスト ----------
local questTab = "daily"
renderQuests = function()
	clear(questPage)
	refreshTop()
	place(label(questPage, "クエスト", { TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left }, 30), 0, 0, 0.2, 0.09)
	for i, t in ipairs({ { "daily", "デイリー（毎日0時に更新）" }, { "normal", "チャレンジ" } }) do
		local b = place(button(questPage, t[2], (questTab == t[1]) and PURPLE or PANEL, function() questTab = t[1]; renderQuests() end, 18), 0.22 + (i - 1) * 0.27, 0.005, 0.25, 0.08)
		stroke(b)
	end
	local sf = place(make("ScrollingFrame", { BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(0, 0, 0, 0), ScrollingDirection = Enum.ScrollingDirection.Y }, questPage), 0, 0.11, 1, 0.89)
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, sf)
	local ord = { ready = 0, doing = 1, claimed = 2 }
	for i, q in ipairs(C.QUESTS) do
		if q.cat == questTab then
			local st = C.questState(D, q, P)
			local prog = math.min(C.questProgress(D, q, P), q.g)
			local row = make("Frame", { BackgroundColor3 = PANEL, BackgroundTransparency = (st == "claimed") and 0.5 or 0.05, Size = UDim2.new(1, -12, 0, 64) }, sf)
			row.LayoutOrder = ord[st] * 100 + i
			corner(row, 0.15); stroke(row, (st == "ready") and GOLD or LINE, (st == "ready") and 2 or 1)
			place(label(row, q.i, nil, 34), 0.01, 0.1, 0.06, 0.8)
			place(label(row, q.t, { TextXAlignment = Enum.TextXAlignment.Left }, 22), 0.08, 0.06, 0.55, 0.42)
			local bar = place(make("Frame", { BackgroundColor3 = Color3.fromRGB(20, 14, 40), BorderSizePixel = 0 }, row), 0.08, 0.58, 0.4, 0.14)
			corner(bar, 0.5)
			local fill = place(make("Frame", { BackgroundColor3 = GOLD, BorderSizePixel = 0 }, bar), 0, 0, prog / q.g, 1)
			corner(fill, 0.5)
			place(label(row, prog .. "/" .. q.g, { TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left }, 16), 0.5, 0.5, 0.1, 0.3)
			place(label(row, "報酬：" .. C.rewardText(q.r), { TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left }, 18), 0.6, 0.1, 0.22, 0.8)
			if st == "ready" then
				place(button(row, "受け取る", GOLD, function()
					local res = call("claim", q.id)
					if res and res.reward then flash(false); sfx("get"); toast("🎁 " .. C.rewardText(res.reward) .. " をゲット！") end
					renderQuests()
				end, 20), 0.83, 0.15, 0.16, 0.7)
			else
				place(label(row, (st == "claimed") and "達成済み" or "挑戦中", { TextColor3 = MUTED }, 18), 0.83, 0.15, 0.16, 0.7)
			end
		end
	end
end

-- ---------- デッキ作り ----------
local diff, deckSel = "easy", nil
-- マイデッキ（3つまで）。1番は、まだ作っていなければ「おまかせ」で戦える
local function myDeckNow(slot)
	slot = slot or 1
	local d = P.decks and P.decks["s" .. slot]
	if d and d.saved and not C.deckProblem(D, d, P.cards) then return d, true end
	if slot == 1 then return C.autoDeck(D, P.cards), false end
	return nil, false
end
function DK.slotOf(key) return (key == "my") and 1 or tonumber(tostring(key or ""):match("^my(%d)$")) end
function DK.icons(d) local t = {} for _, el in ipairs(d and d.types or {}) do table.insert(t, ICON[el]) end return table.concat(t) end
local edit -- 作っているデッキ { cards, types }
local deckFilter = "all"
local function deckCount() local n = 0 for _, k in pairs(edit.cards) do n = n + k end return n end
renderDeck = function()
	clear(deckPage)
	if not edit then
		local base = myDeckNow(DK.slot)
		edit = { cards = {}, types = {} }
		if base then
			for id, k in pairs(base.cards) do edit.cards[id] = k end
			for i, t in ipairs(base.types) do edit.types[i] = t end
		end
	end
	-- 左：持っているカード
	local l = panel(deckPage, 0, 0, 0.62, 1)
	place(label(l, "タップでデッキに入れる（同じカードは2枚まで）", { TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left }, 20), 0.03, 0.02, 0.5, 0.08)
	for i, f in ipairs({ { "all", "すべて" }, { "mon", "幻獣" }, { "awk", "覚醒" }, { "item", "どうぐ" } }) do
		local b = place(button(l, f[2], (deckFilter == f[1]) and PURPLE or PANEL, function() deckFilter = f[1]; renderDeck() end, 16), 0.55 + (i - 1) * 0.11, 0.02, 0.1, 0.08)
		stroke(b)
	end
	local sf = place(make("ScrollingFrame", { BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(0, 0, 0, 0), ScrollingDirection = Enum.ScrollingDirection.Y }, l), 0.02, 0.12, 0.96, 0.86)
	local grid = make("UIGridLayout", { SortOrder = Enum.SortOrder.LayoutOrder, CellPadding = UDim2.fromOffset(6, 6) }, sf)
	local function fit()
		local w = sf.AbsoluteSize.X - 14
		local cw = math.floor((w - 6 * 6) / 7)
		grid.CellSize = UDim2.fromOffset(cw, math.floor(cw / 0.72))
	end
	fit()
	sf:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	local any = false
	for _, c in ipairs(D.list) do
		local f = deckFilter
		local ok = owned(c.id) > 0 and (f == "all" or (f == "mon" and C.isBasic(D, c.id)) or (f == "awk" and c.from) or (f == "item" and (c.item or c.field)))
		if ok then
			any = true
			local cf = cardFrame(sf, c.id, { button = true, mine = true })
			cf.LayoutOrder = c.order
			local inDeck = edit.cards[c.id] or 0
			local lim = math.min(2, owned(c.id))
			local tag = place(label(cf, "デッキ " .. inDeck .. "/" .. lim, { BackgroundColor3 = (inDeck > 0) and PURPLE or Color3.fromRGB(0, 0, 0), BackgroundTransparency = 0.15 }, 14), 0.04, 0.68, 0.92, 0.1)
			corner(tag, 0.4)
			if inDeck >= lim then make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(0, 0, 0), BackgroundTransparency = 0.5 }, cf) end
			cf.Activated:Connect(function()
				if inDeck >= lim then toast("これ以上入れられません"); return end
				if deckCount() >= C.DECK_SIZE then toast("デッキは" .. C.DECK_SIZE .. "枚までです"); return end
				edit.cards[c.id] = inDeck + 1
				renderDeck()
			end)
		end
	end
	if not any then place(label(sf, "カードがありません。パックを開けよう！", { TextColor3 = MUTED }, 20), 0, 0, 1, 0.1) end
	-- 右：デッキ
	local r = panel(deckPage, 0.64, 0, 0.36, 1)
	local n = deckCount()
	-- デッキ1〜3の切りかえ
	for k = 1, 3 do
		local d, sv = myDeckNow(k)
		local tb = place(button(r, "デッキ" .. k .. (sv and (" " .. DK.icons(d)) or ""), (DK.slot == k) and PURPLE or PANEL, function()
			if DK.slot == k then return end
			DK.slot = k; edit = nil; renderDeck()
		end, 16), 0.05 + (k - 1) * 0.31, 0.01, 0.29, 0.06)
		stroke(tb, (DK.slot == k) and GOLD or LINE, (DK.slot == k) and 2 or 1)
	end
	local mons = 0
	for id, k in pairs(edit.cards) do local cc = D.cards[id]; if cc and not cc.item and not cc.field then mons = mons + k end end
	place(label(r, "デッキ" .. DK.slot .. "  " .. n .. " / " .. C.DECK_SIZE .. "　　幻獣 " .. mons .. "枚" .. (mons < C.DECK_MIN_MON and ("（" .. C.DECK_MIN_MON .. "枚以上いるよ）") or ""), { TextColor3 = (n == C.DECK_SIZE and mons >= C.DECK_MIN_MON) and GOLD or WHITE, TextXAlignment = Enum.TextXAlignment.Left }, 24), 0.05, 0.075, 0.9, 0.05)
	place(label(r, "エネルギーのタイプ（2つまで）", { TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left }, 16), 0.05, 0.125, 0.9, 0.035)
	for i, el in ipairs(C.ELEMENTS) do
		local on = table.find(edit.types, el) ~= nil
		local b = place(button(r, ICON[el] .. C.EL[el].n, on and PURPLE or PANEL, function()
			local k = table.find(edit.types, el)
			if k then table.remove(edit.types, k)
			elseif #edit.types >= 2 then toast("タイプは2つまでです")
			else table.insert(edit.types, el) end
			renderDeck()
		end, 16), 0.05 + ((i - 1) % 3) * 0.31, 0.16 + math.floor((i - 1) / 3) * 0.08, 0.28, 0.07)
		stroke(b, on and GOLD or LINE, on and 2 or 1)
	end
	local list = place(make("ScrollingFrame", { BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 5, AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(0, 0, 0, 0), ScrollingDirection = Enum.ScrollingDirection.Y }, r), 0.05, 0.33, 0.9, 0.38)
	make("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	for _, c in ipairs(D.list) do
		local k = edit.cards[c.id]
		if k then
			local b = make("TextButton", { Text = "  " .. c.r .. "  " .. c.name .. "  ×" .. k .. "   ➖", Font = FONT, TextScaled = true, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left,
				BackgroundColor3 = Color3.fromRGB(24, 16, 56), Size = UDim2.new(1, -8, 0, 26) }, list)
			b.LayoutOrder = c.order
			corner(b, 0.3); maxText(b, 16)
			b.Activated:Connect(function()
				edit.cards[c.id] = (k > 1) and (k - 1) or nil
				renderDeck()
			end)
		end
	end
	local why = C.deckProblem(D, edit, P.cards)
	place(label(r, why or "✅ このデッキで戦えます！", { TextColor3 = why and MUTED or GOLD }, 16), 0.05, 0.72, 0.9, 0.07)
	place(button(r, "おまかせ", PANEL, function()
		local a = C.autoDeck(D, P.cards)
		if not a then toast("カードが20枚そろうとおまかせで作れます"); return end
		edit = { cards = a.cards, types = a.types }
		renderDeck()
	end, 18), 0.05, 0.8, 0.28, 0.08)
	place(button(r, "クリア", PANEL, function() edit = { cards = {}, types = {} }; renderDeck() end, 18), 0.36, 0.8, 0.28, 0.08)
	place(button(r, "戻る", PANEL, function() edit = nil; go("battle") end, 18), 0.67, 0.8, 0.28, 0.08)
	local sv = place(button(r, "💾 保存する", GOLD, function()
		local res = call("saveDeck", { cards = edit.cards, types = edit.types }, DK.slot)
		if res and res.ok then toast("デッキ" .. DK.slot .. "を保存しました！"); edit = nil; deckSel = "my" .. DK.slot; go("battle") end
	end, 22), 0.05, 0.89, 0.9, 0.09)
	setEnabled(sv, why == nil)
end

-- ---------- トレード・対戦・プレゼント ----------
local giftsArrived
local function myDeckKey()
	if deckSel and D.rental[deckSel] then return deckSel end
	local sl = DK.slotOf(deckSel)
	if sl and myDeckNow(sl) then return "my" .. sl end
	return myDeckNow(1) and "my1" or "blaze"
end
local tradeWin = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(18, 11, 46), BorderSizePixel = 0, Visible = false, ZIndex = 45, Active = true }, stage)
local reqBar = place(make("Frame", { BackgroundColor3 = PANEL, Visible = false, ZIndex = 96 }, stage), 0.22, 0.12, 0.56, 0.16)
corner(reqBar, 0.15); stroke(reqBar, GOLD, 2)
local TV -- いま開いているトレード（サーバーから届いたもの）
local tradeInfo = { players = {}, left = C.TRADE_PER_DAY, log = {} }
local MODES = { { "all", "だれでも" }, { "friends", "フレンドだけ" }, { "off", "受け付けない" } }
local RRANK = { SSR = 4, SR = 3, R = 2, N = 1 }
local function sortedIds(offer)
	local ids = {}
	for id in pairs(offer or {}) do table.insert(ids, id) end
	table.sort(ids, function(a, b) return D.cards[a].order < D.cards[b].order end)
	return ids
end
local function offerText(offer)
	local t = {}
	for _, id in ipairs(sortedIds(offer)) do table.insert(t, D.cards[id].name .. ((offer[id] > 1) and ("×" .. offer[id]) or "")) end
	return (#t > 0) and table.concat(t, "、") or "なし"
end
local function copyOffer(o) local n = {} for k, v in pairs(o or {}) do n[k] = v end return n end
-- 横スクロールの列のカードを、列の高さに合わせてピクセルで並べる
local function rowCardSize(row)
	local h = math.floor(row.AbsoluteSize.Y - 10)
	if h <= 4 then h = 97 end
	return UDim2.fromOffset(math.floor(h * 0.72), h)
end
local function fitRowCards(row)
	row:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		local sz = rowCardSize(row)
		for _, c in ipairs(row:GetChildren()) do
			if c:IsA("GuiObject") then c.Size = sz end
		end
	end)
end
local function cardRow(parent, x, y, w, h)
	local row = place(make("ScrollingFrame", { BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, ScrollingDirection = Enum.ScrollingDirection.X,
		AutomaticCanvasSize = Enum.AutomaticSize.X, CanvasSize = UDim2.new(0, 0, 1, 0) }, parent), x, y, w, h)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, row)
	fitRowCards(row)
	return row
end
local function rowCard(row, id, order)
	local cf = cardFrame(row, id, { button = true })
	cf.Size = rowCardSize(row)
	cf.LayoutOrder = order
	return cf
end

local function renderTradeWin()
	clear(tradeWin)
	if not TV then tradeWin.Visible = false; return end
	tradeWin.Visible = true
	place(label(tradeWin, "🤝 " .. TV.with .. " とトレード", { TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left }, 30), 0.02, 0.01, 0.7, 0.08)
	local function offerBox(x, title, offer, ok, mine)
		local pnl = panel(tradeWin, x, 0.1, 0.47, 0.36)
		place(label(pnl, title .. "（" .. C.tradeCount(offer) .. "/" .. C.TRADE_MAX_CARDS .. "）", { TextXAlignment = Enum.TextXAlignment.Left }, 22), 0.04, 0.03, 0.6, 0.15)
		if ok then
			local okL = place(label(pnl, "✅ OK", { BackgroundColor3 = Color3.fromRGB(40, 150, 80), TextColor3 = WHITE }, 20), 0.72, 0.03, 0.24, 0.15)
			corner(okL, 0.4)
		end
		local row = cardRow(pnl, 0.03, 0.22, 0.94, 0.74)
		local k = 0
		for _, id in ipairs(sortedIds(offer)) do
			for _ = 1, offer[id] do
				k = k + 1
				local cf = rowCard(row, id, k)
				cf.Activated:Connect(function()
					if not mine then showDetail(id); return end
					if not TV then return end
					local o = copyOffer(TV.mine)
					o[id] = o[id] - 1
					if o[id] <= 0 then o[id] = nil end
					call("tradeSet", o)
				end)
			end
		end
		if k == 0 then place(label(pnl, mine and "下のカードをタップして追加" or "まだ選んでいません", { TextColor3 = MUTED }, 20), 0.05, 0.45, 0.9, 0.2) end
	end
	offerBox(0.02, "あなたが出す", TV.mine, TV.okMine, true)
	offerBox(0.51, "相手が出す", TV.theirs, TV.okTheirs, false)
	local give, get = C.tradeValue(D, TV.mine), C.tradeValue(D, TV.theirs)
	if C.tradeUnfair(D, TV.mine, TV.theirs) then
		local w = place(label(tradeWin, "⚠️ あなたが損をしているかも！ 本当にこの交換でいいか、よく見てね", { BackgroundColor3 = RED, TextColor3 = WHITE }, 22), 0.02, 0.475, 0.62, 0.065)
		corner(w, 0.3)
	end
	place(label(tradeWin, "価値のめやす　出す " .. give .. " ・ もらう " .. get .. "（N=1 R=3 SR=10 SSR=30）", { TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Right }, 16), 0.64, 0.475, 0.34, 0.065)
	-- 出せるカード（ダブり）
	place(label(tradeWin, "出せるカード（ダブっているカード）　タップで追加", { TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left }, 18), 0.02, 0.55, 0.7, 0.05)
	local ids = {}
	for id, n in pairs(P.cards) do if n >= 2 and D.cards[id] then table.insert(ids, id) end end
	table.sort(ids, function(a, b)
		local ra, rb = RRANK[D.cards[a].r], RRANK[D.cards[b].r]
		if ra ~= rb then return ra > rb end
		return D.cards[a].order < D.cards[b].order
	end)
	local row = cardRow(tradeWin, 0.02, 0.6, 0.96, 0.25)
	for i, id in ipairs(ids) do
		local rest = owned(id) - math.max(1, myKira(id)) - ((TV.mine or {})[id] or 0)
		local cf = rowCard(row, id, i)
		local tag = place(label(cf, "出せる" .. rest, { BackgroundColor3 = (rest > 0) and Color3.fromRGB(0, 0, 0) or GRAY, BackgroundTransparency = 0.2 }, 14), 0.4, 0.68, 0.56, 0.1)
		corner(tag, 0.4)
		if rest <= 0 then make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(0, 0, 0), BackgroundTransparency = 0.5 }, cf) end
		cf.Activated:Connect(function()
			if not TV then return end
			if rest <= 0 then toast("もう出せません（最後の1枚は出せません）"); return end
			if C.tradeCount(TV.mine) >= C.TRADE_MAX_CARDS then toast("1回に出せるのは" .. C.TRADE_MAX_CARDS .. "枚までです"); return end
			local o = copyOffer(TV.mine)
			o[id] = (o[id] or 0) + 1
			call("tradeSet", o)
		end)
	end
	if #ids == 0 then place(label(tradeWin, "ダブっているカードがありません（もらうだけでもトレードできます）", { TextColor3 = MUTED }, 20), 0.1, 0.68, 0.8, 0.08) end
	-- ボタン
	if TV.state == "confirm" then
		local cl = place(label(tradeWin, "2人ともOK！ " .. TV.confirm .. "秒後に成立します（カードを変えるとやり直し）", { BackgroundColor3 = GOLD, TextColor3 = Color3.fromRGB(58, 35, 0) }, 22), 0.02, 0.87, 0.62, 0.11)
		corner(cl, 0.3)
	else
		local ok = place(button(tradeWin, TV.okMine and "相手のOKを待っています…" or "OK！", PURPLE, function() call("tradeOk") end, 24), 0.02, 0.87, 0.4, 0.11)
		setEnabled(ok, not TV.okMine and C.tradeCount(TV.mine) + C.tradeCount(TV.theirs) > 0)
	end
	place(button(tradeWin, "トレードをやめる", GRAY, function() call("tradeCancel") end, 22), 0.72, 0.87, 0.26, 0.11)
end

local reqToken
local function showRequest(data)
	reqToken = {}
	local mine = reqToken
	clear(reqBar); reqBar.Visible = true
	sfx("get")
	local isBattle = data.kind == "battle"
	place(label(reqBar, (isBattle and "⚔️ " or "🤝 ") .. data.name .. (isBattle and " から対戦の申し込み" or " からトレードの申し込み"), { TextColor3 = GOLD }, 24), 0.03, 0.06, 0.94, 0.4)
	place(button(reqBar, "受ける", PURPLE, function()
		reqBar.Visible = false
		if isBattle then call("pvpAnswer", data.uid, true, myDeckKey()) else call("tradeAnswer", data.uid, true) end
	end, 22), 0.15, 0.52, 0.32, 0.4)
	place(button(reqBar, "ことわる", GRAY, function()
		reqBar.Visible = false
		if isBattle then call("pvpAnswer", data.uid, false) else call("tradeAnswer", data.uid, false) end
	end, 22), 0.53, 0.52, 0.32, 0.4)
	task.delay(30, function() if reqToken == mine then reqBar.Visible = false end end)
end

local function tradeDone(data)
	TV = nil; renderTradeWin()
	if data.profile then P = data.profile; myPasses = P.passes or {}; gotAt = os.clock() end
	refreshTop()
	local ov = openOverlay()
	place(label(ov, "トレード成立！", { TextColor3 = GOLD, ZIndex = 51 }, 60), 0.2, 0.08, 0.6, 0.14)
	place(label(ov, data.with .. " から もらったカード", { ZIndex = 51 }, 24), 0.2, 0.24, 0.6, 0.07)
	local row = cardRow(ov, 0.1, 0.33, 0.8, 0.36); row.ZIndex = 51
	local ssr, k = false, 0
	for _, id in ipairs(sortedIds(data.get)) do
		for _ = 1, data.get[id] do k = k + 1; rowCard(row, id, k) end
		if D.cards[id].r == "SSR" then ssr = true end
	end
	if k == 0 then place(label(ov, "（なし）", { TextColor3 = MUTED, ZIndex = 51 }, 24), 0.3, 0.45, 0.4, 0.08) end
	place(label(ov, "出したカード：" .. offerText(data.give), { TextColor3 = MUTED, ZIndex = 51 }, 20), 0.15, 0.72, 0.7, 0.07)
	flash(ssr); sfx(ssr and "ssr" or "get")
	local b = place(button(ov, "閉じる", GOLD, function() closeOverlay(); if current == "trade" then renderTrade() end end, 26), 0.4, 0.84, 0.2, 0.11); b.ZIndex = 51
end

-- プレゼントが届いた
giftsArrived = function(data)
	if data.profile then P = data.profile; myPasses = P.passes or {}; gotAt = os.clock() end
	refreshTop()
	local list = data.list or {}
	if #list == 0 then return end
	sfx("get")
	if arena.Visible or overlay.Visible or tradeWin.Visible then toast("🎁 " .. list[1].from .. " からプレゼントが届きました！"); return end
	local ov = openOverlay()
	place(label(ov, "🎁 プレゼントが届いた！", { TextColor3 = GOLD, ZIndex = 51 }, 56), 0.2, 0.08, 0.6, 0.14)
	local froms = {}
	for _, g in ipairs(list) do if not table.find(froms, g.from) then table.insert(froms, g.from) end end
	place(label(ov, table.concat(froms, "、") .. " から", { ZIndex = 51 }, 24), 0.2, 0.24, 0.6, 0.07)
	local row = cardRow(ov, 0.1, 0.33, 0.8, 0.4); row.ZIndex = 51
	for i, g in ipairs(list) do rowCard(row, g.id, i) end
	local b = place(button(ov, "ありがとう！", GOLD, function() closeOverlay(); if current == "trade" then renderTrade() end end, 26), 0.38, 0.8, 0.24, 0.11); b.ZIndex = 51
end

-- フレンドにプレゼント（フレンド → カード → かくにん）
local function giftModal(friend)
	local res = call("friends")
	if not res then return end
	local ov = openOverlay()
	local pnl = panel(ov, 0.08, 0.06, 0.84, 0.88); pnl.ZIndex = 51
	local function close() closeOverlay(); if current == "trade" then renderTrade() end end
	local x = place(button(pnl, "閉じる", GRAY, close, 20), 0.8, 0.03, 0.17, 0.09); x.ZIndex = 52
	if (res.left or 0) <= 0 then
		place(label(pnl, "今日のプレゼントはもう送りました。また明日！", { ZIndex = 52 }, 26), 0.1, 0.4, 0.8, 0.12)
		return
	end
	if not friend then
		place(label(pnl, "🎁 だれにプレゼントする？（このサーバーにいるフレンド）", { TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52 }, 26), 0.04, 0.03, 0.74, 0.09)
		local sf = place(make("ScrollingFrame", { BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.new(0, 0, 0, 0), ScrollingDirection = Enum.ScrollingDirection.Y, ZIndex = 52 }, pnl), 0.04, 0.15, 0.92, 0.8)
		make("UIGridLayout", { CellSize = UDim2.new(0.31, 0, 0, 44), CellPadding = UDim2.new(0.02, 0, 0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, sf)
		for i, f in ipairs(res.friends or {}) do
			local b = button(sf, "🟢 " .. f.name, PURPLE, function() giftModal(f) end, 18)
			b.LayoutOrder = (f.online and 0 or 1000) + i; b.ZIndex = 53
		end
		if #(res.friends or {}) == 0 then place(label(pnl, "このサーバーにフレンドがいません。\nフレンドと一緒のサーバーで遊ぶと、ここに出てきます", { TextColor3 = MUTED, ZIndex = 52 }, 22), 0.1, 0.4, 0.8, 0.1) end
		return
	end
	place(label(pnl, "🎁 " .. friend.name .. " におくるカード（3枚目から1枚）", { TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52 }, 24), 0.04, 0.03, 0.74, 0.09)
	place(label(pnl, "すぐに相手に届きます（デッキ用に2枚は残ります）", { TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52 }, 16), 0.04, 0.12, 0.9, 0.05)
	local ids = {}
	for id, n in pairs(P.cards) do if n >= C.GIFT_MIN_OWN and n - myKira(id) >= 1 and D.cards[id] then table.insert(ids, id) end end
	table.sort(ids, function(a, b) return D.cards[a].order < D.cards[b].order end)
	if #ids == 0 then place(label(pnl, "3枚以上持っているカードがありません", { TextColor3 = MUTED, ZIndex = 52 }, 22), 0.1, 0.4, 0.8, 0.1) end
	local row = cardRow(pnl, 0.04, 0.2, 0.92, 0.42); row.ZIndex = 52
	local pick
	local info = place(label(pnl, "カードを選んでね", { ZIndex = 52 }, 22), 0.04, 0.66, 0.92, 0.08)
	local sendB = place(button(pnl, "おくる", GOLD, function()
		if not pick then return end
		local r = call("gift", friend.uid, pick)
		if r and r.ok then
			closeOverlay(); sfx("get"); toast("🎁 " .. (r.to or friend.name) .. " に " .. D.cards[pick].name .. " をおくりました！")
			if current == "trade" then renderTrade() end
		end
	end, 24), 0.36, 0.78, 0.28, 0.12)
	sendB.ZIndex = 52
	setEnabled(sendB, false)
	for i, id in ipairs(ids) do
		local cf = rowCard(row, id, i); cf.ZIndex = 53
		cf.Activated:Connect(function()
			pick = id
			info.Text = D.cards[id].name .. "（" .. D.cards[id].r .. "）を " .. friend.name .. " におくる？"
			setEnabled(sendB, true)
		end)
	end
end

tradeEvt.OnClientEvent:Connect(function(kind, data)
	if kind == "request" then showRequest(data)
	elseif kind == "declined" then toast(tostring(data) .. " にことわられました")
	elseif kind == "trade" then TV = data; renderTradeWin()
	elseif kind == "closed" then
		TV = nil; renderTradeWin(); toast(data or "トレードは終わりました")
		if current == "trade" and content.Visible then renderTrade() end
	elseif kind == "done" then tradeDone(data)
	elseif kind == "gifts" then giftsArrived(data) end
end)

-- ほかの人の図鑑を見る
local function peekBook(uid, fallbackName, onlyNew)
	local res = call("peekBook", uid)
	if not res or not res.cards then return end
	local ov = openOverlay()
	local pnl = panel(ov, 0.05, 0.05, 0.9, 0.9); pnl.ZIndex = 51
	local n = 0
	for _ in pairs(res.cards) do n = n + 1 end
	place(label(pnl, "📖 " .. (res.name or fallbackName) .. " の図鑑　" .. n .. " / " .. #D.list, { TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52 }, 28), 0.03, 0.02, 0.5, 0.08)
	local b1 = place(button(pnl, "全部", onlyNew and PANEL or PURPLE, function() peekBook(uid, fallbackName, false) end, 18), 0.52, 0.025, 0.14, 0.07)
	local b2 = place(button(pnl, "自分が持っていないカード", onlyNew and PURPLE or PANEL, function() peekBook(uid, fallbackName, true) end, 18), 0.67, 0.025, 0.3, 0.07)
	b1.ZIndex = 52; b2.ZIndex = 52
	local sf = place(make("ScrollingFrame", { BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(0, 0, 0, 0), ScrollingDirection = Enum.ScrollingDirection.Y, ZIndex = 52 }, pnl), 0.02, 0.11, 0.96, 0.76)
	local grid = make("UIGridLayout", { SortOrder = Enum.SortOrder.LayoutOrder, CellPadding = UDim2.fromOffset(6, 6) }, sf)
	local function fit()
		local w = sf.AbsoluteSize.X - 14
		local cw = math.floor((w - 6 * 9) / 10)
		grid.CellSize = UDim2.fromOffset(cw, math.floor(cw / 0.72))
	end
	fit()
	sf:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	local shown = 0
	for _, c in ipairs(D.list) do
		local k = res.cards[c.id] or 0
		local show = (not onlyNew) or (k > 0 and owned(c.id) == 0)
		if show then
			shown = shown + 1
			local kf = (res.kira or {})[c.id] and true or false
			local cf = cardFrame(sf, c.id, { button = true, locked = k == 0, kira = kf })
			cf.LayoutOrder = c.order; cf.ZIndex = 53
			if k > 0 then
				local cnt = place(label(cf, "×" .. k, { BackgroundColor3 = Color3.fromRGB(0, 0, 0), BackgroundTransparency = 0.3, ZIndex = 54 }, 14), 0.66, 0.68, 0.3, 0.1)
				corner(cnt, 0.4)
				if owned(c.id) == 0 then
					local nw = place(label(cf, "持ってない！", { BackgroundColor3 = GOLD, TextColor3 = Color3.fromRGB(58, 35, 0), ZIndex = 54 }, 14), 0.04, 0.56, 0.92, 0.1)
					corner(nw, 0.4)
				end
				cf.Activated:Connect(function() showDetail(c.id, kf, true) end)
			end
		end
	end
	if shown == 0 then place(label(pnl, "あなたが持っていないカードはありません", { TextColor3 = MUTED, ZIndex = 53 }, 22), 0.1, 0.4, 0.8, 0.1) end
	local x = place(button(pnl, "閉じる", GOLD, closeOverlay, 22), 0.38, 0.89, 0.24, 0.09); x.ZIndex = 52
end

-- ランキング
local function rankingModal(kind)
	kind = kind or "wins"
	local res = call("ranking", kind)
	if not res or not res.list then return end
	local ov = openOverlay()
	local pnl = panel(ov, 0.25, 0.06, 0.5, 0.88); pnl.ZIndex = 51
	place(label(pnl, "🏆 ランキング", { TextColor3 = GOLD, ZIndex = 52 }, 30), 0.04, 0.02, 0.92, 0.08)
	for i, t in ipairs({ { "wins", "バトルの勝利数" }, { "kinds", "図鑑の種類" } }) do
		local b = place(button(pnl, t[2], (kind == t[1]) and PURPLE or PANEL, function() rankingModal(t[1]) end, 18), 0.06 + (i - 1) * 0.45, 0.11, 0.43, 0.08)
		b.ZIndex = 52; stroke(b, (kind == t[1]) and GOLD or LINE, 2)
	end
	local unit = (kind == "wins") and "勝" or "種"
	local MEDAL = { "🥇", "🥈", "🥉" }
	for i, e in ipairs(res.list) do
		local y = 0.21 + (i - 1) * 0.058
		local row = place(make("Frame", { BackgroundColor3 = e.me and Color3.fromRGB(90, 60, 20) or Color3.fromRGB(0, 0, 0), BackgroundTransparency = e.me and 0.1 or 0.6, ZIndex = 52 }, pnl), 0.06, y, 0.88, 0.052)
		corner(row, 0.3)
		place(label(row, MEDAL[i] or (i .. "位"), { ZIndex = 53 }, 20), 0.01, 0, 0.12, 1)
		place(label(row, e.name, { ZIndex = 53, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = e.me and GOLD or WHITE }, 18), 0.15, 0, 0.6, 1)
		place(label(row, e.v .. unit, { ZIndex = 53, TextXAlignment = Enum.TextXAlignment.Right }, 20), 0.75, 0, 0.22, 1)
	end
	if #res.list == 0 then place(label(pnl, "まだだれもいません", { TextColor3 = MUTED, ZIndex = 52 }, 22), 0.1, 0.4, 0.8, 0.1) end
	place(label(pnl, "あなた：" .. (res.mine or 0) .. unit .. "（ランキングは少し遅れて更新されます）", { TextColor3 = MUTED, ZIndex = 52 }, 18), 0.04, 0.8, 0.92, 0.06)
	local x = place(button(pnl, "閉じる", GOLD, closeOverlay, 22), 0.38, 0.88, 0.24, 0.09); x.ZIndex = 52
end

renderTrade = function()
	clear(tradePage)
	refreshTop()
	local res = call("tradeList")
	if res and res.players then tradeInfo = res end
	local info = tradeInfo
	local l = panel(tradePage, 0, 0, 0.49, 1)
	place(label(l, "同じサーバーの人", { TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left }, 28), 0.05, 0.03, 0.6, 0.1)
	place(button(l, "🔄 更新", PANEL, function() renderTrade() end, 18), 0.7, 0.03, 0.25, 0.09)
	if #info.players == 0 then
		place(label(l, "ほかの人がいません。\nフレンドやほかの人と同じサーバーに入るとトレードできます", { TextColor3 = MUTED }, 20), 0.05, 0.3, 0.9, 0.2)
	end
	for i, pl in ipairs(info.players) do
		if i > 5 then break end
		local y = 0.15 + (i - 1) * 0.14
		if pl.fav and D.cards[pl.fav] then
			local fc = place(cardFrame(l, pl.fav, { button = true, noText = true, kira = pl.favKira and true or false }), 0.015, y + 0.005, 0.06, 0.11)
			make("UIAspectRatioConstraint", { AspectRatio = 0.72 }, fc)
			fc.Activated:Connect(function() showDetail(pl.fav, pl.favKira and true or false, true) end)
		end
		-- 名前は「表示名＋マーク」「@ユーザー名」「図鑑」の3行に分けて、変なところで折り返さないように
		local disp, uname = tostring(pl.name):match("^(.-)%(@(.+)%)$")
		disp = disp or pl.name
		local nmL = place(label(l, disp .. (pl.marks or ""), { TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd }, 20), 0.08, y + 0.005, 0.29, 0.045)
		if uname then place(label(l, "@" .. uname, { TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = MUTED, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd }, 14), 0.08, y + 0.05, 0.29, 0.03) end
		place(label(l, "図鑑 " .. (pl.kinds or 0) .. "/" .. #D.list .. "　🌈" .. (pl.kiras or 0), { TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GOLD }, 15), 0.08, y + 0.082, 0.29, 0.035)
		place(button(l, "📖 見る", PANEL, function() peekBook(pl.uid, pl.name) end, 16), 0.37, y + 0.01, 0.12, 0.1)
		if pl.open and not pl.busy then
			place(button(l, "🤝 トレード", PURPLE, function()
				local r = call("tradeRequest", pl.uid)
				if r and r.ok then toast(pl.name .. " にトレードを申し込みました。返事を待っています…") end
			end, 16), 0.5, y + 0.01, 0.22, 0.1)
			place(button(l, "⚔️ 対戦", RED, function()
				local r = call("pvpRequest", pl.uid, myDeckKey())
				if r and r.ok then toast(pl.name .. " に対戦を申し込みました。返事を待っています…") end
			end, 16), 0.74, y + 0.01, 0.21, 0.1)
		else
			place(label(l, pl.busy and "いそがしい" or "受け付けていません", { TextColor3 = MUTED }, 16), 0.55, y, 0.4, 0.12)
		end
	end
	local rk = place(button(l, "🏆 ランキング", GOLD, function() rankingModal("wins") end, 20), 0.05, 0.87, 0.9, 0.1)
	local r = panel(tradePage, 0.51, 0, 0.49, 1)
	place(label(r, "トレード", { TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left }, 28), 0.05, 0.03, 0.4, 0.1)
	place(label(r, "今日残り " .. math.max(0, info.left) .. "回", { TextXAlignment = Enum.TextXAlignment.Right }, 22), 0.5, 0.03, 0.45, 0.1)
	place(label(r, "・トレード：ダブっているカードだけ、1回" .. C.TRADE_MAX_CARDS .. "枚・1日" .. C.TRADE_PER_DAY .. "回まで。2人ともOKすると" .. C.TRADE_CONFIRM .. "秒後に成立\n・対戦：勝つと💰" .. C.COIN_PVP_WIN .. "（コインは1日" .. C.PVP_PER_DAY .. "回まで）。使うデッキはバトル画面で選んだもの",
		{ TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top }, 16), 0.05, 0.13, 0.9, 0.17)
	place(button(r, "🎁 フレンドにプレゼント（1日1枚）", GOLD, function() giftModal() end, 18), 0.05, 0.31, 0.9, 0.08)
	place(label(r, "申し込みの受け付け（トレード・対戦）", { TextXAlignment = Enum.TextXAlignment.Left }, 18), 0.05, 0.41, 0.9, 0.06)
	local mode = P.tradeMode or "all"
	for i, m in ipairs(MODES) do
		local b = place(button(r, m[2], (mode == m[1]) and PURPLE or PANEL, function()
			if call("tradeMode", m[1]) then P.tradeMode = m[1] end
			renderTrade()
		end, 18), 0.05 + (i - 1) * 0.31, 0.48, 0.28, 0.09)
		stroke(b, (mode == m[1]) and GOLD or LINE, 2)
	end
	place(label(r, "最近のトレード", { TextXAlignment = Enum.TextXAlignment.Left }, 18), 0.05, 0.6, 0.9, 0.07)
	local lines = {}
	for i, e in ipairs(info.log or {}) do
		if i > 4 then break end
		table.insert(lines, os.date("%m/%d", e.t) .. " " .. e.with .. "\n　出した：" .. offerText(e.give) .. "　もらった：" .. offerText(e.get))
	end
	place(label(r, (#lines > 0) and table.concat(lines, "\n") or "まだありません", { TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top }, 15), 0.05, 0.67, 0.9, 0.31)
end

-- ---------- バトル準備 ----------
local DIFF_ORDER = { { "easy", "🐣" }, { "mid", "🦉" }, { "hard", "🐉" }, { "legend", "👑" } }
local RENTAL_ORDER = { "blaze", "storm", "night" }
local startBattle
renderBattleSetup = function()
	clear(battlePage)
	if deckSel == "my" then deckSel = "my1" end
	local sl = DK.slotOf(deckSel)
	if not deckSel or (sl and not myDeckNow(sl)) then deckSel = myDeckNow(1) and "my1" or "blaze" end
	local l = panel(battlePage, 0, 0, 0.49, 1)
	place(label(l, "使うデッキ", { TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left }, 28), 0.05, 0.03, 0.9, 0.1)
	local y = 0.14
	local function deckBtn(key, text)
		local b = place(button(l, text, (deckSel == key) and PURPLE or PANEL, function() deckSel = key; renderBattleSetup() end, 18), 0.05, y, 0.9, 0.1)
		stroke(b, (deckSel == key) and GOLD or LINE, 2)
		y = y + 0.112
		return b
	end
	for k = 1, 3 do
		local d, saved = myDeckNow(k)
		local text
		if saved then text = "🃏 マイデッキ" .. k .. "  " .. DK.icons(d)
		elseif d then text = "🃏 マイデッキ" .. k .. "（おまかせ20枚）"
		else text = "🃏 マイデッキ" .. k .. "（まだ作っていません）" end
		local mb = deckBtn("my" .. k, text)
		if not d then setEnabled(mb, false) end
	end
	place(button(l, "✏️ デッキを作る", GOLD, function() DK.slot = DK.slotOf(deckSel) or 1; edit = nil; go("deck") end, 20), 0.55, 0.03, 0.4, 0.09)
	for _, k in ipairs(RENTAL_ORDER) do deckBtn(k, "レンタル：" .. D.rental[k].n) end
	place(label(l, "カードが足りないうちはレンタルデッキで遊べます", { TextColor3 = MUTED }, 16), 0.05, y, 0.9, 0.08)
	local r = panel(battlePage, 0.51, 0, 0.49, 1)
	place(label(r, "相手を選ぶ", { TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left }, 28), 0.05, 0.03, 0.9, 0.1)
	for i, dd in ipairs(DIFF_ORDER) do
		local k = dd[1]
		local locked = k == "legend" and ((P.stats and P.stats.dw or {}).hard or 0) < 1
		local txt = dd[2] .. " " .. D.diffs[k].n .. "：" .. D.diffs[k].cpu .. "（勝利 💰" .. C.COIN_WIN[k] .. "）"
		if locked then txt = "🔒 伝説級：上級に1回勝つと挑戦できる" end
		local b = place(button(r, txt, (diff == k) and ((k == "legend") and RED or PURPLE) or PANEL, function() diff = k; renderBattleSetup() end, 19), 0.05, 0.14 + (i - 1) * 0.12, 0.9, 0.105)
		stroke(b, (diff == k or k == "legend") and GOLD or LINE, 2)
		if locked then setEnabled(b, false); if diff == k then diff = "hard" end end
	end
	place(label(r, "ルール：エネルギーをつけて技で攻撃！ 技を使うと、その技のエネルギーはなくなるよ。相手を1体倒すと1ポイント。先に3ポイントで勝ち。弱点を突くと+20", { TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left }, 16), 0.05, 0.64, 0.9, 0.14)
	place(button(r, "⚔️ バトル開始", GOLD, function() startBattle() end, 30), 0.2, 0.8, 0.6, 0.16)
end

-- ---------- バトル ----------
local B
local monWidgets = {}
local timerL
local function updTimer()
	if not (B and B.pvp and timerL and B.phase ~= "over") then return end
	local left = math.max(0, math.floor((B.timeLeft or 0) - (os.clock() - (B.recvAt or os.clock()))))
	local who = (B.phase == "setup") and "準備" or ((B.cur == "me") and "あなたの番" or "相手の番")
	timerL.Text = "⏱ " .. who .. " 残り" .. left .. "秒"
	timerL.TextColor3 = (left <= 10) and RED or MUTED
end
local acting = false
local actToken
local renderBattle
-- 「何をしたか」だけサーバーに送る。結果の盤面は BattleState で届く
local function send(action, a1, a2)
	if acting or not B then return end
	acting = true
	local mine = {}
	actToken = mine
	battleAct:FireServer(action, a1, a2)
	task.delay(5, function() if actToken == mine then acting = false end end) -- 返事が来ないときの保険
end

local function monWidget(m, side, where, x, y, h)
	local w = cardW(h)
	local pick = B.mode and Battle.pickable(B, side, where, m)
	local f, st = cardFrame(arena, m.id, { button = true, noHp = true, battle = true, mine = side == "me", kira = ((side == "me") and B.kiraMe or B.kiraOpp or {})[m.id] and true or false })
	place(f, x, y, w, h); f.ZIndex = 21
	if pick then st.Color = GOLD; st.Thickness = 4 end
	local maxHp = D.cards[m.id].hp
	local ratio = m.hp / maxHp
	local hpL = place(label(f, tostring(m.hp), { BackgroundColor3 = (ratio <= 0.3) and RED or Color3.fromRGB(20, 14, 40), TextColor3 = WHITE }, 20), 0.55, 0.02, 0.43, 0.12)
	corner(hpL, 0.4)
	local bar = place(make("Frame", { BackgroundColor3 = Color3.fromRGB(20, 14, 40), BorderSizePixel = 0 }, f), 0.05, 0.74, 0.9, 0.04)
	local fill = place(make("Frame", { BackgroundColor3 = (ratio <= 0.3) and RED or ((ratio <= 0.6) and GOLD or Color3.fromRGB(110, 220, 120)), BorderSizePixel = 0 }, bar), 0, 0, ratio, 1)
	-- ついているエネルギー（種類ごとにまとめて「⚡×2」のように、下の帯に大きく）
	local counts, order = {}, {}
	for _, e in ipairs(m.en) do
		if not counts[e] then counts[e] = 0; table.insert(order, e) end
		counts[e] = counts[e] + 1
	end
	local strip = place(make("Frame", { BackgroundTransparency = 1, ZIndex = 4 }, f), 0.03, 0.62, 0.94, 0.11)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Left, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0.02, 0) }, strip)
	for _, e in ipairs(order) do
		local chip = make("TextLabel", { Size = UDim2.fromScale(counts[e] > 1 and 0.34 or 0.2, 1), BackgroundColor3 = elColor(e), BackgroundTransparency = 0.1, Text = ICON[e] .. (counts[e] > 1 and ("×" .. counts[e]) or ""),
			TextScaled = true, Font = FONT, TextColor3 = WHITE, TextStrokeTransparency = 0.3, ZIndex = 5 }, strip)
		corner(chip, 0.5)
		make("UIStroke", { Color = WHITE, Thickness = 1, Transparency = 0.3 }, chip)
	end
	if B.koUids and B.koUids[m.uid] then
		make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(0, 0, 0), BackgroundTransparency = 0.35, ZIndex = 25 }, f)
		place(label(f, "きぜつ", { ZIndex = 26, TextColor3 = RED }, 26), 0, 0.4, 1, 0.2)
	end
	if B.attacker == m.uid then
		local dy = (side == "me") and -0.03 or 0.03
		f.Position = UDim2.fromScale(x, y + dy)
		TweenService:Create(f, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true), { Position = UDim2.fromScale(x, y + dy * 2) }):Play()
	end
	f.Activated:Connect(function()
		if acting or not B or B.phase == "over" then return end
		if B.mode == "swapOpp" and side == "cpu" and where == "bench" then
			send("swap", B.pendingIdx, table.find(B.cpu.bench, m))
		elseif B.mode == "awaken" and side == "me" then
			if Battle.canAwakenOn(B, m, B.me.hand[B.pendingIdx]) then send("awaken", B.pendingIdx, m.uid) end
		elseif B.mode == "energy" and side == "me" then
			sfx("energy"); send("energy", m.uid)
		elseif B.mode == "retreat" and side == "me" and where == "bench" then
			send("retreat", table.find(B.me.bench, m))
		elseif B.mode == "replace" and side == "me" and where == "bench" then
			send("replace", table.find(B.me.bench, m))
		elseif not B.mode then
			showDetail(m.id)
		end
	end)
	monWidgets[m.uid] = f
	return f
end

local function showPops()
	for _, p in ipairs(B.pops) do
		local f = monWidgets[p.uid]
		if f then
			local l = place(label(f, p.text, { TextColor3 = p.heal and Color3.fromRGB(120, 255, 150) or Color3.fromRGB(255, 90, 110), TextStrokeTransparency = 0, ZIndex = 30 }, 40), 0, 0.3, 1, 0.25)
			TweenService:Create(l, TweenInfo.new(1.0), { Position = UDim2.fromScale(0, 0.05), TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			task.delay(1.1, function() l:Destroy() end)
			if not p.heal then
				local p0 = f.Position
				task.spawn(function()
					for k = 1, 4 do f.Position = p0 + UDim2.fromScale((k % 2 == 0) and 0.004 or -0.004, 0); task.wait(0.04) end
					f.Position = p0
				end)
			end
		end
	end
	local hit, heal, big = false, false, false
	for _, p in ipairs(B.pops) do
		if p.heal then heal = true else
			hit = true
			local d = tonumber(tostring(p.text or ""):match("%d+"))
			if d and d >= 60 then big = true end
		end
	end
	if hit then sfx(big and "bighit" or "hit") elseif heal then sfx("heal") end
	B.pops = {}
	if B.flash then flash(B.flash == "SSR"); sfx("ssr"); B.flash = nil end
end

-- 覚醒した幻獣の技：カットイン演出（約1.4秒）
local function playCutin(ci)
	local c = D.cards[ci.id]
	if not c then return end
	local mine = ci.who == "me"
	local k = 1 / (DK.speed or 1) -- 早送り中は短く
	local col = elColor(c.el)
	local root = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(0, 0, 0), BackgroundTransparency = 1, ZIndex = 80, ClipsDescendants = true }, gui)
	TweenService:Create(root, TweenInfo.new(0.15), { BackgroundTransparency = 0.35 }):Play()
	-- ななめの帯
	local band = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(1.6, 0.46), Position = UDim2.fromScale(mine and -0.8 or 1.8, 0.5),
		Rotation = mine and -8 or 8, BackgroundColor3 = col, BorderSizePixel = 0, ZIndex = 81 }, root)
	stroke(band, GOLD, 4)
	make("UIGradient", { Color = ColorSequence.new(col:Lerp(Color3.fromRGB(0, 0, 0), 0.55), col:Lerp(WHITE, 0.25)) }, band)
	TweenService:Create(band, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5, 0.5) }):Play()
	-- スピード線
	for k = 1, 10 do
		local y = 0.3 + (k - 1) * 0.045 + (math.random() - 0.5) * 0.02
		local ln = make("Frame", { Size = UDim2.fromScale(0.25 + math.random() * 0.3, 0.006), Position = UDim2.fromScale(mine and 1.1 or -0.6, y),
			BackgroundColor3 = WHITE, BackgroundTransparency = 0.2, BorderSizePixel = 0, ZIndex = 82 }, root)
		TweenService:Create(ln, TweenInfo.new(0.35 + math.random() * 0.4, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 3), { Position = UDim2.fromScale(mine and -0.6 or 1.1, y) }):Play()
	end
	-- 幻獣の絵（横から飛びこんで、少しずつ近づく）
	local img = Images.cards[ci.id]
	local art
	if img then
		art = make("ImageLabel", { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Image = img, ScaleType = Enum.ScaleType.Crop, ZIndex = 83 }, root)
	else
		art = label(root, ICON[c.el], { AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 83 }, 200)
	end
	art.Size = UDim2.fromScale(0.36, 0.86)
	local ax = mine and 0.3 or 0.7
	art.Position = UDim2.fromScale(mine and 1.3 or -0.3, 0.5)
	stroke(art, GOLD, 4)
	TweenService:Create(art, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.fromScale(ax, 0.5) }):Play()
	task.delay(0.3 * k, function()
		if art.Parent then TweenService:Create(art, TweenInfo.new(1.0, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(0.4, 0.95) }):Play() end
	end)
	-- 名前と技名
	local tx = mine and 0.5 or 0.04
	local who = mine and "" or "相手の"
	local nm = place(label(root, who .. c.name, { TextWrapped = false, ZIndex = 84, TextColor3 = WHITE, TextStrokeTransparency = 0, TextXAlignment = mine and Enum.TextXAlignment.Left or Enum.TextXAlignment.Right }, 34), tx, 0.3, 0.46, 0.09)
	local tech = place(label(root, "「" .. ci.n .. "」！", { ZIndex = 84, TextColor3 = GOLD, TextStrokeTransparency = 0, TextXAlignment = mine and Enum.TextXAlignment.Left or Enum.TextXAlignment.Right }, 90), tx, 0.4, 0.46, 0.22)
	local sc = make("UIScale", { Scale = 2.2 }, tech)
	tech.TextTransparency = 1
	sfx("special") -- ギュイーン → 技名が出るところで ドーン！
	task.delay(0.25 * k, function()
		if not tech.Parent then return end
		tech.TextTransparency = 0
		TweenService:Create(sc, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		-- 画面をゆらす
		task.spawn(function()
			local p0 = root.Position
			for k = 1, 6 do root.Position = p0 + UDim2.fromScale((k % 2 == 0) and 0.008 or -0.008, (k % 3 == 0) and 0.006 or -0.004); task.wait(0.03) end
			root.Position = p0
		end)
	end)
	task.delay(0.45 * k, function() if nm.Parent then nm.TextTransparency = 0 end end)
	nm.TextTransparency = 1
	-- おわり：フラッシュして消える
	task.delay(1.3 * k, function()
		flash(false)
		if root.Parent then root:Destroy() end
	end)
end

if _G.GENJU_TEST then _G.GENJU_TEST.reveal = revealPack; _G.GENJU_TEST.call = call; _G.GENJU_TEST.cutin = playCutin; _G.GENJU_TEST.showArt = showArt; _G.GENJU_TEST.bgm = function() return bgmNow end end

local function sideInfo(s, x, y, w, h, isCpu)
	local p = panel(arena, x, y, w, h); p.ZIndex = 21
	local dots = ""
	for i = 1, 3 do dots = dots .. ((i <= s.points) and "●" or "○") end
	place(label(p, ((isCpu and not B.pvp) and (D.diffs[B.d].n .. " ") or "") .. s.name, { TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 22 }, 20), 0.06, 0.05, 0.9, 0.28)
	place(label(p, dots, { TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 22 }, 30), 0.06, 0.33, 0.5, 0.3)
	local stt = {}
	if s.boost > 0 then table.insert(stt, "⚔️+" .. s.boost) end
	if s.guard > 0 then table.insert(stt, "🛡️-" .. s.guard) end
	if s.freeRt then table.insert(stt, "🪶") end
	place(label(p, "山札" .. #s.deck .. " 手札" .. #s.hand .. "  " .. table.concat(stt, " "), { TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 22 }, 16), 0.06, 0.66, 0.9, 0.28)
end

local function finishBattle(out)
	if not B then return end
	if out.profile then P = out.profile; myPasses = P.passes or {}; gotAt = os.clock() end
	local coin = out.coin or 0
	refreshTop()
	local ov = openOverlay()
	local win = B.result == "win"
	sfx(win and "win" or "lose")
	place(label(ov, win and "VICTORY!" or (B.result == "draw" and "DRAW" or "DEFEAT…"), { TextColor3 = win and GOLD or MUTED, ZIndex = 51 }, 80), 0.2, 0.15, 0.6, 0.18)
	place(label(ov, B.me.points .. " − " .. B.cpu.points, { ZIndex = 51 }, 40), 0.3, 0.34, 0.4, 0.1)
	if coin > 0 then
		place(label(ov, "💰 +" .. coin, { TextColor3 = GOLD, ZIndex = 51 }, 50), 0.3, 0.46, 0.4, 0.11)
		if out.first then place(label(ov, "今日初めての勝利ボーナス +" .. C.COIN_FIRST_WIN .. "！", { TextColor3 = MUTED, ZIndex = 51 }, 22), 0.25, 0.57, 0.5, 0.06) end
	end
	local pvp = B.pvp
	if pvp and coin == 0 and out.pvpLeft == 0 then
		place(label(ov, "今日の対戦のコインはおしまい（また明日）", { TextColor3 = MUTED, ZIndex = 51 }, 20), 0.25, 0.57, 0.5, 0.06)
	end
	if not pvp then
		local b1 = place(button(ov, "もう一度", PURPLE, function() closeOverlay(); startBattle() end, 26), 0.28, 0.7, 0.2, 0.11); b1.ZIndex = 51
	end
	local b2 = place(button(ov, "戻る", GOLD, function()
		closeOverlay(); arena.Visible = false; topbar.Visible = true; nav.Visible = true; content.Visible = true; B = nil; setBgm("home"); go(pvp and "trade" or "battle")
	end, 26), pvp and 0.4 or 0.52, 0.7, 0.2, 0.11); b2.ZIndex = 51
end

-- バトルの背景（ステージ）。画像があれば使い、なければ属性の色のグラデーションと動く粒で作る
DK.STAGES = {
	fire = { Color3.fromRGB(40, 6, 10), Color3.fromRGB(150, 45, 20), Color3.fromRGB(255, 150, 60), -1 },
	water = { Color3.fromRGB(4, 16, 48), Color3.fromRGB(20, 90, 140), Color3.fromRGB(150, 230, 255), -1 },
	grass = { Color3.fromRGB(6, 26, 14), Color3.fromRGB(40, 110, 50), Color3.fromRGB(200, 255, 140), -0.4 },
	thunder = { Color3.fromRGB(14, 10, 40), Color3.fromRGB(70, 60, 120), Color3.fromRGB(255, 230, 90), 0.6 },
	light = { Color3.fromRGB(20, 22, 60), Color3.fromRGB(120, 110, 160), Color3.fromRGB(255, 245, 200), -0.3 },
	dark = { Color3.fromRGB(6, 4, 18), Color3.fromRGB(50, 20, 80), Color3.fromRGB(200, 170, 255), -0.15 },
	ice = { Color3.fromRGB(10, 20, 50), Color3.fromRGB(90, 140, 190), Color3.fromRGB(240, 250, 255), 0.5 },
}
function DK.stage()
	if not DK.stageKey then
		local keys = {}
		for k in pairs(Images.stages or {}) do table.insert(keys, k) end
		if #keys == 0 then for k in pairs(DK.STAGES) do table.insert(keys, k) end end
		table.sort(keys)
		DK.stageKey = keys[math.random(#keys)]
		task.spawn(DK.intro)
	end
	local key = DK.stageKey
	local img = Images.stages and Images.stages[key]
	if img then
		make("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = img, ScaleType = Enum.ScaleType.Crop, ZIndex = 20 }, arena)
		-- カードが見やすいように暗いかげ（明るいステージは少し濃く）
		local bright = (key == "light" or key == "grass" or key == "water")
		make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(0, 0, 0), BackgroundTransparency = bright and 0.45 or 0.55, BorderSizePixel = 0, ZIndex = 20 }, arena)
	end
	local pal = DK.STAGES[key] or DK.STAGES.dark
	if not img then DK.stageBase(pal) end
	DK.stageFx(key, pal)
end
DK.STAGE_NAMES = { fire = "🔥 灼熱の火山", water = "💧 蒼き滝の湖", grass = "🌿 花かおる草原", thunder = "⚡ 雷雲の高原",
	light = "✨ 天空の聖域", dark = "🌙 月夜の森", ice = "❄️ オーロラの氷洞" }
-- バトルが始まるときの演出：ステージ名がドーンと出る
function DK.intro()
	if not DK.stageKey then return end
	local key = DK.stageKey
	local pal = DK.STAGES[key] or DK.STAGES.dark
	local root = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(0, 0, 0), BackgroundTransparency = 0.25, ZIndex = 85, Active = true, ClipsDescendants = true }, gui)
	-- ななめの光の帯が左右から
	local function band(y, fromLeft, col)
		local b = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(1.6, 0.012), Position = UDim2.fromScale(fromLeft and -0.8 or 1.8, y), Rotation = -6,
			BackgroundColor3 = col, BorderSizePixel = 0, ZIndex = 86 }, root)
		make("UIGradient", { Transparency = nseq({ { 0, 1 }, { 0.5, 0 }, { 1, 1 } }) }, b)
		TweenService:Create(b, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5, y) }):Play()
		return b
	end
	band(0.3, true, GOLD); band(0.7, false, pal[3])
	local mid = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(1.6, 0), Position = UDim2.fromScale(0.5, 0.5), Rotation = -6,
		BackgroundColor3 = pal[2], BorderSizePixel = 0, ZIndex = 86 }, root)
	make("UIGradient", { Color = ColorSequence.new(pal[1], pal[2]:Lerp(WHITE, 0.15)), Transparency = nseq({ { 0, 0.6 }, { 0.5, 0.1 }, { 1, 0.6 } }) }, mid)
	TweenService:Create(mid, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromScale(1.6, 0.34) }):Play()
	local top = place(label(root, "― STAGE ―", { ZIndex = 88, TextColor3 = GOLD, TextStrokeTransparency = 0.2, TextTransparency = 1 }, 30), 0.2, 0.33, 0.6, 0.07)
	local name = place(label(root, DK.STAGE_NAMES[key] or key, { ZIndex = 88, TextStrokeTransparency = 0, TextTransparency = 1 }, 90), 0.1, 0.4, 0.8, 0.16)
	local sc = make("UIScale", { Scale = 2.4 }, name)
	local opp = B.cpu and B.cpu.name and ("VS " .. ((not B.pvp and B.d and D.diffs[B.d]) and (D.diffs[B.d].n .. " ") or "") .. B.cpu.name) or ""
	local vs = place(label(root, opp, { ZIndex = 88, TextColor3 = WHITE, TextStrokeTransparency = 0.2, TextTransparency = 1 }, 30), 0.2, 0.57, 0.6, 0.07)
	sfx("special")
	task.wait(0.3)
	top.TextTransparency = 0; name.TextTransparency = 0
	TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.wait(0.35)
	vs.TextTransparency = 0
	task.wait(1.0)
	name.Text = "バトル開始！"; top.TextTransparency = 1; vs.TextTransparency = 1
	sc.Scale = 1.6
	TweenService:Create(sc, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.wait(0.6)
	TweenService:Create(root, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("TextLabel") then TweenService:Create(d, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
		elseif d:IsA("Frame") then TweenService:Create(d, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play() end
	end
	task.wait(0.3)
	root:Destroy()
end
function DK.stageBase(pal)
	local bg = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 20 }, arena)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, pal[1]), ColorSequenceKeypoint.new(0.6, pal[1]:Lerp(pal[2], 0.5)), ColorSequenceKeypoint.new(1, pal[2]) }) }, bg)
	-- 地面のぼんやりした光
	local floor = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.44, 0.5), Size = UDim2.fromScale(0.9, 0.7), BackgroundColor3 = pal[3], BackgroundTransparency = 0.82, BorderSizePixel = 0, ZIndex = 20 }, arena)
	corner(floor, 0.5)
	make("UIGradient", { Transparency = nseq({ { 0, 1 }, { 0.5, 0.2 }, { 1, 1 } }) }, floor)
end
function DK.stageFx(key, pal)
	-- ただよう粒（火の粉・あわ・葉っぱの光・星など）
	local dir = pal[4]
	for k = 1, 22 do
		local sz = 0.004 + (k % 4) * 0.002
		local dot = make("Frame", { BackgroundColor3 = pal[3], BorderSizePixel = 0, Size = UDim2.new(sz, 0, sz * 1.7, 0), ZIndex = 20 }, arena)
		corner(dot, 1)
		local x0, sp, ph = (k * 0.137) % 1, 0.03 + (k % 5) * 0.012, k * 0.71
		fxReg[dot] = function(t)
			local u = (t * sp + ph) % 1
			local y = (dir < 0) and (1.05 - u * 1.1) or (dir > 0 and (-0.05 + u * 1.1) or 0.5)
			dot.Position = UDim2.fromScale(x0 + 0.02 * math.sin(t * 0.8 + ph), y)
			dot.BackgroundTransparency = 0.35 + 0.5 * math.abs(math.sin(t * 1.3 + ph))
		end
	end
end
renderBattle = function()
	if not B then return end
	clear(arena); monWidgets = {}; timerL = nil
	DK.stage()
	if B.pvp and B.phase ~= "over" then
		timerL = place(label(arena, "", { ZIndex = 22, TextXAlignment = Enum.TextXAlignment.Right }, 18), 0.7, 0.02, 0.29, 0.05)
		updTimer()
	end
	local me, cpu = B.me, B.cpu
	local myTurn = Battle.myTurn(B)
	-- 相手
	sideInfo(cpu, 0.01, 0.02, 0.19, 0.17, true)
	local bh = 0.13
	for i = 1, 3 do
		local x = 0.44 - cardW(bh) * 1.5 - 0.01 + (i - 1) * (cardW(bh) + 0.01)
		if cpu.bench[i] then monWidget(cpu.bench[i], "cpu", "bench", x, 0.005, bh) end
	end
	if cpu.active then monWidget(cpu.active, "cpu", "act", 0.44 - cardW(0.2) / 2, 0.145, 0.2) end
	-- 自分
	if me.active then monWidget(me.active, "me", "act", 0.44 - cardW(0.2) / 2, 0.37, 0.2)
	else
		local e = place(make("Frame", { BackgroundTransparency = 0.75, BackgroundColor3 = PANEL }, arena), 0.44 - cardW(0.2) / 2, 0.37, cardW(0.2), 0.2)
		corner(e, 0.07); stroke(e, GOLD, 1.5)
		place(label(e, "バトル場", { TextColor3 = MUTED }, 18), 0.05, 0.42, 0.9, 0.16)
	end
	local mb = 0.14
	for i = 1, 3 do
		local x = 0.44 - cardW(mb) * 1.5 - 0.01 + (i - 1) * (cardW(mb) + 0.01)
		if me.bench[i] then monWidget(me.bench[i], "me", "bench", x, 0.585, mb)
		else
			local e = place(make("Frame", { BackgroundTransparency = 0.8, BackgroundColor3 = PANEL }, arena), x, 0.585, cardW(mb), mb)
			corner(e, 0.07); stroke(e, LINE, 1)
		end
	end
	sideInfo(me, 0.01, 0.66, 0.19, 0.17, false)
	-- 場所カード
	if B.field and D.cards[B.field] then
		local fc = D.cards[B.field]
		local fb = place(button(arena, "🏞️ " .. fc.name, Color3.fromRGB(40, 110, 80), function() showDetail(B.field) end, 18), 0.205, 0.405, 0.17, 0.06)
		fb.ZIndex = 22; stroke(fb, GOLD, 2)
	end
	-- ログ
	local lg = panel(arena, 0.01, 0.21, 0.19, 0.43); lg.ZIndex = 21
	place(label(lg, ((B.phase == "play") and ("ターン" .. B.turn .. "  " .. (B.cur == "me" and "あなた" or "相手") .. "\n") or "") .. (B.log or ""), { ZIndex = 22, TextYAlignment = Enum.TextYAlignment.Top, TextXAlignment = Enum.TextXAlignment.Left }, 20), 0.06, 0.04, 0.88, 0.92)
	-- 降参
	local sur = place(button(arena, B.surr and "もう一度で降参" or "降参", GRAY, function()
		if acting or B.phase == "over" then return end
		if B.surr then battleAct:FireServer("surrender") else B.surr = true; renderBattle(); task.delay(3, function() if B then B.surr = false end end) end
	end, 16), 0.01, 0.86, 0.09, 0.07); sur.ZIndex = 22
	-- オートバトル（コンピューター戦だけ）
	if not B.pvp and B.phase ~= "over" then
		local ab = place(button(arena, DK.auto and "🤖 オート中" or "🤖 オート", DK.auto and GOLD or PANEL, function()
			DK.auto = not DK.auto; DK.autoSig = nil
			toast(DK.auto and "🤖 オートバトル ON：自動で戦うよ（もう一度押すと止まる）" or "🤖 オートバトル OFF")
			renderBattle(); DK.autoKick()
		end, 15), 0.105, 0.86, 0.095, 0.07); ab.ZIndex = 22
		stroke(ab, DK.auto and WHITE or GOLD, 2)
		-- 早送り：x1 → x2 → x3 → x1
		local sp = DK.speed or 1
		local fb = place(button(arena, "⏩ x" .. sp, (sp > 1) and GOLD or PANEL, function()
			DK.speed = (sp % 3) + 1
			battleAct:FireServer("speed", DK.speed)
			renderBattle()
		end, 16), 0.01, 0.935, 0.19, 0.055); fb.ZIndex = 22
		stroke(fb, (sp > 1) and WHITE or GOLD, 2)
	end
	-- 右側：操作
	local rx, rw = 0.63, 0.36
	if B.phase == "setup" then
		if B.pvp and B.readyMe then
			place(label(arena, "相手の準備を待っています…", { ZIndex = 22, TextColor3 = MUTED }, 24), rx, 0.42, rw, 0.12)
		else
			local rb = place(button(arena, "準備完了！", GOLD, function() send("ready") end, 30), rx, 0.42, rw, 0.12); rb.ZIndex = 22
			setEnabled(rb, me.active ~= nil)
			if B.pvp and B.readyOpp then place(label(arena, "相手は準備できました", { ZIndex = 22, TextColor3 = MUTED }, 18), rx, 0.55, rw, 0.06) end
		end
	elseif B.mode then
		if B.mode ~= "replace" then
			local cb = place(button(arena, "キャンセル", GRAY, function() B.mode = nil; B.pendingIdx = nil; B.log = ""; renderBattle() end, 22), rx + 0.08, 0.58, rw - 0.16, 0.09); cb.ZIndex = 22
		end
	elseif me.active then
		local atks = D.cards[me.active.id].atks
		for i, a in ipairs(atks) do
			local txt = costText(a.cost) .. "  " .. (Battle.isSpecial(me.active.id, i) and "✨" or "") .. a.n .. "  " .. ((a.d > 0) and tostring(a.d) or "") .. (a.fx and ("\n" .. string.format(C.FX[a.fx], a.v)) or "")
			local ab = place(button(arena, txt, PURPLE, function() send("attack", i) end, 20), rx, 0.2 + (i - 1) * 0.125, rw, 0.115)
			ab.ZIndex = 22
			setEnabled(ab, myTurn and Battle.canPay(me.active.en, a.cost))
		end
		place(label(arena, "⚪ ＝ どの属性のエネルギーでもOK　" .. ICON[D.cards[me.active.id].el] .. " ＝ " .. C.EL[D.cards[me.active.id].el].n .. "エネルギーだけ", { ZIndex = 22, TextColor3 = MUTED }, 15), rx, 0.555, rw, 0.035)
		local rt = Battle.rtCost(B, "me")
		local rb = place(button(arena, "🔄 交代 " .. ((rt > 0) and string.rep("⚪", rt) or "（0）"), PANEL, function()
			B.mode = "retreat"; B.log = "交代するベンチの幻獣を選んでね"; renderBattle()
		end, 18), rx, 0.46, rw * 0.48, 0.09); rb.ZIndex = 22
		stroke(rb)
		setEnabled(rb, myTurn and #me.bench > 0 and not me.retreated and #me.active.en >= rt)
		local eb = place(button(arena, "ターン終了", GOLD, function()
			-- まちがって押さないように「はい／いいえ」で確かめる
			local ov = openOverlay()
			local pnl = panel(ov, 0.3, 0.28, 0.4, 0.42); pnl.ZIndex = 51
			place(label(pnl, "ターンを終わりますか？", { TextColor3 = GOLD, ZIndex = 52 }, 34), 0.05, 0.08, 0.9, 0.2)
			local left = {}
			if me.energy then table.insert(left, "エネルギーをまだつけていないよ") end
			if me.active then
				for _, a in ipairs(D.cards[me.active.id].atks) do
					if Battle.canPay(me.active.en, a.cost) then table.insert(left, "技「" .. a.n .. "」が使えるよ"); break end
				end
			end
			place(label(pnl, (#left > 0) and ("⚠️ " .. table.concat(left, "\n⚠️ ")) or "相手の番になります", { TextColor3 = (#left > 0) and Color3.fromRGB(255, 190, 140) or MUTED, ZIndex = 52 }, 20), 0.05, 0.3, 0.9, 0.3)
			local yb = place(button(pnl, "はい、終わる", GOLD, function() closeOverlay(); send("end") end, 24), 0.05, 0.66, 0.44, 0.24); yb.ZIndex = 52
			local nb = place(button(pnl, "いいえ", GRAY, closeOverlay, 24), 0.51, 0.66, 0.44, 0.24); nb.ZIndex = 52
		end, 22), rx + rw * 0.52, 0.46, rw * 0.48, 0.09)
		eb.ZIndex = 22
		setEnabled(eb, myTurn)
	end
	-- エネルギー
	if myTurn and me.energy and B.mode ~= "replace" then
		local eh = 0.13
		local eb = place(make("TextButton", { Text = ICON[me.energy], TextScaled = true, Font = FONT, BackgroundColor3 = elColor(me.energy), ZIndex = 22 }, arena), 0.53, 0.42, eh / ASPECT, eh)
		corner(eb, 0.5); stroke(eb, (B.mode == "energy") and WHITE or GOLD, 3)
		place(label(arena, "エネルギー", { ZIndex = 22, TextColor3 = MUTED }, 14), 0.515, 0.555, 0.1, 0.04)
		eb.Activated:Connect(function()
			if acting then return end
			if B.mode == "energy" then B.mode = nil; B.log = "" else B.mode = "energy"; B.log = "エネルギーをつける幻獣を選んでね" end
			renderBattle()
		end)
	end
	-- 手札：選んでいるカードは大きく前に。指で横になぞるとカードが回って選べる
	local hh, hy = 0.235, 0.755
	local cw = cardW(hh)
	local n = #me.hand
	local x0, x1 = 0.205, 0.99
	local fits = n <= 1 or cw + (cw + 0.008) * (n - 1) <= x1 - x0
	local step = fits and (cw + 0.008) or cw * 0.62
	local total = cw + step * math.max(0, n - 1)
	local left = math.max(x0, math.min(x1 - total, 0.44 - total / 2))
	local CX = (x0 + x1) / 2
	local cards = {}
	-- 選んでいるカード（前と同じカードがあればそれ、なければ出せるカード）
	local focus
	for i, id in ipairs(me.hand) do if id == B.handFocusId then focus = i end end
	local function canUse(id)
		local c = D.cards[id]
		if c.field then return myTurn and not B.mode and Battle.fieldBlock(B, id) == nil end
		if c.item then return myTurn and not B.mode and Battle.itemBlock(B, "me", id) == nil end
		if c.from then return myTurn and not B.mode and #Battle.awakenTargets(B, "me", id) > 0 end
		return Battle.canPlay(B) and not B.readyMe
	end
	if not focus then for i, id in ipairs(me.hand) do if canUse(id) then focus = i; break end end end
	focus = focus or 1
	local focusTag
	local function layoutHand(anim)
		B.handFocusId = me.hand[focus]
		for i, h in ipairs(cards) do
			local f = (i == focus)
			local x
			if fits then x = left + (i - 1) * step
			else
				x = CX - cw / 2 + (i - focus) * step
				if i < focus then x = x - cw * 0.28 elseif i > focus then x = x + cw * 0.28 end
			end
			local sc = f and 1.14 or 1
			local w, hgt = cw * sc, hh * sc
			local y = f and (0.995 - hgt) or (hy + (h.can and -0.012 or 0.008))
			local pos = UDim2.fromScale(x - (w - cw) / 2, y)
			h.cf.Visible = x + cw > x0 - 0.01 and x < x1 + 0.01
			h.cf.ZIndex = f and 60 or (40 - math.abs(i - focus))
			local goal = { Position = pos, Size = UDim2.fromScale(w, hgt), Rotation = fits and 0 or (i - focus) * 2.5 }
			if anim then TweenService:Create(h.cf, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
			else h.cf.Position, h.cf.Size, h.cf.Rotation = goal.Position, goal.Size, goal.Rotation end
		end
		if focusTag then focusTag:Destroy(); focusTag = nil end
		local fh = cards[focus]
		if fh and fh.can and myTurn ~= nil then
			local c = D.cards[fh.id]
			local txt = (c.item or c.field) and "タップで説明" or (c.from and "タップで覚醒" or "タップで出す")
			focusTag = label(fh.cf, txt, { BackgroundColor3 = GOLD, TextColor3 = Color3.fromRGB(58, 35, 0), ZIndex = 5 }, 14)
			place(focusTag, 0.08, 0.62, 0.84, 0.13); corner(focusTag, 0.4)
		end
	end
	local function act(i)
		local id = me.hand[i]
		local c = D.cards[id]
		if c.field or c.item then
			-- どうぐ・場所：まず説明を出して「使いますか？」
			local why
			if B.phase == "setup" then why = (c.field and "場所カード" or "どうぐ") .. "はバトルが始まってから使えます"
			elseif not myTurn then why = "自分の番に使えます"
			elseif B.mode then why = "いまは使えません"
			else why = c.field and Battle.fieldBlock(B, id) or Battle.itemBlock(B, "me", id) end
			local ov = openOverlay()
			local pnl = panel(ov, 0.22, 0.16, 0.56, 0.62); pnl.ZIndex = 51
			local cf = place(cardFrame(pnl, id, { kira = (B.kiraMe or {})[id] and true or false }), 0.04, 0.06, cardW(0.88 * 0.62) / 0.56, 0.88)
			cf.ZIndex = 52
			place(label(pnl, c.name, { TextWrapped = false, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52 }, 30), 0.44, 0.05, 0.53, 0.12)
			place(label(pnl, (c.field and "🏞️ 場所カード" or "🎒 どうぐカード"), { TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52 }, 18), 0.44, 0.17, 0.53, 0.07)
			place(label(pnl, c.itemText or "", { TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 52 }, 22), 0.44, 0.26, 0.53, 0.3)
			if why then
				place(label(pnl, "⚠️ " .. why, { TextColor3 = Color3.fromRGB(255, 140, 140), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52 }, 18), 0.44, 0.58, 0.53, 0.1)
			else
				place(label(pnl, (c.field and "この場所を出しますか？" or "このどうぐを使いますか？"), { TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52 }, 22), 0.44, 0.58, 0.53, 0.1)
			end
			local ub = place(button(pnl, c.field and "出す！" or "使う！", GOLD, function()
				closeOverlay()
				if why then return end
				if c.field then sfx("flip"); send("field", i)
				elseif c.fx == "swap" then
					B.mode = "swapOpp"; B.pendingIdx = i; B.log = "交代の巻物：相手のベンチから、バトル場に出す幻獣を選んでね"; renderBattle()
				else sfx("flip"); send("item", i) end
			end, 24), 0.44, 0.74, 0.26, 0.16)
			ub.ZIndex = 52
			setEnabled(ub, why == nil)
			local nb = place(button(pnl, "やめる", GRAY, closeOverlay, 22), 0.72, 0.74, 0.25, 0.16)
			nb.ZIndex = 52
			return
		end
		if B.mode then return end
		-- 幻獣：出す前に、HP・技・必要なエネルギー・ダメージを見せて「出しますか？」
		local function ask(question, okText, why, onOk)
			showDetail(id, (B.kiraMe or {})[id] and true or false, true, function(pnl, shown)
				local tx0 = 0.05 + cardW(0.8 * 0.9) / 0.88
				local x = place(button(pnl, "やめる", GRAY, closeOverlay, 22), 0.81, 0.86, 0.16, 0.1); x.ZIndex = 52
				if shown ~= id then return end -- 覚醒前・後のカードを見ているときは「やめる」だけ
				place(label(pnl, why and ("⚠️ " .. why) or question, { ZIndex = 52, TextColor3 = why and Color3.fromRGB(255, 140, 140) or GOLD, TextXAlignment = Enum.TextXAlignment.Left }, 18), tx0, 0.85, math.max(0.1, 0.57 - tx0), 0.11)
				local b = place(button(pnl, okText, GOLD, function() closeOverlay(); if not why then onOk() end end, 24), 0.59, 0.86, 0.2, 0.1)
				b.ZIndex = 52
				setEnabled(b, why == nil)
			end)
		end
		if c.from then
			local why
			if B.phase == "setup" then why = "覚醒カードはバトルが始まってから使えます"
			elseif not myTurn then why = "自分の番に使えます"
			elseif B.turn <= 2 then why = "最初のターンは覚醒できません"
			elseif #Battle.awakenTargets(B, "me", id) == 0 then why = "覚醒できる" .. D.cards[c.from].name .. "が場にいません（出したばかりの幻獣は次の番から）" end
			ask(D.cards[c.from].name .. "を覚醒させますか？", "✨ 覚醒させる！", why, function()
				B.mode = "awaken"; B.pendingIdx = i; B.log = "覚醒させる" .. D.cards[c.from].name .. "を選んでね"; renderBattle()
			end)
			return
		end
		local why
		if not Battle.canPlay(B) then
			if not myTurn then why = "自分の番に出せます"
			elseif #me.bench >= 3 then why = "ベンチがいっぱいです"
			else why = "いまは出せません" end
		end
		local where = me.active and "ベンチ" or "バトル場"
		ask("この幻獣を" .. where .. "に出しますか？", "出す！", why, function() sfx("flip"); send("play", i) end)
	end
	for i, id in ipairs(me.hand) do
		local can = canUse(id)
		local cf, cst = cardFrame(arena, id, { button = true, battle = true, kira = (B.kiraMe or {})[id] and true or false })
		local h = { cf = cf, can = can, id = id }
		cards[i] = h
		if can then
			-- 出せるカード：金のふちが回って、ふわっと光る
			cst.Color = GOLD; cst.Thickness = 3.5
			local g = make("UIGradient", { Color = GOLDSEQ }, cst)
			local glow = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(255, 230, 140), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 7 }, cf)
			corner(glow, 0.07)
			make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.45, 1), NumberSequenceKeypoint.new(1, 0.35) }), Rotation = 90 }, glow)
			fxReg[g] = function(t)
				g.Rotation = (t * 120) % 360
				local v = (math.sin(t * 4) + 1) / 2
				cst.Thickness = 3.5 + v * 3
				glow.BackgroundTransparency = 0.55 + (1 - v) * 0.4
			end
		else
			corner(make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(0, 0, 0), BackgroundTransparency = 0.5, BorderSizePixel = 0, ZIndex = 2 }, cf), 0.07)
		end
		-- 横になぞると、選ぶカードが回る
		local startFocus
		local drag = dragOn(cf, {
			start = function() startFocus = focus end,
			move = function(dx)
				local px = math.max(20, step * arena.AbsoluteSize.X)
				local nf = math.max(1, math.min(n, startFocus - math.floor(dx / px + 0.5)))
				if nf ~= focus then
					focus = nf
					-- 音は 0.18 秒に1回まで（なぞるとカタカタ鳴りすぎないように）
					if os.clock() - (B.tickAt or 0) > 0.18 then B.tickAt = os.clock(); sfx("click") end
					layoutHand(true)
				end
			end,
		})
		cf.Activated:Connect(function()
			if drag.recent() then return end
			if acting or B.phase == "over" then return end
			if i ~= focus then focus = i; sfx("click"); layoutHand(true); return end -- 1回目：選ぶ
			act(i) -- 選んでいるカードをもう一度タップ：使う
		end)
	end
	layoutHand(false)
	-- はじめての人へのヒント
	if B.tutorial and B.phase ~= "over" then
		local hint
		if B.phase == "setup" then
			hint = me.active and "ベンチにも3体まで出せるよ。準備ができたら右の「準備完了！」を押そう" or "👆 金色に光っている手札の幻獣をタップして、バトル場に出そう"
		elseif B.mode == "replace" then hint = "ベンチから、次に戦う幻獣をタップしよう"
		elseif B.mode == "energy" then hint = "エネルギーをつける幻獣をタップしよう（金色の枠の幻獣）"
		elseif B.mode == "retreat" then hint = "交代するベンチの幻獣をタップしよう"
		elseif B.mode then hint = "金色の枠の幻獣をタップしよう"
		elseif myTurn then
			local canAtk = false
			for _, a in ipairs(D.cards[me.active.id].atks) do if Battle.canPay(me.active.en, a.cost) then canAtk = true end end
			if me.energy then hint = "まるいエネルギーをタップ → 幻獣をタップで、エネルギーをつけよう"
			elseif canAtk then hint = "技のボタンを押して攻撃！ 攻撃するとターンが終わるよ"
			else hint = "技にはエネルギーが足りないね。できることが終わったら「ターン終了」" end
		end
		if hint then
			local h = place(label(arena, "💡 " .. hint, { BackgroundColor3 = GOLD, BackgroundTransparency = 0.05, TextColor3 = Color3.fromRGB(58, 35, 0), ZIndex = 40 }, 22), 0.6, 0.2, 0.39, 0.12)
			corner(h, 0.2)
			make("UIPadding", { PaddingLeft = UDim.new(0.03, 0), PaddingRight = UDim.new(0.03, 0) }, h)
		end
	end
	showPops()
end

-- ---------- オートバトル：いまの盤面から、次にすることを1つ決める ----------
DK.autoPick = function() return Battle.autoPick(B) end -- 作戦は Battle.lua（交代・弱点・倒せる技・どうぐ・場所）
DK.autoKick = function()
	if not (DK.auto and B and not B.pvp and B.phase ~= "over") then return end
	local mine = B
	task.delay(0.7 / (DK.speed or 1), function()
		if B ~= mine or acting or not DK.auto or B.phase == "over" then return end
		local ok, a, x, y = pcall(DK.autoPick)
		if not ok or not a then return end
		-- 同じ盤面で同じことをくり返したら、ターン終了にする（止まらないための保険）
		local sig = (B.turn or 0) .. a .. tostring(x) .. tostring(y) .. #B.me.hand .. tostring(B.me.energy)
		if sig == DK.autoSig then
			if Battle.myTurn(B) and a ~= "end" then a, x, y = "end", nil, nil else return end
		end
		DK.autoSig = sig
		send(a, x, y)
	end)
end

-- サーバーから盤面が届いた
battleState.OnClientEvent:Connect(function(snap)
	if type(snap) ~= "table" then return end
	if not B then
		-- 対人戦が始まった
		if not snap.pvp or snap.reward then return end
		closeOverlay(); TV = nil; renderTradeWin(); reqBar.Visible = false
		B = {}
		DK.stageKey = nil -- 新しいバトルでステージを選びなおす
		topbar.Visible = false; nav.Visible = false; content.Visible = false; arena.Visible = true; setBgm("battle")
		sfx("flip")
	end
	local keep = { tutorial = B.tutorial, surr = B.surr }
	B = snap
	B.tutorial = keep.tutorial; B.surr = keep.surr
	B.recvAt = os.clock()
	if snap.ko and #snap.ko > 0 then
		B.koUids = {}
		for _, uid in ipairs(snap.ko) do B.koUids[uid] = true end
	end
	acting = false; actToken = nil
	renderBattle()
	DK.autoKick()
	if snap.cutin then local ok, e = pcall(playCutin, snap.cutin); if not ok then warn("[genju] cutin " .. tostring(e)) end end
	if snap.reward then
		local rw = snap.reward
		task.delay(0.8, function() finishBattle(rw) end)
	end
end)

startBattle = function()
	local key = myDeckKey()
	local res = call("battleStart", diff, key)
	if not res or not res.snap then return end
	acting = false
	B = res.snap
	B.tutorial = (P.stats and P.stats.battles or 0) <= 2 -- はじめの2回はヒントを出す
	DK.stageKey = nil -- 新しいバトルでステージを選びなおす
	topbar.Visible = false; nav.Visible = false; content.Visible = false; arena.Visible = true; setBgm("battle")
	if (DK.speed or 1) > 1 then battleAct:FireServer("speed", DK.speed) end
	renderBattle()
	DK.autoKick()
end

-- ---------- オープニング（紙芝居アニメ） ----------
-- 絵をゆっくりズーム・パンさせて、文字と光を重ねる。タップで次へ、「スキップ」で終わり
DK.OP = {
	{ k = "op1", t = "ここは、幻獣たちが くらす世界", dur = 4.5, z0 = 1.05, z1 = 1.15, x0 = 0.02, x1 = -0.02 },
	{ k = "op2", t = "月の光の下で、幻獣たちは しずかに ねむる…", dur = 4.8, z0 = 1.15, z1 = 1.05, x0 = -0.03, x1 = 0.02, spark = Color3.fromRGB(200, 180, 255) },
	{ k = "op3", t = "ある夜、空から ふしぎなカードが ふってきた", dur = 4.6, z0 = 1.02, z1 = 1.16, y0 = 0.03, y1 = -0.02, spark = Color3.fromRGB(255, 235, 170), se = "rare" },
	{ k = "op4", t = "カードにやどる 幻獣の力が めざめる！", dur = 4.2, z0 = 1.18, z1 = 1.06, bgm = "battle", se = "special" },
	{ k = "op5", t = "ぶつかりあう 必殺技！", dur = 3.6, z0 = 1.04, z1 = 1.14, boom = true },
	{ k = "op6", logo = true, dur = 7, z0 = 1.14, z1 = 1.03, y0 = 0.03, y1 = 0, bgm = "home", spark = Color3.fromRGB(255, 255, 255) },
}
function DK.opening(onDone)
	local imgs = Images.opening or {}
	local list = {}
	for _, sc in ipairs(DK.OP) do if imgs[sc.k] then table.insert(list, sc) end end
	if #list == 0 then if onDone then onDone() end return end
	local root = make("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(0, 0, 0), BorderSizePixel = 0, ZIndex = 96, ClipsDescendants = true }, gui)
	root.Name = "Opening"
	local st = { i = 0, skip = false, next = false, done = false }
	local function finish()
		if st.done then return end
		st.done = true
		TweenService:Create(root, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("ImageLabel") then TweenService:Create(d, TweenInfo.new(0.5), { ImageTransparency = 1 }):Play()
			elseif d:IsA("TextLabel") or d:IsA("TextButton") then TweenService:Create(d, TweenInfo.new(0.5), { TextTransparency = 1, BackgroundTransparency = 1 }):Play() end
		end
		task.delay(0.55, function() root:Destroy(); if onDone then onDone() end end)
	end
	local skipB = make("TextButton", { Text = "スキップ ▶", Font = FONT, TextScaled = true, TextColor3 = WHITE, BackgroundColor3 = Color3.fromRGB(0, 0, 0), BackgroundTransparency = 0.4,
		Position = UDim2.fromScale(0.84, 0.03), Size = UDim2.fromScale(0.14, 0.07), ZIndex = 99 }, root)
	corner(skipB, 0.4); maxText(skipB, 24)
	skipB.Activated:Connect(function() st.skip = true; finish() end)
	root.Activated:Connect(function() st.next = true end)
	local white = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 98 }, root)
	task.spawn(function()
		local prev
		for n, sc in ipairs(list) do
			if st.skip then return end
			st.next = false
			if sc.bgm then setBgm(sc.bgm) end
			-- 絵（ゆっくりズームしながら動く）
			local f = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 96 + 0 }, root)
			local im = make("ImageLabel", { BackgroundTransparency = 1, Image = imgs[sc.k], ScaleType = Enum.ScaleType.Crop, ImageTransparency = 1, ZIndex = 96,
				AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(1, 1), Position = UDim2.fromScale(0.5 + (sc.x0 or 0), 0.5 + (sc.y0 or 0)) }, f)
			local us = make("UIScale", { Scale = sc.z0 }, im)
			TweenService:Create(im, TweenInfo.new(0.7), { ImageTransparency = 0 }):Play()
			TweenService:Create(us, TweenInfo.new(sc.dur + 0.8, Enum.EasingStyle.Sine), { Scale = sc.z1 }):Play()
			TweenService:Create(im, TweenInfo.new(sc.dur + 0.8, Enum.EasingStyle.Sine), { Position = UDim2.fromScale(0.5 + (sc.x1 or 0), 0.5 + (sc.y1 or 0)) }):Play()
			if prev then local p0 = prev; task.delay(0.8, function() p0:Destroy() end) end
			prev = f
			if sc.spark then local sp = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 97 }, f); sparkles(sp, 16, sc.spark) end
			if sc.se then sfx(sc.se) end
			-- 下のほうを少し暗くして文字を読みやすく
			local sh = make("Frame", { Size = UDim2.fromScale(1, 0.32), Position = UDim2.fromScale(0, 0.68), BackgroundColor3 = Color3.fromRGB(0, 0, 0), BorderSizePixel = 0, ZIndex = 97 }, f)
			make("UIGradient", { Rotation = 90, Transparency = nseq({ { 0, 1 }, { 1, 0.35 } }) }, sh)
			if sc.t then
				local cap = make("TextLabel", { BackgroundTransparency = 1, Text = sc.t, Font = FONT, TextScaled = true, TextColor3 = WHITE, TextTransparency = 1, TextStrokeTransparency = 1,
					TextStrokeColor3 = Color3.fromRGB(40, 20, 80), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.86), Size = UDim2.fromScale(0.8, 0.08), ZIndex = 98 }, f)
				maxText(cap, 46)
				task.delay(0.5, function()
					if cap.Parent then
						TweenService:Create(cap, TweenInfo.new(0.7), { TextTransparency = 0, TextStrokeTransparency = 0.2, Position = UDim2.fromScale(0.5, 0.84) }):Play()
					end
				end)
			end
			if sc.boom then -- 必殺技：白く光って、画面がゆれる
				sfx("bighit")
				task.delay(0.25, function()
					white.BackgroundTransparency = 0
					TweenService:Create(white, TweenInfo.new(0.7), { BackgroundTransparency = 1 }):Play()
					for k = 1, 10 do
						if not im.Parent then break end
						f.Position = UDim2.fromScale((math.random() - 0.5) * 0.03 * (1 - k / 10), (math.random() - 0.5) * 0.03 * (1 - k / 10))
						task.wait(0.05)
					end
					if f.Parent then f.Position = UDim2.fromScale(0, 0) end
				end)
			end
			if sc.logo then -- 最後：ロゴがどーんと出る
				local lg = make("TextLabel", { BackgroundTransparency = 1, Text = "幻獣覚醒", Font = FONT, TextScaled = true, TextColor3 = GOLD, TextStrokeTransparency = 0, TextStrokeColor3 = Color3.fromRGB(70, 30, 0),
					AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromScale(0.6, 0.18), TextTransparency = 1, ZIndex = 98 }, f)
				make("UIGradient", { Color = GOLDSEQ, Rotation = 90 }, lg)
				local ls = make("UIScale", { Scale = 2.2 }, lg)
				local sub = make("TextLabel", { BackgroundTransparency = 1, Text = "GENJUU  KAKUSEI", Font = FONT, TextScaled = true, TextColor3 = WHITE, TextTransparency = 1, TextStrokeTransparency = 1,
					AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.31), Size = UDim2.fromScale(0.3, 0.045), ZIndex = 98 }, f)
				local go2 = make("TextLabel", { BackgroundTransparency = 1, Text = "▶ タップして 始めよう", Font = FONT, TextScaled = true, TextColor3 = WHITE, TextTransparency = 1, TextStrokeTransparency = 0.3,
					AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.87), Size = UDim2.fromScale(0.5, 0.065), ZIndex = 98 }, f)
				task.delay(0.6, function()
					if not lg.Parent then return end
					sfx("start")
					white.BackgroundTransparency = 0.2
					TweenService:Create(white, TweenInfo.new(0.8), { BackgroundTransparency = 1 }):Play()
					TweenService:Create(lg, TweenInfo.new(0.5), { TextTransparency = 0 }):Play()
					TweenService:Create(ls, TweenInfo.new(0.6, Enum.EasingStyle.Back), { Scale = 1 }):Play()
					TweenService:Create(sub, TweenInfo.new(1), { TextTransparency = 0, TextStrokeTransparency = 0.4 }):Play()
					task.wait(1.2)
					if go2.Parent then fxReg[go2] = function(t) go2.TextTransparency = 0.15 + 0.35 * (0.5 + 0.5 * math.sin(t * 3)) end end
				end)
			end
			-- 時間がたつか、タップで次へ（最後の絵はタップか時間で終わり）
			local t0 = os.clock()
			repeat task.wait(0.05) until st.skip or st.done or (st.next and os.clock() - t0 > 0.6) or os.clock() - t0 > sc.dur
			if st.skip or st.done then return end
			if n == #list then finish() end
		end
	end)
	return root
end
if _G.GENJU_TEST then _G.GENJU_TEST.opening = DK.opening; _G.GENJU_TEST.DK = DK end

-- ---------- はじまり ----------
-- タイトル画面（メインの絵とロゴ）
DK.titleUp = true
local titleF = make("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(6, 3, 18), BorderSizePixel = 0, ZIndex = 85 }, gui)
if Images.title then
	local ti = make("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = Images.title, ScaleType = Enum.ScaleType.Crop }, titleF)
	local sc = make("UIScale", { Scale = 1 }, ti)
	TweenService:Create(sc, TweenInfo.new(14, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.07 }):Play()
else
	place(label(titleF, "幻獣覚醒", { TextColor3 = GOLD }, 90), 0.2, 0.25, 0.6, 0.2)
end
local shade = make("Frame", { Size = UDim2.fromScale(1, 0.4), Position = UDim2.fromScale(0, 0.6), BackgroundColor3 = Color3.fromRGB(0, 0, 0), BorderSizePixel = 0 }, titleF)
make("UIGradient", { Rotation = 90, Transparency = nseq({ { 0, 1 }, { 1, 0.25 } }) }, shade)
local sparkF = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, titleF)
sparkles(sparkF, 14, Color3.fromRGB(255, 240, 200))
local tapL = make("TextLabel", { BackgroundTransparency = 1, Text = "読み込み中…", TextScaled = true, Font = FONT, TextColor3 = WHITE, TextStrokeTransparency = 0.3,
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.88), Size = UDim2.fromScale(0.6, 0.065) }, titleF)
make("UITextSizeConstraint", { MaxTextSize = 44 }, tapL)
fxReg[tapL] = function(t) tapL.TextTransparency = 0.15 + 0.35 * (0.5 + 0.5 * math.sin(t * 3)) end

local first = call("get")
if P and type(P.snd) == "table" then
	for k, v in pairs(P.snd) do if snd[k] ~= nil and type(v) == type(snd[k]) then snd[k] = v end end
	soundIcon()
end
DK.setLang((P and type(P.snd) == "table" and (P.snd.lang == "en" or P.snd.lang == "ja")) and P.snd.lang or DK.defaultLang())
snd.lang = DK.Lang.lang
go("home")
local titleReady = false
tapL.Text = "▶ タップしてスタート"
titleReady = true
function DK.titleStart()
	if not titleReady then return end
	titleReady = false
	DK.titleUp = false
	if DK.pendingGift then local g = DK.pendingGift; DK.pendingGift = nil; task.delay(3, function() DK.showEvGift(g) end) end
	if DK.wantOp or (P.stats and (P.stats.packs or 0) == 0 and Images.opening and next(Images.opening)) then
		-- はじめての人（と「オープニングを見る」を押した人）は、オープニングから
		DK.wantOp = false
		titleF:Destroy()
		DK.opening(function() setBgm("home") end)
		return
	end
	sfx("start"); flash(true)
	task.delay(2.2, function() setBgm("home") end) -- ジャーン！のあとに曲が始まる
	titleF:Destroy()
end
titleF.Activated:Connect(DK.titleStart)
if Images.opening and next(Images.opening) then
	local ob = make("TextButton", { Text = "🎬 オープニングを見る", Font = FONT, TextScaled = true, TextColor3 = WHITE, BackgroundColor3 = Color3.fromRGB(0, 0, 0), BackgroundTransparency = 0.45,
		Position = UDim2.fromScale(0.78, 0.03), Size = UDim2.fromScale(0.2, 0.065), ZIndex = 86 }, titleF)
	corner(ob, 0.4); maxText(ob, 22)
	ob.Activated:Connect(function() if titleReady then DK.wantOp = true; DK.titleStart() end end)
end
if first and P.stats and (P.stats.packs or 0) == 0 then
	local ov = openOverlay()
	place(label(ov, "ようこそ、幻獣テイマー！", { TextColor3 = GOLD, ZIndex = 51 }, 50), 0.15, 0.18, 0.7, 0.14)
	place(label(ov, "初めてのプレゼント：💰" .. C.START_COINS .. " と 無料パック" .. C.PACK_MAX .. "つ！\nパックを開けてカードを集め、バトルでコインをかせごう。", { ZIndex = 51 }, 26), 0.15, 0.36, 0.7, 0.2)
	local b = place(button(ov, "始める！", GOLD, function() closeOverlay(); DK.loginBonus() end, 30), 0.38, 0.64, 0.24, 0.12); b.ZIndex = 51
else
	DK.loginBonus()
end
task.spawn(function()
	while true do
		if current == "home" and homePage.Visible and content.Visible then tickTimer() end
		updTimer()
		task.wait(1)
	end
end)
