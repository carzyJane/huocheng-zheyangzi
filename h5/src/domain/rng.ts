import type { RngState } from "./types.js";

/**
 * Seeded RNG (mulberry32). Lua used unseeded math.random in 84 places;
 * the jam build routes every draw through here so a save (seed + internal
 * state + counter) reproduces a run exactly.
 *
 * Usage: keep one Rng per game, constructed from state.rngState, and write
 * rng.serialize() back into state.rngState before saving.
 */
export class Rng {
  private seed: number;
  private state: number;
  private counter: number;

  constructor(seedOrState: number | RngState) {
    if (typeof seedOrState === "number") {
      this.seed = seedOrState >>> 0;
      this.state = this.seed;
      this.counter = 0;
    } else {
      this.seed = seedOrState.seed >>> 0;
      this.state = seedOrState.state >>> 0;
      this.counter = seedOrState.counter;
    }
  }

  static fromState(state: RngState): Rng {
    return new Rng(state);
  }

  serialize(): RngState {
    return { seed: this.seed, state: this.state >>> 0, counter: this.counter };
  }

  /** Next float in [0, 1). */
  next(): number {
    this.counter += 1;
    this.state = (this.state + 0x6d2b79f5) >>> 0;
    let t = this.state;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  }

  /** Integer in [min, max], both inclusive (Lua math.random(min, max)). */
  int(min: number, max: number): number {
    if (max < min) throw new RangeError(`Rng.int: max ${max} < min ${min}`);
    return min + Math.floor(this.next() * (max - min + 1));
  }

  /** Uniform pick; throws on empty array rather than returning undefined. */
  pick<T>(items: readonly T[]): T {
    if (items.length === 0) throw new RangeError("Rng.pick: empty array");
    return items[Math.floor(this.next() * items.length)] as T;
  }

  /** True with probability p (p clamped to [0, 1]). */
  chance(p: number): boolean {
    if (p <= 0) return false;
    if (p >= 1) return true;
    return this.next() < p;
  }

  /**
   * Weighted pick. Weights <= 0 are never chosen; if every weight is <= 0
   * this throws, so content bugs surface instead of silently picking [0].
   */
  weighted<T>(items: readonly T[], weightOf: (item: T) => number): T {
    if (items.length === 0) throw new RangeError("Rng.weighted: empty array");
    let total = 0;
    for (const item of items) total += Math.max(0, weightOf(item));
    if (total <= 0) throw new RangeError("Rng.weighted: all weights <= 0");
    let roll = this.next() * total;
    for (const item of items) {
      roll -= Math.max(0, weightOf(item));
      if (roll < 0) return item;
    }
    return items[items.length - 1] as T;
  }
}

export function createRngState(seed: number): RngState {
  const normalized = seed >>> 0;
  return { seed: normalized, state: normalized, counter: 0 };
}
