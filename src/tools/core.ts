import { ToolModule, ROUTING_PROPS } from "./types";

export const coreTools: ToolModule[] = [
  {
    definition: {
      name: "execute_luau",
      description: "Eksekusi kode Luau sembarang secara langsung di Roblox Studio dan kembalikan output/hasilnya (mendukung return table, primitif, dan console log).",
      annotations: { destructiveHint: true },
      inputSchema: {
        type: "object",
        properties: {
          code: { type: "string", description: "Kode Luau yang akan dieksekusi di Roblox Studio." },
          target: { type: "string", description: "Path opsional objek target (contoh: 'Workspace.Map')." },
          ...ROUTING_PROPS,
        },
        required: ["code"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch("execute_luau", args.target || "", String(args.code), { placeId: args.placeId, studioId: args.studioId }),
  },
  {
    definition: {
      name: "get_children",
      description: "Ambil daftar child langsung (nama dan ClassName) dari suatu Instance di Roblox Studio.",
      annotations: { readOnlyHint: true, idempotentHint: true },
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path absolut dari objek target (contoh: 'Workspace', 'ReplicatedStorage.Modules')." },
          ...ROUTING_PROPS,
        },
        required: ["target"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch("get_children", String(args.target), "", { placeId: args.placeId, studioId: args.studioId }),
  },
  {
    definition: {
      name: "get_full_tree",
      description: "Ambil struktur hierarki pohon instance secara rekursif hingga kedalaman (depth) tertentu.",
      annotations: { readOnlyHint: true, idempotentHint: true },
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path root objek untuk hierarki (contoh: 'Workspace', 'StarterGui')." },
          max_depth: { type: "number", minimum: 1, maximum: 10, description: "Kedalaman maksimal penelusuran (default: 2)." },
          ...ROUTING_PROPS,
        },
        required: ["target"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch("get_full_tree", String(args.target), String(args.max_depth ?? 2), { placeId: args.placeId, studioId: args.studioId }),
  },
  {
    definition: {
      name: "get_properties",
      description: "Ambil properti umum, attributes, dan tags dari suatu Instance di Roblox Studio.",
      annotations: { readOnlyHint: true, idempotentHint: true },
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path absolut ke Instance (contoh: 'Workspace.Baseplate', 'Lighting')." },
          ...ROUTING_PROPS,
        },
        required: ["target"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch("get_properties", String(args.target), "", { placeId: args.placeId, studioId: args.studioId }),
  },
  {
    definition: {
      name: "set_properties",
      description: "Ubah properti dari suatu Instance di Roblox Studio menggunakan key-value JSON.",
      annotations: { idempotentHint: true },
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path absolut ke Instance target (contoh: 'Workspace.Part')." },
          properties: { type: "object", description: "Objek key-value properti (contoh: { \"Anchored\": true, \"Size\": [10, 2, 10] })." },
          ...ROUTING_PROPS,
        },
        required: ["target", "properties"],
      },
    },
    handler: async (args, ctx) => {
      const propsData = typeof args.properties === "string" ? args.properties : JSON.stringify(args.properties);
      return ctx.dispatch("set_properties", String(args.target), propsData, { placeId: args.placeId, studioId: args.studioId });
    },
  },
  {
    definition: {
      name: "create_instance",
      description: "Buat Instance baru di Roblox Studio di bawah parent target dengan ClassName dan properti awal opsional.",
      inputSchema: {
        type: "object",
        properties: {
          class_name: { type: "string", description: "ClassName Roblox (contoh: 'Part', 'Folder', 'RemoteEvent', 'Script')." },
          target: { type: "string", description: "Path parent tempat Instance akan dibuat." },
          properties: { type: "object", description: "Properti awal opsional yang disetel saat instance dibuat." },
          ...ROUTING_PROPS,
        },
        required: ["class_name", "target"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch(
        "create_instance",
        String(args.target),
        JSON.stringify({ ClassName: String(args.class_name), Properties: args.properties || {} }),
        { placeId: args.placeId, studioId: args.studioId }
      ),
  },
  {
    definition: {
      name: "delete_instance",
      description: "Hapus (Destroy) Instance dari game. Service utama dilindungi guardrail dan objek dengan >10 descendant memerlukan force: true.",
      annotations: { destructiveHint: true },
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path absolut ke Instance yang ingin dihapus." },
          force: { type: "boolean", description: "Wajib disetel ke true jika instance memiliki lebih dari 10 descendants." },
          ...ROUTING_PROPS,
        },
        required: ["target"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch("delete_instance", String(args.target), args.force ? "force" : "", { placeId: args.placeId, studioId: args.studioId }),
  },
  {
    definition: {
      name: "search_instance",
      description: "Cari Instance berdasarkan nama atau substring di dalam hierarki Roblox Studio.",
      annotations: { readOnlyHint: true, idempotentHint: true },
      inputSchema: {
        type: "object",
        properties: {
          query: { type: "string", description: "Nama atau substring instance yang dicari." },
          target: { type: "string", description: "Scope root opsional tempat mencari (default: seluruh service utama)." },
          ...ROUTING_PROPS,
        },
        required: ["query"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch("search_instance", args.target || "", String(args.query), { placeId: args.placeId, studioId: args.studioId }),
  },
  {
    definition: {
      name: "generate_terrain",
      description: "Generate blok voxel terrain di Workspace.Terrain dengan material, posisi, dan ukuran tertentu.",
      inputSchema: {
        type: "object",
        properties: {
          material: { type: "string", description: "Nama material terrain (contoh: 'Grass', 'Water', 'Sand', 'Rock', 'Snow')." },
          position: { type: "array", minItems: 3, maxItems: 3, items: { type: "number" }, description: "Posisi voxel region [X, Y, Z]." },
          size: { type: "array", minItems: 3, maxItems: 3, items: { type: "number" }, description: "Ukuran dimensi voxel region [X, Y, Z]." },
          ...ROUTING_PROPS,
        },
        required: ["material", "position", "size"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch(
        "generate_terrain",
        "",
        JSON.stringify({ Material: String(args.material), Position: args.position, Size: args.size }),
        { placeId: args.placeId, studioId: args.studioId }
      ),
  },
  {
    definition: {
      name: "batch_create_instances",
      description: "Pembangun instance massal dan deklaratif dalam satu kali pemanggilan (mode hierarki tree atau flat array instances).",
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path root tujuan tempat menaruh instance (contoh: 'StarterGui.MyScreen', 'Workspace.Map')." },
          tree: { type: "object", description: "Objek hierarki bersarang { className, name, properties, children: [...] }." },
          instances: { type: "array", description: "Daftar array datar [{ className, name, parent, properties }]." },
          ...ROUTING_PROPS,
        },
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch(
        "batch_create_instances",
        args.target || "Workspace",
        JSON.stringify({ target: args.target, tree: args.tree, instances: args.instances }),
        { placeId: args.placeId, studioId: args.studioId }
      ),
  },
  {
    definition: {
      name: "batch_set_properties",
      description: "Ubah properti pada banyak instance sekaligus dalam satu kali request atomik.",
      annotations: { idempotentHint: true },
      inputSchema: {
        type: "object",
        properties: {
          updates: { type: "array", minItems: 1, description: "Array pembaruan: [{ target: 'Path.To.Instance', properties: { PropName: value } }]." },
          ...ROUTING_PROPS,
        },
        required: ["updates"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch("batch_set_properties", "", JSON.stringify({ updates: args.updates }), { placeId: args.placeId, studioId: args.studioId }),
  },
];
