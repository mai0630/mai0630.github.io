'use strict';
/* =========================================================
   幻獣覚醒 ‐ GENJUU KAKUSEI ‐  オリジナルカードゲーム v2
   ========================================================= */

// ---------- 基本データ ----------
const EL = {
  fire:    { n: '火', i: '🔥' },
  water:   { n: '水', i: '💧' },
  grass:   { n: '草', i: '🌿' },
  thunder: { n: '雷', i: '⚡' },
  light:   { n: '光', i: '✨' },
  dark:    { n: '闇', i: '🌙' },
};
const KEY2EL = { F: 'fire', W: 'water', G: 'grass', T: 'thunder', L: 'light', D: 'dark', '*': 'any' };
// a が b に強い（b の弱点が a。弱点を突くとダメージ+20）
const ADV = { fire: 'grass', grass: 'thunder', thunder: 'water', water: 'fire', light: 'dark', dark: 'light' };
const weakOf = el => Object.keys(ADV).find(k => ADV[k] === el);
const ICON = e => e === 'any' ? '⚪' : EL[e].i;
const SERIES = { 1: '第1弾', 2: '第2弾', 3: '第3弾', 4: '第4弾', 5: '覚醒' };

const FX = {
  heal:    v => `自分のHPを${v}回復`,
  healAll: v => `自分の幻獣全員のHPを${v}回復`,
  draw:    v => `山札からカードを${v}枚引く`,
  coin:    v => `コインを投げてオモテならダメージ+${v}`,
  snipe:   v => `相手のベンチ全員にも${v}ダメージ`,
  discard: v => `自分のエネルギーを${v}個トラッシュ`,
};

// [id, 弾, レア, 属性, 名前, HP, にげる, 技[[名前, コスト, ダメージ, 効果, 値]], 説明]
const RAW = [
  // ===== 第2弾 =====
  ['crystal_wolf', 2, 'SSR', 'W', 'クリスタルウルフ', 160, 2, [['氷晶の牙', 'W*', 60], ['ダイヤモンドハウル', 'WW**', 150, 'discard', 2]], '氷の結晶をまとう孤高の狼。その牙はどんな守りも砕く。'],
  ['star_whale', 2, 'SSR', 'L', 'ホシミクジラ', 180, 3, [['星のうた', '**', 30, 'healAll', 30], ['星海のさざなみ', 'LL**', 120, 'snipe', 20]], '星の海を泳ぐ大きなクジラ。仲間がピンチのとき、星々が力を貸す。'],
  ['flame_lion', 2, 'SR', 'F', 'グレンレオ', 130, 2, [['ほのおのキバ', '**', 40], ['獅子王の咆哮', 'FF*', 110, 'discard', 1]], '黄金の鎧をまとう炎の獅子王。燃えさかるたてがみは誇りの証。'],
  ['star_owl', 2, 'SR', 'D', 'ホシヨミフクロウ', 100, 1, [['星詠み', '*', 10, 'draw', 2], ['ナイトメアウィング', 'DD*', 90]], 'ランタンを手に星を読む魔法使いのフクロウ。夜の森の道しるべ。'],
  ['leaf_dragon', 2, 'R', 'G', 'ワカバリュウ', 90, 2, [['つるのムチ', '*', 20], ['若葉のブレス', 'GG*', 80]], '花と若葉に包まれた小さな竜。春の訪れとともに目を覚ます。'],
  ['sakura_rabbit', 2, 'R', 'G', 'サクラウサギ', 70, 1, [['花びらまい', '*', 20], ['桜のいやし', 'G*', 30, 'healAll', 20]], '桜の花びらをまとうウサギ。ひと跳びごとに春風が舞う。'],
  // ===== 第1弾 =====
  ['white_dragon', 1, 'SSR', 'L', 'ハクギンリュウ', 170, 3, [['白銀の息吹', 'L**', 80], ['天翔ける白銀', 'LL**', 160, 'discard', 2]], '雲海の上に住む白銀の竜。その息吹は相手の闘志をしずめる。'],
  ['thunder_wolf', 1, 'SR', 'T', 'ライガ', 110, 1, [['迅雷', '**', 40], ['ライトニングファング', 'TT*', 100]], '稲妻とともに駆ける狼。誰よりも速く戦場に現れる。'],
  ['sky_griffin', 1, 'SR', 'T', 'ソラノグリフ', 110, 1, [['疾風', '*', 20, 'snipe', 10], ['天空のかぎ爪', 'T**', 80]], '断崖の空を統べるグリフォン。鋭い眼光で相手をすくませる。'],
  ['moon_cat', 1, 'R', 'D', 'ツキヨネコ', 80, 1, [['シャドーステップ', '*', 10, 'draw', 1], ['つきよのツメ', 'D*', 30, 'coin', 30]], '満月の夜にだけ姿を見せる黒猫。三日月の模様が光る。'],
  ['jellyfish', 1, 'R', 'W', 'ユメクラゲ', 70, 1, [['ゆめのしずく', '*', 10, 'draw', 1], ['しびれるしょくしゅ', 'W*', 30, 'snipe', 10]], '夢の海をただようクラゲ。ふれると不思議な夢を見るという。'],
  ['crystal_golem', 1, 'R', 'L', 'ショウセキゴーレム', 120, 3, [['いわおとし', '**', 30], ['光晶のこぶし', 'L**', 70]], '光る鉱石でできた岩の番人。山奥の遺跡を何百年も守っている。'],
  ['panda', 1, 'N', 'G', 'タケノコパンダ', 80, 2, [['たけやり', '*', 20], ['ハンマーナックル', 'G**', 60]], 'ゴーグルとハンマーがトレードマークの冒険家パンダ。'],
  ['fire_fox', 1, 'N', 'F', 'ホムラギツネ', 60, 1, [['たいあたり', '*', 10], ['ひのこ', 'F*', 40]], 'しっぽの炎がゆらめく元気な子ギツネ。'],
  ['water_otter', 1, 'N', 'W', 'ミズタマラッコ', 70, 1, [['みずあそび', '*', 10], ['アクアジェット', 'W*', 40]], '波と泡で遊ぶのが大好きな水の子。'],
  ['leaf_sprite', 1, 'N', 'G', 'ハナメブキ', 60, 1, [['こうごうせい', '*', 0, 'heal', 30], ['はっぱカッター', 'G*', 40]], '頭の葉っぱで日なたぼっこする、森の小さな精。'],
  // ===== 第3弾 =====
  ['phoenix', 3, 'SSR', 'F', 'ツキヨノホウオウ', 160, 2, [['不死鳥の羽ばたき', 'F**', 70, 'heal', 30], ['紅蓮の月輪', 'FF**', 150, 'discard', 2]], '月夜にだけ舞い降りる炎の鳥。その羽は傷をいやし、闇を焼きはらう。'],
  ['kitsune', 3, 'SSR', 'D', 'キュウビ', 150, 1, [['狐火', 'D**', 60, 'snipe', 20], ['九尾の幻術', 'DD**', 140, 'coin', 30]], '九本の尾を持つ白狐。紅い組紐に古い術が宿っている。'],
  ['thunder_dragon', 3, 'SSR', 'T', 'ライジンリュウ', 170, 3, [['雷雲の咆哮', 'T**', 80], ['天雷', 'TT**', 160, 'discard', 2]], '雷雲の中を泳ぐ黄金の竜。ひと吠えで空が光る。'],
  ['aqua_serpent', 3, 'SR', 'W', 'アオミズチ', 120, 2, [['うずしお', '**', 40], ['蒼き大波', 'WW*', 100]], '清流の底で眠る水の竜。目覚めると川があふれるという。'],
  ['wave_dragon', 3, 'SR', 'W', 'ナミノリュウ', 130, 2, [['しぶき', '*', 20], ['怒涛', 'W**', 90, 'discard', 1]], '荒れる海の主。大波とともに姿を現す。'],
  ['crystal_dragon', 3, 'SR', 'W', 'ヒョウショウリュウ', 130, 3, [['氷のつぶて', '**', 40, 'snipe', 10], ['クリスタルブレス', 'WW*', 100]], '氷の結晶でできた竜。息を吐くと辺り一面が凍りつく。'],
  ['star_deer', 3, 'SR', 'L', 'ホシカゲジカ', 110, 1, [['星の角', '**', 40], ['流星の導き', 'LL*', 90, 'healAll', 10]], '星座の角を持つ白い鹿。迷った旅人を星明かりで導く。'],
  ['pegasus', 3, 'SR', 'L', 'ニジノペガサス', 110, 1, [['虹のはばたき', '*', 20, 'draw', 1], ['レインボーダイブ', 'L**', 90]], '虹色のたてがみの天馬。空を駆けたあとには虹がかかる。'],
  ['wind_dragon', 3, 'SR', 'T', 'コガネカゼリュウ', 120, 2, [['つむじ風', '**', 40], ['黄金の竜巻', 'TT*', 100]], '風をまとう黄金の竜。通ったあとにはつむじ風が残る。'],
  ['qilin', 3, 'SR', 'T', 'コガネキリン', 120, 2, [['瑞雲', '*', 20, 'heal', 20], ['霹靂', 'TT*', 100]], '雲に乗って現れる金色の霊獣。めでたいことの前ぶれとされる。'],
  ['moss_golem', 3, 'SR', 'G', 'コケノモリビト', 140, 3, [['大地のこぶし', '**', 40], ['森のいかり', 'GG*', 100, 'heal', 20]], '苔むした森の番人。何百年も森を見守ってきた。'],
  ['snow_leopard', 3, 'R', 'W', 'ユキヒョウ', 90, 1, [['こおりのツメ', '*', 20], ['ふぶき', 'W*', 50]], '雪山に住むしなやかなヒョウ。足音ひとつ立てずに歩く。'],
  ['moss_turtle', 3, 'R', 'G', 'コケガメ', 120, 3, [['こうらでガード', '*', 10, 'heal', 20], ['たきのぼり', 'G**', 60]], '背中に小さな森を背負った大亀。滝のそばでのんびり暮らす。'],
  ['koi', 3, 'R', 'F', 'モミジゴイ', 80, 1, [['はねる', '*', 20], ['紅葉のうず', 'F*', 50]], '紅葉の川を泳ぐ鯉。秋になると体が燃えるように色づく。'],
  ['crystal_fox', 3, 'R', 'L', 'スイショウギツネ', 80, 1, [['きらめき', '*', 20], ['プリズムビーム', 'L*', 50]], '水晶の耳を持つキツネ。光を集めて虹をつくる。'],
  ['snow_owl', 3, 'R', 'D', 'オーロラフクロウ', 80, 1, [['夜の見張り', '*', 10, 'draw', 1], ['オーロラウィング', 'D*', 50]], 'オーロラの夜に現れるシロフクロウ。'],
  ['spirit_deer', 3, 'R', 'L', 'セイレイジカ', 90, 1, [['せいれいの歌', '*', 0, 'healAll', 20], ['ひかりの角', 'L*', 50]], '雲の上を歩く精霊の鹿。体は月の光でできている。'],
  ['gold_drake', 3, 'R', 'T', 'コガネドラ', 80, 1, [['ちいさなツメ', '*', 20], ['ピリピリブレス', 'T*', 50]], '金色の小さなドラゴン。まだ上手に雷を出せない。'],
  ['fairy_fox', 3, 'R', 'G', 'ハネヨウセイ', 70, 1, [['りんぷん', '*', 10, 'snipe', 10], ['ようせいのいたずら', 'G*', 40, 'coin', 30]], '蝶の羽を持つ森の妖精。いたずらが大好き。'],
  ['crow', 3, 'R', 'D', 'ヨルガラス', 80, 1, [['つつく', '*', 20], ['やみのはばたき', 'D*', 50]], '夜桜の枝にとまる黒いカラス。闇夜を自由に飛ぶ。'],
  ['aurora_fox', 3, 'R', 'D', 'オーロラギツネ', 80, 1, [['ゆきあそび', '*', 20], ['極光のまぼろし', 'D*', 40, 'coin', 30]], 'オーロラの下で踊る氷のキツネ。'],
  ['night_fennec', 3, 'N', 'D', 'ヨイヤミフェネック', 60, 1, [['おおきなみみ', '*', 10, 'draw', 1], ['よいやみダッシュ', 'D*', 30]], '大きな耳で夜の音を聞く小さなキツネ。'],
  ['red_panda', 3, 'N', 'F', 'モミジレッサー', 70, 1, [['ひっかく', '*', 20], ['もみじびんた', 'F*', 40]], '紅葉の森に住むレッサーパンダ。しっぽのしましまが自慢。'],
  ['bubble_dragon', 3, 'N', 'W', 'アワワドラ', 70, 1, [['あわ', '*', 10], ['バブルショット', 'W*', 40]], 'あわを吹くのが得意な水の子竜。'],
  ['hedgehog', 3, 'N', 'G', 'キノコハリネズミ', 70, 2, [['ころがる', '*', 20], ['トゲトゲ', 'G*', 40]], 'キノコの森に住むハリネズミ。'],
  ['squirrel', 3, 'N', 'G', 'ドングリリス', 60, 1, [['どんぐりなげ', '*', 20], ['ほおぶくろ', 'G*', 20, 'heal', 20]], 'どんぐり集めに夢中なリス。'],
  ['penguin', 3, 'N', 'W', 'マフラーペンギン', 70, 1, [['すべりこみ', '*', 20], ['こおりのくちばし', 'W*', 40]], 'お気に入りのマフラーを手放さないペンギン。'],
  ['dolphin', 3, 'N', 'W', 'ユウヒイルカ', 70, 1, [['ジャンプ', '*', 20], ['しおふき', 'W*', 40]], '夕日の海で跳ねる元気なイルカ。'],
  ['seal', 3, 'N', 'W', 'ユキアザラシ', 80, 2, [['ごろごろ', '*', 20], ['こおりのいき', 'W*', 40]], '流氷の上でオーロラを見るのが好きなアザラシ。'],
  ['tanuki', 3, 'N', 'D', 'トリイタヌキ', 80, 2, [['はらつづみ', '*', 10, 'heal', 20], ['ばけばけ', 'D*', 40]], '鳥居のそばに住むタヌキ。化けるのはまだ練習中。'],
  ['crane', 3, 'N', 'L', 'サクラヅル', 60, 1, [['はばたき', '*', 20], ['しらはねの舞', 'L*', 40]], '桜の下で舞うツル。'],
  ['shiba', 3, 'N', 'F', 'チョウチンシバ', 70, 1, [['かみつく', '*', 20], ['ちょうちんビーム', 'F*', 40]], 'ちょうちんを持って夜道を照らすシバ犬。'],
  ['axolotl', 3, 'N', 'F', 'モミジウーパー', 60, 1, [['ぷかぷか', '*', 10, 'heal', 20], ['もみじのうず', 'F*', 40]], '紅葉の池に住むピンクのウーパールーパー。'],
  ['lotus_frog', 3, 'N', 'G', 'ハスカエル', 60, 1, [['はっぱジャンプ', '*', 20], ['はすのしずく', 'G*', 30, 'heal', 10]], '満月の夜、ハスの葉の上で歌うカエル。'],
  // ===== 第4弾 =====
  ['jukai_dragon', 4, 'SSR', 'G', 'ジュカイリュウ', 170, 3, [['森羅の息吹', 'G**', 70, 'healAll', 20], ['世界樹の怒り', 'GG**', 150, 'discard', 2]], '世界樹に宿る白い竜。森が傷つくと目を覚まし、すべての命を守る。'],
  ['lava_rhino', 4, 'SR', 'F', 'ヨウガンサイ', 140, 3, [['いわくだき', '**', 40], ['マグマチャージ', 'FF*', 110, 'discard', 1]], '溶岩の鎧をまとうサイ。突進すると大地が赤く燃える。'],
  ['flame_eagle', 4, 'SR', 'F', 'ホムラワシ', 110, 1, [['ねっぷう', '*', 20, 'snipe', 10], ['フレイムダイブ', 'F**', 90]], '炎の翼で空を裂く大鷲。夕焼けの空を守っている。'],
  ['shadow_panther', 4, 'SR', 'D', 'カゲヒョウ', 110, 1, [['かげうち', '*', 30], ['シャドークロー', 'DD*', 100]], '月夜の影にとけこむ黒豹。紫の紋様が闇の中で光る。'],
  ['forest_bear', 4, 'SR', 'G', 'タイジュグマ', 140, 2, [['のしかかり', '**', 40], ['大樹のかいな', 'GG*', 100, 'heal', 20]], '背中に森を背負う大きなクマ。動くたびに花が咲く。'],
  ['spark_hamster', 4, 'N', 'T', 'パチパチハム', 60, 1, [['ほおぶくろでんき', '*', 10], ['ちいさなかみなり', 'T*', 40]], 'ほっぺに電気をためこむハムスター。うれしいとパチパチ光る。'],
  ['cloud_sheep', 4, 'N', 'T', 'ワタグモヒツジ', 70, 1, [['もこもこ', '*', 10, 'heal', 20], ['せいでんきタックル', 'T*', 40]], '雷雲のような毛のヒツジ。さわるとビリッとする。'],
  ['firefly', 4, 'N', 'T', 'ホタルビ', 50, 1, [['ひかりのダンス', '*', 10, 'draw', 1], ['でんこうせっか', 'T*', 30, 'coin', 20]], '夜の森を照らすホタルの精。'],
];
// 覚醒した姿 [id, 覚醒前, レア, 属性, 名前, HP, にげる, 技, 説明]
const AWAKE_RAW = [
  ['a_fire_fox', 'fire_fox', 'R', 'F', '覚醒ホムラギツネ', 110, 1, [['火炎のしっぽ', 'F*', 50], ['九尾の業火', 'FF*', 90]], '炎の尾が九本に分かれた姿。燃える瞳は勇気の証。'],
  ['a_water_otter', 'water_otter', 'R', 'W', '覚醒ミズタマラッコ', 120, 1, [['うずまきアタック', 'W*', 50], ['タイダルウェーブ', 'WW*', 90]], '大波を自在にあやつる姿。金の模様は海の守り神の印。'],
  ['a_leaf_sprite', 'leaf_sprite', 'R', 'G', '覚醒ハナメブキ', 110, 1, [['花のいやし', '*', 20, 'healAll', 20], ['リーフストーム', 'GG*', 90]], '大きな葉の翼を広げた姿。歩くたびに花が咲く。'],
  ['a_panda', 'panda', 'R', 'G', '覚醒タケノコパンダ', 140, 2, [['冒険のハンマー', 'G*', 50], ['大冒険の一撃', 'GG**', 120]], '数々の冒険を越えた冒険王。マントは仲間からの贈り物。'],
  ['a_moon_cat', 'moon_cat', 'SR', 'D', '覚醒ツキヨネコ', 130, 1, [['月影の爪', 'D*', 60], ['新月の幻影', 'DD*', 110, 'coin', 30]], '月の力を宿した姿。三日月の紋様が金色に輝く。'],
  ['a_crystal_golem', 'crystal_golem', 'SR', 'L', '覚醒ショウセキゴーレム', 180, 3, [['巨岩のこぶし', 'L**', 80], ['晶光の大地', 'LL**', 140]], '山ほどの大きさになった岩の番人。滝さえもせき止める。'],
  ['a_thunder_wolf', 'thunder_wolf', 'SSR', 'T', '覚醒ライガ', 170, 1, [['雷光の牙', 'T*', 70], ['天雷のいかずち', 'TT**', 160, 'discard', 2]], '雷そのものとなった狼。遠吠えひとつで嵐を呼ぶ。'],
  ['a_white_dragon', 'white_dragon', 'SSR', 'L', '覚醒ハクギンリュウ', 200, 3, [['聖なる翼', 'L**', 90, 'healAll', 20], ['セイクリッドノヴァ', 'LL***', 200, 'discard', 3]], '聖なる翼を得た白銀の竜。その光は夜空を昼に変える。'],
];
// どうぐカード [id, レア, 名前, 効果, 値, 効果の説明, 説明]
const ITEM_FX = {
  healAct:  v => `自分のバトル場の幻獣のHPを${v}回復する`,
  healAll:  v => `自分の幻獣全員のHPを${v}回復する`,
  freeRt:   () => 'このターン、自分の幻獣の「にげる」に必要なエネルギーが0になる',
  draw:     v => `山札からカードを${v}枚引く`,
  energy:   v => `自分のバトル場の幻獣に、エネルギーを${v}個つける（デッキのタイプから）`,
  guard:    v => `次の相手の番、自分の幻獣が受けるダメージ-${v}`,
  swap:     () => '相手のベンチの幻獣を1体選び、相手のバトル場の幻獣と入れ替える',
  boost:    v => `このターン、自分の幻獣の技のダメージ+${v}`,
};
const ITEMS_RAW = [
  ['i_potion',   'N',  '回復の秘薬',     'healAct', 30, '森の花から作った赤いくすり。'],
  ['i_feather',  'N',  '交代の羽',       'freeRt',  0,  '風をまとう羽。持つと体が軽くなる。'],
  ['i_stardrop', 'N',  '星のしずく',     'draw',    2,  'オーロラの夜に降る星のかけら。'],
  ['i_spring',   'R',  '潮流のポーション', 'healAll', 20, '星の泉からくんだ水。仲間みんなを元気にする。'],
  ['i_book',     'R',  '森の魔導書',     'energy',  1,  '森の魔法が記された本。読むと力がわいてくる。'],
  ['i_orb',      'R',  '星詠みのオーブ', 'guard',   20, '星の光で仲間を守る水晶玉。'],
  ['i_scroll',   'SR', '交代の巻物',     'swap',    0,  '相手の陣形を入れ替える古い巻物。'],
  ['i_crystal',  'SR', '覚醒の結晶',     'boost',   30, '幻獣の力を一時的に覚醒させる結晶。'],
];
const CARDS = [...RAW.map(([id, s, r, el, name, hp, rt, atks, fl]) => ({
  id, s, r, el: KEY2EL[el], name, hp, rt, fl, item: false,
  atks: atks.map(([n, c, d, fx, v]) => ({ n, cost: [...c].map(k => KEY2EL[k]), d, fx, v })),
})), ...AWAKE_RAW.map(([id, from, r, el, name, hp, rt, atks, fl]) => ({
  id, s: 5, r, el: KEY2EL[el], name, hp, rt, fl, item: false, from,
  atks: atks.map(([n, c, d, fx, v]) => ({ n, cost: [...c].map(k => KEY2EL[k]), d, fx, v })),
})), ...ITEMS_RAW.map(([id, r, name, fx, v, fl]) => ({ id, s: 4, r, name, fx, v, fl, item: true, atks: [] }))];
const isMon = id => !CMAP[id].item;
const isBasic = id => !CMAP[id].item && !CMAP[id].from;
const itemText = c => ITEM_FX[c.fx](c.v);
const CMAP = Object.fromEntries(CARDS.map(c => [c.id, c]));
const RORDER = { N: 0, R: 1, SR: 2, SSR: 3 };
const ptsOf = id => CMAP[id].r === 'SSR' ? 2 : 1;

