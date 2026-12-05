'use strict';
/* =========================================================
   幻獣覚醒 ‐ GENJUU KAKUSEI ‐  オリジナルカードゲーム
   ========================================================= */

// ---------- データ ----------
const EL = {
  fire:    { n: '火', i: '🔥' },
  water:   { n: '水', i: '💧' },
  grass:   { n: '草', i: '🌿' },
  thunder: { n: '雷', i: '⚡' },
  light:   { n: '光', i: '✨' },
  dark:    { n: '闇', i: '🌙' },
};
// 有利な相手（1.5倍）
const ADV = { fire: ['grass'], grass: ['thunder'], thunder: ['water'], water: ['fire'], light: ['dark'], dark: ['light'] };
const advOf = (a, b) => ADV[a].includes(b);

const SKILL = {
  noweak:   { n: '属性不利を受けない' },
  adv2:     { n: '有利属性のとき倍率が2倍' },
  debuff:   { n: '相手のパワーを下げる' },
  comeback: { n: '負けているときパワーアップ' },
  first:    { n: '1ラウンド目にパワーアップ' },
};

const CARDS = [
  // 第2弾（幻獣覚醒）
  { id: 'crystal_wolf',  s: 2, r: 'SSR', el: 'water',   atk: 78, name: 'クリスタルウルフ', sk: ['noweak'],       skn: '氷晶の鎧', fl: '氷の結晶をまとう孤高の狼。その牙はどんな属性の守りも砕く。' },
  { id: 'star_whale',    s: 2, r: 'SSR', el: 'light',   atk: 74, name: 'ホシミクジラ',     sk: ['comeback', 20], skn: '星海の祈り', fl: '星の海を泳ぐ大きなクジラ。仲間がピンチのとき、星々が力を貸す。' },
  { id: 'flame_lion',    s: 2, r: 'SR',  el: 'fire',    atk: 62, name: 'グレンレオ',       sk: ['adv2'],         skn: '獅子王の咆哮', fl: '黄金の鎧をまとう炎の獅子王。燃えさかるたてがみは誇りの証。' },
  { id: 'star_owl',      s: 2, r: 'SR',  el: 'dark',    atk: 60, name: 'ホシヨミフクロウ', sk: ['comeback', 12], skn: '夜明けの導き', fl: 'ランタンを手に星を読む魔法使いのフクロウ。夜の森の道しるべ。' },
  { id: 'leaf_dragon',   s: 2, r: 'R',   el: 'grass',   atk: 46, name: 'ワカバリュウ',     sk: ['first', 8],     skn: '芽吹きの一撃', fl: '花と若葉に包まれた小さな竜。春の訪れとともに目を覚ます。' },
  { id: 'sakura_rabbit', s: 2, r: 'R',   el: 'grass',   atk: 44, name: 'サクラウサギ',     sk: null,             fl: '桜の花びらをまとうウサギ。ひと跳びごとに春風が舞う。' },
  // 第1弾
  { id: 'white_dragon',  s: 1, r: 'SSR', el: 'light',   atk: 76, name: 'ハクギンリュウ',   sk: ['debuff', 12],   skn: '白銀の息吹', fl: '雲海の上に住む白銀の竜。その息吹は相手の闘志をしずめる。' },
  { id: 'thunder_wolf',  s: 1, r: 'SR',  el: 'thunder', atk: 63, name: 'ライガ',           sk: ['first', 15],    skn: '迅雷', fl: '稲妻とともに駆ける狼。誰よりも速く戦場に現れる。' },
  { id: 'sky_griffin',   s: 1, r: 'SR',  el: 'thunder', atk: 61, name: 'ソラノグリフ',     sk: ['debuff', 8],    skn: '天空の威圧', fl: '断崖の空を統べるグリフォン。鋭い眼光で相手をすくませる。' },
  { id: 'moon_cat',      s: 1, r: 'R',   el: 'dark',    atk: 45, name: 'ツキヨネコ',       sk: null,             fl: '満月の夜にだけ姿を見せる黒猫。三日月の模様が光る。' },
  { id: 'jellyfish',     s: 1, r: 'R',   el: 'water',   atk: 43, name: 'ユメクラゲ',       sk: null,             fl: '夢の海をただようクラゲ。ふれると不思議な夢を見るという。' },
  { id: 'crystal_golem', s: 1, r: 'R',   el: 'light',   atk: 42, name: 'ショウセキゴーレム', sk: null,           fl: '光る鉱石でできた岩の番人。山奥の遺跡を何百年も守っている。' },
  { id: 'panda',         s: 1, r: 'N',   el: 'grass',   atk: 33, name: 'タケノコパンダ',   sk: null,             fl: 'ゴーグルとハンマーがトレードマークの冒険家パンダ。' },
  { id: 'fire_fox',      s: 1, r: 'N',   el: 'fire',    atk: 31, name: 'ホムラギツネ',     sk: null,             fl: 'しっぽの炎がゆらめく元気な子ギツネ。' },
  { id: 'water_otter',   s: 1, r: 'N',   el: 'water',   atk: 31, name: 'ミズタマラッコ',   sk: null,             fl: '波と泡で遊ぶのが大好きな水の子。' },
  { id: 'leaf_sprite',   s: 1, r: 'N',   el: 'grass',   atk: 30, name: 'ハナメブキ',       sk: null,             fl: '頭の葉っぱで日なたぼっこする、森の小さな精。' },
];
const CMAP = Object.fromEntries(CARDS.map(c => [c.id, c]));
const RORDER = { N: 0, R: 1, SR: 2, SSR: 3 };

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

