import './style.css';
import {
  advanceMonth,
  initialState,
  load,
  makeChoices,
  save,
  settleChoice,
  wishLabel,
  type GameState,
  type Identity,
  type Screen,
  type Wish,
} from './game';

const app = document.querySelector<HTMLDivElement>('#app');
const asset = (path: string): string => `${import.meta.env.BASE_URL}${path}`;
document.documentElement.style.setProperty('--pixel-font-url', `url("${asset('assets/fonts/fusion-pixel-12px-monospaced-sc-latin-400-normal.woff2')}")`);
document.documentElement.style.setProperty('--cover-url', `url("${asset('assets/image/ui/start-page-cover.png')}")`);
if (!app) throw new Error('Missing #app root');

let state = load();
let screen: Screen = 'title';
let notice = '';

function render(): void {
  if (!app) return;
  app.innerHTML = `<main class="shell">${screenContent()}${notice ? `<div class="toast" role="status">${escapeHtml(notice)}</div>` : ''}<footer>活成这样子 <span>H5 试玩切片 · 进度仅保存在本设备浏览器</span></footer></main>`;
  bindActions();
}

function screenContent(): string {
  if (screen === 'title') return titleScreen();
  if (screen === 'setup') return setupScreen();
  if (screen === 'event') return eventScreen();
  return resultScreen();
}

function titleScreen(): string {
  const continueAction = state
    ? `<button class="button button-secondary" data-action="continue">继续人生 <span>第 ${state.year} 年 · ${state.month} 月</span></button>`
    : '';
  return `<section class="title-screen">
    <div class="cover" aria-hidden="true"></div>
    <div class="title-copy"><p class="eyebrow">一款按月推进的荒诞人生养成游戏</p><h1>活成<br><em>这样子</em></h1>
      <p class="lede">工作、关系、睡眠，还有第二天照常要去练的腿。</p>
      <div class="actions"><button class="button button-primary" data-action="new">开始新的人生 <span>→</span></button>${continueAction}</div>
      <p class="small-note">你不能控制人生发生什么，只能偶尔决定自己如何回应。</p>
    </div>
    <div class="cover-caption">生活占用了大部分前台。<br>训练继续在后台等待。</div>
  </section>`;
}

function setupScreen(): string {
  return `<section class="panel setup-panel"><div class="topline"><span>新的人生 · 01 / 03</span><button class="text-button" data-action="home">返回</button></div>
    <h2>先认识一下<br><em>这位本人。</em></h2><p class="muted">这些信息会影响你接下来遇到的生活。</p>
    <form id="setup-form">
      <label class="field-label" for="player-name">怎么称呼你</label><input id="player-name" name="name" maxlength="12" placeholder="本人" autocomplete="nickname" />
      <fieldset><legend>现在的生活身份</legend><div class="choice-grid">
        ${identityOption('研究生', '论文、课题与一些不太稳定的作息')}
        ${identityOption('办公室职员', '会议、项目，以及下班后的时间')}
        ${identityOption('平台骑手', '天气、订单和身体都在排班')}
        ${identityOption('自由职业者', '自由是真的，收入也是真的不固定')}
      </div></fieldset>
      <fieldset><legend>最初的身体愿望</legend><div class="pills">
        ${wishOption('JUST_TRY', '先试试看')}${wishOption('LOSE_FAT', '想瘦一点')}${wishOption('BUILD_MUSCLE', '想练壮一点')}
      </div></fieldset>
      <fieldset><legend>这一年的安排</legend><div class="pills">
        <label class="pill"><input type="radio" name="commitment" value="KEEP_REGULAR" checked><span>尽量规律</span></label>
        <label class="pill"><input type="radio" name="commitment" value="WHEN_POSSIBLE"><span>有空再说</span></label>
      </div></fieldset>
      <button class="button button-primary full-width" type="submit">进入第一个月 <span>→</span></button>
    </form>
  </section>`;
}

function identityOption(identity: Identity, detail: string): string {
  return `<label class="identity-option"><input type="radio" name="identity" value="${identity}" ${identity === '研究生' ? 'checked' : ''}><span><b>${identity}</b><small>${detail}</small></span></label>`;
}

function wishOption(wish: Wish, label: string): string {
  return `<label class="pill"><input type="radio" name="wish" value="${wish}" ${wish === 'JUST_TRY' ? 'checked' : ''}><span>${label}</span></label>`;
}