const RATES = {
  normal:  [['N', 60], ['R', 27], ['SR', 10], ['SSR', 3]],
  premium: [['N', 49], ['R', 25], ['SR', 20], ['SSR', 6]],
};
const PACK_VARIANTS = [
  { n: 'ミスティック', f: 'none' },
  { n: 'サクラ',       f: 'hue-rotate(55deg) saturate(1.15)' },
  { n: 'フレイム',     f: 'hue-rotate(125deg) saturate(1.3)' },
  { n: 'アイス',       f: 'hue-rotate(315deg) brightness(1.08)' },
  { n: 'フォレスト',   f: 'hue-rotate(215deg) saturate(1.1)' },
  { n: 'スターリー',   f: 'hue-rotate(280deg) saturate(1.2)' },
];
const H = 3600e3, PACK_INTERVAL = 12 * H, PACK_MAX = 2, PICK_INTERVAL = 4 * H;

const D = (...p) => { const o = {}; for (let i = 0; i < p.length; i += 2) o[p[i]] = p[i + 1]; return o; };
const RENTAL = {
  blaze: { n: '紅蓮と若葉のデッキ', i: '🔥', types: ['fire', 'grass'],
    cards: D('fire_fox', 2, 'i_stardrop', 2, 'shiba', 2, 'i_potion', 2, 'flame_lion', 2, 'leaf_sprite', 2, 'panda', 2, 'a_panda', 2, 'leaf_dragon', 2, 'a_fire_fox', 2) },
  storm: { n: '蒼い雷鳴のデッキ', i: '⚡', types: ['water', 'thunder'],
    cards: D('water_otter', 2, 'penguin', 2, 'spark_hamster', 2, 'jellyfish', 2, 'a_water_otter', 2, 'gold_drake', 2, 'thunder_wolf', 2, 'sky_griffin', 2, 'i_feather', 2, 'i_potion', 2) },
  night: { n: '星と月夜のデッキ', i: '🌙', types: ['light', 'dark'],
    cards: D('i_potion', 2, 'night_fennec', 2, 'i_stardrop', 2, 'moon_cat', 2, 'crow', 2, 'a_moon_cat', 2, 'spirit_deer', 2, 'star_owl', 2, 'crystal_golem', 2, 'snow_owl', 2) },
};
const DIFFS = {
  easy: { n: '初級', i: '🐣', cpu: 'もりの見習いテイマー', deck: D('fire_fox', 2, 'water_otter', 2, 'leaf_sprite', 2, 'panda', 2, 'squirrel', 2, 'i_potion', 2, 'a_leaf_sprite', 2, 'penguin', 2, 'sakura_rabbit', 2, 'jellyfish', 2) },
  mid:  { n: '中級', i: '🦉', cpu: 'ほしよみの魔法使い', deck: D('i_potion', 2, 'i_orb', 2, 'moon_cat', 2, 'a_moon_cat', 2, 'crow', 2, 'crystal_fox', 2, 'spirit_deer', 2, 'star_owl', 2, 'star_deer', 2, 'pegasus', 2) },
  hard: { n: '上級', i: '🐉', cpu: '幻獣王の使者', deck: D('i_potion', 2, 'snow_leopard', 2, 'aqua_serpent', 2, 'crystal_dragon', 2, 'crystal_wolf', 2, 'a_thunder_wolf', 2, 'thunder_wolf', 2, 'wind_dragon', 2, 'i_crystal', 1, 'thunder_dragon', 2, 'i_scroll', 1) },
};

