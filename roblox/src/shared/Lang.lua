-- ことば（日本語 ⇔ 英語）
-- 画面に出る文字を、出るときにまとめて英語にする。
-- 1) まるごと一致 → 2) 書式（%d など）の型 → 3) 知っている言葉をつぎつぎ置きかえ
local L = { lang = "ja" }
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local function req(name) return require(Shared:WaitForChild(name)) end
local EN = req("LangEn")
local CardEn = req("CardEn")
local D = req("CardData")
local Lore = req("Lore")

local JP = "[\227-\233\239]" -- ひらがな・カタカナ・漢字（UTF-8の先頭バイト）
local exact, pats, frags = {}, {}, {}

local function addPair(ja, en)
	if type(ja) ~= "string" or type(en) ~= "string" or ja == "" then return end
	if ja:find("%%[%d%.]*[dsf]") then
		-- 書式つき：%d → 数、%s → 文字 として型にする
		local kinds = {}
		local p = ja:gsub("%%%%", "\2")
		p = p:gsub("%%[%d%.]*([dsf])", function(k) table.insert(kinds, k); return "\1" .. k end)
		p = p:gsub("([%^%$%(%)%.%[%]%*%+%-%?%%])", "%%%1")
		p = p:gsub("\1([dsf])", function(k) return (k == "s") and "(.-)" or "([%d%.%-]+)" end)
		p = p:gsub("\2", "%%%%")
		table.insert(pats, { p = p, en = en, kinds = kinds, num = not ja:find("%%s") })
	else
		exact[ja] = en
		-- 1文字だけの言葉（「無」「勝」など）は、ほかの言葉をこわすので、まるごと一致のときだけ
		if not ja:match("^[\227-\233][\128-\191][\128-\191]$") then table.insert(frags, ja) end
	end
end
for ja, en in pairs(EN.words) do addPair(ja, en) end
-- カード：名前・技・説明・効果・ひみつ
for _, c in ipairs(D.list) do
	local e = CardEn[c.id]
	if e then
		addPair(c.name, e.n)
		for i, a in ipairs(c.atks or {}) do if e.a and e.a[i] then addPair(a.n, e.a[i]) end end
		if c.fl and e.fl then addPair(c.fl, e.fl) end
		if c.itemText and e.it then addPair(c.itemText, e.it) end
		if Lore[c.id] and e.lore then addPair(Lore[c.id], e.lore) end
	end
end
table.sort(frags, function(a, b) return #a > #b end) -- 長い言葉から先に置きかえる
-- 文の型（語順がちがうもの）：{ 日本語の型, 英語（%1 %2 …） }
for _, r in ipairs(EN.rules) do table.insert(pats, { p = r[1], en = r[2], rule = true }) end

local memo = {}
local PUNCT = { ["　"] = " ", ["（"] = " (", ["）"] = ")", ["「"] = "\"", ["」"] = "\"", ["！"] = "!", ["？"] = "?",
	["、"] = ", ", ["："] = ": ", ["。"] = ". ", ["…"] = "…", ["〜"] = "–", ["＝"] = "=" }
local tr
local function fill(pt, caps)
	if pt.rule then
		return (pt.en:gsub("%%(%d)", function(n) return tr(caps[tonumber(n)] or "") end))
	end
	local args = {}
	for i, k in ipairs(pt.kinds) do
		local v = caps[i]
		if k == "s" then args[i] = tr(v) else args[i] = tonumber(v) or 0 end
	end
	local ok, out = pcall(string.format, pt.en, unpack(args))
	return ok and out or pt.en
end
-- まるごと一致か、文の形が一致したときだけ訳す
local function direct(s)
	local out = exact[s]
	if out then return out end
	for _, pt in ipairs(pats) do
		local caps = { s:match("^" .. pt.p .. "$") }
		if caps[1] ~= nil then return fill(pt, caps) end
	end
end
-- 文字の区切り（UTF-8の1文字目）か
local function isStart(s, i) local c = s:byte(i); return c and (c < 128 or c >= 192) end
-- 前後に絵文字・数・記号がついているとき：ついていない部分で探す
local function affix(s)
	local a = s:find(JP)
	local b = #s
	while b > 0 and not s:sub(1, b):find(JP .. "[\128-\191]*$") do b = b - 1 end
	local starts, ends = {}, {}
	for i = 1, a do if isStart(s, i) then table.insert(starts, i) end end
	for j = #s, b, -1 do if j == #s or isStart(s, j + 1) then table.insert(ends, j) end end
	for _, i in ipairs(starts) do
		for _, j in ipairs(ends) do
			if i > 1 or j < #s then
				local hit = direct(s:sub(i, j))
				if hit then return s:sub(1, i - 1) .. hit .. s:sub(j + 1) end
			end
		end
	end
	return nil, s:sub(1, a - 1), s:sub(a, b), s:sub(b + 1)
end
tr = function(s)
	if type(s) ~= "string" or s == "" or not s:find(JP) then return s end
	local m = memo[s]
	if m then return m end
	local out = direct(s)
	if not out and s:find("\n") then
		-- 何行かあるときは、1行ずつ
		local parts = {}
		for line in (s .. "\n"):gmatch("(.-)\n") do table.insert(parts, tr(line)) end
		out = table.concat(parts, "\n")
	end
	local pre, core, post
	if not out then out, pre, core, post = affix(s) end
	if not out and s:find("　") then
		-- 全角スペースで区切られているときは、1つずつ
		local parts = {}
		for part in (s .. "　"):gmatch("(.-)　") do table.insert(parts, tr(part)) end
		out = table.concat(parts, "  ")
	end
	if not out and (pre ~= "" or post ~= "") then out = pre .. tr(core) .. post end
	if not out then
		out = s
		-- 数だけの書式の型を、文の中から探す
		for _, pt in ipairs(pats) do
			if pt.num and out:find(JP) then
				out = out:gsub(pt.p, function(...) return fill(pt, { ... }) end)
			end
		end
		for _, ja in ipairs(frags) do
			if not out:find(JP) then break end
			if out:find(ja, 1, true) then
				local en = exact[ja]
				local i = 1
				while true do
					local a, b = out:find(ja, i, true)
					if not a then break end
					out = out:sub(1, a - 1) .. en .. out:sub(b + 1)
					i = a + #en
				end
			end
		end
		for ja, en in pairs(PUNCT) do out = out:gsub(ja, en) end
	end
	memo[s] = out
	return out
end

function L.t(s) if L.lang == "en" then return tr(s) end return s end
function L.has(s) return type(s) == "string" and s:find(JP) ~= nil end
function L.set(lang) L.lang = (lang == "en") and "en" or "ja" end
return L
