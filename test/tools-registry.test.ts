import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import { TOOLS, TOOL_MAP, ALL_TOOL_MODULES } from "../dist/tools/index.js";
import { STATIC_RESOURCES, readResourceContent } from "../dist/resources.js";
import { PROMPTS, renderPrompt } from "../dist/prompts.js";
import { validateLuauSyntax } from "../dist/luau-validator.js";

test("all registered tools have unique names, valid inputSchema, and handlers", () => {
  const seen = new Set<string>();
  assert.ok(TOOLS.length >= 55, `Expected >= 55 tools in v4, got ${TOOLS.length}`);
  for (const mod of ALL_TOOL_MODULES) {
    const { name, inputSchema, description } = mod.definition;
    assert.ok(name && !seen.has(name), `Duplicate or empty tool name: ${name}`);
    seen.add(name);
    assert.ok(description && description.length > 10, `Tool '${name}' missing description`);
    assert.equal(inputSchema.type, "object", `Tool '${name}' inputSchema.type must be object`);
    assert.equal(typeof mod.handler, "function", `Tool '${name}' missing handler`);
    assert.equal(TOOL_MAP.get(name), mod);
  }
});

test("all Studio skill lua files exist for v3 commands", () => {
  const pluginDir = path.join(process.cwd(), "studio-plugin");
  const requiredSkills = [
    "Main.server.lua",
    "nv_kinematics.lua",
    "nv_fk.lua",
    "nv_joint_limits.lua",
    "nv_pose_library.lua",
    "nv_motion_recipes.lua",
    "nv_motion_layers.lua",
    "nv_motion_generator.lua",
    "nv_anim_dispatcher.lua",
    "nv_vfx_serializer.lua",
    "nv_vfx_composer.lua",
    "animate_character.lua",
    "solve_limb_ik.lua",
    "scrub_timeline.lua",
    "reset_rig_pose.lua",
    "list_animations.lua",
    "inspect_animation.lua",
    "edit_animation.lua",
    "preview_animation.lua",
    "scan_vfx.lua",
    "apply_vfx.lua",
    "compose_vfx.lua",
    "tune_vfx.lua",
    "preview_vfx.lua",
    "lint_vfx.lua",
    "bind_vfx_to_animation.lua",
    "get_scene_context.lua",
    "undo_last.lua",
    "run_self_tests.lua",
    "spatial_query.lua",
    "focus_camera.lua",
    "analyze_script_graph.lua",
    "transaction_manager.lua",
    "run_module_test.lua",
    "nv_facs_expressions.lua",
    "nv_spring_dynamics.lua",
    "nv_fabrik_ik.lua",
    "nv_curve_builder.lua",
    "convert_animation_format.lua",
    "blend_animations.lua",
    "retarget_animation.lua",
    "play_preview.lua",
    "nv_color_harmony.lua",
    "nv_vfx_mesh_layers.lua",
    "compose_vfx_sequence.lua",
    "play_vfx_sequence.lua",
    "generate_vfx_variants.lua",
  ];
  for (const file of requiredSkills) {
    assert.ok(fs.existsSync(path.join(pluginDir, file)), `Missing studio-plugin/${file}`);
  }
});

test("all static MCP resources and prompts resolve cleanly", () => {
  for (const res of STATIC_RESOURCES) {
    const content = readResourceContent(res.uri);
    assert.ok(content.text.length > 20, `Empty resource: ${res.uri}`);
    if (res.mimeType === "application/json") {
      assert.doesNotThrow(() => JSON.parse(content.text), `Invalid JSON resource: ${res.uri}`);
    }
  }

  const vfxDetail = readResourceContent("nvstudio://vfx/preset-cyan-slash");
  const parsed = JSON.parse(vfxDetail.text);
  assert.equal(parsed.id, "preset-cyan-slash");

  for (const p of PROMPTS) {
    const rendered = renderPrompt(p.name, {});
    assert.ok(rendered.messages.length > 0, `Empty prompt: ${p.name}`);
  }
});

test("all studio-plugin/*.lua files pass Luau syntax validation", () => {
  const pluginDir = path.join(process.cwd(), "studio-plugin");
  for (const file of fs.readdirSync(pluginDir).filter((f) => f.endsWith(".lua"))) {
    const src = fs.readFileSync(path.join(pluginDir, file), "utf-8");
    const res = validateLuauSyntax(src);
    assert.equal(res.valid, true, `Syntax error in studio-plugin/${file}: ${res.error} (line ${res.line})`);
  }
});