// ---------- セーブ ----------
const KEY = 'genjuu_kakusei_save_v2', OLDKEY = 'genjuu_kakusei_save_v1';
const today = () => { const d = new Date(); return `${d.getFullYear()}-${d.getMonth() + 1}-${d.getDate()}`; };
function freshSave() {
  return {
    cards: {}, normal: 0, prem: 0, hour: 0, star: 0, coins: 0, shop: { date: '', bought: {} },
    packBase: Date.now() - PACK_INTERVAL * PACK_MAX, pick: null,
    myDeck: { cards: {}, types: [] },
    stats: { wins: 0, battles: 0, packs: 0, loginDays: 0, lastLogin: '', dw: { easy: 0, mid: 0, hard: 0 }, ssr: 0, picks: 0, kos: 0 },
    daily: { date: '', battles: 0, wins: 0, packs: 0, kos: 0, coins: 0, claimed: {} },
    claimed: {}, repBase: 0, sound: true, started: false, v2: false,
  };
}
function load() {
  let s = null;
  try { s = JSON.parse(localStorage.getItem(KEY) || 'null'); } catch (e) { s = null; }
  if (s) { const n = Object.assign(freshSave(), s); n.stats = Object.assign(freshSave().stats, s.stats); n.daily = Object.assign(freshSave().daily, s.daily); return n; }
  const n = freshSave();
  try { // 旧バージョンから引き継ぎ
    const o = JSON.parse(localStorage.getItem(OLDKEY) || 'null');
    if (o) {
      n.cards = o.cards || {}; n.normal = o.normal || 0; n.prem = o.prem || 0;
      Object.assign(n.stats, o.stats || {}); n.stats.dw = Object.assign({ easy: 0, mid: 0, hard: 0 }, (o.stats || {}).dw);
      n.claimed = o.claimed || {}; n.repBase = o.repBase || 0; n.started = !!o.started; n.sound = o.sound !== false;
    }
  } catch (e) { /* ignore */ }
  return n;
}
const S = load();
const save = () => { try { localStorage.setItem(KEY, JSON.stringify(S)); } catch (e) { /* ignore */ } };

// ---------- ユーティリティ ----------
const $ = s => document.querySelector(s);
const $$ = s => [...document.querySelectorAll(s)];
const rnd = a => a[Math.floor(Math.random() * a.length)];
const shuffle = a => { a = [...a]; for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; } return a; };
const sleep = ms => new Promise(r => setTimeout(r, ms));
const owned = id => S.cards[id] || 0;
const totalCards = () => Object.values(S.cards).reduce((a, b) => a + b, 0);
const kinds = (f = () => true) => CARDS.filter(c => owned(c.id) && f(c)).length;
const fmtTime = ms => { ms = Math.max(0, ms); const h = Math.floor(ms / H), m = Math.floor(ms % H / 60e3), s = Math.floor(ms % 60e3 / 1e3);
  return `${h}:${String(m).padStart(2, '0')}:${String(s).padStart(2, '0')}`; };
const costHTML = cost => `<span class="costs">${cost.map(e => `<i class="en ${e}">${ICON(e)}</i>`).join('')}</span>`;

function toast(msg) {
  const t = document.createElement('div'); t.className = 'toast'; t.textContent = msg;
  document.body.appendChild(t); setTimeout(() => t.remove(), 2700);
}
function flash(rainbow) {
  const f = $('#flash'); f.className = 'flash' + (rainbow ? ' rainbow' : '');
  void f.offsetWidth; f.classList.add('go');
}

// ---------- サウンド ----------
let AC;
function tone(freq, dur = .12, type = 'sine', vol = .15, delay = 0) {
  if (!S.sound) return;
  try {
    AC = AC || new (window.AudioContext || window.webkitAudioContext)();
    const o = AC.createOscillator(), g = AC.createGain(), t = AC.currentTime + delay;
    o.type = type; o.frequency.setValueAtTime(freq, t);
    g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(.001, t + dur);
    o.connect(g).connect(AC.destination); o.start(t); o.stop(t + dur);
  } catch (e) { /* ignore */ }
}
const SFX = {
  click: () => tone(660, .06, 'triangle', .08),
  flip:  () => tone(520, .1, 'triangle', .12),
  rare:  () => [523, 659, 784].forEach((f, i) => tone(f, .25, 'triangle', .14, i * .08)),
  ssr:   () => [523, 659, 784, 1047, 1319].forEach((f, i) => tone(f, .4, 'sine', .16, i * .09)),
  tear:  () => { for (let i = 0; i < 6; i++) tone(200 + Math.random() * 300, .05, 'sawtooth', .05, i * .03); },
  win:   () => [392, 523, 659, 784].forEach((f, i) => tone(f, .3, 'square', .07, i * .12)),
  lose:  () => [392, 330, 262].forEach((f, i) => tone(f, .35, 'triangle', .1, i * .15)),
  hit:   () => tone(150, .18, 'square', .12),
  heal:  () => [660, 880].forEach((f, i) => tone(f, .2, 'sine', .1, i * .08)),
  get:   () => [784, 988, 1319].forEach((f, i) => tone(f, .2, 'sine', .12, i * .07)),
  energy:() => tone(880, .12, 'sine', .1),
};

// ---------- カード描画 ----------
function cardHTML(id, o = {}) {
  const c = CMAP[id], locked = o.locked;
  const cls = ['card', c.r, o.size || '', locked ? 'locked' : '', o.cls || ''].join(' ');
  return `<div class="${cls}" data-id="${id}"${o.attr || ''}>
    <img class="bg" src="img/cards/${id}.jpg" alt="" loading="lazy" draggable="false">
    <img class="art" src="img/cards/${id}.jpg" alt="${locked ? '？？？' : c.name}" loading="lazy" draggable="false">
    <div class="top"><span class="rb ${c.r}">${c.r}</span><span class="el">${c.item ? '🎒' : EL[c.el].i}</span></div>
    ${c.from && !locked ? '<span class="awk">覚醒</span>' : ''}
    ${o.isNew ? '<span class="newb">NEW</span>' : ''}
    ${o.count ? `<span class="cnt">×${o.count}</span>` : ''}
    <div class="bot"><div class="nm">${locked ? '？？？' : c.name}</div>
      <div class="atk">${c.item ? '<span>どうぐ</span><span><b>どうぐ</b></span>' : `<span>${EL[c.el].n}属性</span><span>HP <b>${locked ? '??' : c.hp}</b></span>`}</div></div>
    ${o.holo ? '<div class="holo"></div>' : ''}
  </div>`;
}

// ---------- 画面切り替え ----------
let current = 'home';
function go(name) {
  if (B && B.active && name !== 'battle') { toast('バトル中です！'); return; }
  current = name;
  $$('.screen').forEach(s => s.classList.toggle('on', s.id === 's-' + name));
  $$('nav button').forEach(b => b.classList.toggle('on', b.dataset.go === name));
  render(); window.scrollTo({ top: 0 });
}
document.addEventListener('click', e => {
  const g = e.target.closest('[data-go]'); if (g) { SFX.click(); go(g.dataset.go); }
});
function render() {
  $('#cntNormal').textContent = S.normal; $('#cntPrem').textContent = S.prem;
  $('#cntHour').textContent = S.hour; $('#cntStar').textContent = S.star; $('#cntCoin').textContent = S.coins;
  $('#btnSound').textContent = S.sound ? '🔊' : '🔇';
  $('#questDot').hidden = !QUESTS.some(q => qState(q) === 'ready');
  if (current === 'home') renderHome();
  if (current === 'quest') renderQuests();
  if (current === 'shop') renderShop();
  if (current === 'book') renderBook();
  if (current === 'deck') renderDeck();
  if (current === 'battle' && !(B && B.active)) renderBattleSetup();
}

// ---------- パック時間 ----------
const packCharges = () => Math.min(PACK_MAX, Math.floor((Date.now() - S.packBase) / PACK_INTERVAL));
const nextPackIn = () => PACK_INTERVAL - ((Date.now() - S.packBase) % PACK_INTERVAL);
function useCharge() {
  if (packCharges() >= PACK_MAX) S.packBase = Date.now() - PACK_INTERVAL * (PACK_MAX - 1);
  else S.packBase += PACK_INTERVAL;
}

// ---------- ホーム ----------
let packVariant = 0;
$('#packRow').innerHTML = PACK_VARIANTS.map((v, i) =>
  `<div class="packsel" data-v="${i}"><img src="img/pack.webp" style="filter:${v.f}" alt="パック ${v.n}" draggable="false"><small>${v.n}</small></div>`).join('');
function renderHome() {
  $('#stDays').textContent = S.stats.loginDays; $('#stWins').textContent = S.stats.wins;
  $('#stCards').textContent = totalCards(); $('#stPacks').textContent = S.stats.packs;
  $$('#packRow .packsel').forEach(p => p.classList.toggle('on', +p.dataset.v === packVariant));
  updateTimer();
  const t = [];
  if (S.normal) t.push(`<button class="btn purple small" id="openTicket">🎴 チケットで開ける（${S.normal}）</button>`);
  if (S.prem) t.push(`<button class="btn red small" id="openPrem">👑 プレミアムパック（${S.prem}）</button>`);
  t.push(`<button class="btn ghost small" id="buyHome">🪙 ${PRICE.normal}でパックを買う</button>`);
  $('#ticketRow').innerHTML = t.join('');
  $('#buyHome').onclick = () => { SFX.click(); go('shop'); };
  if (S.normal) $('#openTicket').onclick = () => openPack('normal', 'ticket');
  if (S.prem) $('#openPrem').onclick = () => openPack('premium', 'ticket');
  renderPick();
}
function updateTimer() {
  const c = packCharges();
  $('#charges').innerHTML = Array.from({ length: PACK_MAX }, (_, i) => `<i class="${i < c ? 'full' : ''}"></i>`).join('');
  $('#timerText').textContent = c >= PACK_MAX ? 'パックが満タンです！' : `次のパックまで ${fmtTime(nextPackIn())}`;
  $('#timerBar').style.width = c >= PACK_MAX ? '100%' : ((PACK_INTERVAL - nextPackIn()) / PACK_INTERVAL * 100) + '%';
  $('#openFree').disabled = c < 1;
  $('#openFree').textContent = c ? `パックを開ける（${c}）` : 'パック回復中…';
  $('#useHour').disabled = c >= PACK_MAX || S.hour < 1;
  if (S.pick) $('#pickTimer').textContent = `次のくじまで ${fmtTime(PICK_INTERVAL - (Date.now() - S.pick.at))}`;
}
$('#packRow').addEventListener('click', e => {
  const p = e.target.closest('.packsel'); if (!p) return; SFX.click(); packVariant = +p.dataset.v; renderHome();
});
$('#openFree').onclick = () => openPack('normal', 'free');
$('#useHour').onclick = () => {
  if (S.hour < 1 || packCharges() >= PACK_MAX) return;
  const use = Math.min(S.hour, Math.ceil(nextPackIn() / H));
  S.hour -= use; S.packBase -= use * H; save(); SFX.get();
  toast(`⏳ 砂時計を${use}個使って${use}時間短縮しました`); render();
};
$('#btnRates').onclick = () => {
  const row = t => RATES[t].map(([r, p]) => `<tr><td><span class="rb ${r}">${r}</span></td><td>${CARDS.filter(c => c.r === r).length}種</td><td>${p.toFixed(1)}%</td></tr>`).join('');
  modal(`<h3>提供割合</h3><div class="muted">1パック5枚。全${CARDS.length}種のカードから出ます（1枚ごとに下の確率でレアリティが決まり、その中から等しい確率で選ばれます）。</div>
    <b style="display:block;margin-top:10px">通常パック</b><table class="ratetbl">${row('normal')}</table>
    <b style="display:block;margin-top:10px">プレミアムパック（レア2倍）</b><table class="ratetbl">${row('premium')}</table>
    <button class="btn" style="margin-top:14px" data-close>とじる</button>`);
};

function rollRarity(type) {
  let x = Math.random() * 100;
  for (const [r, p] of RATES[type]) { if ((x -= p) < 0) return r; }
  return 'N';
}
function drawPack(type) {
  const out = [];
  for (let i = 0; i < 5; i++) { const r = rollRarity(type); out.push(rnd(CARDS.filter(c => c.r === r)).id); }
  return out.sort((a, b) => RORDER[CMAP[a].r] - RORDER[CMAP[b].r]);
}
function addCards(ids) {
  const seen = {};
  return ids.map(id => {
    const isNew = !owned(id) && !seen[id]; seen[id] = 1;
    S.cards[id] = owned(id) + 1;
    if (CMAP[id].r === 'SSR') S.stats.ssr++;
    return isNew;
  });
}

// ---------- パック開封 ----------
function openPack(type, src) {
  if (src === 'free') { if (packCharges() < 1) return; useCharge(); }
  else if (src === 'coin') { /* 支払いずみ */ }
  else if (type === 'normal') { if (S.normal < 1) return; S.normal--; }
  else { if (S.prem < 1) return; S.prem--; }
  const ids = drawPack(type);
  const isNew = addCards(ids);
  S.stats.packs++; S.daily.packs++;
  save();

  const ov = $('#ovOpen');
  const img = type === 'premium' ? 'img/pack2.webp' : 'img/pack.webp';
  const filt = type === 'premium' ? 'none' : PACK_VARIANTS[packVariant].f;
  ov.innerHTML = `
    <div class="packwrap" id="pw">
      <img src="${img}" style="filter:${filt}" id="pwBody" alt="パック" draggable="false">
      <div class="tear"><img src="${img}" style="filter:${filt}" alt="" draggable="false"></div>
      <div class="cutline"></div><div class="cuttrail" id="trail"></div>
    </div>
    <div class="hint">◀ 指で横になぞって開封 ▶</div>`;
  ov.classList.add('on');
  const pw = $('#pw'), trail = $('#trail');
  let sx = null, done = false;
  const cut = async () => {
    if (done) return; done = true;
    trail.style.width = '92%'; SFX.tear();
    pw.classList.add('shake'); await sleep(350); pw.classList.remove('shake');
    pw.classList.add('torn'); $('#pwBody').style.clipPath = 'inset(9% 0 0 0)';
    const best = Math.max(...ids.map(id => RORDER[CMAP[id].r]));
    await sleep(450); flash(best === 3); if (best >= 2) SFX.rare();
    await sleep(250);
    stackReveal(ids, isNew, type, src);
  };
  pw.onpointerdown = e => { sx = e.clientX; try { pw.setPointerCapture(e.pointerId); } catch (x) { /* ignore */ } };
  pw.onpointermove = e => {
    if (sx === null || done) return;
    const w = pw.getBoundingClientRect().width, d = Math.abs(e.clientX - sx);
    trail.style.width = Math.min(92, d / w * 100) + '%';
    if (d > w * .6) cut();
  };
  pw.onpointerup = e => { if (done || sx === null) return; if (Math.abs(e.clientX - sx) < 10) cut(); else trail.style.width = 0; sx = null; };
  render();
}

