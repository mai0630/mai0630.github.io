-- Roblox の API を最低限まねして、UI とサーバーのスクリプトを Lua 5.1 で動かすためのもの（テスト専用）
local M = { errors = {}, delayed = {}, created = 0 }

-- 値の型
local UDim2mt = {}
UDim2mt.__index = UDim2mt
UDim2mt.__add = function(a, b) return setmetatable({ xs = a.xs + b.xs, xo = a.xo + b.xo, ys = a.ys + b.ys, yo = a.yo + b.yo }, UDim2mt) end
UDim2 = {
	new = function(xs, xo, ys, yo) return setmetatable({ xs = xs or 0, xo = xo or 0, ys = ys or 0, yo = yo or 0 }, UDim2mt) end,
	fromScale = function(x, y) assert(type(x) == "number" and type(y) == "number", "fromScale needs numbers"); return setmetatable({ xs = x, xo = 0, ys = y, yo = 0 }, UDim2mt) end,
	fromOffset = function(x, y) return setmetatable({ xs = 0, xo = x, ys = 0, yo = y }, UDim2mt) end,
}
UDim = { new = function(s, o) return { s = s, o = o } end }
Vector2 = { new = function(x, y) return { X = x, Y = y } end }
Vector3 = { new = function(x, y, z) return { X = x or 0, Y = y or 0, Z = z or 0 } end }
Vector3.zero = Vector3.new(0, 0, 0)
local CFmt = {}
CFmt.__mul = function(a, b) return setmetatable({ rx = (a.rx or 0) + (b.rx or 0), ry = (a.ry or 0) + (b.ry or 0) }, CFmt) end
CFrame = { new = function() return setmetatable({}, CFmt) end, Angles = function(x, y) return setmetatable({ rx = x, ry = y }, CFmt) end }
local C3mt = {}
C3mt.__index = { Lerp = function(a, b, t) return setmetatable({ r = a.r + (b.r - a.r) * t, g = a.g, b = a.b }, C3mt) end }
Color3 = { fromRGB = function(r, g, b) assert(r and g and b, "fromRGB"); return setmetatable({ r = r, g = g, b = b }, C3mt) end,
	fromHSV = function(h, s, v) assert(h >= 0 and h <= 1 and s >= 0 and s <= 1 and v >= 0 and v <= 1, "fromHSV"); return setmetatable({ r = v, g = v, b = v }, C3mt) end }
