# 幻獣覚醒 Roblox版

Web版（`genju/`）のカード・ルールをそのまま使った Roblox 版です。

## 入っているもの
- ホーム：無料パック（12時間ごとに1つ、最大2つ）、コインでパック購入（通常100・プレミアム300）
- 図鑑：全74種。持っていないカードはシルエット
- バトル：CPU（初級・中級・上級）と対戦。覚醒カード・どうぐカードも使える。勝つとコイン
- ショップ：天井（10パックでSR以上・50パックでSSR確定）、キラキラパック、ダブりのコイン化、カード交換所
- クエスト：デイリーとチャレンジ。ほうびはコインとプレミアムパック券
- デッキ作り：持っているカードで20枚のデッキを組んで保存
- トレード：同じサーバーの人とカード交換（ダブりのみ・1回5枚・1日5回・両方OKで3秒後に成立・損かもの注意・受け付け設定・記録）
- 対人戦：同じサーバーの人と対戦（持ち時間60秒・コインは1日3回まで）
- プレゼント：Roblox のフレンドに、3枚以上持っているカード（3枚目から）を1日1枚（オフラインでも次に遊んだときに届く）
- 図鑑の見せ合い：「みんな」で同じサーバーの人の図鑑を見られる（自分が持っていないカードだけも見られる）
- ランキング：バトルの勝利数・図鑑の種類の上位10人（OrderedDataStore）
- ゲームパス（Robux）：キラキラパス（カードが金色に光る枠）・応援パス（名前に💖）。見た目だけで強さは変わらない。Config.lua の C.PASSES に番号を入れると買えるようになる
- はじめの2回のバトルはヒントを表示。効果音（🔊でオンオフ）
- セーブ：Roblox の DataStore（サーバー側）に保存
- バトルはサーバーで計算。画面は「何をしたか」を送り、盤面を受け取って表示するだけ（ずる対策・対人戦の準備）

## フォルダ
| 場所 | 中身 |
|---|---|
| `src/shared/` | カードデータ・設定・バトルのルール（サーバーと画面で共通） |
| `src/server/Main.server.lua` | セーブ・パック・コイン・バトルの計算（画面からは操作だけが届く） |
| `src/client/UI.client.lua` | 画面 |
| `tools/build_place.py` | `src` から `build/genju.rbxlx` を作る |
| `tools/roblox_cloud.py` | Open Cloud で画像・効果音のアップロード、公開 |
| `tools/make_sfx.py` | 効果音（WAV）を作る |
| `tests/` | Lua 5.1 で動かすテスト（Roblox の API をまねして画面も動かす） |

## テスト
```
lua5.1 roblox/tests/battle_test.lua 600
lua5.1 roblox/tests/ui_test.lua
lua5.1 roblox/tests/trade_test.lua
lua5.1 roblox/tests/pvp_gift_test.lua
```

## 公開の準備（アカウントの持ち主が1回だけ）
1. Roblox Studio で空のゲームを1つ作って公開する
2. Creator Hub でそのゲームの「ユニバースID」と「プレイスID」を確認する
3. Creator Hub → Open Cloud → API キーを作る。権限は次の2つ
   - **Assets API**：読み取り・書き込み（画像のアップロード）
   - **Universe Places / Place Publishing**：書き込み（公開）。対象のゲームを選ぶ
4. ゲームの設定で「Studio からの API サービスへのアクセス」をオンにする（DataStore のテスト用）
5. 誰でも遊べるようにするには、公開設定と年齢区分のアンケートに答える

## 公開
```
python3 roblox/tools/roblox_cloud.py upload  --user <ユーザーID>
python3 roblox/tools/roblox_cloud.py publish --universe <ユニバースID> --place <プレイスID>
```
