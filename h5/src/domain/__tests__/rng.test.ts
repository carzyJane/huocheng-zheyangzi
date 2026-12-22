import assert from "node:assert/strict";
import { describe, test } from "node:test";
import { Rng, createRngState } from "../index.js";

describe("Rng (mulberry32, serializable)", () => {
  test("same seed produces the same sequence", () => {
    const a = new Rng(12345);
    const b = new Rng(12345);
    const seqA = Array.from({ length: 20 }, () => a.next());
    const seqB = Array.from({ length: 20 }, () => b.next());
    assert.deepEqual(seqA, seqB);
    for (const value of seqA) assert.ok(value >= 0 && value < 1);
  });

  test("different seeds diverge", () => {
    const a = new Rng(1);
    const b = new Rng(2);
    assert.notDeepEqual(
      Array.from({ length: 5 }, () => a.next()),
      Array.from({ length: 5 }, () => b.next()),
    );
  });

  test("serialize/restore continues the same sequence", () => {
    const rng = new Rng(999);
    for (let i = 0; i < 7; i++) rng.next();
    const saved = JSON.parse(JSON.stringify(rng.serialize())) as ReturnType<Rng["serialize"]>;
    const expected = Array.from({ length: 10 }, () => rng.next());
    const restored = Rng.fromState(saved);
    const actual = Array.from({ length: 10 }, () => restored.next());
    assert.deepEqual(actual, expected);
    assert.equal(restored.serialize().counter, 17);
    assert.equal(restored.serialize().seed, 999);
  });

  test("createRngState matches a fresh Rng", () => {
    const fromState = Rng.fromState(createRngState(31337));
    const fresh = new Rng(31337);
    assert.equal(fromState.next(), fresh.next());
  });

  test("int is inclusive and within bounds", () => {
    const rng = new Rng(2026);
    const seen = new Set<number>();
    for (let i = 0; i < 2000; i++) {
      const value = rng.int(1, 6);
      assert.ok(value >= 1 && value <= 6 && Number.isInteger(value));
      seen.add(value);
    }
    assert.equal(seen.size, 6);
    assert.equal(new Rng(5).int(3, 3), 3);
    assert.throws(() => rng.int(6, 1), RangeError);
  });

  test("pick and chance", () => {
    const rng = new Rng(77);
    for (let i = 0; i < 100; i++) assert.ok(["a", "b", "c"].includes(rng.pick(["a", "b", "c"])));
    assert.throws(() => rng.pick([]), RangeError);
    assert.equal(rng.chance(0), false);
    assert.equal(rng.chance(1), true);
    const coin = new Rng(8);
    let heads = 0;
    for (let i = 0; i < 1000; i++) if (coin.chance(0.5)) heads += 1;
    assert.ok(heads > 400 && heads < 600, `heads=${heads}`);
  });

  test("weighted never picks zero-weight items", () => {
    const rng = new Rng(4242);
    for (let i = 0; i < 200; i++) {
      assert.equal(rng.weighted(["never", "always"], (item) => (item === "always" ? 1 : 0)), "always");
    }
    assert.throws(() => rng.weighted(["x"], () => 0), RangeError);
  });
});