-- 本物と同じように、キーポイントは 0 から 1 まで順番に並んでいないとエラー
local function checkKeys(kp, what)
	assert(#kp >= 2 and #kp <= 20, what .. " keypoint count")
	assert(kp[1].t == 0 and kp[#kp].t == 1, what .. " must start at 0 and end at 1")
	for i = 2, #kp do assert(kp[i].t >= kp[i - 1].t, what .. " keypoints out of order") end
end
ColorSequence = { new = function(a, b)
	if type(a) == "table" and a[1] and a[1].t then checkKeys(a, "ColorSequence") end
	return { a, b } end }
ColorSequenceKeypoint = { new = function(t, c) assert(type(t) == "number" and c, "ColorSequenceKeypoint"); return { t = t, c = c } end }
NumberSequence = { new = function(a) if type(a) == "table" then checkKeys(a, "NumberSequence") end return { a } end }
NumberSequenceKeypoint = { new = function(t, v) assert(type(t) == "number" and v >= 0 and v <= 1, "NumberSequenceKeypoint value"); return { t = t, v = v } end }
TweenInfo = { new = function() return {} end }
local function enumTable(path)
	return setmetatable({}, { __index = function(t, k) local v = enumTable(path .. "." .. k); rawset(t, k, v); return v end, __tostring = function() return path end })
end
Enum = enumTable("Enum")

-- 信号
local function Signal()
	local s = { fns = {} }
	function s:Connect(f) table.insert(self.fns, f); return { Disconnect = function() end } end
	function s:Fire(...) for _, f in ipairs(self.fns) do f(...) end end
	return s
end

-- Instance
local Inst = {}
local methods = {}
function methods:Destroy() self.Parent = nil; self._destroyed = true end
function methods:GetChildren() local o = {} for _, c in ipairs(self._children) do table.insert(o, c) end return o end
function methods:GetDescendants() local o = {} local function r(n) for _, c in ipairs(n._children) do table.insert(o, c); r(c) end end r(self) return o end
function methods:IsA(cls)
	if cls == "UIBase" then return self.ClassName:sub(1, 2) == "UI" end
	return self.ClassName == cls
end
function methods:FindFirstChildOfClass(cls) for _, c in ipairs(self._children) do if c.ClassName == cls then return c end end end
function methods:FindFirstChild(n) for _, c in ipairs(self._children) do if c.Name == n then return c end end end
function methods:WaitForChild(n) local c = self:FindFirstChild(n); assert(c, "WaitForChild: missing " .. n); return c end
function methods:SetAttribute(k, v) self._attr[k] = v end
function methods:GetAttribute(k) return self._attr[k] end
function methods:GetPropertyChangedSignal(prop)
	self._sig = self._sig or {}
	if not self._sig[prop] then self._sig[prop] = Signal() end
	return self._sig[prop]
end
function methods:Play() if self.ClassName == "Sound" then table.insert(M.played, self.SoundId); self.IsPlaying = true end end
function methods:Stop() self.IsPlaying = false end
function methods:PreloadAsync() end
function methods:InvokeServer(...) return self.OnServerInvoke(M.player, ...) end
function methods:FireServer(...) self.OnServerEvent:Fire(M.player, ...) end
function methods:FireClient(pl, ...) if pl == M.player then self.OnClientEvent:Fire(...) end end -- 画面はテスト用プレイヤー1人分だけ
M.friends = {}
function methods:IsFriendsWith(uid) return M.friends[uid] == true end
local function newInst(cls)
	M.created = M.created + 1
	local o = { _p = { ClassName = cls, Name = cls }, _children = {}, _attr = {}, Activated = Signal(), InputBegan = Signal() }
	o._p.AbsoluteSize = Vector2.new(800, 450)
	o._p.AbsolutePosition = Vector2.new(0, 0)
	return setmetatable(o, Inst)
end
Inst.__index = function(o, k)
	if methods[k] then return methods[k] end
	if (k == "OnServerEvent" or k == "OnClientEvent" or k == "DescendantAdded") and o._p[k] == nil then o._p[k] = Signal() end
	local v = o._p[k]
	if v == nil and k == "Position" then return UDim2.new() end
	return v
end
Inst.__newindex = function(o, k, v)
	if k == "Parent" then
		local old = o._p.Parent
		if old then for i, c in ipairs(old._children) do if c == o then table.remove(old._children, i); break end end end
		if v then table.insert(v._children, o) end
		o._p[k] = v
		-- 本物と同じく、先祖の DescendantAdded に知らせる（自分と、その子どもたち）
		local a = v
		while a do
			local sig = rawget(a, "_p").DescendantAdded
			if sig then sig:Fire(o); for _, d in ipairs(o:GetDescendants()) do sig:Fire(d) end end
			a = a._p.Parent
		end
		return
	end
	local old = o._p[k]
	o._p[k] = v
	if old ~= v and o._sig and o._sig[k] then o._sig[k]:Fire() end
end
Instance = { new = function(cls) return newInst(cls) end }

-- サービス
local services = {}
local function svc(name) local s = services[name]; if not s then s = newInst(name); s.Name = name; services[name] = s end return s end
game = { GetService = function(_, n) return svc(n) end, BindToClose = function() end }
local UIS = svc("UserInputService")
UIS.InputChanged = Signal(); UIS.InputEnded = Signal()
svc("GuiService").GetGuiInset = function() return Vector2.new(0, 36), Vector2.new(0, 0) end
-- 指でなぞる（btn を押して dx, dy 動かして離す）
function M.swipe(btn, dx, dy, steps)
	local T = Enum.UserInputType.Touch
	btn.InputBegan:Fire({ UserInputType = T, Position = { X = 100, Y = 100 } })
	steps = steps or 4
	for k = 1, steps do UIS.InputChanged:Fire({ UserInputType = T, Position = { X = 100 + dx * k / steps, Y = 100 + (dy or 0) * k / steps } }) end
	UIS.InputEnded:Fire({ UserInputType = T, Position = { X = 100 + dx, Y = 100 + (dy or 0) } })
end
local Players = svc("Players")
Players.PlayerAdded = Signal()
Players.PlayerRemoving = Signal()
M.player = newInst("Player"); M.player.Name = "Tester"; M.player.UserId = 1
local pg = newInst("PlayerGui"); pg.Name = "PlayerGui"; pg.Parent = M.player
Players.LocalPlayer = M.player
M.players = {}
M.friendList = {} -- [uid] = { { Id, Username, DisplayName, IsOnline } }
function Players:GetFriendsAsync(uid)
	local list = M.friendList[uid] or {}
	return { IsFinished = true, GetCurrentPage = function() return list end, AdvanceToNextPageAsync = function() end }
end
function Players:GetPlayers() local o = {} for _, p in ipairs(M.players) do table.insert(o, p) end return o end
function M.newPlayer(name, uid) local p = newInst("Player"); p.Name = name; p.DisplayName = name; p.UserId = uid; return p end
svc("TweenService").Create = function() return { Play = function() end } end
svc("StarterGui").SetCoreGuiEnabled = function() end
svc("RunService").Heartbeat = Signal()
local MS = svc("MarketplaceService")
MS.PromptGamePassPurchaseFinished = Signal()
M.ownedPasses = {} -- [uid] = { [passId] = true }
M.prompts = {}
function MS:UserOwnsGamePassAsync(uid, id) return (M.ownedPasses[uid] or {})[id] == true end
function MS:GetProductInfo(id) return { PriceInRobux = 99 } end
function MS:PromptGamePassPurchase(pl, id) table.insert(M.prompts, id) end
M.played = {}
svc("SoundService").PlayLocalSound = function(_, snd) table.insert(M.played, snd.SoundId) end
local store = { data = {} }
function store:GetAsync(k) return self.data[k] end
function store:SetAsync(k, v) self.data[k] = v end
function store:UpdateAsync(k, f) local v = f(self.data[k]); if v ~= nil then self.data[k] = v end end
svc("DataStoreService").GetDataStore = function() return store end
M.ordered = {}
svc("DataStoreService").GetOrderedDataStore = function(_, name)
	if not M.ordered[name] then
		local o = { data = {} }
		function o:SetAsync(k, v) self.data[k] = v end
		function o:GetSortedAsync(asc, n)
			local arr = {}
			for k, v in pairs(self.data) do table.insert(arr, { key = k, value = v }) end
			table.sort(arr, function(x, y) if asc then return x.value < y.value end return x.value > y.value end)
			local page = {}
			for i = 1, math.min(n, #arr) do page[i] = arr[i] end
			return { GetCurrentPage = function() return page end }
		end
		M.ordered[name] = o
	end
	return M.ordered[name]
end
function Players:GetNameFromUserIdAsync(uid) return "user" .. uid end
M.store = store

-- モジュール
local RS = svc("ReplicatedStorage")
local shared = newInst("Folder"); shared.Name = "Shared"; shared.Parent = RS
local root = "roblox/src/"
for _, n in ipairs({ "CardData", "Config", "Battle", "Images", "Lore", "CardEn", "LangEn", "Lang" }) do
	local ms = newInst("ModuleScript"); ms.Name = n; ms._file = root .. "shared/" .. n .. ".lua"; ms.Parent = shared
end
local cache = {}
function require(ms)
	if not cache[ms] then cache[ms] = dofile(ms._file) end
	return cache[ms]
end

-- 関数
math.clamp = function(x, a, b) return math.max(a, math.min(b, x)) end
table.clone = function(t) local o = {} for k, v in pairs(t) do o[k] = v end return o end
table.find = function(t, v) for i, x in ipairs(t) do if x == v then return i end end end
local rmt = {}
rmt.__index = { NextInteger = function(_, a, b) return math.random(a, b) end, NextNumber = function() return math.random() end }
Random = { new = function() return setmetatable({}, rmt) end }
warn = function(...) local t = {} for _, x in ipairs({ ... }) do table.insert(t, tostring(x)) end table.insert(M.errors, table.concat(t, " ")) end
local clock = 0
os.clock = function() clock = clock + 1; return clock end
M.advance = function(sec) clock = clock + sec end
task = {
	wait = function(s) if coroutine.running() then coroutine.yield() end clock = clock + (s or 0) end,
	spawn = function(f, ...) local co = coroutine.create(f); local ok, e = coroutine.resume(co, ...); if not ok then table.insert(M.errors, e) end end,
	delay = function(_, f, ...) table.insert(M.delayed, { f, { ... } }) end,
}
function M.runDelayed()
	local list = M.delayed; M.delayed = {}
	for _, d in ipairs(list) do local ok, e = pcall(d[1], unpack(d[2])); if not ok then table.insert(M.errors, e) end end
end

-- 画面の木から探す
function M.find(node, pred, out)
	out = out or {}
	for _, c in ipairs(node._children) do
		if pred(c) then table.insert(out, c) end
		M.find(c, pred, out)
	end
	return out
end
function M.texts(node) local t = {} for _, l in ipairs(M.find(node, function(c) return c.Text and c.Text ~= "" and M.visible(c) end)) do table.insert(t, l.Text) end return t end
function M.click(b) assert(b and not b._destroyed, "click on missing button"); b.Activated:Fire() end
function M.visible(c)
	while c do
		if c.Visible == false then return false end
		c = c.Parent
	end
	return true
end
function M.button(node, pattern)
	local list = M.find(node, function(c) return c.ClassName == "TextButton" and c.Text and c.Text:find(pattern, 1, true) and not c:GetAttribute("off") and M.visible(c) end)
	return list[1]
end

function JA(c) return c:GetAttribute("jaTx") or c.Text end -- 元の日本語の文字
-- 英語モードのテスト（en_test.lua）：画面は英語。テストは元の日本語で探し、残った日本語を集める
if _G.GENJU_EN then
	M.player.LocaleId = "en-us"
	M.leftJa = {}; _G.GENJU_EN_M = M
	local JP = "[\227-\233]"
	function M.scanJa()
		for _, c in ipairs(M.find(M.player, function(c) return type(c.Text) == "string" and c.Text ~= "日本語" and c.Text:gsub("・", ""):gsub("　", ""):find(JP) and M.visible(c) end)) do
			M.leftJa[c.Text] = true
		end
	end
	M.texts = function(node)
		M.scanJa()
		local t = {} for _, l in ipairs(M.find(node, function(c) return c.Text and c.Text ~= "" and M.visible(c) end)) do table.insert(t, JA(l)) end return t
	end
	M.button = function(node, pattern)
		local list = M.find(node, function(c) return c.ClassName == "TextButton" and c.Text and JA(c):find(pattern, 1, true) and not c:GetAttribute("off") and M.visible(c) end)
		return list[1]
	end
	local click = M.click
	M.click = function(b) M.scanJa(); click(b) end
end
return M