function stackReveal(ids, isNew, type, src) {
  const ov = $('#ovOpen');
  ov.innerHTML = `<div class="stackwrap" id="stk">${ids.map((id, i) => cardHTML(id, { isNew: isNew[i], attr: ` style="z-index:${10 - i}"` })).join('')}</div>
    <div class="revcount" id="revc"></div>
    <div class="row" style="justify-content:center;margin-top:12px"><button class="btn ghost small" id="skip">スキップ</button></div>`;
  let idx = 0;
  const cards = [...ov.querySelectorAll('#stk .card')];
  const show = () => {
    cards.forEach((c, i) => c.classList.toggle('behind', i > idx));
    $('#revc').textContent = `${idx + 1} / ${ids.length}　タップで次へ`;
    const c = CMAP[ids[idx]];
    if (c.r === 'SSR') {
      flash(true); SFX.ssr();
      const t = document.createElement('div'); t.className = 'ssrtext'; t.textContent = 'SSR ' + c.name + '!!';
      document.body.appendChild(t); setTimeout(() => t.remove(), 1900);
    } else if (c.r === 'SR') SFX.rare(); else SFX.flip();
  };
  show();
  $('#stk').onclick = () => { cards[idx].classList.add('gone'); idx++; if (idx >= ids.length) summary(); else show(); };
  $('#skip').onclick = summary;
  function summary() {
    const more = src === 'free' ? packCharges() : src === 'coin' ? Math.floor(S.coins / PRICE[type]) : type === 'normal' ? S.normal : S.prem;
    ov.innerHTML = `<h2 style="margin:0 0 12px">ゲットしたカード</h2>
      <div class="summary">${ids.map((id, i) => cardHTML(id, { isNew: isNew[i] })).join('')}</div>
      <div class="row" style="justify-content:center;margin-top:18px">
        ${more ? `<button class="btn purple" id="again">${src === 'coin' ? `もう1パック買う（🪙${PRICE[type]}）` : `もう1パック開ける（${more}）`}</button>` : ''}
        <button class="btn" id="closeRev">とじる</button></div>`;
    $('#closeRev').onclick = () => { ov.classList.remove('on'); ov.innerHTML = ''; render(); };
    if (more) $('#again').onclick = () => src === 'coin' ? buyPack(type, true) : openPack(type, src);
    ov.querySelectorAll('.summary .card').forEach(c => c.onclick = () => showDetail(c.dataset.id));
    checkQuestToast();
  }
}

// ---------- 星詠みのくじ ----------
function ensurePick() {
  if (!S.pick || Date.now() - S.pick.at >= PICK_INTERVAL) { S.pick = { at: Date.now(), cards: shuffle(drawPack('normal')), done: false }; save(); }
}
function renderPick() {
  ensurePick();
  $('#pickRow').innerHTML = S.pick.cards.map(id => cardHTML(id, { size: 'sm' })).join('');
  $('#btnPick').disabled = S.pick.done || S.star < 1;
  $('#btnPick').textContent = S.pick.done ? '引きました（次のくじを待ってね）' : `くじを引く（✦1 / 所持${S.star}）`;
}
$('#pickRow').addEventListener('click', e => { const c = e.target.closest('.card'); if (c) showDetail(c.dataset.id, true); });
$('#btnPick').onclick = async () => {
  ensurePick(); if (S.pick.done || S.star < 1) return;
  S.star--; S.pick.done = true; save();
  const shown = S.pick.cards, order = shuffle(shown);
  const ov = $('#ovOpen');
  ov.innerHTML = `<h2 style="margin:0 0 6px">✦ 星詠みのくじ</h2><div class="muted" id="pkMsg">カードをよく見てね…</div>
    <div class="pickarea" id="pa" style="margin-top:14px">${shown.map((id, i) => `
      <div class="flip open" style="--sx:${(i - 2) * -30}px;--sr:${(i - 2) * 6}deg">
        <div class="in"><div class="back"></div><div class="face">${cardHTML(id, {})}</div></div></div>`).join('')}</div>`;
  ov.classList.add('on'); render();
  await sleep(1800);
  const flips = [...ov.querySelectorAll('.flip')];
  flips.forEach(f => f.classList.remove('open')); SFX.flip();
  await sleep(700);
  flips.forEach((f, i) => { f.querySelector('.face').innerHTML = cardHTML(order[i], {}); });
  $('#pa').classList.add('shuffling'); SFX.tear();
  await sleep(950);
  $('#pa').classList.remove('shuffling');
  $('#pkMsg').textContent = '1枚えらんでタップ！';
  flips.forEach((f, i) => f.onclick = async () => {
    flips.forEach(x => x.onclick = null);
    const id = order[i], isNew = addCards([id])[0];
    S.stats.picks++; save();
    f.classList.add('open');
    if (CMAP[id].r === 'SSR') { flash(true); SFX.ssr(); } else if (CMAP[id].r === 'SR') SFX.rare(); else SFX.flip();
    await sleep(900);
    flips.forEach((x, j) => { if (j !== i) { x.classList.add('open'); x.style.opacity = .45; } });
    $('#pkMsg').innerHTML = `<b>${CMAP[id].name}</b>（${CMAP[id].r}）をゲット！${isNew ? ' <span class="rb SSR">NEW</span>' : ''}`;
    ov.insertAdjacentHTML('beforeend', '<div class="row" style="justify-content:center;margin-top:18px"><button class="btn" id="pkClose">とじる</button></div>');
    $('#pkClose').onclick = () => { ov.classList.remove('on'); ov.innerHTML = ''; render(); checkQuestToast(); };
  });
};

// ---------- モーダル・カード詳細 ----------
function modal(html) {
  const ov = $('#ovModal');
  ov.innerHTML = `<div class="modal panel">${html}</div>`;
  ov.classList.add('on');
  const close = () => { ov.classList.remove('on'); ov.innerHTML = ''; render(); };
  ov.onclick = e => { if (e.target === ov || e.target.closest('[data-close]')) close(); };
  return close;
}
function atkHTML(c) {
  return c.atks.map(a => `<div class="atkline">${costHTML(a.cost)}
    <div class="an">${a.n}${a.fx ? `<small>${FX[a.fx](a.v)}</small>` : ''}</div><div class="ad">${a.d || ''}</div></div>`).join('');
}
function showDetail(id, preview) {
  const c = CMAP[id];
  if (c.item) {
    modal(`<div class="tilt" id="tilt">${cardHTML(id, { size: 'lg', holo: true })}</div>
      <h3 style="margin:12px 0 4px">${c.name} <span class="rb ${c.r}">${c.r}</span></h3>
      <div class="muted">${SERIES[c.s]} ・ どうぐカード${preview ? '' : ` ・ 所持 ${owned(id)}枚`}</div>
      <div class="skill">🎒 ${itemText(c)}<div class="muted" style="margin-top:6px">自分の番に手札から使えます（何枚でも）。使ったらなくなります。</div></div>
      <div class="muted" style="font-style:italic">「${c.fl}」</div>
      <button class="btn" style="margin-top:14px" data-close>とじる</button>`);
    return tiltSetup();
  }
  modal(`
    <div class="tilt" id="tilt">${cardHTML(id, { size: 'lg', holo: true })}</div>
    <h3 style="margin:12px 0 4px">${c.name} <span class="rb ${c.r}">${c.r}</span></h3>
    <div class="muted">${SERIES[c.s]} ・ ${EL[c.el].i}${EL[c.el].n}属性 ・ HP ${c.hp}${preview ? '' : ` ・ 所持 ${owned(id)}枚`}</div>
    ${c.from ? `<div class="skill">✨ <b>${CMAP[c.from].name}</b>から覚醒する幻獣。場にいる${CMAP[c.from].name}に重ねて出します（エネルギーとダメージは引きつぐ）。</div>` : ''}
    <div class="skill" style="padding:2px 8px">${atkHTML(c)}
      <div class="muted" style="padding:6px 4px;text-align:left">弱点 ${EL[weakOf(c.el)].i}+20 ・ にげる ${c.rt ? costHTML(Array(c.rt).fill('any')) : 'なし'}${c.r === 'SSR' ? ' ・ 倒されると相手に2ポイント' : ''}</div></div>
    <div class="muted" style="font-style:italic">「${c.fl}」</div>
    <button class="btn" style="margin-top:14px" data-close>とじる</button>`);
  tiltSetup();
}
function tiltSetup() {
  const t = $('#tilt'), card = t.querySelector('.card');
  const mv = e => {
    const r = card.getBoundingClientRect();
    const x = Math.min(1, Math.max(0, (e.clientX - r.left) / r.width)), y = Math.min(1, Math.max(0, (e.clientY - r.top) / r.height));
    card.style.setProperty('--ry', ((x - .5) * 30) + 'deg'); card.style.setProperty('--rx', ((.5 - y) * 30) + 'deg');
    card.style.setProperty('--mx', x * 100 + '%'); card.style.setProperty('--my', y * 100 + '%');
  };
  t.onpointermove = mv; t.onpointerdown = mv;
  t.onpointerleave = () => ['--rx', '--ry'].forEach(p => card.style.setProperty(p, '0deg'));
}

// ---------- クエスト ----------
const QUESTS = [
  { id: 'd_login',  cat: 'daily',   i: '📅', t: '今日ログインする',             g: 1,  p: () => 1,                 r: { h: 3, c: 20 } },
  { id: 'd_pack',   cat: 'daily',   i: '🎴', t: 'パックを1回開ける',            g: 1,  p: () => S.daily.packs,     r: { st: 1 } },
  { id: 'd_battle', cat: 'daily',   i: '⚔️', t: 'バトルに1回挑戦する',          g: 1,  p: () => S.daily.battles,   r: { h: 2 } },
  { id: 'd_ko',     cat: 'daily',   i: '💥', t: '相手の幻獣を3体たおす',        g: 3,  p: () => S.daily.kos,       r: { st: 1 } },
  { id: 'd_item',   cat: 'daily',   i: '🎒', t: 'どうぐカードを2回使う',        g: 2,  p: () => S.daily.items || 0, r: { h: 2 } },
  { id: 'd_win',    cat: 'daily',   i: '🏆', t: 'バトルで2回勝利する',          g: 2,  p: () => S.daily.wins,      r: { n: 1, c: 50 } },
  { id: 'd_coin',   cat: 'daily',   i: '🪙', t: 'バトルでコインを100枚かせぐ',  g: 100, p: () => S.daily.coins || 0, r: { st: 1 } },
  { id: 'q_buy',    cat: 'normal',  i: '🛒', t: 'ショップでパックを買う',       g: 1,  p: () => S.stats.bought || 0, r: { c: 100 } },
  { id: 'q_rep',    cat: 'normal',  i: '🔁', t: 'バトルで3回勝利する（くり返し）', g: 3, p: () => S.stats.wins - S.repBase, r: { n: 1, st: 1 }, repeat: true },
  { id: 'q_win5',   cat: 'normal',  i: '⚔️', t: 'バトルで5回勝利する',          g: 5,  p: () => S.stats.wins,      r: { n: 2 } },
  { id: 'q_card10', cat: 'normal',  i: '🃏', t: 'カードを10枚集める',           g: 10, p: totalCards,              r: { n: 2 } },
  { id: 'q_login3', cat: 'normal',  i: '📅', t: '3日間ログインする',            g: 3,  p: () => S.stats.loginDays, r: { n: 3 } },
  { id: 'q_kind15', cat: 'normal',  i: '📖', t: '図鑑を15種類うめる',           g: 15, p: () => kinds(),           r: { n: 2, h: 6 } },
  { id: 'q_pick3',  cat: 'normal',  i: '✦',  t: '星詠みのくじを3回引く',        g: 3,  p: () => S.stats.picks,     r: { n: 1, st: 2 } },
  { id: 'q_awake',  cat: 'normal',  i: '✨', t: 'バトルで幻獣を覚醒させる',     g: 1,  p: () => S.stats.awakens || 0, r: { n: 2 } },
  { id: 'q_deck',   cat: 'normal',  i: '🃏', t: 'マイデッキ（20枚）を完成させる', g: 1,  p: () => +deckValid(),        r: { n: 2 } },
  { id: 's_easy',   cat: 'special', i: '🐣', t: '初級CPUに勝利する',            g: 1,  p: () => S.stats.dw.easy,   r: { p: 1 } },
  { id: 's_mid',    cat: 'special', i: '🦉', t: '中級CPUに勝利する',            g: 1,  p: () => S.stats.dw.mid,    r: { p: 1 } },
  { id: 's_hard',   cat: 'special', i: '🐉', t: '上級CPUに勝利する',            g: 1,  p: () => S.stats.dw.hard,   r: { p: 2 } },
  { id: 's_win10',  cat: 'special', i: '🏆', t: 'バトルで10回勝利する',         g: 10, p: () => S.stats.wins,      r: { p: 1 } },
  { id: 's_card50', cat: 'special', i: '🃏', t: 'カードを50枚集める',           g: 50, p: totalCards,              r: { p: 1 } },
  { id: 's_login7', cat: 'special', i: '📅', t: '7日間ログインする',            g: 7,  p: () => S.stats.loginDays, r: { p: 2 } },
  { id: 's_s2',     cat: 'special', i: '🌸', t: '第2弾の全6種を集める',          g: 6,  p: () => kinds(c => c.s === 2), r: { p: 2 } },
  { id: 's_ssr',    cat: 'special', i: '💎', t: 'SSRカードを手に入れる',        g: 1,  p: () => S.stats.ssr,       r: { p: 1 } },
  { id: 's_half',   cat: 'special', i: '📖', t: '図鑑を25種類うめる',           g: 25, p: () => kinds(),           r: { p: 2 } },
  { id: 's_comp',   cat: 'special', i: '👑', t: '図鑑をコンプリートする',        g: CARDS.length, p: () => kinds(), r: { p: 5 } },
];
const qClaimed = q => q.cat === 'daily' ? !!S.daily.claimed[q.id] : (!q.repeat && !!S.claimed[q.id]);
const qState = q => qClaimed(q) ? 'claimed' : q.p() >= q.g ? 'ready' : 'doing';
const rewardText = r => [r.n ? `通常パック×${r.n}` : '', r.p ? `プレミアムパック×${r.p}` : '', r.h ? `砂時計×${r.h}` : '', r.st ? `星のかけら×${r.st}` : '', r.c ? `コイン×${r.c}` : ''].filter(Boolean).join('・');

