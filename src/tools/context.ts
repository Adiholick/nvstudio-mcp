import { ToolModule, ROUTING_PROPS } from "./types";
import { validateLuauSyntax } from "../luau-validator";
import { getRobloxDocs } from "../roblox-docs";
import { getVfxDatabase } from "../vfx-database";

export const contextTools: ToolModule[] = [
  {
    definition: {
      name: "get_scene_context",
      description: "Orientasi kondisi Roblox Studio dalam 1 panggilan: mode Edit/Play, seleksi aktif, daftar rig karakter (tipe, jumlah motor, clip AnimSaves, status polusi C0), kontainer VFX, dan status Undo.",
      annotations: { readOnlyHint: true, idempotentHint: true },
      inputSchema: {
        type: "object",
        properties: { ...ROUTING_PROPS },
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch("get_scene_context", "", "", { placeId: args.placeId, studioId: args.studioId }),
  },
  {
    definition: {
      name: "undo_last",
      description: "Batalkan (Undo / Ctrl+Z) satu langkah waypoint perubahan terakhir di Roblox Studio melalui ChangeHistoryService.",
      inputSchema: {
        type: "object",
        properties: { ...ROUTING_PROPS },
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch("undo_last", "", "", { placeId: args.placeId, studioId: args.studioId }),
  },
  {
    definition: {
      name: "run_self_tests",
      description: "Jalankan suite self-test Luau otomatis langsung di dalam Roblox Studio (menguji sanitizeForJson, VFX Serializer v2, FK/LimbIK, ROM limits, Animation Engine v3, dan VFX Composer + Lint). Membersihkan objek sementara secara otomatis.",
      annotations: { idempotentHint: true },
      inputSchema: {
        type: "object",
        properties: { ...ROUTING_PROPS },
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch("run_self_tests", "", "", { placeId: args.placeId, studioId: args.studioId }),
  },
  {
    definition: {
      name: "get_logs",
      description: "Ambil log konsol / output terbaru Roblox Studio yang ditangkap oleh plugin.",
      annotations: { readOnlyHint: true, idempotentHint: true },
      inputSchema: {
        type: "object",
        properties: { ...ROUTING_PROPS },
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch("get_logs", "", "", { placeId: args.placeId, studioId: args.studioId }),
  },
  {
    definition: {
      name: "list_connected_studios",
      description: "Lihat daftar seluruh sesi Roblox Studio yang sedang terhubung ke Bridge Server, Place ID masing-masing, status koneksi, dan transport.",
      annotations: { readOnlyHint: true, idempotentHint: true },
      inputSchema: {
        type: "object",
        properties: {},
      },
    },
    handler: async (_args, ctx) => ctx.getConnectedStudiosList(),
  },
  {
    definition: {
      name: "get_roblox_docs",
      description: "Ambil dokumentasi resmi Roblox Engine API langsung dari Creator Docs (Classes, Services, Data types, Enums, Libraries) dengan caching lokal.",
      annotations: { readOnlyHint: true, idempotentHint: true, openWorldHint: true },
      inputSchema: {
        type: "object",
        properties: {
          query: { type: "string", description: "Nama Class, Service, Data type, Enum, atau Library Roblox (contoh: 'TweenService', 'Pose', 'UDim2')." },
          member: { type: "string", description: "Opsional: Nama method, property, event, atau enum item spesifik." },
          category: { type: "string", enum: ["class", "datatype", "enum", "library", "auto"], description: "Kategori dokumentasi (default: 'auto')." },
        },
        required: ["query"],
      },
    },
    handler: async (args) => {
      const query = String(args.query).trim();
      const member = args.member ? String(args.member).trim() : undefined;
      const category = args.category ? String(args.category).trim() : "auto";
      return getRobloxDocs(query, member, category);
    },
  },
  {
    definition: {
      name: "call_mcp_tool",
      description: "Legacy tool dispatcher untuk kompatibilitas mundur. Untuk penggunaan baru, pilih tool spesifik secara langsung.",
      inputSchema: {
        type: "object",
        properties: {
          command: { type: "string", description: "Nama perintah yang dieksekusi." },
          target: { type: "string", description: "Path objek target di Roblox Studio." },
          data: { type: "string", description: "Data tambahan sesuai command." },
          ...ROUTING_PROPS,
        },
        required: ["command"],
      },
    },
    handler: async (args, ctx) => {
      const { command, target, data, placeId, studioId } = args;

      if (command === "update_script_source" && data) {
        const validation = validateLuauSyntax(String(data));
        if (!validation.valid) {
          throw new Error(`Syntax error terdeteksi (Pre-commit check Node.js): ${validation.error} pada baris ${validation.line || "unknown"}`);
        }
        if (target) ctx.backupScript(target, String(data));
      }

      if (command === "get_roblox_docs") {
        const qp = typeof data === "string" ? (() => { try { return JSON.parse(data); } catch { return { query: data }; } })() : (data || {});
        return getRobloxDocs(String(qp.query || target || "").trim(), qp.member, qp.category);
      }

      if (command === "search_asset" && data) {
        const qp = typeof data === "string" ? JSON.parse(data) : data;
        return ctx.searchAsset(qp.keyword || "", qp.category);
      }

      if (command === "list_vfx_database") {
        const qp = typeof data === "string" ? JSON.parse(data || "{}") : (data || {});
        const db = getVfxDatabase();
        const items = db.listVfx(qp);
        return { total: items.length, categories: db.getCategories(), items };
      }

      if (command === "delete_vfx") {
        const qp = typeof data === "string" ? JSON.parse(data || "{}") : (data || {});
        return { success: getVfxDatabase().deleteVfx(qp.id || target || "") };
      }

      if (command === "apply_vfx") {
        const qp = typeof data === "string" ? JSON.parse(data || "{}") : (data || {});
        const item = getVfxDatabase().getVfx(qp.vfx_id || qp.id || "");
        if (!item) throw new Error("VFX tidak ditemukan di database MCP.");
        if (item.integrity === "corrupt") {
          throw new Error(`VFX '${item.id}' bertanda korup dan tidak dapat diterapkan. Pindai ulang via scan_vfx.`);
        }
        return ctx.dispatch("apply_vfx", target || qp.target || "Workspace", JSON.stringify({ data: item.data, scale: qp.scale, enabled: qp.enabled }), { placeId, studioId });
      }

      return ctx.dispatch(command, target || "", data, { placeId, studioId });
    },
  },
];
