import test from "node:test";
import assert from "node:assert/strict";
import { validateToolArgs, truncateOutput } from "../dist/schema-validator.js";
import { TOOL_MAP } from "../dist/tools/index.js";

test("validateToolArgs accepts valid animate_character payload", () => {
  const mod = TOOL_MAP.get("animate_character")!;
  const res = validateToolArgs(mod.definition, {
    target: "Workspace.Dummy",
    action: "heavy_slash",
    parameters: { duration: 1.0, weight: "heavy" },
  });
  assert.equal(res.valid, true);
  assert.deepEqual(res.errors, []);
});

test("validateToolArgs rejects missing required field with helpful message", () => {
  const mod = TOOL_MAP.get("solve_limb_ik")!;
  const res = validateToolArgs(mod.definition, { target: "Workspace.Dummy", limb: "RightArm" });
  assert.equal(res.valid, false);
  assert.ok(res.errors.some((e: string) => e.includes("goal")));
});

test("validateToolArgs rejects invalid enum and short array", () => {
  const mod = TOOL_MAP.get("solve_limb_ik")!;
  const res = validateToolArgs(mod.definition, {
    target: "Workspace.Dummy",
    limb: "Tail",
    goal: [1, 2],
  });
  assert.equal(res.valid, false);
  assert.ok(res.errors.some((e: string) => e.includes("Tail")));
  assert.ok(res.errors.some((e: string) => e.includes("minimal memiliki 3")));
});

test("validateToolArgs enforces numeric bounds", () => {
  const mod = TOOL_MAP.get("compose_vfx")!;
  const res = validateToolArgs(mod.definition, {
    archetype: "slash",
    name: "TestSlash",
    scale: 0,
  });
  assert.equal(res.valid, false);
  assert.ok(res.errors.some((e: string) => e.includes("minimal 0.1")));
});

test("truncateOutput keeps small payloads untouched and truncates oversized payloads", () => {
  const small = truncateOutput({ ok: true }, 1000);
  assert.equal(small.truncated, false);
  assert.ok(small.text.includes('"ok": true'));

  const huge = truncateOutput({ data: "x".repeat(5000) }, 600);
  assert.equal(huge.truncated, true);
  assert.ok(huge.text.includes("[TRUNCATED:"));
});

test("truncateOutput handles undefined without throwing", () => {
  const res = truncateOutput(undefined);
  assert.equal(res.truncated, false);
  assert.equal(res.text, "null");
});