const DIFFS = {
  easy: { n: '初級', i: '🐣', cpu: 'もりの見習いテイマー', lv: 1, pick: { N: 4, R: 1 } },
  mid:  { n: '中級', i: '🦉', cpu: 'ほしよみの魔法使い',   lv: 2, pick: { R: 3, SR: 2 } },
  hard: { n: '上級', i: '🐉', cpu: '幻獣王の使者',         lv: 3, pick: { SR: 4, SSR: 1 } },
};

const LV_MAX = 5, LV_BONUS = 3;

// ---------- セーブデータ ----------
const KEY = 'genjuu_kakusei_save_v1';
const today = () => { const d = new Date(); return `${d.getFullYear()}-${d.getMonth() + 1}-${d.getDate()}`; };
function freshSave() {
  return {
    cards: {}, seen: {}, normal: 0, prem: 0, deck: [],
    stats: { wins: 0, battles: 0, packs: 0, loginDays: 0, lastLogin: '', dw: { easy: 0, mid: 0, hard: 0 }, ssr: 0 },
    daily: { date: '', battles: 0, wins: 0, packs: 0, claimed: {} },
    claimed: {}, repBase: 0, sound: true, started: false,
  };
}
let S;
try { S = Object.assign(freshSave(), JSON.parse(localStorage.getItem(KEY) || '{}')); } catch (e) { S = freshSave(); }
const save = () => { try { localStorage.setItem(KEY, JSON.stringify(S)); } catch (e) {} };

// ---------- ユーティリティ ----------
const $ = s => document.querySelector(s);
const $$ = s => [...document.querySelectorAll(s)];
const rnd = a => a[Math.floor(Math.random() * a.length)];
const shuffle = a => { a = [...a]; for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; } return a; };
const sleep = ms => new Promise(r => setTimeout(r, ms));
const owned = id => S.cards[id] || 0;
const lvOf = id => Math.max(1, Math.min(LV_MAX, owned(id)));
const atkOf = (id, lv = lvOf(id)) => CMAP[id].atk + (lv - 1) * LV_BONUS;
const totalCards = () => Object.values(S.cards).reduce((a, b) => a + b, 0);
const kinds = (f = () => true) => CARDS.filter(c => owned(c.id) && f(c)).length;

function toast(msg) {
  const t = document.createElement('div'); t.className = 'toast'; t.textContent = msg;
  document.body.appendChild(t); setTimeout(() => t.remove(), 2700);
}
function flash(rainbow) {
  const f = $('#flash'); f.className = 'flash' + (rainbow ? ' rainbow' : '');
  void f.offsetWidth; f.classList.add('go');
}

// ---------- サウンド（WebAudio） ----------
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
  hit:   () => tone(180, .15, 'square', .1),
  get:   () => [784, 988, 1319].forEach((f, i) => tone(f, .2, 'sine', .12, i * .07)),
};

// ---------- カード描画 ----------
function cardHTML(id, o = {}) {
  const c = CMAP[id], lv = o.lv ?? lvOf(id), locked = o.locked;
  const cls = ['card', c.r, o.size || '', locked ? 'locked' : '', o.cls || ''].join(' ');
  return `<div class="${cls}" data-id="${id}">
    <img class="bg" src="img/cards/${id}.jpg" alt="" loading="lazy">
    <img class="art" src="img/cards/${id}.jpg" alt="${locked ? '？？？' : c.name}" loading="lazy">
    <div class="top"><span class="rb ${c.r}">${c.r}</span><span class="el">${EL[c.el].i}</span></div>
    ${o.isNew ? '<span class="newb">NEW</span>' : (!locked && lv > 1 ? `<span class="lv">Lv.${lv}</span>` : '')}
    ${o.count ? `<span class="cnt">×${o.count}</span>` : ''}
    <div class="bot"><div class="nm">${locked ? '？？？' : c.name}</div>
      <div class="atk"><span>${EL[c.el].n}属性${c.sk ? ' ★' : ''}</span><span>ATK <b>${locked ? '??' : atkOf(id, lv)}</b></span></div></div>
  </div>`;
}

