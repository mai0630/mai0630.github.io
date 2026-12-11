-- lua5.1 roblox/tests/en_test.lua  （roblox フォルダの親で実行）
-- 英語モードで ui_test と同じように遊び、画面に日本語が残っていないか調べる
_G.GENJU_EN = true
local src = io.open("roblox/tests/ui_test.lua"):read("*a")
-- テストは元の日本語の文字で確かめる（c.Text → JA(c)）
src = src:gsub("(%f[%w_][%a_][%w_]*)%.Text%f[^%w_]", "JA(%1)")
src = src:gsub('print%("UI OK"%)', "")
local f = assert(loadstring(src, "ui_test(en)"))
f()
local M = _G.GENJU_EN_M
local list = {}
for t in pairs(M.leftJa) do if not t:find("テスト技") then table.insert(list, t) end end -- テスト技 はテストで作った技
table.sort(list)
for _, t in ipairs(list) do print("JA: " .. t:gsub("\n", "\\n")) end
if #list > 0 then print("FAIL: " .. #list .. " texts still in Japanese"); os.exit(1) end
local gui = M.player:FindFirstChild("PlayerGui"):FindFirstChild("Genju")
local function shown(t) for _, c in ipairs(M.find(gui, function(c) return c.Text == t and M.visible(c) end)) do return true end return false end
local function closeAll() local b = M.button(gui, "閉じる") while b do M.click(b); b = M.button(gui, "閉じる") end end
closeAll()
game:GetService("Players").PlayerAdded:Fire(M.player) -- ui_test の最後で一度ぬけたので、もう一度入る
assert(shown("🏠 Home"), "english tab")
-- 音の設定から日本語にもどす → 画面がすぐ日本語に。サーバーにも保存
M.click(M.find(gui, function(c) return c.ClassName == "TextButton" and c.Text == "🔊" end)[1])
assert(shown("🔊 Settings") and shown("English") and shown("日本語"), "lang buttons")
M.click(M.button(gui, "日本語"))
assert(shown("🔊 音の設定") and shown("🏠 ホーム") and not shown("🏠 Home"), "back to japanese")
assert(_G.GENJU_TEST.profiles[M.player].snd.lang == "ja", "lang saved ja")
M.click(M.button(gui, "English"))
assert(shown("🏠 Home") and shown("🔊 Settings"), "english again")
assert(_G.GENJU_TEST.profiles[M.player].snd.lang == "en", "lang saved en")
closeAll()
assert(#M.errors == 0, "errors: " .. table.concat(M.errors, " / "))
print("lang switch ok")
print("EN OK")
