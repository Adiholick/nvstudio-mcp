import test from "node:test";
import assert from "node:assert/strict";
import { validateLuauSyntax } from "../dist/luau-validator.js";

test("validateLuauSyntax accepts Luau backtick interpolated strings with braces and keywords", () => {
  const code = [
    'local name = "Hero"',
    'local msg = `Hello {name}, if (1 + 1 == 2) then end!`',
    'local nested = `Score: {if true then 10 else 0} pts`',
    'return msg, nested',
  ].join("\n");
  const res = validateLuauSyntax(code);
  assert.equal(res.valid, true, res.error);
});

test("validateLuauSyntax accepts multi-line if / elseif statements", () => {
  const code = [
    "local function check(a, b, c)",
    "  if (",
    "    a and b",
    "  ) then",
    "    return 1",
    "  elseif (",
    "    c",
    "  ) then",
    "    return 2",
    "  end",
    "  return 0",
    "end",
  ].join("\n");
  const res = validateLuauSyntax(code);
  assert.equal(res.valid, true, res.error);
});

test("validateLuauSyntax ignores keyword-named properties and methods after '.' or ':'", () => {
  const code = [
    "local t = { ['end'] = 1 }",
    "local x = t.end + obj.do",
    "obj:function()",
    "return x",
  ].join("\n");
  const res = validateLuauSyntax(code);
  assert.equal(res.valid, true, res.error);
});

test("validateLuauSyntax still catches real syntax errors", () => {
  assert.equal(validateLuauSyntax("local function f()\n  return 1").valid, false);
  assert.equal(validateLuauSyntax("local s = `unclosed {x}").valid, false);
  assert.equal(validateLuauSyntax("local a = (1 + 2))").valid, false);
});

test("validateLuauSyntax does not misclassify statement if after numeric/string literal", () => {
  const code = [
    'local x = ""',
    'if x == "" then',
    '  local d = tonumber("1") or 0.6',
    '  if d > 0 then',
    '    return d',
    '  end',
    'end',
  ].join("\n");
  const res = validateLuauSyntax(code);
  assert.equal(res.valid, true, res.error);
});