let questTab = 'daily';
const QLABEL = { daily: 'デイリー', normal: '通常', special: '特別 👑' };
function renderQuests() {
  $$('#questTabs button').forEach(b => {
    const n = QUESTS.filter(q => q.cat === b.dataset.q && qState(q) === 'ready').length;
    b.classList.toggle('on', b.dataset.q === questTab);
    b.textContent = QLABEL[b.dataset.q] + (n ? ` (${n})` : '');
  });
  const ord = { ready: 0, doing: 1, claimed: 2 };
  const list = QUESTS.filter(q => q.cat === questTab).sort((a, b) => ord[qState(a)] - ord[qState(b)]);
  $('#questList').innerHTML = list.map(q => {
    const st = qState(q), p = Math.max(0, Math.min(q.p(), q.g));
    return `<div class="quest ${st === 'claimed' ? 'done' : ''}">
      <div class="qi">${q.i}</div>
      <div class="qb"><b>${q.t}</b>
        <div class="progress"><i style="width:${p / q.g * 100}%"></i></div>
        <div class="rw">報酬：${rewardText(q.r)}　<span class="muted">${p}/${q.g}</span></div></div>
      ${st === 'ready' ? `<button class="btn small ${q.r.p ? 'red' : ''}" data-claim="${q.id}">受け取る</button>`
        : st === 'claimed' ? '<span class="muted">達成済</span>' : '<span class="muted">挑戦中</span>'}
    </div>`;
  }).join('');
}
$('#questTabs').addEventListener('click', e => {
  const b = e.target.closest('button'); if (!b) return; SFX.click(); questTab = b.dataset.q; renderQuests();
});
$('#questList').addEventListener('click', e => {
  const b = e.target.closest('[data-claim]'); if (!b) return;
  const q = QUESTS.find(x => x.id === b.dataset.claim); if (qState(q) !== 'ready') return;
  if (q.cat === 'daily') S.daily.claimed[q.id] = 1;
  else if (q.repeat) S.repBase += q.g;
  else S.claimed[q.id] = 1;
  S.normal += q.r.n || 0; S.prem += q.r.p || 0; S.hour += q.r.h || 0; S.star += q.r.st || 0; S.coins += q.r.c || 0;
  save(); SFX.get(); toast(`🎁 ${rewardText(q.r)} をゲット！`); render();
});
let lastReady = 0;
function checkQuestToast() {
  const n = QUESTS.filter(q => qState(q) === 'ready').length;
  if (n > lastReady) toast('📜 クエスト達成！報酬を受け取ろう');
  lastReady = n; render();
}

// ---------- 図鑑 ----------
let bookFilter = 'all';
$('#bookFilter').innerHTML = '<button data-f="all" class="on">すべて</button>' + ['SSR', 'SR', 'R', 'N'].map(r => `<button data-f="${r}">${r}</button>`).join('') +
  '<button data-f="awk">覚醒</button><button data-f="item">どうぐ</button>' + [4, 3, 2, 1].map(s => `<button data-f="s${s}">${SERIES[s]}</button>`).join('');
function renderBook() {
  const f = bookFilter;
  const list = CARDS.filter(c => f === 'all' || c.r === f || f === 's' + c.s || (f === 'item' && c.item) || (f === 'awk' && c.from)).sort((a, b) => a.s - b.s || a.item - b.item || RORDER[b.r] - RORDER[a.r]);
  $('#bookGrid').innerHTML = list.map(c => cardHTML(c.id, { locked: !owned(c.id), count: owned(c.id) > 1 ? owned(c.id) : 0, size: 'sm' })).join('');
  const k = kinds();
  $('#compRate').textContent = `${k}/${CARDS.length}`; $('#compBar').style.width = k / CARDS.length * 100 + '%';
  $('#bookSeries').textContent = [1, 2, 3, 4].map(s => `${SERIES[s]} ${kinds(c => c.s === s)}/${CARDS.filter(c => c.s === s).length}`).join(' ・ ');
  $$('#bookFilter button').forEach(b => b.classList.toggle('on', b.dataset.f === f));
}
$('#bookFilter').addEventListener('click', e => {
  const b = e.target.closest('button'); if (!b) return; SFX.click(); bookFilter = b.dataset.f; renderBook();
});
$('#bookGrid').addEventListener('click', e => {
  const c = e.target.closest('.card'); if (!c) return;
  if (!owned(c.dataset.id)) { toast('まだ持っていないカードです'); return; }
  showDetail(c.dataset.id);
});

// ---------- デッキ ----------
const deckCount = d => Object.values(d.cards).reduce((a, b) => a + b, 0);
function deckValid() {
  return deckCount(S.myDeck) === 20 && S.myDeck.types.length > 0 && Object.keys(S.myDeck.cards).some(isBasic) && Object.entries(S.myDeck.cards).every(([id, n]) => n <= Math.min(2, owned(id)));
}
function suggestTypes(cards) {
  const sc = {};
  for (const [id, n] of Object.entries(cards)) for (const a of CMAP[id].atks) for (const e of a.cost) if (e !== 'any') sc[e] = (sc[e] || 0) + n;
  return Object.entries(sc).sort((a, b) => b[1] - a[1]).slice(0, 2).map(x => x[0]);
}
function renderDeck() {
  const d = S.myDeck, n = deckCount(d);
  $('#deckCount').textContent = n;
  $('#deckCount').style.color = n === 20 ? '#7dffa0' : 'var(--gold)';
  $('#typeSel').innerHTML = Object.keys(EL).map(e => `<button data-t="${e}" class="${d.types.includes(e) ? 'on' : ''}">${EL[e].i}${EL[e].n}</button>`).join('') +
    '<button data-t="auto">おすすめ</button>';
  $('#deckMsg').textContent = deckValid() ? '✅ デッキ完成！バトルで「マイデッキ」が使えます。'
    : totalCards() < 20 ? 'カードがまだ足りません（20枚必要）。それまではバトルでレンタルデッキが使えます。'
    : !d.types.length && n === 20 ? 'エネルギータイプを選んでね。' : `あと${20 - n}枚えらんでね。`;
  const list = CARDS.filter(c => owned(c.id)).sort((a, b) => a.item - b.item || (a.el || '').localeCompare(b.el || '') || RORDER[b.r] - RORDER[a.r]);
  $('#deckList').innerHTML = list.length ? list.map(c => {
    const k = d.cards[c.id] || 0, max = Math.min(2, owned(c.id));
    return `<div class="drow">${cardHTML(c.id, { size: 'sm' })}
      <div class="stepper"><button data-m="${c.id}" ${k ? '' : 'disabled'} aria-label="減らす">−</button><b>${k}</b><button data-p="${c.id}" ${k < max && n < 20 ? '' : 'disabled'} aria-label="増やす">＋</button></div></div>`;
  }).join('') : '<span class="muted">カードを持っていません。パックを開けよう！</span>';
}
$('#deckList').addEventListener('click', e => {
  const p = e.target.closest('[data-p]'), m = e.target.closest('[data-m]'), c = e.target.closest('.card');
  const d = S.myDeck;
  if (p) { d.cards[p.dataset.p] = (d.cards[p.dataset.p] || 0) + 1; SFX.click(); }
  else if (m) { d.cards[m.dataset.m]--; if (!d.cards[m.dataset.m]) delete d.cards[m.dataset.m]; SFX.click(); }
  else { if (c) showDetail(c.dataset.id); return; }
  if (!d.types.length && deckCount(d) === 20) d.types = suggestTypes(d.cards);
  save(); renderDeck(); checkQuestToast();
});
$('#typeSel').addEventListener('click', e => {
  const b = e.target.closest('button'); if (!b) return; const d = S.myDeck;
  if (b.dataset.t === 'auto') d.types = suggestTypes(d.cards);
  else if (d.types.includes(b.dataset.t)) d.types = d.types.filter(x => x !== b.dataset.t);
  else { d.types.push(b.dataset.t); if (d.types.length > 2) d.types.shift(); }
  SFX.click(); save(); renderDeck(); checkQuestToast();
});
$('#deckClear').onclick = () => { S.myDeck = { cards: {}, types: [] }; save(); renderDeck(); };
$('#deckAuto').onclick = () => {
  const sc = {};
  CARDS.forEach(c => { if (owned(c.id) && !c.item) sc[c.el] = (sc[c.el] || 0) + Math.min(2, owned(c.id)) * (1 + RORDER[c.r]); });
  const types = Object.entries(sc).sort((a, b) => b[1] - a[1]).slice(0, 2).map(x => x[0]);
  const pool = CARDS.filter(c => owned(c.id) && isBasic(c.id)).sort((a, b) => (types.includes(b.el) - types.includes(a.el)) || RORDER[b.r] - RORDER[a.r]);
  const cards = {}; let n = 0;
  // どうぐは最大4枚まで先に入れる
  for (const c of CARDS.filter(c => owned(c.id) && c.item).sort((a, b) => RORDER[b.r] - RORDER[a.r])) { const k = Math.min(2, owned(c.id), 4 - n); if (k > 0) { cards[c.id] = k; n += k; } }
  for (const c of pool) { const k = Math.min(2, owned(c.id), 16 - n); if (k > 0) { cards[c.id] = k; n += k; } }
  for (const c of CARDS.filter(c => owned(c.id) && c.from && cards[c.from])) { const k = Math.min(2, owned(c.id), 20 - n); if (k > 0) { cards[c.id] = k; n += k; } }
  for (const c of pool) { const k = Math.min(2, owned(c.id), (cards[c.id] || 0) + 20 - n) - (cards[c.id] || 0); if (k > 0) { cards[c.id] = (cards[c.id] || 0) + k; n += k; } }
  S.myDeck = { cards, types };
  save(); SFX.get(); renderDeck(); checkQuestToast();
  toast(n === 20 ? 'おまかせでデッキを組みました' : `カードが足りず${n}枚になりました`);
};

// =========================================================
//   バトル
// =========================================================
let B = null, diff = 'easy', deckSel = 'blaze';
function renderBattleSetup() {
  $('#battleSetup').style.display = ''; $('#battleArena').style.display = 'none';
  if (deckSel === 'my' && !deckValid()) deckSel = 'blaze';
  const opts = [['my', '🃏', 'マイデッキ', deckValid() ? `${S.myDeck.types.map(t => EL[t].i).join('')} 20枚` : '未完成（デッキ画面で作ろう）'],
    ...Object.entries(RENTAL).map(([k, r]) => [k, r.i, r.n, `レンタル ${r.types.map(t => EL[t].i).join('')}`])];
  $('#deckChoice').innerHTML = opts.map(([k, i, n, sub]) => `
    <div class="panel diff ${k === deckSel ? 'on' : ''}" data-k="${k}" style="margin:0;${k === 'my' && !deckValid() ? 'opacity:.5' : ''}">
      <div class="big">${i}</div><b>${n}</b><div class="muted">${sub}</div></div>`).join('');
  $('#diffList').innerHTML = Object.entries(DIFFS).map(([k, d]) => `
    <div class="panel diff ${k === diff ? 'on' : ''}" data-d="${k}" style="margin:0">
      <div class="big">${d.i}</div><b>${d.n}</b><div class="muted">${d.cpu}</div>
      <div class="muted">勝利数 ${S.stats.dw[k]}</div></div>`).join('');
  $('#elChart').innerHTML = Object.entries(ADV).map(([a, b]) => `<span>${EL[a].i}${EL[a].n} → ${EL[b].i}${EL[b].n} に強い</span>`).join('');
}
$('#deckChoice').addEventListener('click', e => {
  const d = e.target.closest('.diff'); if (!d) return;
  if (d.dataset.k === 'my' && !deckValid()) { toast('マイデッキが未完成です'); return; }
  SFX.click(); deckSel = d.dataset.k; renderBattleSetup();
});
$('#diffList').addEventListener('click', e => {
  const d = e.target.closest('.diff'); if (!d) return; SFX.click(); diff = d.dataset.d; renderBattleSetup();
});
$('#startBattle').onclick = startBattle;

let UID = 0;
const expand = cards => Object.entries(cards).flatMap(([id, n]) => Array(n).fill(id));
function mkSide(name, cards, types) {
  let deck, hand;
  do { deck = shuffle(expand(cards)); hand = deck.slice(0, 5); } while (!hand.some(isBasic));
  deck.splice(0, 5);
  return { name, deck, hand, active: null, bench: [], points: 0, types, energy: null, retreated: false, boost: 0, guard: 0, freeRt: false };
}
const mkMon = id => ({ uid: ++UID, id, hp: CMAP[id].hp, en: [], placed: B ? B.turn : 0 });
const other = w => w === 'me' ? 'cpu' : 'me';

