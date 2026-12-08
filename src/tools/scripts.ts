import { ToolModule, ROUTING_PROPS } from "./types";
import { validateLuauSyntax } from "../luau-validator";

export const scriptTools: ToolModule[] = [
  {
    definition: {
      name: "get_script_source",
      description: "Baca seluruh isi source code Luau dari sebuah Script, LocalScript, atau ModuleScript.",
      annotations: { readOnlyHint: true, idempotentHint: true },
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path absolut ke Script target (contoh: 'ServerScriptService.GameManager')." },
          ...ROUTING_PROPS,
        },
        required: ["target"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch("get_script_source", String(args.target), "", { placeId: args.placeId, studioId: args.studioId }),
  },
  {
    definition: {
      name: "update_script_source",
      description: "Ganti seluruh isi source code script dengan kode baru. Dilengkapi validasi sintaks otomatis dan riwayat rollback.",
      annotations: { idempotentHint: true },
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path absolut ke Script target." },
          code: { type: "string", description: "Source code Luau baru yang akan ditulis." },
          ...ROUTING_PROPS,
        },
        required: ["target", "code"],
      },
    },
    handler: async (args, ctx) => {
      const target = String(args.target);
      const code = String(args.code ?? "");
      const validation = validateLuauSyntax(code);
      if (!validation.valid) {
        throw new Error(`Syntax error terdeteksi (Pre-commit check Node.js): ${validation.error} pada baris ${validation.line || "unknown"}`);
      }
      ctx.backupScript(target, code);
      return ctx.dispatch("update_script_source", target, code, { placeId: args.placeId, studioId: args.studioId });
    },
  },
  {
    definition: {
      name: "patch_script_source",
      description: "Ganti bagian tertentu dari source code script (mode exact chunk via target_content atau mode rentang baris via start_line & end_line) tanpa menimpa seluruh file.",
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path absolut ke Script target." },
          target_content: { type: "string", description: "Potongan kode lama yang ingin diganti persis karakter per karakter (mode chunk)." },
          replacement_content: { type: "string", description: "Potongan kode baru sebagai pengganti." },
          allow_multiple: { type: "boolean", description: "Jika true, ganti semua kemunculan pada mode chunk (default: false)." },
          start_line: { type: "integer", minimum: 1, description: "Nomor baris awal 1-based (mode line range, alternatif target_content)." },
          end_line: { type: "integer", minimum: 1, description: "Nomor baris akhir 1-based inklusif (mode line range)." },
          ...ROUTING_PROPS,
        },
        required: ["target", "replacement_content"],
      },
    },
    handler: async (args, ctx) => {
      const hasChunk = typeof args.target_content === "string" && args.target_content.length > 0;
      const hasRange = typeof args.start_line === "number" && typeof args.end_line === "number";
      if (!hasChunk && !hasRange) {
        throw new Error("Sertakan 'target_content' (mode chunk) atau pasangan 'start_line' & 'end_line' (mode rentang baris).");
      }
      return ctx.dispatch(
        "patch_script_source",
        String(args.target),
        JSON.stringify({
          target_content: args.target_content,
          replacement_content: args.replacement_content,
          allow_multiple: !!args.allow_multiple,
          start_line: args.start_line,
          end_line: args.end_line,
        }),
        { placeId: args.placeId, studioId: args.studioId }
      );
    },
  },
  {
    definition: {
      name: "rollback_script",
      description: "Kembalikan source code script ke versi sebelumnya dari riwayat backup sesi saat ini.",
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path absolut ke Script yang ingin di-rollback." },
          ...ROUTING_PROPS,
        },
        required: ["target"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch("rollback_script", String(args.target), "", { placeId: args.placeId, studioId: args.studioId }),
  },
  {
    definition: {
      name: "script_grep",
      description: "Cari teks atau pola (pattern) di dalam seluruh script di dalam game (Workspace, ServerScriptService, dll.).",
      annotations: { readOnlyHint: true, idempotentHint: true },
      inputSchema: {
        type: "object",
        properties: {
          query: { type: "string", description: "String atau pola teks yang ingin dicari di baris kode." },
          target: { type: "string", description: "Scope root opsional tempat mencari script." },
          ...ROUTING_PROPS,
        },
        required: ["query"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch("script_grep", args.target || "", String(args.query), { placeId: args.placeId, studioId: args.studioId }),
  },
];