// ---------- 画面切り替え ----------
let current = 'home';
function go(name) {
  if (battle && battle.active && name !== 'battle') { toast('バトル中です！'); return; }
  current = name;
  $$('.screen').forEach(s => s.classList.toggle('on', s.id === 's-' + name));
  $$('nav button').forEach(b => b.classList.toggle('on', b.dataset.go === name));
  render(); window.scrollTo({ top: 0, behavior: 'smooth' });
}
document.addEventListener('click', e => {
  const g = e.target.closest('[data-go]'); if (g) { SFX.click(); go(g.dataset.go); }
});

function render() {
  $('#cntNormal').textContent = S.normal; $('#cntPrem').textContent = S.prem;
  $('#btnSound').textContent = S.sound ? '🔊' : '🔇';
  $('#questDot').hidden = !QUESTS.some(q => qState(q) === 'ready');
  if (current === 'home') renderHome();
  if (current === 'pack') renderPack();
  if (current === 'quest') renderQuests();
  if (current === 'book') renderBook();
  if (current === 'battle' && !(battle && battle.active)) renderBattleSetup();
}

function renderHome() {
  $('#stDays').textContent = S.stats.loginDays; $('#stWins').textContent = S.stats.wins;
  $('#stCards').textContent = totalCards(); $('#stPacks').textContent = S.stats.packs;
  const ready = QUESTS.filter(q => qState(q) === 'ready').length;
  $('#homeQuest').textContent = ready ? `受け取れる報酬 ${ready}件！` : 'クリアしてパックをゲット';
  $('#homeBook').textContent = `図鑑 ${kinds()}/${CARDS.length}`;
}

// ---------- パック ----------
let packVariant = 0;
function renderPack() {
  $('#packRow').innerHTML = PACK_VARIANTS.map((v, i) =>
    `<div class="packsel ${i === packVariant ? 'on' : ''}" data-v="${i}"><img src="img/pack.webp" style="filter:${v.f}" alt="通常パック ${v.n}"><small>${v.n}</small></div>`).join('');
  $('#openNormal .n').textContent = S.normal; $('#openNormal').disabled = S.normal < 1;
  $('#openPrem .n').textContent = S.prem; $('#openPrem').disabled = S.prem < 1;
}
$('#packRow').addEventListener('click', e => {
  const p = e.target.closest('.packsel'); if (!p) return; SFX.click(); packVariant = +p.dataset.v; renderPack();
});
$('#openNormal').onclick = () => openPack('normal');
$('#openPrem').onclick = () => openPack('premium');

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

function openPack(type) {
  if (type === 'normal' ? S.normal < 1 : S.prem < 1) return;
  if (type === 'normal') S.normal--; else S.prem--;
  const ids = drawPack(type);
  const isNew = ids.map(() => false);
  const seenNow = {};
  ids.forEach((id, i) => {
    if (!owned(id) && !seenNow[id]) { isNew[i] = true; seenNow[id] = 1; }
    S.cards[id] = owned(id) + 1;
    if (CMAP[id].r === 'SSR') S.stats.ssr++;
  });
  S.stats.packs++; S.daily.packs++;
  if (S.deck.length < 5) autoDeck(true);
  save();

  const ov = $('#ovOpen');
  const src = type === 'premium' ? 'img/pack2.webp' : 'img/pack.webp';
  const filt = type === 'premium' ? 'none' : PACK_VARIANTS[packVariant].f;
  ov.innerHTML = `
    <div class="packwrap" id="pw">
      <img src="${src}" style="filter:${filt}" id="pwBody" alt="パック">
      <div class="tear"><img src="${src}" style="filter:${filt}" alt=""></div>
    </div>
    <div class="hint">▼ タップして開封 ▼</div>`;
  ov.classList.add('on');
  const pw = $('#pw');
  pw.onclick = async () => {
    pw.onclick = null; pw.classList.add('shake'); SFX.tear();
    await sleep(650);
    pw.classList.remove('shake'); pw.classList.add('torn');
    $('#pwBody').style.clipPath = 'inset(9% 0 0 0)';
    const best = Math.max(...ids.map(id => RORDER[CMAP[id].r]));
    await sleep(450); flash(best === 3); if (best >= 2) SFX.rare();
    await sleep(250);
    showReveal(ids, isNew, type);
  };
  render();
}

