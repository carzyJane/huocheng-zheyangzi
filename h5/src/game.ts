export type Screen = 'title' | 'setup' | 'event' | 'result';
export type Identity = '研究生' | '办公室职员' | '平台骑手' | '自由职业者';
export type Wish = 'JUST_TRY' | 'LOSE_FAT' | 'BUILD_MUSCLE';

export interface GameState {
  version: 1;
  name: string;
  identity: Identity;
  wish: Wish;
  commitment: 'KEEP_REGULAR' | 'WHEN_POSSIBLE';
  year: number;
  month: number;
  health: number;
  energy: number;
  stress: number;
  weight: number;
  muscle: number;
  tendency: number;
  lastChoice: string;
  lastResult: string;
}

export interface Choice {
  id: string;
  title: string;
  detail: string;
  result: string;
  changes: Partial<Pick<GameState, 'health' | 'energy' | 'stress' | 'weight' | 'muscle' | 'tendency'>>;
}

export const SAVE_KEY = 'life-simulator-h5-save-v1';

export const initialState = (name: string, identity: Identity, wish: Wish, commitment: GameState['commitment']): GameState => ({
  version: 1,
  name: name.trim() || '本人',
  identity,
  wish,
  commitment,
  year: 1,
  month: 1,
  health: 72,
  energy: 65,
  stress: 35,
  weight: 62,
  muscle: 24,
  tendency: 0,
  lastChoice: '',
  lastResult: '',
});

export function makeChoices(state: GameState): Choice[] {
  const stressed = state.stress >= 65;
  return [
    {
      id: 'train',
      title: '还是去了健身房',
      detail: '照计划练。身体说今天适合轻一点，你决定先假装没听见。',
      result: '你完成了训练。重量没有明显增加，但回家时心情比出门前好了一点。',
      changes: { energy: -12, stress: -7, muscle: 0.2, weight: -0.15, tendency: 2 },
    },
    {
      id: 'rest',
      title: '回家休息',
      detail: stressed ? '工作已经把今天用完了。你决定把剩下的时间还给自己。' : '你把训练计划留到下个月，先补觉。',
      result: '你没有训练。睡眠稍微补回来一些，健身房的器械没有对此发表意见。',
      changes: { energy: 9, health: 3, stress: -5, tendency: -1 },
    },
    {
      id: 'social',
      title: '答应朋友的邀约',
      detail: '有人问你要不要一起吃饭。你记得原本安排了训练，但没有提起。',
      result: '饭吃得很开心。训练计划没有取消，只是暂时无人认领。',
      changes: { energy: -4, stress: -9, weight: 0.15, tendency: 1 },
    },
  ];
}

export function settleChoice(state: GameState, choice: Choice): GameState {
  const next = { ...state, ...choice.changes };
  next.health = clamp(next.health, 0, 100);
  next.energy = clamp(next.energy, 0, 100);
  next.stress = clamp(next.stress, 0, 100);
  next.weight = Math.round(next.weight * 10) / 10;
  next.muscle = Math.round(next.muscle * 10) / 10;
  next.lastChoice = choice.title;
  next.lastResult = choice.result;
  return next;
}

export function advanceMonth(state: GameState): GameState {
  const month = state.month === 12 ? 1 : state.month + 1;
  return { ...state, year: state.month === 12 ? state.year + 1 : state.year, month };
}

export function save(state: GameState): boolean {
  try {
    localStorage.setItem(SAVE_KEY, JSON.stringify(state));
    return true;
  } catch {
    return false;
  }
}

export function load(): GameState | null {
  try {
    const raw = localStorage.getItem(SAVE_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as Partial<GameState>;
    if (parsed.version !== 1 || typeof parsed.name !== 'string' || typeof parsed.month !== 'number') return null;
    return parsed as GameState;
  } catch {
    return null;
  }
}

export function clearSave(): void {
  localStorage.removeItem(SAVE_KEY);
}

export function wishLabel(wish: Wish): string {
  if (wish === 'LOSE_FAT') return '想瘦一点';
  if (wish === 'BUILD_MUSCLE') return '想练壮一点';
  return '先试试看';
}

function clamp(value: number, min: number, max: number): number {
  return Math.max(min, Math.min(max, value));
}
