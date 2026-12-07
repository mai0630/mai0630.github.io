# 続きから始めるためのメモ（新しいチャット用）

新しいチャットを始めたら、最初にこう伝えてください：

> `roblox/HANDOFF.md` を読んで、幻獣覚醒（Roblox）の続きをやって。返事はやさしい日本語で。

---

## 1. 保存場所
- GitHub：`mai0630/mai0630.github.io` の **`roblox/` フォルダ**
- **main ブランチ**にまとめてあります（新しいチャットでは、そのまま main から始めればOK）
- **このリポジトリは公開（public）です。** API キーやメールアドレスは、ここに書かないこと
  - API キーは、クラウド環境の「ネットワークの秘密」に入っています（`x-api-key` をプロキシが付ける）

| 場所 | 中身 |
|---|---|
| `src/shared/CardData.lua` | カードのデータ（名前・HP・技・レア度・パック）、パックの一覧、CPUのデッキ |
| `src/shared/Lore.lua` | カードの「ひみつ」（裏話） |
| `src/shared/Config.lua` | 確率・ねだん・クエスト・交換所・プレゼント・テスト用の設定 |
| `src/shared/Battle.lua` | バトルのルールとCPU・オートの作戦 |
| `src/shared/Images.lua` | 画像のID（`tools/roblox_cloud.py upload` が自動で書く。手で直さない） |
| `src/server/Main.server.lua` | サーバー（セーブ・パック・コイン・バトル・トレード） |
| `src/client/UI.client.lua` | 画面ぜんぶ |
| `tests/` | テスト（Roblox をまねして画面も動かす） |
| `tools/` | 画像づくり・アップロード・公開・勝率しらべ |
| `design/` | パックの企画と、ChatGPT に貼る絵のプロンプト |
| `images.json` | アップロード済みの画像のID一覧 |

## 2. いつもの作業の流れ
```
# テスト（リポジトリのいちばん上で）
for t in roblox/tests/*_test.lua; do lua5.1 $t; done
# 作る → 公開
python3 roblox/tools/build_place.py
python3 roblox/tools/roblox_cloud.py publish --universe 10781739115 --place 71270858430278
```
- 画像を足したとき：`python3 roblox/tools/roblox_cloud.py upload --user 5812025607`（新しい画像だけ送る。60枚で7分くらい）
- 勝率のめやす：`lua5.1 roblox/tools/winrate_sim.lua 60`（目標：初級80%・中級50%・上級30%・伝説級10%くらい）
- 公開しても、**開いたままの古いサーバーは古いまま**。入り直すと新しくなる
- サーバーの再起動（全員がゲームから出される）は、持ち主のOKがあるときだけ

## 3. 新しいモンスターを足すとき
1. **企画**：`design/pack_yuki.md` のような表を作る（ID・名前・レア度・HP・交代・技2つ・ひみつ）。強さは同じレア度のカードにそろえる
2. **絵のプロンプト**：`design/prompt_template.md` のひな形で、1体ずつ ChatGPT に貼る文を作る
3. **絵を受け取ったら**：`assets/cards/<ID>.jpg` に入れる（縦長 2:3）
4. **データ**：`CardData.lua` の `D.list` に1行足す（`pk` にパックID）。`Lore.lua` にひみつを足す
5. **カードの表の絵**：`python3 roblox/tools/make_round.py` と `python3 roblox/tools/make_face.py <ID>`
   - 作った絵（cards_round・cards_face）は大きいので git には入れない。いつでも作り直せる
   - 横長だった絵18枚は、縦長に描き直した版が `genju/img/cards/` に入っている
6. **アップロード → テスト → 公開**（上の2.）
- 新しいパックを作るとき：`D.packs` に足す、パックの絵を `assets/` に入れる、`roblox_cloud.py` の `sources()` と `UI.client.lua` の `PACK_IMG`・`PREM_IMG` に足す

## 4. いまのゲームのようす（大事なルール）
- バトル：先に3ポイントで勝ち。どの幻獣も1体倒すと1ポイント
  - **技を使うと、その技のエネルギーはなくなる**。交代はエネルギー最大1つ。60ターンで引き分け
- CPU：初級・中級・上級・伝説級（伝説級は上級に1回勝つと出る）。オートバトル・早送りあり
- パック
  - 通常💰100・プレミアム💰300、10パックまとめ買いあり。3時間ごとにパックが交代
  - キラキラパック 0.1%（全部SR以上・SSR1枚以上確定）、伝説のSSRパック 0.01%（全部SSR）
  - どちらも、開ける前に「いつもと様子が違う…？」、開けたらカットインで名前が出る
- 開けたあと：5枚の3Dの束 → 1枚ずつ。SSRが見えた瞬間にカットイン
- 交換所：3時間ごとに8枚が入れ替わる（8枚目にときどきSSR）。1枚ずつ1回だけ交換できる
- 言葉：子ども向けのやさしい日本語。よく出る言葉は漢字（報酬・挑戦中・済み・閉じる など）

## 5. テストプレイ用の設定（Config.lua）
いまは @kaito_170307 だけに入っています。いらなくなったら消す。
- `C.INFINITE_COINS`：コインがいつも最大（💰9,999,999）で減らない
- `C.LEGEND_GIFTS`：次に開けるパックを、キラキラパックや伝説パックにする（1行で1回）
- `C.GRANTS`：コインのプレゼント（1回だけ）

## 6. アカウントなど
- 作った人：かいママ（@NorthHill0630）、遊ぶ子：@kaito_170307（9歳）
- ユニバースID `10781739115` ／ プレイスID `71270858430278` ／ 画像をアップするユーザーID `5812025607`
- 年齢区分のアンケートは答えてあります（Minimal 16+ と表示）