function showReveal(ids, isNew, type) {
  const ov = $('#ovOpen');
  ov.innerHTML = `
    <div class="reveal">${ids.map((id, i) => `
      <div class="flip" data-i="${i}" style="animation-delay:${i * .09}s">
        <div class="in"><div class="back g${CMAP[id].r}"></div><div class="face">${cardHTML(id, { isNew: isNew[i] })}</div></div>
      </div>`).join('')}</div>
    <div class="row" style="justify-content:center;margin-top:22px" id="revBtns">
      <button class="btn purple" id="flipAll">すべてめくる</button>
    </div>`;
  let opened = 0;
  const flipOne = (el) => {
    if (el.classList.contains('open')) return;
    el.classList.add('open'); opened++;
    const c = CMAP[ids[+el.dataset.i]];
    if (c.r === 'SSR') {
      flash(true); SFX.ssr();
      const t = document.createElement('div'); t.className = 'ssrtext'; t.textContent = 'SSR ' + c.name + '!!';
      document.body.appendChild(t); setTimeout(() => t.remove(), 1900);
    } else if (c.r === 'SR') { SFX.rare(); } else SFX.flip();
    if (opened === ids.length) done();
  };
  const done = () => {
    const more = type === 'normal' ? S.normal : S.prem;
    $('#revBtns').innerHTML = `
      ${more ? `<button class="btn ${type === 'normal' ? 'purple' : 'red'}" id="again">もう1パック開ける（残り${more}）</button>` : ''}
      <button class="btn" id="closeRev">とじる</button>`;
    $('#closeRev').onclick = () => { ov.classList.remove('on'); ov.innerHTML = ''; render(); };
    if (more) $('#again').onclick = () => openPack(type);
    checkQuestToast();
  };
  ov.querySelectorAll('.flip').forEach(f => f.onclick = () => flipOne(f));
  $('#flipAll').onclick = async () => {
    for (const f of ov.querySelectorAll('.flip:not(.open)')) { flipOne(f); await sleep(CMAP[ids[+f.dataset.i]].r === 'SSR' ? 900 : 220); }
  };
}

// ---------- クエスト ----------
const QUESTS = [
  { id: 'd_login',  cat: 'daily',   i: '📅', t: '今日ログインする',             g: 1,  p: () => 1,                 r: { n: 1 } },
  { id: 'd_battle', cat: 'daily',   i: '⚔️', t: 'バトルに1回挑戦する',          g: 1,  p: () => S.daily.battles,   r: { n: 1 } },
  { id: 'd_win',    cat: 'daily',   i: '🏆', t: 'バトルで2回勝利する',          g: 2,  p: () => S.daily.wins,      r: { n: 1 } },
  { id: 'd_pack',   cat: 'daily',   i: '🎴', t: 'パックを1回開ける',            g: 1,  p: () => S.daily.packs,     r: { n: 1 } },
  { id: 'q_rep',    cat: 'normal',  i: '🔁', t: 'バトルで3回勝利する（くり返し）', g: 3, p: () => S.stats.wins - S.repBase, r: { n: 1 }, repeat: true },
  { id: 'q_win5',   cat: 'normal',  i: '⚔️', t: 'バトルで5回勝利する',          g: 5,  p: () => S.stats.wins,      r: { n: 2 } },
  { id: 'q_card10', cat: 'normal',  i: '🃏', t: 'カードを10枚集める',           g: 10, p: totalCards,              r: { n: 2 } },
  { id: 'q_login3', cat: 'normal',  i: '📅', t: '3日間ログインする',            g: 3,  p: () => S.stats.loginDays, r: { n: 3 } },
  { id: 'q_kind8',  cat: 'normal',  i: '📖', t: '図鑑を8種類うめる',            g: 8,  p: () => kinds(),           r: { n: 2 } },
  { id: 's_easy',   cat: 'special', i: '🐣', t: '初級CPUに勝利する',            g: 1,  p: () => S.stats.dw.easy,   r: { p: 1 } },
  { id: 's_mid',    cat: 'special', i: '🦉', t: '中級CPUに勝利する',            g: 1,  p: () => S.stats.dw.mid,    r: { p: 1 } },
  { id: 's_hard',   cat: 'special', i: '🐉', t: '上級CPUに勝利する',            g: 1,  p: () => S.stats.dw.hard,   r: { p: 2 } },
  { id: 's_win10',  cat: 'special', i: '🏆', t: 'バトルで10回勝利する',         g: 10, p: () => S.stats.wins,      r: { p: 1 } },
  { id: 's_card30', cat: 'special', i: '🃏', t: 'カードを30枚集める',           g: 30, p: totalCards,              r: { p: 1 } },
  { id: 's_login7', cat: 'special', i: '📅', t: '7日間ログインする',            g: 7,  p: () => S.stats.loginDays, r: { p: 2 } },
  { id: 's_s2',     cat: 'special', i: '🌸', t: '第2弾の全6種を集める',          g: 6,  p: () => kinds(c => c.s === 2), r: { p: 2 } },
  { id: 's_ssr',    cat: 'special', i: '💎', t: 'SSRカードを手に入れる',        g: 1,  p: () => S.stats.ssr,       r: { p: 1 } },
  { id: 's_comp',   cat: 'special', i: '👑', t: '図鑑をコンプリートする',        g: CARDS.length, p: () => kinds(), r: { p: 3 } },
];
function qClaimed(q) { return q.cat === 'daily' ? !!S.daily.claimed[q.id] : (!q.repeat && !!S.claimed[q.id]); }
function qState(q) { if (qClaimed(q)) return 'claimed'; return q.p() >= q.g ? 'ready' : 'doing'; }
const rewardText = r => [r.n ? `通常パック×${r.n}` : '', r.p ? `プレミアムパック×${r.p}` : ''].filter(Boolean).join('・');

