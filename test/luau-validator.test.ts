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

test("validateLuauSyntax accepts nested Luau if-expressions and mixed statement/expression if", () => {
  const code = [
    "local a = if x then if y then 1 else 2 else 3",
    "local b = if x then 1 else if y then 2 else 3",
    "local c = if x then 1 elseif y then if z then 2 else 3 else 4",
    "local total = 0",
    "total += if x then 5 else 1",
    "if cond1 then",
    "  local inner = if cond2 then 10 else 20",
    "  return inner",
    "else",
    "  if cond3 then",
    "    return a + b + c + total",
    "  end",
    "end",
  ].join("\n");
  const res = validateLuauSyntax(code);
  assert.equal(res.valid, true, res.error);
});

test("validateLuauSyntax accepts backslash line continuation inside string literals", () => {
  const code = 'local msg = "hello \\\nworld"\nreturn msg';
  const res = validateLuauSyntax(code);
  assert.equal(res.valid, true, res.error);
});
