import { ToolModule, ROUTING_PROPS } from "./types";

export const assetTools: ToolModule[] = [
  {
    definition: {
      name: "preview_asset",
      description: "Pratinjau hierarki dan pemindaian keamanan aset Creator Store secara terisolasi sebelum dimasukkan ke game.",
      annotations: { readOnlyHint: true, openWorldHint: true },
      inputSchema: {
        type: "object",
        properties: {
          asset_id: { type: "string", description: "Roblox Asset ID angka (atau rbxassetid://) dari Creator Store." },
          deep_scan: { type: "boolean", description: "Jika true (default), memindai source code seluruh skrip di dalam model." },
          ...ROUTING_PROPS,
        },
        required: ["asset_id"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch(
        "preview_asset",
        "",
        JSON.stringify({ asset_id: String(args.asset_id), deep_scan: args.deep_scan !== false }),
        { placeId: args.placeId, studioId: args.studioId }
      ),
  },
  {
    definition: {
      name: "scan_security",
      description: "Audit keamanan instance atau model yang sudah ada di dalam game untuk mendeteksi skrip backdoor, virus, webhook discord, dan kode berbahaya.",
      annotations: { readOnlyHint: false },
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path instance atau folder yang ingin diaudit (default: 'Workspace')." },
          deep_scan: { type: "boolean", description: "Jika true (default), memindai isi source code skrip." },
          clean_threats: { type: "boolean", description: "Jika true, otomatis menghapus skrip berbahaya (default: false)." },
          ...ROUTING_PROPS,
        },
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch(
        "scan_security",
        args.target || "Workspace",
        JSON.stringify({ deep_scan: args.deep_scan !== false, clean_threats: args.clean_threats === true }),
        { placeId: args.placeId, studioId: args.studioId }
      ),
  },
  {
    definition: {
      name: "insert_asset",
      description: "Muat dan masukkan aset Roblox (Model/Package) berdasarkan Asset ID ke dalam Workspace atau target tertentu dengan sanitasi skrip otomatis.",
      annotations: { openWorldHint: true },
      inputSchema: {
        type: "object",
        properties: {
          asset_id: { type: "string", description: "Roblox Asset ID angka (atau rbxassetid://)." },
          target: { type: "string", description: "Parent tujuan tempat menempatkan model (default: 'Workspace')." },
          strip_scripts: { type: "boolean", description: "Jika true (default), otomatis menghapus semua skrip dari model." },
          scan_security: { type: "boolean", description: "Jika true (default), memindai potensi ancaman sebelum insert." },
          ...ROUTING_PROPS,
        },
        required: ["asset_id"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch(
        "insert_asset",
        args.target || "Workspace",
        JSON.stringify({
          asset_id: String(args.asset_id),
          strip_scripts: args.strip_scripts !== false,
          scan_security: args.scan_security !== false,
        }),
        { placeId: args.placeId, studioId: args.studioId }
      ),
  },
  {
    definition: {
      name: "search_asset",
      description: "Cari aset publik di Roblox Creator Store / Marketplace (Model, Audio, Decal, Image).",
      annotations: { readOnlyHint: true, idempotentHint: true, openWorldHint: true },
      inputSchema: {
        type: "object",
        properties: {
          keyword: { type: "string", description: "Kata kunci pencarian aset." },
          category: { type: "string", enum: ["Model", "Audio", "Decal", "Image"], description: "Kategori aset (default: 'Model')." },
        },
        required: ["keyword"],
      },
    },
    handler: async (args, ctx) => ctx.searchAsset(String(args.keyword), args.category),
  },
];