function eventScreen(): string {
  if (!state) return titleScreen();
  const choices = makeChoices(state);
  const stressLabel = state.stress >= 65 ? '工作已经把今天用完了。' : '这个月的时间仍有一些缝隙。';
  return `<section class="game-screen">
    ${statusBar(state)}
    <div class="month-heading"><p class="eyebrow">第 ${state.year} 年 · ${state.month} 月</p><h2>日子照常<br><em>挤了过来。</em></h2></div>
    <div class="scene-card"><div class="scene-art"><img src="${asset('assets/image/ui/scene/window-night.png')}" alt="夜里的城市窗景"/><span>本月生活切片</span></div><div class="scene-copy"><h3>项目进入上线阶段。</h3><p>你连续四天在健身房关门后下班。今天终于稍微早了一点，但腰有些发紧，手机里还有一条朋友的消息。</p><p class="scene-note">${stressLabel}健身计划仍然留在备忘录里。</p></div></div>
    <div class="decision-title"><div><p class="eyebrow">关键回应</p><h3>今晚，你会怎么做？</h3></div><span>选择会留下痕迹</span></div>
    <div class="choice-list">${choices.map((choice, index) => `<button class="decision-card" data-action="choose" data-choice="${choice.id}"><span class="choice-index">0${index + 1}</span><span class="choice-text"><b>${choice.title}</b><small>${choice.detail}</small></span><span class="choice-arrow">↗</span></button>`).join('')}</div>
  </section>`;
}

function statusBar(current: GameState): string {
  return `<header class="status-bar"><button class="brand" data-action="home"><span class="brand-mark">活</span><span>活成这样子</span></button><div class="status-summary"><span>${escapeHtml(current.name)} · ${current.identity}</span><button class="text-button" data-action="save">保存</button></div></header>`;
}

function resultScreen(): string {
  if (!state) return titleScreen();
  const current = state;
  return `<section class="game-screen result-screen">
    ${statusBar(current)}
    <div class="month-heading"><p class="eyebrow">第 ${current.year} 年 · ${current.month} 月 · 月度记录</p><h2>事情没有做完。<br><em>身体先交了报告。</em></h2></div>
    <article class="report-card"><p class="eyebrow">本月回应</p><h3>${escapeHtml(current.lastChoice)}</h3><p>${escapeHtml(current.lastResult)}</p><div class="report-divider"></div><div class="report-line"><span>最初的愿望</span><b>${wishLabel(current.wish)}</b></div><div class="report-line"><span>本月结束时</span><b>${current.energy < 40 ? '能量偏低，生活继续' : '状态尚可，生活继续'}</b></div><div class="body-stats"><div><span>健康</span><b>${current.health}<small>/100</small></b><i><u style="width:${current.health}%"></u></i></div><div><span>精力</span><b>${current.energy}<small>/100</small></b><i><u style="width:${current.energy}%"></u></i></div><div><span>压力</span><b>${current.stress}<small>/100</small></b><i><u class="stress-fill" style="width:${current.stress}%"></u></i></div></div></article>
    <p class="quote-line">“${current.month === 1 ? '本月仍在运行。窗外对此提供了有限照明。' : '相关生活仍然顺利完成。'}”</p>
    <div class="actions result-actions"><button class="button button-primary" data-action="next">继续到下个月 <span>→</span></button><button class="text-button" data-action="new">重新开始</button></div>
  </section>`;
}

function bindActions(): void {
  app?.querySelectorAll<HTMLElement>('[data-action]').forEach((element) => {
    element.addEventListener('click', () => handleAction(element));
  });
  app?.querySelector<HTMLFormElement>('#setup-form')?.addEventListener('submit', (event) => {
    event.preventDefault();
    const form = new FormData(event.currentTarget as HTMLFormElement);
    state = initialState(
      String(form.get('name') ?? ''),
      String(form.get('identity') ?? '研究生') as Identity,
      String(form.get('wish') ?? 'JUST_TRY') as Wish,
      String(form.get('commitment') ?? 'KEEP_REGULAR') as GameState['commitment'],
    );
    screen = 'event';
    persist();
    render();
  });
}

function handleAction(element: HTMLElement): void {
  const action = element.dataset.action;
  if (action === 'new') { state = null; screen = 'setup'; notice = ''; render(); return; }
  if (action === 'home') { screen = 'title'; render(); return; }
  if (action === 'continue') { state = load(); screen = state?.lastChoice ? 'result' : 'event'; render(); return; }
  if (action === 'save') { persist(); render(); return; }
  if (action === 'choose' && state) {
    const choice = makeChoices(state).find((item) => item.id === element.dataset.choice);
    if (!choice) return;
    state = settleChoice(state, choice);
    screen = 'result';
    persist();
    render();
    return;
  }
  if (action === 'next' && state) {
    state = advanceMonth(state);
    state.lastChoice = '';
    state.lastResult = '';
    screen = 'event';
    persist();
    render();
  }
}

function persist(): void {
  notice = state && save(state) ? '进度已保存在这台设备。' : '无法保存：浏览器存储不可用。';
  window.setTimeout(() => { notice = ''; app?.querySelector('.toast')?.remove(); }, 2200);
}

function escapeHtml(value: string): string {
  return value.replace(/[&<>"']/g, (char) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[char] ?? char);
}

window.addEventListener('storage', (event) => {
  if (event.key === 'life-simulator-h5-save-v1') state = load();
});
window.addEventListener('keydown', (event) => {
  if (event.key === 'Escape' && screen !== 'title') { screen = 'title'; render(); }
});

render();