let questTab = 'daily';
function renderQuests() {
  $$('#questTabs button').forEach(b => {
    const n = QUESTS.filter(q => q.cat === b.dataset.q && qState(q) === 'ready').length;
    b.classList.toggle('on', b.dataset.q === questTab);
    b.innerHTML = b.innerHTML.replace(/ \(\d+\)$/, '') + (n ? ` (${n})` : '');
  });
  const list = QUESTS.filter(q => q.cat === questTab)
    .sort((a, b) => ({ ready: 0, doing: 1, claimed: 2 }[qState(a)] - { ready: 0, doing: 1, claimed: 2 }[qState(b)]));
  $('#questList').innerHTML = list.map(q => {
    const st = qState(q), p = Math.min(q.p(), q.g);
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
  S.normal += q.r.n || 0; S.prem += q.r.p || 0;
  save(); SFX.get(); toast(`🎁 ${rewardText(q.r)} をゲット！`); render();
});
let lastReady = 0;
function checkQuestToast() {
  const n = QUESTS.filter(q => qState(q) === 'ready').length;
  if (n > lastReady) toast('📜 クエスト達成！報酬を受け取ろう');
  lastReady = n; render();
}

// ---------- 図鑑・デッキ ----------
let bookFilter = 'all';
function renderBook() {
  const f = bookFilter;
  const list = CARDS.filter(c => f === 'all' || c.r === f || (f === 's1' && c.s === 1) || (f === 's2' && c.s === 2));
  $('#bookGrid').innerHTML = list.map(c => cardHTML(c.id, {
    locked: !owned(c.id), count: owned(c.id) > 1 ? owned(c.id) : 0, size: 'sm', cls: S.deck.includes(c.id) ? 'sel' : '',
  })).join('');
  const k = kinds();
  $('#compRate').textContent = `${k}/${CARDS.length}`; $('#compBar').style.width = k / CARDS.length * 100 + '%';
  $('#bookSeries').textContent = `第2弾 ${kinds(c => c.s === 2)}/6 ・ 第1弾 ${kinds(c => c.s === 1)}/10`;
  $$('#bookFilter button').forEach(b => b.classList.toggle('on', b.dataset.f === f));
  $('#deckBar').innerHTML = S.deck.map(id => cardHTML(id, { size: 'sm' })).join('') +
    Array(Math.max(0, 5 - S.deck.length)).fill('<div class="slot" style="width:104px">空き</div>').join('');
  $('#deckPow').textContent = S.deck.reduce((a, id) => a + atkOf(id), 0);
}
$('#bookFilter').addEventListener('click', e => {
  const b = e.target.closest('button'); if (!b) return; SFX.click(); bookFilter = b.dataset.f; renderBook();
});
$('#bookGrid').addEventListener('click', e => {
  const c = e.target.closest('.card'); if (!c) return;
  if (!owned(c.dataset.id)) { toast('まだ持っていないカードです'); return; }
  showDetail(c.dataset.id);
});
$('#deckBar').addEventListener('click', e => {
  const c = e.target.closest('.card'); if (c) showDetail(c.dataset.id);
});
$('#autoDeck').onclick = () => { autoDeck(); SFX.get(); toast('最強デッキを編成しました'); };
function autoDeck(silent) {
  S.deck = CARDS.filter(c => owned(c.id)).sort((a, b) => atkOf(b.id) - atkOf(a.id)).slice(0, 5).map(c => c.id);
  save(); if (!silent) render();
}
function skillText(c) {
  if (!c.sk) return 'スキルなし';
  const [k, v] = c.sk;
  const d = { noweak: '相手の属性有利（1.5倍）を無効にする', adv2: '自分が属性有利のとき、倍率が1.5倍→2倍になる',
    debuff: `相手のパワーを${v}下げる`, comeback: `ラウンド数で負けているとき、パワー+${v}`, first: `1ラウンド目に出すとパワー+${v}` }[k];
  return `<b>★ ${c.skn}</b>：${d}`;
}
function showDetail(id) {
  const c = CMAP[id], lv = lvOf(id), inDeck = S.deck.includes(id);
  const ov = $('#ovModal');
  const adv = ADV[c.el].map(e => EL[e].i + EL[e].n).join('');
  ov.innerHTML = `<div class="modal panel">
    <div style="display:flex;justify-content:center">${cardHTML(id, { size: 'lg' })}</div>
    <h3 style="margin:12px 0 4px">${c.name} <span class="rb ${c.r}">${c.r}</span></h3>
    <div class="muted">第${c.s}弾 ・ ${EL[c.el].i}${EL[c.el].n}属性（${adv}に強い） ・ 所持 ${owned(id)}枚</div>
    <div class="muted">Lv.${lv}${lv < LV_MAX ? `（あと${LV_MAX - lv}枚でLv.MAX）` : '（MAX）'} ・ ATK ${atkOf(id)}（基本${c.atk}＋${(lv - 1) * LV_BONUS}）</div>
    <div class="skill">${skillText(c)}</div>
    <div class="muted" style="font-style:italic">「${c.fl}」</div>
    <div class="row" style="justify-content:center;margin-top:14px">
      <button class="btn ${inDeck ? 'ghost' : 'purple'}" id="deckTog">${inDeck ? 'デッキから外す' : 'デッキに入れる'}</button>
      <button class="btn" id="closeM">とじる</button>
    </div></div>`;
  ov.classList.add('on');
  const close = () => { ov.classList.remove('on'); render(); };
  $('#closeM').onclick = close;
  ov.onclick = e => { if (e.target === ov) close(); };
  $('#deckTog').onclick = () => {
    if (inDeck) S.deck = S.deck.filter(x => x !== id);
    else if (S.deck.length >= 5) { toast('デッキは5枚まで。先にどれかを外してね'); return; }
    else S.deck.push(id);
    save(); SFX.click(); close();
  };
}

// ---------- バトル ----------
let battle = null, diff = 'easy';
function renderBattleSetup() {
  $('#battleSetup').style.display = ''; $('#battleArena').style.display = 'none';
  $('#diffList').innerHTML = Object.entries(DIFFS).map(([k, d]) => `
    <div class="panel diff ${k === diff ? 'on' : ''}" data-d="${k}" style="margin:0">
      <div class="big">${d.i}</div><b>${d.n}</b><div class="muted">${d.cpu}</div>
      <div class="muted">勝利数 ${S.stats.dw[k]}</div></div>`).join('');
  $('#battleDeck').innerHTML = S.deck.length ? S.deck.map(id => cardHTML(id, { size: 'sm' })).join('') : '<span class="muted">デッキが空です</span>';
  $('#startBattle').disabled = S.deck.length < 5;
  $('#elChart').innerHTML = Object.entries(ADV).map(([a, bs]) => `<span>${EL[a].i}${EL[a].n} → ${bs.map(b => EL[b].i + EL[b].n).join('')} に強い</span>`).join('');
}
$('#diffList').addEventListener('click', e => {
  const d = e.target.closest('.diff'); if (!d) return; SFX.click(); diff = d.dataset.d; renderBattleSetup();
});
$('#startBattle').onclick = startBattle;

function cpuDeck(d) {
  const ids = [];
  for (const [r, n] of Object.entries(DIFFS[d].pick)) ids.push(...shuffle(CARDS.filter(c => c.r === r).map(c => c.id)).slice(0, n));
  return shuffle(ids);
}
function startBattle() {
  if (S.deck.length < 5) return;
  battle = { active: true, d: diff, round: 0, me: 0, cpu: 0, hand: [...S.deck], used: [], cpuHand: cpuDeck(diff), cpuUsed: [], busy: false };
  S.stats.battles++; S.daily.battles++; save();
  $('#battleSetup').style.display = 'none'; $('#battleArena').style.display = '';
  $('#cpuName').textContent = `${DIFFS[diff].i} ${DIFFS[diff].cpu}（${DIFFS[diff].n}）`;
  $('#blog').innerHTML = '相手の手札を見て、出すカードを選ぼう！（相手もこの中から1枚出してきます）';
  drawArena(); render(); window.scrollTo({ top: 0 });
}
function drawArena() {
  const b = battle;
  const dots = n => Array.from({ length: 3 }, (_, i) => `<i class="${i < n ? 'w' : ''}"></i>`).join('');
  $('#meScore').innerHTML = dots(b.me); $('#cpuScore').innerHTML = dots(b.cpu);
  $('#hand').innerHTML = b.hand.map(id => cardHTML(id, { size: 'sm', cls: b.used.includes(id) ? 'used' : '' })).join('');
  // 相手の残り手札（属性とATKが見える）
  const cpuLv = DIFFS[b.d].lv;
  let rem = document.getElementById('cpuRem');
  if (!rem) { rem = document.createElement('div'); rem.id = 'cpuRem'; rem.className = 'hand'; rem.style.minHeight = '0';
    $('#battleArena').insertBefore(rem, $('#battleArena').children[1]); }
  rem.innerHTML = b.cpuHand.map(id => cardHTML(id, { size: 'sm', lv: cpuLv, cls: b.cpuUsed.includes(id) ? 'used' : '' })).join('');
  rem.querySelectorAll('.card').forEach(c => { c.style.width = '64px'; c.style.pointerEvents = 'none';
    c.querySelector('.bot').style.display = 'none'; });
}
$('#hand').addEventListener('click', e => {
  const c = e.target.closest('.card'); if (!c || !battle || battle.busy) return;
  if (battle.used.includes(c.dataset.id)) return;
  playRound(c.dataset.id);
});

function calcPower(my, myLv, opp, oppLv, ctx) {
  const c = CMAP[my], o = CMAP[opp], notes = [];
  let p = c.atk + (myLv - 1) * LV_BONUS;
  if (advOf(c.el, o.el)) {
    if (o.sk && o.sk[0] === 'noweak') notes.push(`<span class="sk">${o.name}の${o.skn}！属性有利が無効</span>`);
    else { const m = c.sk && c.sk[0] === 'adv2' ? 2 : 1.5; p *= m; notes.push(`<span class="adv">${EL[c.el].i}属性有利 ×${m}</span>`);
      if (m === 2) notes.push(`<span class="sk">${c.skn}！</span>`); }
  }
  if (c.sk) {
    const [k, v] = c.sk;
    if (k === 'first' && ctx.round === 1) { p += v; notes.push(`<span class="sk">${c.skn} +${v}</span>`); }
    if (k === 'comeback' && ctx.myScore < ctx.oppScore) { p += v; notes.push(`<span class="sk">${c.skn} +${v}</span>`); }
  }
  p *= 0.92 + Math.random() * 0.16;
  if (o.sk && o.sk[0] === 'debuff') { p -= o.sk[1]; notes.push(`<span class="sk">${o.skn} −${o.sk[1]}</span>`); }
  return { p: Math.max(1, Math.round(p)), notes };
}
function cpuChoose() {
  const b = battle, left = b.cpuHand.filter(id => !b.cpuUsed.includes(id));
  if (b.d === 'easy') return rnd(left);
  // 中級・上級：強いカードを少し優先（プレイヤーのカードは見ない）
  const w = left.map(id => atkOf(id, DIFFS[b.d].lv) ** (b.d === 'hard' ? 2 : 1));
  let x = Math.random() * w.reduce((a, c) => a + c, 0);
  for (let i = 0; i < left.length; i++) { if ((x -= w[i]) < 0) return left[i]; }
  return left[0];
}
async function playRound(myId) {
  const b = battle; b.busy = true; b.round++;
  const cpuId = cpuChoose(), cpuLv = DIFFS[b.d].lv, myLv = lvOf(myId);
  b.used.push(myId); b.cpuUsed.push(cpuId);
  const sm = $('#slotMe'), sc = $('#slotCpu');
  sm.className = sc.className = 'slot';
  sm.innerHTML = cardHTML(myId, {}); sc.innerHTML = '<div class="flip" style="width:100%"><div class="in"><div class="back"></div><div class="face">' + cardHTML(cpuId, { lv: cpuLv }) + '</div></div></div>';
  drawArena(); SFX.flip();
  $('#blog').innerHTML = `第${b.round}ラウンド！`;
  await sleep(600);
  sc.querySelector('.flip').classList.add('open'); SFX.flip();
  await sleep(700);
  const ctxMe = { round: b.round, myScore: b.me, oppScore: b.cpu }, ctxCpu = { round: b.round, myScore: b.cpu, oppScore: b.me };
  const m = calcPower(myId, myLv, cpuId, cpuLv, ctxMe), c = calcPower(cpuId, cpuLv, myId, myLv, ctxCpu);
  sm.insertAdjacentHTML('beforeend', `<div class="pw">${m.p}</div>`);
  sc.insertAdjacentHTML('beforeend', `<div class="pw">${c.p}</div>`);
  SFX.hit();
  let msg;
  if (m.p > c.p) { b.me++; sm.classList.add('win'); sc.classList.add('lose'); msg = `<b>ラウンド勝利！</b>`; SFX.rare(); }
  else if (m.p < c.p) { b.cpu++; sc.classList.add('win'); sm.classList.add('lose'); msg = `<b>ラウンド敗北…</b>`; }
  else { msg = '<b>引き分け！</b>'; }
  const n = [...m.notes.map(x => 'あなた：' + x), ...c.notes.map(x => '相手：' + x)];
  $('#blog').innerHTML = `${msg}<br>${n.join('　') || '<span class="muted">特殊効果なし</span>'}`;
  drawArena();
  await sleep(1300);
  if (b.me >= 3 || b.cpu >= 3 || b.round >= 5) return endBattle();
  b.busy = false;
  $('#blog').innerHTML += '<br><span class="muted">次のカードを選ぼう！</span>';
}
function endBattle() {
  const b = battle; b.active = false;
  const res = b.me > b.cpu ? 'win' : b.me < b.cpu ? 'lose' : 'draw';
  if (res === 'win') { S.stats.wins++; S.daily.wins++; S.stats.dw[b.d]++; SFX.win(); } else SFX.lose();
  save();
  const ov = $('#ovModal');
  ov.innerHTML = `<div class="modal panel">
    <div class="result ${res === 'win' ? '' : 'lose'}">${{ win: 'VICTORY!', lose: 'DEFEAT…', draw: 'DRAW' }[res]}</div>
    <div style="font-size:20px;font-weight:900">${b.me} − ${b.cpu}</div>
    <div class="muted" style="margin:8px 0">${res === 'win' ? 'おめでとう！クエストの進み具合をチェックしよう。' : res === 'draw' ? 'いい勝負でした！' : '属性相性を考えて、デッキを見直してみよう！'}</div>
    <div class="row" style="justify-content:center;margin-top:10px">
      <button class="btn purple" id="again">もう一度</button>
      <button class="btn" id="toQuest">クエストへ</button>
      <button class="btn ghost" id="back">もどる</button>
    </div></div>`;
  ov.classList.add('on');
  const close = () => { ov.classList.remove('on'); battle = null; $('#slotMe').innerHTML = $('#slotCpu').innerHTML = '?'; $('#slotMe').className = $('#slotCpu').className = 'slot'; };
  $('#again').onclick = () => { close(); startBattle(); };
  $('#toQuest').onclick = () => { close(); go('quest'); };
  $('#back').onclick = () => { close(); render(); };
  checkQuestToast();
}

// ---------- その他 ----------
$('#btnSound').onclick = () => { S.sound = !S.sound; save(); render(); SFX.click(); };
let resetArm = 0;
$('#btnReset').onclick = () => {
  if (Date.now() - resetArm > 4000) { resetArm = Date.now(); $('#btnReset').textContent = 'もう一度押すとリセット'; toast('本当に消す場合はもう一度押してください'); return; }
  try { localStorage.removeItem(KEY); } catch (e) {} location.reload();
};

function dailyCheck() {
  const t = today();
  if (S.stats.lastLogin !== t) {
    S.stats.lastLogin = t; S.stats.loginDays++;
    S.daily = { date: t, battles: 0, wins: 0, packs: 0, claimed: {} };
  }
}
function welcome() {
  S.started = true;
  ['fire_fox', 'water_otter', 'leaf_sprite', 'panda', 'sakura_rabbit'].forEach(id => S.cards[id] = 1);
  S.normal = 2; S.prem = 1; autoDeck(true); save();
  const ov = $('#ovModal');
  ov.innerHTML = `<div class="modal panel">
    <h2 style="margin:4px 0">ようこそ、幻獣テイマー！</h2>
    <div class="muted">はじめてのプレゼントを受け取ってね</div>
    <div class="cardgrid" style="margin:14px 0">${['fire_fox', 'water_otter', 'leaf_sprite', 'panda', 'sakura_rabbit'].map(id => cardHTML(id, { size: 'sm' })).join('')}</div>
    <div>🎴 通常パック×2　👑 プレミアムパック×1</div>
    <div class="muted" style="margin-top:6px">さらに「クエスト」でパックがもらえます！</div>
    <button class="btn" style="margin-top:14px" id="closeW">はじめる！</button></div>`;
  ov.classList.add('on');
  $('#closeW').onclick = () => { ov.classList.remove('on'); SFX.get(); go('pack'); };
}

dailyCheck();
if (!S.started) welcome();
save();
lastReady = QUESTS.filter(q => qState(q) === 'ready').length;
render();
// 日付が変わったときのため、定期チェック
setInterval(() => { const before = S.stats.lastLogin; dailyCheck(); if (before !== S.stats.lastLogin) { save(); render(); toast('新しい日になりました！デイリークエスト更新'); } }, 60000);