function startBattle() {
  const mine = deckSel === 'my' ? S.myDeck : RENTAL[deckSel];
  const dd = DIFFS[diff];
  B = {
    active: true, d: diff, turn: 0, cur: null, phase: 'setup', mode: null, busy: false, log: '', pendingNext: null,
    me: mkSide('あなた', mine.cards, mine.types),
    cpu: mkSide(dd.cpu, dd.deck, suggestTypes(dd.deck)),
  };
  S.stats.battles++; S.daily.battles++; save();
  $('#battleSetup').style.display = 'none'; $('#battleArena').style.display = '';
  const c = B.cpu, best = c.hand.filter(isBasic).sort((a, b) => CMAP[b].hp - CMAP[a].hp)[0];
  c.active = mkMon(best); c.hand.splice(c.hand.indexOf(best), 1);
  for (const id of c.hand.filter(isBasic).slice(0, 2)) { c.bench.push(mkMon(id)); c.hand.splice(c.hand.indexOf(id), 1); }
  B.log = '手札からバトル場に出す幻獣を選んでね';
  drawBattle(); window.scrollTo({ top: 0 });
}

// ---- 描画 ----
function monHTML(m, side, where) {
  const c = CMAP[m.id], ratio = m.hp / c.hp;
  const pick = B.mode && pickable(side, where, m);
  return `<div class="mon ${pick ? 'pickable' : ''}" data-uid="${m.uid}" data-side="${side}" data-where="${where}">
    ${cardHTML(m.id, { size: 'sm fc' })}
    <div class="hp ${ratio <= .3 ? 'low' : ''}">${m.hp}</div>
    <div class="hpbar"><i class="${ratio <= .3 ? 'low' : ratio <= .6 ? 'mid' : ''}" style="width:${ratio * 100}%"></i></div>
    <div class="ens">${m.en.map(e => `<i class="en ${e}">${ICON(e)}</i>`).join('')}</div></div>`;
}
function zoneHTML(side, where) {
  const s = B[side];
  if (where === 'act') return s.active ? monHTML(s.active, side, 'act') : '<div class="emptyslot"></div>';
  return [0, 1, 2].map(i => s.bench[i] ? monHTML(s.bench[i], side, 'bench') : '<div class="emptyslot"></div>').join('');
}
const ptsHTML = n => Array.from({ length: 3 }, (_, i) => `<i class="${i < n ? 'w' : ''}"></i>`).join('');
const myTurn = () => B.phase === 'play' && B.cur === 'me' && !B.busy;
function awaken(who, m, idx) {
  const s = B[who], nid = s.hand.splice(idx, 1)[0], dmg = CMAP[m.id].hp - m.hp;
  const old = CMAP[m.id].name;
  m.id = nid; m.hp = Math.max(1, CMAP[nid].hp - dmg); m.placed = B.turn;
  if (who === 'me') { S.stats.awakens = (S.stats.awakens || 0) + 1; save(); }
  B.log = `✨ ${who === 'me' ? '' : '相手の'}${old}が<b>${CMAP[nid].name}</b>に覚醒した！`;
  flash(CMAP[nid].r === 'SSR'); SFX.ssr(); drawBattle();
  const el = monEl(m); if (el) el.insertAdjacentHTML('beforeend', '<div class="dmgpop heal">覚醒！</div>');
}
function canPlay() { return (B.phase === 'setup' || (myTurn() && !B.mode)) && (!B.me.active || B.me.bench.length < 3); }
const canAwakenOn = (m, id) => !!m && !!id && CMAP[id].from === m.id && m.placed < B.turn && B.turn > 2;
function awakenTargets(who, id) { const s = B[who]; return [s.active, ...s.bench].filter(m => canAwakenOn(m, id)); }
function pickable(side, where, m) {
  if (B.mode === 'awaken') return side === 'me' && canAwakenOn(m, B.me.hand[B.pendingItem]);
  if (B.mode === 'swapOpp') return side === 'cpu' && where === 'bench';
  if (side !== 'me') return false;
  if (B.mode === 'energy') return true;
  return (B.mode === 'retreat' || B.mode === 'replace') && where === 'bench';
}
const rtCost = w => B[w].freeRt ? 0 : CMAP[B[w].active.id].rt;
const statusHTML = s => [s.boost ? `⚔️+${s.boost}` : '', s.guard ? `🛡️-${s.guard}` : '', s.freeRt ? '🪶' : ''].filter(Boolean).join(' ');
function drawBattle() {
  const me = B.me, cpu = B.cpu, act = me.active;
  let actions = '';
  if (B.phase === 'setup') {
    actions = `<button class="btn big" id="ready" ${me.active ? '' : 'disabled'}>準備完了！</button>`;
  } else if (B.mode) {
    actions = B.mode === 'replace' ? '' : '<div class="row" style="justify-content:center"><button class="btn ghost" id="cancelMode">キャンセル</button></div>';
  } else {
    const can = myTurn() && act;
    actions = act ? CMAP[act.id].atks.map((a, i) => `<button class="abtn" data-atk="${i}" ${can && canPay(act.en, a.cost) ? '' : 'disabled'}>${costHTML(a.cost)}
      <span class="an">${a.n}${a.fx ? `<small>${FX[a.fx](a.v)}</small>` : ''}</span><span class="ad">${a.d || ''}</span></button>`).join('') : '';
    const rt = act ? rtCost('me') : 0;
    actions += `<div class="arow">
      <button class="btn ghost" id="retreat" ${can && !me.retreated && me.bench.length && act.en.length >= rt ? '' : 'disabled'}>にげる ${rt ? costHTML(Array(rt).fill('any')) : ''}</button>
      <button class="btn purple" id="endTurn" ${myTurn() ? '' : 'disabled'}>ターン終了</button></div>`;
  }
  const tokOn = myTurn() && me.energy;
  document.body.classList.toggle('inbattle', !!B.active);
  $('#battleArena').innerHTML = `<div class="bt">
    <div class="binfo"><button class="surrender" id="surrender">${B.surr ? 'もう一度押すと降参' : '降参'}</button><b>${DIFFS[B.d].i} ${cpu.name} ${statusHTML(cpu)}</b><span class="muted">山札${cpu.deck.length} 手札${cpu.hand.length}</span><div class="pts">${ptsHTML(cpu.points)}</div></div>
    <div class="zone bench">${zoneHTML('cpu', 'bench')}</div>
    <div class="zone act">${zoneHTML('cpu', 'act')}</div>
    <div class="midbar">
      <span class="tn">${B.phase === 'setup' ? '準備' : `ターン${B.turn}<br>${B.cur === 'me' ? 'あなた' : '相手'}`}</span>
      <span class="lg" id="blog">${B.log}</span>
      <span class="etoken en ${me.energy || 'any'} ${tokOn ? '' : 'off'} ${B.mode === 'energy' ? 'sel' : ''}" id="etoken" title="エネルギー">${me.energy ? ICON(me.energy) : '・'}</span>
    </div>
    <div class="zone act">${zoneHTML('me', 'act')}</div>
    <div class="zone bench">${zoneHTML('me', 'bench')}</div>
    <div class="binfo"><b>あなた ${statusHTML(me)}</b><span class="muted">山札${me.deck.length} ・ エネルギー${me.types.map(t => EL[t].i).join('')}</span><div class="pts">${ptsHTML(me.points)}</div></div>
    <div class="handrow" id="hand">${me.hand.map((id, i) => cardHTML(id, { size: 'sm', cls: canPlay() ? 'can' : '', attr: ` data-h="${i}"` })).join('')}</div>
    <div class="actions">${actions}</div>
  </div>`;
}

// ---- 入力 ----
$('#battleArena').addEventListener('click', e => {
  if (!B || !B.active) return;
  const t = e.target;
  if (t.closest('#ready')) return beginPlay();
  if (t.closest('#surrender')) { if (B.surr) { B.surrendered = true; return finish('lose'); } B.surr = true; setTimeout(() => { if (B) B.surr = false; }, 3000); return drawBattle(); }
  if (t.closest('#endTurn')) { SFX.click(); return endTurn(); }
  if (t.closest('#cancelMode')) { B.mode = null; B.log = ''; return drawBattle(); }
  if (t.closest('#retreat')) { B.mode = 'retreat'; B.log = '交代するベンチの幻獣を選んでね'; SFX.click(); return drawBattle(); }
  const ab = t.closest('[data-atk]'); if (ab) { if (!ab.disabled) playerAttack(+ab.dataset.atk); return; }
  if (t.closest('#etoken')) {
    if (myTurn() && B.me.energy && B.mode !== 'replace') { B.mode = B.mode === 'energy' ? null : 'energy'; B.log = B.mode ? 'エネルギーをつける幻獣を選んでね' : ''; SFX.click(); drawBattle(); }
    return;
  }
  const h = t.closest('[data-h]');
  if (h && CMAP[h.dataset.id].from) {
    const id = h.dataset.id, base = CMAP[CMAP[id].from].name;
    if (B.phase === 'setup') { toast('覚醒カードはバトルが始まってから使えます'); return; }
    if (!myTurn() || B.mode) { if (!B.mode) showDetail(id, true); return; }
    if (B.turn <= 2) { toast('最初のターンは覚醒できません'); return; }
    if (!awakenTargets('me', id).length) { toast(`覚醒できる${base}が場にいません（出したばかりの幻獣は次の番から）`); return; }
    B.mode = 'awaken'; B.pendingItem = +h.dataset.h; B.log = `覚醒させる${base}を選んでね`; SFX.click(); return drawBattle();
  }
  if (h && !isMon(h.dataset.id)) {
    if (B.phase === 'setup') { toast('どうぐはバトルが始まってから使えます'); return; }
    if (!myTurn() || B.mode) { if (!B.mode) showDetail(h.dataset.id, true); return; }
    return useItem('me', +h.dataset.h);
  }
  if (h) {
    if (!canPlay()) { if (myTurn() && !B.mode && B.me.bench.length >= 3) toast('ベンチがいっぱいです'); else if (!B.mode) showDetail(h.dataset.id, true); return; }
    const id = B.me.hand.splice(+h.dataset.h, 1)[0];
    if (!B.me.active) B.me.active = mkMon(id); else B.me.bench.push(mkMon(id));
    SFX.flip();
    B.log = B.phase === 'setup' ? 'ベンチにも3体まで出せます。準備ができたら「準備完了！」' : `${CMAP[id].name}をベンチに出した`;
    return drawBattle();
  }
  const m = t.closest('.mon'); if (!m) return;
  const side = m.dataset.side, uid = +m.dataset.uid, s = B[side];
  const mon = s.active && s.active.uid === uid ? s.active : s.bench.find(x => x.uid === uid);
  if (!mon) return;
  if (B.mode === 'swapOpp' && side === 'cpu' && m.dataset.where === 'bench') {
    const o = B.cpu, idx = o.bench.indexOf(mon), old = o.active;
    o.bench[idx] = old; o.active = mon; B.mode = null;
    consumeItem('me', B.pendingItem); B.pendingItem = null;
    B.log = `交代の巻物！相手の${CMAP[mon.id].name}がバトル場に出てきた`; SFX.flip(); return drawBattle();
  }
  if (B.mode === 'awaken' && side === 'me') {
    if (!canAwakenOn(mon, B.me.hand[B.pendingItem])) return;
    const idx = B.pendingItem; B.mode = null; B.pendingItem = null;
    awaken('me', mon, idx); return;
  }
  if (B.mode && side === 'me') {
    if (B.mode === 'energy') {
      mon.en.push(B.me.energy); B.me.energy = null; B.mode = null;
      B.log = `${CMAP[mon.id].name}にエネルギーをつけた`; SFX.energy(); return drawBattle();
    }
    if ((B.mode === 'retreat' || B.mode === 'replace') && m.dataset.where === 'bench') {
      const old = s.active, idx = s.bench.indexOf(mon), was = B.mode;
      if (was === 'retreat') { old.en.splice(0, rtCost('me')); s.retreated = true; s.bench[idx] = old; }
      else s.bench.splice(idx, 1);
      s.active = mon; B.mode = null;
      B.log = `${CMAP[mon.id].name}がバトル場に出た！`; SFX.flip(); drawBattle();
      if (was === 'replace') { B.busy = false; const n = B.pendingNext; B.pendingNext = null; setTimeout(() => startTurn(n), 500); }
    }
    return;
  }
  if (!B.mode) showDetail(mon.id, true);
});

