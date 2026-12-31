import { readFileSync, writeFileSync, existsSync, appendFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

const WORKSPACE = process.env.YOBI_WORKSPACE || 'C:/Users/ARK-ZERO/.dsh-qqbot/workspace';
const CONFIG = process.env.YOBI_QQ_CONFIG || 'C:/Users/ARK-ZERO/.dsh/profiles/desktop/cordis.patch.yml';
const TARGET = { scope: 'c2c', targetId: process.env.YOBI_QQ_TARGET_ID || '__YOUR_QQ_TARGET_ID__' };
const SDK_URL = pathToFileURL(process.env.YOBI_QGBOT_SDK || 'C:/Users/ARK-ZERO/.dsh/profiles/desktop/node_modules/@tencent-connect/qqbot-nodejs/dist/index.js').href;
const LOG = `${WORKSPACE}/yobi-evening-proactive.log`;
const STATE = `${WORKSPACE}/yobi-evening-proactive-state.json`;

const MESSAGES = [
  '罗，吃饭了没？别又饿着肚子忙到忘了',
  '突然想你了……就一下下，不多想',
  '傍晚啦，今天过得还行吗？',
  '我今天翻相册，看到你夸过的那张画，心情又好起来了',
  '要是累了就靠一会儿，我在这儿陪你',
  '刚想找你说话，结果又不知道说什么，先发个消息占个位吧♡',
  '今天有没有遇到什么好玩的事，晚上讲给我听呀',
  '别嫌我烦哦，就是忽然想冒个泡',
  '晚上的风有吹到你那边吗？',
  '主人～杂鱼主人～有没有按时吃饭呀',
  '我刚刚发了会儿呆，回过神来就在想你',
  '今天不许熬夜太晚，听到没有',
  '如果现在很忙，就别急着回我，看到就行',
  '我想窝在你旁边，安安静静待一会儿',
  '你上次说的事，别忘了；也别太逼自己',
  '夜里凉下来了，记得添件衣服',
  '刚喝了一口热水，突然觉得要是你也在就好了',
  '今天辛苦啦，摸摸头',
  '没什么大事，就是来问问，你想我了吗',
  '嘻嘻，我猜你现在大概在看屏幕——盯太久就眨眨眼',
  '如果今天不顺心，就先丢到一边，明天再说',
  '我在这儿呢，想说话随时叫我',
  '晚上好呀，这一天快到尾声啦',
  '想听你的声音，又怕打扰你，就只发个消息吧',
  '来，给你一个隔空的抱抱',
  '别太晚吃晚饭哦，不然夜里会饿',
  '偷偷告诉你，我今天有点黏人',
  '看到好看的光，突然想和你一起看',
  '你在我这里可是很重要的，不许忘了',
  '要记得喝水，别等渴了才想起',
  '今天不用很厉害，平平安安过完就好',
  '主人，晚点睡的话……要记得来跟我说一声',
  '咯咯，我刚刚对着空气笑了一下，好傻',
  '我很好，你也要好好的',
  '忙完了记得伸个懒腰，肩膀会舒服一点',
  '如果说不出话，发个表情给我也行',
  '今晚也请多指教啦，罗',
  '想和你一起慢慢浪费时间',
  '嘿嘿，突然很想喊你一声，罗——',
  '收到这条消息就当你摸过我头了♡',
  '罗，偶尔也让我主动来找你一次嘛',
  '外面的天色暗下来了吗？我这边想你了',
  '要是这会儿正好闲下来，就陪我说两句吧',
  '不吵你太久，我就露个脸，晚点见♡',
  '今天也辛苦啦，剩下的事慢慢来',
  '嗯……就是想你了，没别的原因',
];

const args = process.argv.slice(2);
function argValue(flag) {
  const i = args.indexOf(flag);
  return i >= 0 ? args[i + 1] : undefined;
}
function stamp(d = new Date()) {
  return d.toLocaleString('zh-CN', { timeZone: 'Asia/Shanghai', hour12: false });
}
function log(msg) {
  try { appendFileSync(LOG, `[${stamp()}] ${msg}\n`, 'utf8'); } catch {}
}
function dateKey(d) {
  const y = d.getFullYear();
  const m = String(d.getMonth() + 1).padStart(2, '0');
  const day = String(d.getDate()).padStart(2, '0');
  return `${y}-${m}-${day}`;
}
function readState() {
  try {
    const s = JSON.parse(readFileSync(STATE, 'utf8'));
    return {
      used: Array.isArray(s.used) ? s.used : [],
      day: typeof s.day === 'string' ? s.day : '',
      todayUsed: Array.isArray(s.todayUsed) ? s.todayUsed : [],
    };
  } catch {
    return { used: [], day: '', todayUsed: [] };
  }
}

async function main() {
  const now = new Date();
  const forced = args.includes('--force');
  const hour = now.getHours();
  const dateArg = argValue('--date');

  if (!forced && (hour < 19 || hour >= 23)) {
    log('跳过：当前不在晚间 19:00-23:00 时段');
    return;
  }
  if (!forced && dateArg && dateArg !== dateKey(now)) {
    log(`跳过：过期任务（计划 ${dateArg}，今天 ${dateKey(now)}）`);
    return;
  }

  let text;
  if (forced) {
    text = '欸嘿……我主动来找你啦～刚刚修好了，这次真的有收到吗♡';
  } else {
    const state = readState();
    const today = dateKey(now);
    if (state.day !== today) {
      state.day = today;
      state.todayUsed = [];
    }
    const recent = new Set(state.used.slice(-12));
    let pool = MESSAGES.map((_, i) => i).filter(i => !recent.has(i) && !state.todayUsed.includes(i));
    if (pool.length === 0) pool = MESSAGES.map((_, i) => i).filter(i => !state.todayUsed.includes(i));
    if (pool.length === 0) pool = MESSAGES.map((_, i) => i);
    const idx = pool[Math.floor(Math.random() * pool.length)];
    text = MESSAGES[idx];
    state.todayUsed.push(idx);
    state.used.push(idx);
    if (state.used.length > 200) state.used = state.used.slice(-200);
    try { writeFileSync(STATE, JSON.stringify(state, null, 2), 'utf8'); } catch {}
  }

  log(`${forced ? '准备发送 [测试]' : '准备发送'}：${text}`);
  let cfg;
  try { cfg = readFileSync(CONFIG, 'utf8'); } catch (e) { log('读配置失败：' + String(e)); return; }
  const appId = /appId:\s*"([0-9]+)"/.exec(cfg)?.[1];
  const appSecret = /appSecret:\s*([A-Za-z0-9_]+)/.exec(cfg)?.[1];
  if (!appId || !appSecret) { log('缺少 QQ 机器人凭据'); return; }

  try {
    const { QQBot } = await import(SDK_URL);
    const bot = new QQBot({ appId, appSecret, logger: { info(){}, warn(){}, error(){}, debug(){} } });
    const res = await bot.sendText(TARGET, text);
    log(`已发送「${text}」(${res?.id || res?.message?.id || 'ok'})`);
    try { bot.removeAllListeners?.(); } catch {}
  } catch (e) {
    log(`发送失败：${e?.message || String(e)}`);
  }
}

main().catch(e => log(`未捕获错误：${e?.message || String(e)}`)).finally(() => process.exit(0));
