import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import {
  isAllowedLoopbackHost,
  isAllowedLoopbackOrigin,
  safeTokenEqual,
} from "../dist/bridge-security.js";
import { isValidDocQuery, getRobloxDocs } from "../dist/roblox-docs.js";
import { VfxDatabase, checkVfxDataIntegrity } from "../dist/vfx-database.js";

test("bridge-security validates loopback Host and Origin strictly", () => {
  assert.equal(isAllowedLoopbackHost("localhost:3055", 3055), true);
  assert.equal(isAllowedLoopbackHost("127.0.0.1:3055", 3055), true);
  assert.equal(isAllowedLoopbackHost("[::1]:3055", 3055), true);
  assert.equal(isAllowedLoopbackHost("evil.com:3055", 3055), false);
  assert.equal(isAllowedLoopbackHost("localhost:9999", 3055), false);
  assert.equal(isAllowedLoopbackHost(undefined, 3055), false);

  assert.equal(isAllowedLoopbackOrigin("http://localhost:3055", 3055), true);
  assert.equal(isAllowedLoopbackOrigin("http://127.0.0.1:3055", 3055), true);
  assert.equal(isAllowedLoopbackOrigin("https://evil.example", 3055), false);
  assert.equal(isAllowedLoopbackOrigin("http://localhost:3055.evil.com", 3055), false);
  assert.equal(isAllowedLoopbackOrigin(undefined, 3055), false);

  assert.equal(safeTokenEqual("secret-token-1234", "secret-token-1234"), true);
  assert.equal(safeTokenEqual("secret-token-1234", "secret-token-9999"), false);
  assert.equal(safeTokenEqual("short", "longer-token"), false);
  assert.equal(safeTokenEqual(undefined, "secret"), false);
});

test("roblox-docs rejects path traversal queries", async () => {
  assert.equal(isValidDocQuery("TweenService"), true);
  assert.equal(isValidDocQuery("Vector3"), true);
  assert.equal(isValidDocQuery("../package"), false);
  assert.equal(isValidDocQuery("..\\..\\secret"), false);
  assert.equal(isValidDocQuery("classes/Part"), false);
  assert.equal(isValidDocQuery("Part.yaml"), false);
  assert.equal(isValidDocQuery(""), false);

  const res = await getRobloxDocs("../../package");
  assert.ok(res.includes("tidak ditemukan"));
});

test("VfxDatabase rejects reserved 'index' ID, missing name, and deeply nested payloads", () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "nvstudio-vfx-sec-"));
  try {
    const db = new VfxDatabase(dir);
    assert.throws(
      () =>
        db.saveVfx({
          id: "index",
          name: "CollisionTest",
          category: "Magic",
          tags: [],
          nodeCount: 1,
          stats: { emitters: 0, beams: 0, trails: 0, lights: 0 },
          data: { nodes: [] },
        }),
      /tercadang/
    );
    assert.throws(
      () =>
        db.saveVfx({
          name: "   ",
          category: "Magic",
          tags: [],
          nodeCount: 1,
          stats: { emitters: 0, beams: 0, trails: 0, lights: 0 },
          data: { nodes: [] },
        }),
      /name/
    );

    // Build deeply nested object (>64 levels) and ensure checkVfxDataIntegrity handles it without stack overflow
    let deep: any = { leaf: "ok" };
    for (let i = 0; i < 120; i++) {
      deep = { child: deep };
    }
    const integrity = checkVfxDataIntegrity({ nodes: [deep] });
    assert.equal(integrity.integrity, "corrupt");
    assert.ok(integrity.corruptValues >= 1);
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("Studio security scanner and dashboard XSS guards are intact", () => {
  const scannerSrc = fs.readFileSync(
    path.join(process.cwd(), "studio-plugin", "security_scanner.lua"),
    "utf-8"
  );
  assert.equal(scannerSrc.includes('if not string.sub(trimmed, 1, 2) == "--"'), false);
  assert.ok(scannerSrc.includes('if string.sub(trimmed, 1, 2) ~= "--"'));
  assert.equal(scannerSrc.includes("webhook%.site|grabify%.link"), false);

  const serializerSrc = fs.readFileSync(
    path.join(process.cwd(), "studio-plugin", "nv_vfx_serializer.lua"),
    "utf-8"
  );
  assert.ok(serializerSrc.includes("isAllowedVfxClass"));
  assert.ok(serializerSrc.includes("ALLOWED_PROPS_BY_CLASS"));

  const dashboardHtml = fs.readFileSync(
    path.join(process.cwd(), "public", "index.html"),
    "utf-8"
  );
  assert.equal(dashboardHtml.includes("onclick=\"openApplyModal("), false);
  assert.ok(dashboardHtml.includes("escapeHtml(s.studioId"));
  assert.ok(dashboardHtml.includes("X-NVStudio-CSRF"));
});