// ---- 進行 ----
function beginPlay() {
  if (!B.me.active) return;
  B.phase = 'play'; B.busy = true;
  const first = Math.random() < .5 ? 'me' : 'cpu';
  drawBattle();
  modal(`<div class="coin">🪙</div><h2>${first === 'me' ? 'あなたが先攻！' : '相手が先攻！'}</h2><div class="muted">先攻の最初のターンはエネルギーをつけられません</div>`);
  SFX.flip();
  setTimeout(() => { $('#ovModal').classList.remove('on'); $('#ovModal').innerHTML = ''; B.busy = false; startTurn(first); }, 1600);
}
function startTurn(who) {
  if (!B || !B.active) return;
  B.turn++; B.cur = who; const s = B[who];
  s.retreated = false; s.boost = 0; s.guard = 0; s.freeRt = false; B[other(who)].boost = 0;
  if (B.turn > 40) return finish('draw');
  if (s.deck.length) s.hand.push(s.deck.shift());
  s.energy = B.turn === 1 ? null : rnd(s.types.length ? s.types : Object.keys(EL));
  B.log = who === 'me' ? 'あなたのターン！' + (s.energy ? '<br>右のエネルギーをタップしてつけよう' : '') : '相手のターン…';
  drawBattle();
  if (who === 'cpu') cpuTurn();
}
function endTurn() {
  if (!myTurn()) return;
  B.me.energy = null; B.mode = null;
  startTurn('cpu');
}
function canPay(en, cost) {
  const pool = [...en];
  for (const c of cost) if (c !== 'any') { const i = pool.indexOf(c); if (i < 0) return false; pool.splice(i, 1); }
  return pool.length >= cost.filter(c => c === 'any').length;
}
const monEl = m => document.querySelector(`.mon[data-uid="${m.uid}"]`);
function pop(m, text, heal) {
  const el = monEl(m); if (!el) return;
  el.insertAdjacentHTML('beforeend', `<div class="dmgpop ${heal ? 'heal' : ''}">${text}</div>`);
  if (!heal) { el.classList.remove('hit'); void el.offsetWidth; el.classList.add('hit'); }
}
async function doAttack(who, i) {
  const s = B[who], o = B[other(who)], atk = s.active, def = o.active, a = CMAP[atk.id].atks[i];
  B.busy = true; B.mode = null;
  B.log = `${who === 'me' ? '' : '相手の'}${CMAP[atk.id].name}の<b>${a.n}</b>！`; drawBattle();
  const ael = monEl(atk); if (ael) ael.classList.add(who === 'me' ? 'atk-me' : 'atk-cpu');
  await sleep(450);
  let dmg = a.d; const notes = [];
  if (a.fx === 'coin') { const head = Math.random() < .5; notes.push(head ? '🪙オモテ！' : '🪙ウラ'); if (head) dmg += a.v; }
  if (dmg > 0 && weakOf(CMAP[def.id].el) === CMAP[atk.id].el) { dmg += 20; notes.push('弱点！+20'); }
  if (dmg > 0 && s.boost) { dmg += s.boost; notes.push(`覚醒+${s.boost}`); }
  if (dmg > 0 && o.guard) { dmg = Math.max(0, dmg - o.guard); notes.push(`守り-${o.guard}`); }
  if (dmg > 0) { def.hp = Math.max(0, def.hp - dmg); SFX.hit(); }
  const hurt = [];
  const sv = Math.max(0, (a.v || 0) - o.guard);
  if (a.fx === 'snipe' && sv) o.bench.forEach(m => { m.hp = Math.max(0, m.hp - sv); hurt.push(m); });
  if (a.fx === 'heal') atk.hp = Math.min(CMAP[atk.id].hp, atk.hp + a.v);
  if (a.fx === 'healAll') [s.active, ...s.bench].forEach(m => m.hp = Math.min(CMAP[m.id].hp, m.hp + a.v));
  if (a.fx === 'draw') for (let k = 0; k < a.v && s.deck.length; k++) s.hand.push(s.deck.shift());
  if (a.fx === 'discard') atk.en.splice(0, a.v);
  B.log = `${who === 'me' ? '' : '相手の'}${CMAP[atk.id].name}の<b>${a.n}</b>！ ${dmg ? dmg + 'ダメージ ' : ''}${notes.join(' ')}`;
  drawBattle();
  if (dmg > 0) pop(def, '-' + dmg);
  hurt.forEach(m => pop(m, '-' + sv));
  if (a.fx === 'heal') { pop(atk, '+' + a.v, true); SFX.heal(); }
  if (a.fx === 'healAll') { [s.active, ...s.bench].forEach(m => pop(m, '+' + a.v, true)); SFX.heal(); }
  if (a.fx === 'draw') toast(`${who === 'me' ? '' : '相手が'}${a.v}枚ドロー`);
  await sleep(1000);
  // きぜつ判定
  const kos = [def, ...o.bench].filter(m => m && m.hp <= 0);
  kos.forEach(m => { const el = monEl(m); if (el) el.classList.add('ko'); });
  if (kos.length) await sleep(650);
  let gained = 0;
  for (const m of kos) {
    gained += ptsOf(m.id);
    if (who === 'me') { S.stats.kos++; S.daily.kos++; }
    if (o.active === m) o.active = null; else o.bench = o.bench.filter(x => x !== m);
  }
  s.points += gained;
  if (kos.length) { B.log = `${kos.map(m => CMAP[m.id].name).join('・')}をたおした！ ${who === 'me' ? 'あなた' : '相手'}に+${gained}ポイント`; save(); }
  if (s.points >= 3 || (!o.active && !o.bench.length)) { drawBattle(); await sleep(600); return finish(who === 'me' ? 'win' : 'lose'); }
  if (!o.active) {
    if (who === 'me') { cpuReplace(); drawBattle(); await sleep(800); }
    else {
      B.mode = 'replace'; B.pendingNext = 'me'; B.busy = false; B.cur = 'me';
      B.log += '<br>ベンチからバトル場に出す幻獣を選んでね';
      return drawBattle(); // 選択後に自分のターンへ
    }
  }
  B.busy = false;
  drawBattle();
  await sleep(400);
  if (who === 'me') { B.me.energy = null; startTurn('cpu'); } else startTurn('me');
}
function playerAttack(i) {
  if (!myTurn() || !B.me.active) return;
  if (!canPay(B.me.active.en, CMAP[B.me.active.id].atks[i].cost)) return;
  doAttack('me', i);
}

// ---- どうぐ ----
function consumeItem(who, idx) {
  const s = B[who], id = s.hand.splice(idx, 1)[0];
  if (who === 'me') { S.stats.items = (S.stats.items || 0) + 1; S.daily.items = (S.daily.items || 0) + 1; save(); }
  return id;
}
// 使えない理由（使えるなら空文字）
function itemBlock(who, id) {
  const s = B[who], o = B[other(who)], c = CMAP[id], a = s.active;
  switch (c.fx) {
    case 'healAct': return !a || a.hp >= CMAP[a.id].hp ? 'HPが減っていません' : '';
    case 'healAll': return [a, ...s.bench].every(m => !m || m.hp >= CMAP[m.id].hp) ? 'HPが減っている幻獣がいません' : '';
    case 'freeRt': return s.freeRt ? 'もう使っています' : !s.bench.length ? 'ベンチに幻獣がいません' : '';
    case 'draw': return !s.deck.length ? '山札がありません' : '';
    case 'energy': return !a ? 'バトル場に幻獣がいません' : '';
    case 'guard': return s.guard ? 'もう使っています' : '';
    case 'swap': return !o.bench.length ? '相手のベンチに幻獣がいません' : '';
    case 'boost': return s.boost ? 'もう使っています' : '';
  }
  return '';
}
function applyItem(who, idx) {
  const s = B[who], id = s.hand[idx], c = CMAP[id], a = s.active;
  consumeItem(who, idx);
  const name = (who === 'me' ? '' : '相手は') + c.name + 'を使った！';
  let healed = [];
  if (c.fx === 'healAct') { a.hp = Math.min(CMAP[a.id].hp, a.hp + c.v); healed = [a]; }
  if (c.fx === 'healAll') { healed = [a, ...s.bench].filter(Boolean); healed.forEach(m => m.hp = Math.min(CMAP[m.id].hp, m.hp + c.v)); }
  if (c.fx === 'freeRt') s.freeRt = true;
  if (c.fx === 'draw') for (let k = 0; k < c.v && s.deck.length; k++) s.hand.push(s.deck.shift());
  if (c.fx === 'energy') for (let k = 0; k < c.v; k++) a.en.push(rnd(s.types.length ? s.types : Object.keys(EL)));
  if (c.fx === 'guard') s.guard = c.v;
  if (c.fx === 'boost') s.boost = c.v;
  B.log = name + '<br><span class="muted">' + itemText(c) + '</span>';
  drawBattle(); SFX.get();
  healed.forEach(m => pop(m, '+' + c.v, true));
}
function useItem(who, idx) {
  const id = B[who].hand[idx], why = itemBlock(who, id);
  if (why) { toast(`${CMAP[id].name}：${why}`); return; }
  if (CMAP[id].fx === 'swap' && who === 'me') {
    B.mode = 'swapOpp'; B.pendingItem = idx; B.log = '交代の巻物：相手のベンチから、バトル場に出す幻獣を選んでね'; SFX.click(); return drawBattle();
  }
  applyItem(who, idx);
}
async function cpuItems(phase) {
  const c = B.cpu, me = B.me;
  for (let guard = 0; guard < 6; guard++) {
    const idx = c.hand.findIndex(id => {
      if (isMon(id) || itemBlock('cpu', id)) return false;
      const x = CMAP[id], a = c.active;
      if (phase === 'pre') {
        if (x.fx === 'healAct') return a.hp <= CMAP[a.id].hp - x.v;
        if (x.fx === 'healAll') return [a, ...c.bench].reduce((t, m) => t + CMAP[m.id].hp - m.hp, 0) >= 40;
        if (x.fx === 'draw') return c.hand.length <= 4;
        if (x.fx === 'energy') { const big = CMAP[a.id].atks[1]; return !canPay(a.en, big.cost); }
        if (x.fx === 'guard') return B.d !== 'easy';
        if (x.fx === 'freeRt') return a.hp <= 30 && c.bench.length && B.d !== 'easy';
      } else {
        if (x.fx === 'boost') return true;
        if (x.fx === 'swap') return me.bench.some(m => m.hp <= 60 && me.active.hp > 60);
      }
      return false;
    });
    if (idx < 0) return;
    const id = c.hand[idx];
    if (CMAP[id].fx === 'swap') {
      consumeItem('cpu', idx);
      const tgt = [...me.bench].sort((p, q) => p.hp - q.hp)[0], ti = me.bench.indexOf(tgt);
      me.bench[ti] = me.active; me.active = tgt;
      B.log = `相手は交代の巻物を使った！ あなたの${CMAP[tgt.id].name}がバトル場に引きずり出された`;
      drawBattle(); SFX.flip();
    } else applyItem('cpu', idx);
    await sleep(900);
  }
}

// ---- CPU ----
function cpuReplace() {
  const c = B.cpu; if (!c.bench.length) return;
  const best = [...c.bench].sort((a, b) => (b.en.length * 30 + b.hp) - (a.en.length * 30 + a.hp))[0];
  c.bench.splice(c.bench.indexOf(best), 1); c.active = best;
  B.log += `<br>相手は${CMAP[best.id].name}をバトル場に出した`;
}
async function cpuTurn() {
  const c = B.cpu, me = B.me;
  B.busy = true; await sleep(900);
  if (!B.active) return;
  c.hand.sort((a, b) => RORDER[CMAP[b].r] - RORDER[CMAP[a].r]);
  let mi;
  while (c.bench.length < 3 && (mi = c.hand.findIndex(isBasic)) >= 0) {
    c.bench.push(mkMon(c.hand.splice(mi, 1)[0])); B.log = '相手はベンチに幻獣を出した'; drawBattle(); SFX.flip(); await sleep(450);
  }
  for (let k = 0; k < c.hand.length; k++) {
    const id = c.hand[k]; if (!CMAP[id].from) continue;
    const t = awakenTargets('cpu', id)[0];
    if (t) { awaken('cpu', t, k); await sleep(1000); k = -1; }
  }
  await cpuItems('pre');
  // にげる：HPが少なく、ベンチにもっと元気なのがいるとき（初級はしない）
  let act = c.active; const rt = rtCost('cpu');
  if (B.d !== 'easy' && act.hp <= 30 && c.bench.length && act.en.length >= rt) {
    const best = [...c.bench].sort((a, b) => b.hp - a.hp)[0];
    if (best.hp > act.hp * 2) {
      act.en.splice(0, rt); c.bench[c.bench.indexOf(best)] = act; c.active = best; act = best;
      B.log = `相手は${CMAP[best.id].name}に交代した`; drawBattle(); SFX.flip(); await sleep(700);
    }
  }
  // エネルギー：バトル場の大技がまだ打てないならバトル場、打てるならベンチ
  if (c.energy) {
    const big = CMAP[act.id].atks[CMAP[act.id].atks.length - 1];
    let target = act;
    if (canPay(act.en, big.cost) && c.bench.length) target = [...c.bench].sort((x, y) => y.en.length - x.en.length || CMAP[y.id].hp - CMAP[x.id].hp)[0];
    target.en.push(c.energy); c.energy = null;
    B.log = `相手は${CMAP[target.id].name}にエネルギーをつけた`; drawBattle(); SFX.energy(); await sleep(700);
  }
  if (!B.active) return;
  act = c.active;
  const atks = CMAP[act.id].atks.map((x, i) => ({ x, i })).filter(o => canPay(act.en, o.x.cost));
  if (atks.length) await cpuItems('atk');
  if (atks.length) {
    const lowHp = act.hp <= CMAP[act.id].hp * .4;
    const score = o => o.x.d + (o.x.fx === 'coin' ? o.x.v / 2 : 0) + ((o.x.fx === 'heal' || o.x.fx === 'healAll') && lowHp ? o.x.v : 0) + (o.x.fx === 'snipe' ? o.x.v * me.bench.length : 0);
    atks.sort((p, q) => score(q) - score(p));
    const pick = (B.d === 'easy' && Math.random() < .35) ? atks[atks.length - 1] : atks[0];
    return doAttack('cpu', pick.i);
  }
  B.log = '相手はターンを終えた'; B.busy = false; drawBattle(); await sleep(500);
  startTurn('me');
}

