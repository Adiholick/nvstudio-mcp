import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import {
  VfxDatabase,
  checkVfxDataIntegrity,
  analyzeVfxData,
  normalizeNodesArray,
  DEFAULT_PRESETS,
} from "../dist/vfx-database.js";

function makeTempDir() {
  return fs.mkdtempSync(path.join(os.tmpdir(), "nvstudio-vfx-test-"));
}

test("normalizeNodesArray converts object-shaped nodes to dense array", () => {
  const obj = { "2": { name: "B" }, "1": { name: "A" }, "3": { name: "C" } };
  const arr = normalizeNodesArray(obj);
  assert.deepEqual(arr.map((n: any) => n.name), ["A", "B", "C"]);
});

test("checkVfxDataIntegrity detects corrupt table: 0x strings", () => {
  const bad = {
    nodes: {
      "1": { class: "ParticleEmitter", properties: { Size: { t: "NumberSequence", v: "table: 0xdeadbeef" } } },
    },
  };
  const check = checkVfxDataIntegrity(bad);
  assert.equal(check.integrity, "corrupt");
  assert.equal(check.corruptValues, 1);

  const okCheck = checkVfxDataIntegrity(DEFAULT_PRESETS[0].data);
  assert.equal(okCheck.integrity, "ok");
  assert.equal(okCheck.corruptValues, 0);
});

test("analyzeVfxData extracts dominant color, auto-tags, and particle budget", () => {
  const analysis = analyzeVfxData(DEFAULT_PRESETS[1].data); // Solar Flare Burst
  assert.equal(analysis.dominantColor, "orange");
  assert.ok(analysis.autoTags.includes("orange"));
  assert.ok(analysis.autoTags.includes("lit"));
  assert.equal(analysis.estimatedPeakParticles, 160);
  assert.equal(analysis.textures.length, 1);
});

test("VfxDatabase migrates legacy v1 JSON, drops corrupt items, and writes per-item v2 files", () => {
  const dir = makeTempDir();
  try {
    const legacy = [
      DEFAULT_PRESETS[0],
      {
        id: "corrupt-1",
        name: "BrokenFX",
        category: "Magic",
        tags: ["broken"],
        createdAt: "2026-01-01T00:00:00.000Z",
        nodeCount: 1,
        stats: { emitters: 1, beams: 0, trails: 0, lights: 0 },
        data: {
          nodes: {
            "1": { class: "ParticleEmitter", properties: { Size: { t: "NumberSequence", v: "table: 0x1234" } } },
          },
        },
      },
    ];
    fs.writeFileSync(path.join(dir, "vfx-database.json"), JSON.stringify(legacy));

    const db = new VfxDatabase(dir);
    const items = db.listVfx({ includeCorrupt: true });
    assert.equal(items.length, 1);
    assert.equal(items[0].id, "preset-cyan-slash");
    assert.equal(items[0].integrity, "ok");
    assert.ok(fs.existsSync(path.join(dir, "vfx", "index.json")));
    assert.ok(fs.existsSync(path.join(dir, "vfx", "preset-cyan-slash.json")));

    // Reload from v2 index
    const db2 = new VfxDatabase(dir);
    assert.equal(db2.listVfx().length, 1);
    const full = db2.getVfx("preset-cyan-slash");
    assert.ok(full && Array.isArray(full.data.nodes));

    const summary = db2.getVfxSummary("preset-cyan-slash");
    assert.equal(summary?.dominantColor, "cyan");
    assert.equal(summary?.layers.length, 5);
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("VfxDatabase supports weighted search, color filter, maxParticles, and pagination", () => {
  const dir = makeTempDir();
  try {
    const db = new VfxDatabase(dir);
    assert.equal(db.listVfx().length, 5);

    const cyanItems = db.listVfx({ color: "cyan" });
    assert.ok(cyanItems.some((i: any) => i.id === "preset-cyan-slash"));

    const lowBudget = db.listVfx({ maxParticles: 50 });
    assert.ok(lowBudget.every((i: any) => (i.estimatedPeakParticles ?? 0) <= 50));

    const paged = db.listVfx({ limit: 2, offset: 1 });
    assert.equal(paged.length, 2);

    const searchRes = db.listVfx({ query: "Solar" });
    assert.equal(searchRes[0].id, "preset-solar-burst");
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});
