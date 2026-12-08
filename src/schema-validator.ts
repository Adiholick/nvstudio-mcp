import { Tool } from "@modelcontextprotocol/sdk/types.js";

export interface SchemaValidationResult {
  valid: boolean;
  errors: string[];
}

function describeType(v: any): string {
  if (v === null) return "null";
  if (Array.isArray(v)) return "array";
  return typeof v;
}

/**
 * Validasi argumen pemanggilan tool terhadap JSON Schema `inputSchema`
 * sebelum dikirim ke Roblox Studio, mengembalikan error spesifik per field.
 */
export function validateToolArgs(
  tool: Tool,
  args: Record<string, any> | undefined
): SchemaValidationResult {
  const schema = tool.inputSchema as any;
  if (!schema || schema.type !== "object") return { valid: true, errors: [] };

  const input = args || {};
  const errors: string[] = [];
  const props = (schema.properties || {}) as Record<string, any>;
  const required: string[] = Array.isArray(schema.required) ? schema.required : [];

  for (const reqField of required) {
    const val = input[reqField];
    if (val === undefined || val === null || (typeof val === "string" && val.trim() === "")) {
      const hint = props[reqField]?.description ? ` (${props[reqField].description})` : "";
      errors.push(`Field wajib '${reqField}' belum diisi${hint}.`);
    }
  }

  for (const [key, val] of Object.entries(input)) {
    if (val === undefined || val === null) continue;
    const propSchema = props[key];
    if (!propSchema) continue;

    const expected = propSchema.type;
    const actual = describeType(val);

    if (expected === "number" || expected === "integer") {
      if (typeof val !== "number" || Number.isNaN(val)) {
        errors.push(`Field '${key}' harus berupa angka (number), bukan ${actual}.`);
        continue;
      }
      if (expected === "integer" && !Number.isInteger(val)) {
        errors.push(`Field '${key}' harus berupa bilangan bulat (integer).`);
      }
      if (typeof propSchema.minimum === "number" && val < propSchema.minimum) {
        errors.push(`Field '${key}' minimal ${propSchema.minimum} (diterima ${val}).`);
      }
      if (typeof propSchema.maximum === "number" && val > propSchema.maximum) {
        errors.push(`Field '${key}' maksimal ${propSchema.maximum} (diterima ${val}).`);
      }
    } else if (expected === "string") {
      if (typeof val !== "string") {
        errors.push(`Field '${key}' harus berupa string, bukan ${actual}.`);
        continue;
      }
    } else if (expected === "boolean") {
      if (typeof val !== "boolean") {
        errors.push(`Field '${key}' harus berupa boolean, bukan ${actual}.`);
        continue;
      }
    } else if (expected === "array") {
      if (!Array.isArray(val)) {
        errors.push(`Field '${key}' harus berupa array, bukan ${actual}.`);
        continue;
      }
      if (typeof propSchema.minItems === "number" && val.length < propSchema.minItems) {
        errors.push(`Field '${key}' minimal memiliki ${propSchema.minItems} elemen (diterima ${val.length}).`);
      }
      if (typeof propSchema.maxItems === "number" && val.length > propSchema.maxItems) {
        errors.push(`Field '${key}' maksimal memiliki ${propSchema.maxItems} elemen (diterima ${val.length}).`);
      }
      if (propSchema.items?.type === "number") {
        const badIdx = val.findIndex((x: any) => typeof x !== "number" || Number.isNaN(x));
        if (badIdx !== -1) {
          errors.push(`Elemen '${key}[${badIdx}]' harus berupa angka.`);
        }
      }
    } else if (expected === "object") {
      if (actual !== "object") {
        errors.push(`Field '${key}' harus berupa object JSON, bukan ${actual}.`);
        continue;
      }
    }

    if (Array.isArray(propSchema.enum) && !propSchema.enum.includes(val)) {
      errors.push(`Field '${key}' bernilai '${String(val)}' tidak valid. Pilihan: ${propSchema.enum.join(", ")}.`);
    }
  }

  return { valid: errors.length === 0, errors };
}

/**
 * Potong payload output yang terlalu besar agar tidak membanjiri jendela konteks LLM.
 */
export function truncateOutput(result: any, maxChars = 48000): { text: string; truncated: boolean } {
  const raw =
    result === undefined
      ? "null"
      : typeof result === "string"
        ? result
        : (JSON.stringify(result, null, 2) ?? "null");
  if (raw.length <= maxChars) {
    return { text: raw, truncated: false };
  }
  const head = raw.slice(0, maxChars - 350);
  const notice = `\n\n... [TRUNCATED: output ${raw.length} karakter melebihi batas ${maxChars}. Gunakan parameter limit/offset/max_depth atau target yang lebih spesifik.]`;
  return { text: head + notice, truncated: true };
}