function finish(res) {
  if (!B.active) return;
  B.active = false; B.busy = true;
  document.body.classList.remove('inbattle');
  const firstWin = res === 'win' && !S.daily.wins;
  const coin = B.surrendered ? 0 : res === 'win' ? COIN_WIN[B.d] + (firstWin ? 50 : 0) : 10;
  S.coins += coin; S.daily.coins = (S.daily.coins || 0) + coin; S.stats.coinsEarned = (S.stats.coinsEarned || 0) + coin;
  if (res === 'win') { S.stats.wins++; S.daily.wins++; S.stats.dw[B.d]++; S.star += 1; SFX.win(); } else if (res === 'lose') SFX.lose();
  save();
  if (coin) setTimeout(() => SFX.get(), 700);
  modal(`<div class="result ${res === 'win' ? '' : 'lose'}">${{ win: 'VICTORY!', lose: 'DEFEAT…', draw: 'DRAW' }[res]}</div>
    <div style="font-size:20px;font-weight:900">${B.me.points} − ${B.cpu.points}</div>
    ${coin ? `<div class="coinpop">🪙 +${coin}</div>${firstWin ? '<div class="muted">今日はじめての勝利ボーナス +50！</div>' : ''}` : ''}
    <div class="muted" style="margin:8px 0">${res === 'win' ? '勝利ボーナス：星のかけら×1 ✦' : res === 'draw' ? 'ターン数の上限に達しました。' : 'エネルギーのつけ方や弱点を考えてみよう！'}</div>
    <div class="row" style="justify-content:center;margin-top:10px">
      <button class="btn purple" id="again" data-close>もう一度</button>
      <button class="btn" id="toQuest" data-close>クエストへ</button>
      <button class="btn ghost" id="back" data-close>もどる</button></div>`);
  $('#again').addEventListener('click', () => setTimeout(startBattle, 0));
  $('#toQuest').addEventListener('click', () => setTimeout(() => go('quest'), 0));
  checkQuestToast();
}

// ---------- ショップ ----------
const PRICE = { normal: 100, premium: 300 };
const COIN_WIN = { easy: 30, mid: 50, hard: 80 };
const SELL = { N: 5, R: 15, SR: 40, SSR: 100 };
const EXCH = { N: 60, R: 150, SR: 400, SSR: 1000 };
const SHOP_ITEMS = [
  { id: 'normal',  ic: '<img src="img/pack.webp" alt="">',  n: '通常パック',       d: 'カード5枚。すぐに開けられます', c: PRICE.normal, buy: () => buyPack('normal') },
  { id: 'premium', ic: '<img src="img/pack2.webp" alt="">', n: 'プレミアムパック', d: 'レアが出やすい5枚入り',          c: PRICE.premium, buy: () => buyPack('premium') },
  { id: 'hour1',   ic: '⏳',  n: '砂時計 ×1',  d: 'パックの時間を1時間短縮', c: 20,  buy: () => { S.hour += 1; } },
  { id: 'hour5',   ic: '⏳',  n: '砂時計 ×5',  d: 'まとめ買いでおトク',      c: 90,  buy: () => { S.hour += 5; } },
  { id: 'star1',   ic: '✦',   n: '星のかけら ×1', d: '星詠みのくじに使います', c: 40,  buy: () => { S.star += 1; } },
  { id: 'star3',   ic: '✦',   n: '星のかけら ×3', d: 'まとめ買いでおトク',     c: 110, buy: () => { S.star += 3; } },
];
function shopDay() {
  if (S.shop.date !== today()) {
    const pool = CARDS.filter(c => c.r === 'R' || c.r === 'SR');
    S.shop = { date: today(), bought: {}, card: rnd(pool).id };
  }
}
function dailyItems() {
  shopDay();
  const c = CMAP[S.shop.card];
  return [
    { id: 'd_free',  ic: '🎁', n: 'まいにちプレゼント', d: '1日1回コインがもらえる',  c: 0,  give: 30, buy: () => { S.coins += 30; } },
    { id: 'd_pack',  ic: '<img src="img/pack.webp" alt="">', n: '通常パック 半額', d: '1日1回だけ', c: 50, buy: () => buyPack('normal') },
    { id: 'd_card',  ic: `<img src="img/cards/${c.id}.jpg" alt="" style="border-radius:6px">`, n: `${c.name}`, d: `きょうのカード（${c.r}）`, c: Math.round(EXCH[c.r] / 2), buy: () => { addCards([c.id]); toast(`🃏 ${c.name}をゲット！`); } },
  ];
}
function shopItemHTML(it, daily) {
  const sold = daily && S.shop.bought[it.id];
  const label = sold ? '購入ずみ' : it.c ? `🪙 ${it.c}` : 'もらう';
  return `<div class="shopitem ${sold ? 'sold' : ''}">${daily && !sold && it.c ? '<span class="tag">おトク</span>' : ''}
    <div class="ic">${it.ic}</div><b>${it.n}</b><small>${it.d}</small>
    <button class="btn ${it.c > S.coins ? 'ghost' : ''} small" data-buy="${it.id}" ${sold || it.c > S.coins ? 'disabled' : ''}>${label}</button></div>`;
}
function buyPack(type, again) {
  const price = PRICE[type];
  if (S.coins < price) { toast('コインが足りません'); return false; }
  S.coins -= price; S.stats.bought = (S.stats.bought || 0) + 1; save();
  if (again) { $('#ovOpen').classList.remove('on'); }
  openPack(type, 'coin');
  return true;
}
let exFilter = 'SSR';
$('#exFilter').innerHTML = ['SSR', 'SR', 'R', 'N'].map(r => `<button data-f="${r}">${r}（🪙${EXCH[r]}）</button>`).join('');
function renderShop() {
  shopDay();
  $('#shopCoin').textContent = S.coins;
  $('#shopDaily').innerHTML = dailyItems().map(it => shopItemHTML(it, true)).join('');
  $('#shopList').innerHTML = SHOP_ITEMS.map(it => shopItemHTML(it)).join('');
  $$('#exFilter button').forEach(b => b.classList.toggle('on', b.dataset.f === exFilter));
  $('#exGrid').innerHTML = CARDS.filter(c => c.r === exFilter).sort((a, b) => owned(a.id) - owned(b.id)).map(c => {
    const full = owned(c.id) >= 2;
    return `<div class="exwrap ${full ? 'max' : ''}" data-ex="${c.id}">${cardHTML(c.id, { size: 'sm' })}<span class="price">${full ? `所持${owned(c.id)}` : `🪙${EXCH[c.r]}`}</span></div>`;
  }).join('');
  const dup = sellable(), total = dup.reduce((a, [id, k]) => a + k * SELL[CMAP[id].r], 0), cnt = dup.reduce((a, [, k]) => a + k, 0);
  $('#sellBox').innerHTML = cnt ? `<div class="summary" style="margin-bottom:10px">${dup.slice(0, 8).map(([id, k]) => `<div class="exwrap">${cardHTML(id, { size: 'sm' })}<span class="price">×${k}</span></div>`).join('')}</div>
    <div class="row" style="justify-content:center"><button class="btn purple" id="sellAll">${cnt}枚を 🪙${total} にする</button></div>`
    : '<div class="muted" style="text-align:center">3枚以上持っているカードはありません</div>';
  if (cnt) $('#sellAll').onclick = sellAll;
}
const sellable = () => Object.entries(S.cards).filter(([id, k]) => CMAP[id] && k > 2).map(([id, k]) => [id, k - 2]);
let sellArm = 0;
function sellAll() {
  if (Date.now() - sellArm > 4000) { sellArm = Date.now(); $('#sellAll').textContent = 'もう一度押すと交換'; return; }
  let total = 0;
  for (const [id, k] of sellable()) { total += k * SELL[CMAP[id].r]; S.cards[id] = 2; }
  S.coins += total; save(); SFX.get(); toast(`🪙 ${total}コインになりました！`); render();
}
$('#s-shop').addEventListener('click', e => {
  const b = e.target.closest('[data-buy]');
  if (b && !b.disabled) {
    const id = b.dataset.buy, daily = dailyItems().find(x => x.id === id), it = daily || SHOP_ITEMS.find(x => x.id === id);
    if (daily && S.shop.bought[id]) return;
    if (S.coins < it.c) return toast('コインが足りません');
    if (it.id === 'normal' || it.id === 'premium') { SFX.click(); return buyPack(it.id); }
    S.coins -= it.c;
    if (daily) S.shop.bought[id] = 1;
    if (id === 'd_pack') { S.stats.bought = (S.stats.bought || 0) + 1; save(); return openPack('normal', 'coin'); }
    it.buy(); save(); SFX.get();
    if (id !== 'd_card') toast(it.c ? `🛒 ${it.n}を買いました` : '🎁 コイン30枚をもらいました！');
    return render();
  }
  const f = e.target.closest('#exFilter button');
  if (f) { SFX.click(); exFilter = f.dataset.f; return renderShop(); }
  const x = e.target.closest('[data-ex]');
  if (x) return exchangeModal(x.dataset.ex);
});
function exchangeModal(id) {
  const c = CMAP[id], price = EXCH[c.r], full = owned(id) >= 2;
  modal(`<div class="tilt" id="tilt">${cardHTML(id, { size: 'lg', holo: true })}</div>
    <h3 style="margin:12px 0 4px">${c.name} <span class="rb ${c.r}">${c.r}</span></h3>
    <div class="muted">所持 ${owned(id)}枚 ・ もっているコイン 🪙${S.coins}</div>
    <div class="row" style="justify-content:center;margin-top:14px">
      <button class="btn purple" id="doEx" ${S.coins < price ? 'disabled' : ''}>🪙${price}で交換する</button>
      <button class="btn ghost" data-close>やめる</button></div>
    ${full ? '<div class="muted" style="margin-top:8px">※もう2枚持っています（デッキには2枚まで入れられます）</div>' : ''}`);
  tiltSetup();
  $('#doEx').onclick = () => {
    if (S.coins < price) return;
    S.coins -= price; addCards([id]); S.stats.bought = S.stats.bought || 0; save();
    $('#ovModal').classList.remove('on'); $('#ovModal').innerHTML = '';
    flash(c.r === 'SSR'); c.r === 'SSR' ? SFX.ssr() : SFX.rare(); toast(`🃏 ${c.name}を手に入れた！`); render();
  };
}

// ---------- その他 ----------
$('#btnSound').onclick = () => { S.sound = !S.sound; save(); render(); SFX.click(); };
let resetArm = 0;
$('#btnReset').onclick = () => {
  if (Date.now() - resetArm > 4000) { resetArm = Date.now(); $('#btnReset').textContent = 'もう一度押すとリセット'; toast('本当に消す場合はもう一度押してください'); return; }
  try { localStorage.removeItem(KEY); localStorage.removeItem(OLDKEY); } catch (e) { /* ignore */ }
  location.reload();
};
function dailyCheck() {
  const t = today();
  if (S.stats.lastLogin !== t) {
    S.stats.lastLogin = t; S.stats.loginDays++;
    S.daily = { date: t, battles: 0, wins: 0, packs: 0, kos: 0, coins: 0, claimed: {} };
  }
}
function welcome() {
  const first = !S.started;
  S.started = true; S.v2 = true;
  if (first) { S.normal += 3; S.prem += 1; }
  S.hour += 6; S.star += 3;
  S.packBase = Date.now() - PACK_INTERVAL * PACK_MAX;
  save();
  modal(`<h2 style="margin:4px 0">${first ? 'ようこそ、幻獣テイマー！' : '幻獣覚醒がパワーアップ！'}</h2>
    <div class="muted">${first ? 'はじめてのプレゼントを受け取ってね' : `新しい幻獣が加わって全${CARDS.length}種に！ 本格バトルや星詠みのくじも登場。`}</div>
    <div class="summary" style="margin:14px auto">${['phoenix', 'kitsune', 'thunder_dragon'].map(id => cardHTML(id, { size: 'sm' })).join('')}</div>
    <div>${first ? '🎴 通常パックチケット×3　👑 プレミアム×1<br>' : ''}🪙 コイン×300　⏳ 砂時計×6　✦ 星のかけら×3<br>パック2つ分がすぐ開けられます！</div>
    <button class="btn" style="margin-top:14px" data-close>はじめる！</button>`);
}

function v3notice() {
  S.v3 = true; S.normal += 2; save();
  modal(`<h2 style="margin:4px 0">第4弾が登場！</h2>
    <div class="muted">新しい幻獣8種、幻獣が強い姿になる「覚醒カード」8種、バトルで使える「どうぐカード」8種が加わりました。</div>
    <div class="summary" style="margin:14px auto">${['jukai_dragon', 'a_white_dragon', 'i_crystal'].map(id => cardHTML(id, { size: 'sm' })).join('')}</div>
    <div>記念に 🎴 通常パックチケット×2 をプレゼント！</div>
    <button class="btn" style="margin-top:14px" data-close>OK</button>`);
}
function v4notice() {
  S.v4 = true; S.coins += 300; save();
  modal(`<h2 style="margin:4px 0">🪙 ショップがオープン！</h2>
    <div class="muted">バトルをするとコインがもらえるようになりました。コインでパックや砂時計を買ったり、ほしいカードと交換したりできます。カードの絵もきれいになりました。</div>
    <div class="coinpop">🪙 +300</div>
    <div>オープン記念にコイン300枚をプレゼント！</div>
    <div class="row" style="justify-content:center;margin-top:14px"><button class="btn purple" id="toShop" data-close>ショップへ</button><button class="btn" data-close>OK</button></div>`);
  $('#toShop').addEventListener('click', () => setTimeout(() => go('shop'), 0));
}
dailyCheck();
if (!S.v2) { S.v3 = S.v4 = true; S.coins += 300; welcome(); } else if (!S.v3) { S.v4 = true; S.coins += 300; v3notice(); } else if (!S.v4) v4notice();
save();
lastReady = QUESTS.filter(q => qState(q) === 'ready').length;
render();
setInterval(() => {
  if (current === 'home') {
    if (S.pick && Date.now() - S.pick.at >= PICK_INTERVAL) renderPick();
    updateTimer();
  }
  const before = S.stats.lastLogin; dailyCheck();
  if (before !== S.stats.lastLogin) { save(); render(); toast('新しい日になりました！デイリークエスト更新'); }
}, 1000);
