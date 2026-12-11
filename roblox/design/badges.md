# バッジ（Roblox のバッジ）

Creator Hub で作る → できたバッジの番号（ID）を `Config.lua` の `C.BADGES` の `id` に入れる → 公開。
番号が 0 のバッジは配らない。番号を入れると、条件を満たした人に自動で1回だけ配られる（前に条件を満たしていた人にも、次に遊んだときに配られる）。

作り方：Creator Hub → 幻獣覚醒 → 関連アイテム（Associated Items）→ バッジ → バッジを作成
（1日に5つまでは無料のはず。Robux がかかると出たら、作らずに止める）

| key | 画像 | 名前 | 説明 | 条件 |
|---|---|---|---|---|
| pack1 | assets/store/badges/badge_pack1.png | First Pack｜はじめてのパック | Opened your first pack! / はじめてパックを開けた！ | パックを1回開ける |
| win1 | badge_win1.png | First Victory｜はじめての勝利 | Won your first battle! / はじめてバトルに勝った！ | バトルに1回勝つ |
| awaken1 | badge_awaken1.png | Power of Awakening｜覚醒の力 | Awakened a Genju in battle! / バトルで幻獣を覚醒させた！ | バトルで覚醒1回 |
| ssr | badge_ssr.png | Got an SSR!｜SSRゲット | Got an SSR card! / SSRのカードを手に入れた！ | SSRを1枚持つ |
| legend | badge_legend.png | Beyond Legend｜伝説を超えた者 | Defeated the Legend CPU! / 伝説級のCPUに勝った！ | 伝説級に1回勝つ |

# コード（あいことば）

`Config.lua` の `C.CODES` に足す（大文字・空白なし）。`from` / `to` に日時を入れると、その間だけ使える（自動で始まって、自動で終わる）。
入れた人に1回だけ、自動でプレゼント（`r = { c = コイン, prem = プレミアム券 }`）。

いまのコード：
- `GENJU`：💰300（いつでも）
- `THANKYOU`：👑プレミアム券1枚（いつでも）
- `MERRYXMAS`：👑プレミアム券2枚（12/15〜1/6）

コードはゲームページの説明文・お知らせ・SNS などで発表する。
