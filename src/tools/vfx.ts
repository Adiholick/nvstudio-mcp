import { ToolModule, ROUTING_PROPS } from "./types";
import { getVfxDatabase } from "../vfx-database";

export const VFX_ARCHETYPES = [
  "slash", "impact_burst", "aura", "projectile", "explosion",
  "charge_up", "shockwave_ring", "beam_laser", "heal", "lightning",
] as const;

export const vfxTools: ToolModule[] = [
  {
    definition: {
      name: "scan_vfx",
      description: "Pindai efek visual (ParticleEmitter, Beam, Trail, Light, Sound, Part, Attributes) di Roblox Studio (serializer v2) dan simpan ke database persisten MCP dengan auto-tagging warna & budget.",
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path objek target di Roblox Studio (contoh: 'Workspace.MagicSpell')." },
          name: { type: "string", description: "Nama efek visual di database MCP (opsional, default: nama objek)." },
          category: {
            type: "string",
            enum: ["Slash", "Explosion", "Aura", "Projectile", "Magic", "Impact", "Beam", "Ambient"],
            description: "Kategori efek visual.",
          },
          tags: { type: "array", items: { type: "string" }, description: "Kata kunci pencarian tambahan." },
          description: { type: "string", description: "Catatan penjelasan tentang efek visual ini." },
          ...ROUTING_PROPS,
        },
        required: ["target"],
      },
    },
    handler: async (args, ctx) => {
      const target = String(args.target);
      const scanRes = await ctx.dispatch(
        "scan_vfx",
        target,
        JSON.stringify({ name: args.name, category: args.category, tags: args.tags, description: args.description }),
        { placeId: args.placeId, studioId: args.studioId }
      );
      if (scanRes && (scanRes.status === "success" || !scanRes.error)) {
        const scanned = scanRes.result || scanRes;
        const db = getVfxDatabase();
        const saved = db.saveVfx({
          name: scanned.name || args.name || "Scanned_VFX",
          category: scanned.category || args.category || "Ambient",
          tags: scanned.tags || args.tags || [],
          description: scanned.description || args.description,
          sourcePlaceId: args.placeId,
          stats: scanned.stats,
          nodeCount: scanned.nodeCount,
          data: scanned.data,
        });
        return {
          status: "success",
          message: `VFX '${saved.name}' berhasil dipindai (integritas=${saved.integrity}, warna=${saved.dominantColor}) dan disimpan dengan ID '${saved.id}'.`,
          item: {
            id: saved.id,
            name: saved.name,
            category: saved.category,
            tags: saved.tags,
            integrity: saved.integrity,
            dominantColor: saved.dominantColor,
            estimatedPeakParticles: saved.estimatedPeakParticles,
            nodeCount: saved.nodeCount,
            stats: saved.stats,
          },
        };
      }
      throw new Error(scanRes?.error || "Gagal memindai VFX dari Studio.");
    },
  },
  {
    definition: {
      name: "apply_vfx",
      description: "Terapkan efek visual dari database MCP ke objek target di Studio (mendukung mode mount langsung ke BasePart/Attachment atau mode template ke Folder, scaling lengkap, dan proteksi anti-data-korup).",
      inputSchema: {
        type: "object",
        properties: {
          vfx_id: { type: "string", description: "ID efek visual dari database MCP (contoh: 'preset-cyan-slash')." },
          target: { type: "string", description: "Path objek tujuan di Studio (contoh: 'Workspace.Dummy.RightHand' atau 'ReplicatedStorage.VFX')." },
          scale: { type: "number", minimum: 0.05, maximum: 50, description: "Faktor skala ukuran & kecepatan efek (default: 1.0)." },
          enabled: { type: "boolean", description: "Paksa status Enabled pada seluruh emitter/beam (opsional)." },
          weld_parts: { type: "boolean", description: "Las Part visual ke target BasePart agar mengikuti karakter (default: true)." },
          ...ROUTING_PROPS,
        },
        required: ["vfx_id", "target"],
      },
    },
    handler: async (args, ctx) => {
      const db = getVfxDatabase();
      const item = db.getVfx(String(args.vfx_id));
      if (!item) throw new Error(`VFX dengan ID '${args.vfx_id}' tidak ditemukan di database MCP.`);
      if (item.integrity === "corrupt") {
        throw new Error(`VFX '${item.id}' bertanda korup dan tidak dapat diterapkan. Pindai ulang dari place sumber via scan_vfx.`);
      }
      return ctx.dispatch(
        "apply_vfx",
        String(args.target),
        JSON.stringify({ data: item.data, scale: args.scale, enabled: args.enabled, weld_parts: args.weld_parts }),
        { placeId: args.placeId, studioId: args.studioId }
      );
    },
  },
  {
    definition: {
      name: "list_vfx_database",
      description: "Cari katalog efek visual di database persisten MCP dengan pencarian berbobot, filter kategori, warna dominan, batas partikel, dan pagination.",
      annotations: { readOnlyHint: true, idempotentHint: true },
      inputSchema: {
        type: "object",
        properties: {
          category: { type: "string", description: "Filter kategori (Slash, Aura, Explosion, Magic, Beam, Impact, Projectile, Ambient)." },
          query: { type: "string", description: "Kata kunci pencarian nama, tag, atau deskripsi." },
          color: { type: "string", description: "Filter warna dominan (cyan, blue, red, orange, yellow, green, purple, pink, white, dark)." },
          max_particles: { type: "number", minimum: 0, description: "Batas maksimum estimasi puncak partikel aktif." },
          limit: { type: "number", minimum: 1, maximum: 100, description: "Jumlah maksimum item yang dikembalikan (default: 30)." },
          offset: { type: "number", minimum: 0, description: "Offset pagination (default: 0)." },
          include_corrupt: { type: "boolean", description: "Sertakan item korup jika ada (default: false)." },
        },
      },
    },
    handler: async (args) => {
      const db = getVfxDatabase();
      const allMatches = db.listVfx({
        category: args.category,
        query: args.query,
        color: args.color,
        maxParticles: args.max_particles,
        includeCorrupt: args.include_corrupt === true,
      });
      const offset = Math.max(0, Number(args.offset) || 0);
      const limit = Math.min(100, Math.max(1, Number(args.limit) || 30));
      const paged = allMatches.slice(offset, offset + limit);
      return {
        total: allMatches.length,
        returned: paged.length,
        offset,
        truncated: offset + paged.length < allMatches.length,
        categories: db.getCategories(),
        items: paged,
      };
    },
  },
  {
    definition: {
      name: "get_vfx_details",
      description: "Ambil ringkasan detail satu item VFX di database MCP (layer, warna dominan, daftar tekstur, statistik, estimasi budget partikel) tanpa membanjiri konteks.",
      annotations: { readOnlyHint: true, idempotentHint: true },
      inputSchema: {
        type: "object",
        properties: {
          id: { type: "string", description: "ID item VFX di database MCP." },
        },
        required: ["id"],
      },
    },
    handler: async (args) => {
      const db = getVfxDatabase();
      const summary = db.getVfxSummary(String(args.id));
      if (!summary) throw new Error(`VFX dengan ID '${args.id}' tidak ditemukan.`);
      return summary;
    },
  },
  {
    definition: {
      name: "delete_vfx",
      description: "Hapus efek visual dari database persisten MCP berdasarkan ID.",
      annotations: { destructiveHint: true },
      inputSchema: {
        type: "object",
        properties: {
          id: { type: "string", description: "ID efek visual yang akan dihapus." },
        },
        required: ["id"],
      },
    },
    handler: async (args) => {
      const db = getVfxDatabase();
      const deleted = db.deleteVfx(String(args.id));
      if (!deleted) throw new Error(`VFX dengan ID '${args.id}' tidak ditemukan di database MCP.`);
      return { status: "success", message: `VFX '${args.id}' berhasil dihapus dari database.` };
    },
  },
  {
    definition: {
      name: "compose_vfx",
      description: "Rakit efek visual baru sebagai Instance Roblox konkret (patuh Rule 11) dari 10 archetype 5-layer + elemental/color harmony + optional Animated Mesh Layer (shockwave_dome/ring, crescent_arc, ground_crater, pillar_beam) + flipbook + Attribute EmitCount/EmitDelay + lint performa otomatis.",
      inputSchema: {
        type: "object",
        properties: {
          archetype: { type: "string", enum: [...VFX_ARCHETYPES], description: "Jenis pola VFX yang dirakit." },
          name: { type: "string", description: "Nama template VFX yang dibuat (contoh: 'AzureCrescent')." },
          target: { type: "string", description: "Path parent opsional di Studio (default otomatis: ReplicatedStorage.VFX.<Category>)." },
          element: { type: "string", enum: ["fire", "ice", "lightning", "void", "holy", "poison", "wind", "blood", "cosmic"], description: "Tema elemen otomatis (3-stop color harmony)." },
          harmony: { type: "string", enum: ["complementary", "triadic", "analogous"], description: "Aturan harmoni warna otomatis dari palette.primary." },
          palette: { type: "object", description: "Palet warna { primary: [R,G,B], secondary?: [R,G,B], accent?: [R,G,B] } (0..1 atau 0..255)." },
          mesh_layer: { type: "string", enum: ["shockwave_dome", "shockwave_ring", "crescent_arc", "ground_crater", "pillar_beam"], description: "Layer geometri 3D konkret tambahan dengan Attribute tween." },
          flipbook: { type: "object", description: "Opsi flipbook partikel: { layout: 'Grid2x2'|'Grid4x4'|'Grid8x8', mode: 'Loop'|'OneShot'|'PingPong', framerate: number, start_random?: boolean }." },
          scale: { type: "number", minimum: 0.1, maximum: 20, description: "Faktor skala efek (default: 1.0)." },
          intensity: { type: "number", minimum: 0.1, maximum: 10, description: "Faktor intensitas partikel/cahaya (default: 1.0)." },
          duration: { type: "number", minimum: 0.05, maximum: 20, description: "Durasi utama efek dalam detik." },
          length: { type: "number", minimum: 1, description: "Panjang beam/petir untuk archetype beam_laser/lightning (default: 28)." },
          layers: { type: "object", description: "Aktif/nonaktif layer: { core?, emitters?, ribbons?, glow?, sound? }." },
          textures: { type: "object", description: "Override tekstur opsional per peran ({ beam?, spark?, fire?, ring?, trail? })." },
          ...ROUTING_PROPS,
        },
        required: ["archetype", "name"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch("compose_vfx", args.target || "", JSON.stringify(args), { placeId: args.placeId, studioId: args.studioId }),
  },
  {
    definition: {
      name: "tune_vfx",
      description: "Ubah cepat seluruh pohon VFX di Studio tanpa merakit ulang: geser hue, ganti palet warna, skala ukuran/kecepatan, ubah intensitas Rate/Brightness/EmitCount, atau TimeScale.",
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path objek/folder VFX di Studio." },
          hue_shift_deg: { type: "number", description: "Pergeseran rona warna dalam derajat (-360 s/d 360)." },
          palette: { type: "object", description: "Ganti warna seluruh ColorSequence: { primary: [R,G,B], secondary?: [R,G,B] }." },
          scale: { type: "number", minimum: 0.05, maximum: 20, description: "Pengali skala ukuran, kecepatan, range cahaya, dan lebar beam." },
          intensity: { type: "number", minimum: 0.05, maximum: 10, description: "Pengali Rate, Brightness, dan EmitCount." },
          time_scale: { type: "number", minimum: 0.05, maximum: 10, description: "Setel TimeScale pada seluruh ParticleEmitter." },
          enabled: { type: "boolean", description: "Setel status Enabled seluruh emitter/beam/light." },
          ...ROUTING_PROPS,
        },
        required: ["target"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch("tune_vfx", String(args.target), JSON.stringify(args), { placeId: args.placeId, studioId: args.studioId }),
  },
  {
    definition: {
      name: "preview_vfx",
      description: "Picu pratinjau VFX di Viewport Studio secara deterministik: menghormati Attribute EmitCount & EmitDelay, menyalakan Beam/Trail/Light selama duration lalu memulihkan state semula.",
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path objek VFX di Studio." },
          duration: { type: "number", minimum: 0.05, maximum: 5, description: "Lama beam/light aktif sebelum dipulihkan (detik)." },
          emit_count: { type: "number", minimum: 1, description: "Fallback jumlah partikel bila tidak ada Attribute EmitCount." },
          restore_after: { type: "boolean", description: "Pulihkan Enabled semula setelah duration (default: true)." },
          play_sound: { type: "boolean", description: "Mainkan Sound jika memiliki SoundId (default: true)." },
          ...ROUTING_PROPS,
        },
        required: ["target"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch("preview_vfx", String(args.target), JSON.stringify(args), { placeId: args.placeId, studioId: args.studioId }),
  },
  {
    definition: {
      name: "lint_vfx",
      description: "Audit kualitas & budget performa pohon VFX di Studio: estimasi puncak partikel aktif, validitas Attachment Beam/Trail, parent ParticleEmitter, jumlah Light+Shadows, Brightness ekstrem, dan skor 0-100.",
      annotations: { readOnlyHint: true, idempotentHint: true },
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path objek/folder VFX di Studio." },
          ...ROUTING_PROPS,
        },
        required: ["target"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch("lint_vfx", String(args.target), "", { placeId: args.placeId, studioId: args.studioId }),
  },
  {
    definition: {
      name: "bind_vfx_to_animation",
      description: "Hubungkan template VFX konkret ke clip KeyframeSequence: menyisipkan KeyframeMarker pada waktu t dan membuat ModuleScript binder tipis di ReplicatedStorage.NV_VFXBinders (hanya clone + Emit + Debris, patuh Rule 11).",
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path Model rig yang memiliki clip di AnimSaves." },
          clip: { type: "string", description: "Nama clip KeyframeSequence di AnimSaves." },
          vfx_path: { type: "string", description: "Path template VFX konkret (contoh: 'ReplicatedStorage.VFX.Slash.AzureCrescent')." },
          time: { type: "number", minimum: 0, description: "Timestamp (detik) pemicu efek di animasi." },
          marker_name: { type: "string", description: "Nama KeyframeMarker (default: 'VFX_Trigger')." },
          attach_part: { type: "string", description: "Nama part karakter tempat efek ditempel (default: 'HumanoidRootPart')." },
          duration: { type: "number", minimum: 0.05, description: "Estimasi durasi hidup efek (detik)." },
          create_controller: { type: "boolean", description: "Buat ModuleScript binder otomatis (default: true)." },
          controller_name: { type: "string", description: "Nama kustom ModuleScript binder (opsional)." },
          ...ROUTING_PROPS,
        },
        required: ["target", "vfx_path", "time"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch("bind_vfx_to_animation", String(args.target), JSON.stringify(args), { placeId: args.placeId, studioId: args.studioId }),
  },
  {
    definition: {
      name: "compose_vfx_sequence",
      description: "Rakit koreografi VFX multi-tahap (Charge -> Anticipation -> Impact Mesh/Crater/Beam -> Aftermath) sebagai pohon Instance konkret di ReplicatedStorage.VFX.Sequences.<Name> (patuh Rule 11) lengkap dengan lint performa.",
      inputSchema: {
        type: "object",
        properties: {
          name: { type: "string", description: "Nama urutan koreografi VFX (contoh: 'AzureDomainSlash')." },
          target: { type: "string", description: "Path parent opsional (default: ReplicatedStorage.VFX.Sequences)." },
          element: { type: "string", enum: ["fire", "ice", "lightning", "void", "holy", "poison", "wind", "blood", "cosmic"], description: "Tema elemen default untuk seluruh tahap." },
          harmony: { type: "string", enum: ["complementary", "triadic", "analogous"] },
          palette: { type: "object", description: "Palet warna default { primary, secondary?, accent? }." },
          scale: { type: "number", minimum: 0.1, maximum: 20, description: "Pengali skala global." },
          intensity: { type: "number", minimum: 0.1, maximum: 10, description: "Pengali intensitas global." },
          stages: {
            type: "array",
            minItems: 1,
            description: "Daftar tahap [{ t: number, archetype: string, duration?: number, scale?: number, intensity?: number, element?: string, mesh_layer?: string, flash_bloom?: number, offset?: [X,Y,Z] }].",
          },
          ...ROUTING_PROPS,
        },
        required: ["name", "stages"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch("compose_vfx_sequence", args.target || "", JSON.stringify(args), { placeId: args.placeId, studioId: args.studioId }),
  },
  {
    definition: {
      name: "play_vfx_sequence",
      description: "Putar koreografi VFX multi-tahap secara real-time di Viewport Studio (memicu tiap stage sesuai NV_StageTime, tween mesh layer, flash Lighting.BloomEffect sementara, dan opsional sinkron dengan animasi karakter).",
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path folder VFX Sequence di Studio." },
          speed: { type: "number", minimum: 0.2, maximum: 4, description: "Kecepatan putar (default: 1.0)." },
          sync_rig: { type: "string", description: "Path rig karakter opsional untuk diputar serentak bersama VFX." },
          sync_clip: { type: "string", description: "Nama clip animasi pada sync_rig." },
          focus_camera: { type: "boolean", description: "Arahkan kamera otomatis (default: true)." },
          ...ROUTING_PROPS,
        },
        required: ["target"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch("play_vfx_sequence", String(args.target), JSON.stringify(args), { placeId: args.placeId, studioId: args.studioId }),
  },
  {
    definition: {
      name: "generate_vfx_variants",
      description: "Buat 3 variasi VFX berdampingan di Workspace (Compact / Balanced / Cinematic, atau daftar elemen berbeda) lengkap dengan preview & framing kamera otomatis agar developer bisa membandingkan langsung.",
      inputSchema: {
        type: "object",
        properties: {
          archetype: { type: "string", enum: [...VFX_ARCHETYPES], description: "Archetype VFX yang dibandingkan." },
          name: { type: "string", description: "Nama grup variasi." },
          target: { type: "string", description: "Parent penempatan (default: Workspace)." },
          element: { type: "string", enum: ["fire", "ice", "lightning", "void", "holy", "poison", "wind", "blood", "cosmic"] },
          elements: { type: "array", items: { type: "string" }, description: "Alternatif: bandingkan beberapa tema elemen (misal ['fire', 'ice', 'void'])." },
          mesh_layer: { type: "string", enum: ["shockwave_dome", "shockwave_ring", "crescent_arc", "ground_crater", "pillar_beam"] },
          origin: { type: "array", minItems: 3, maxItems: 3, items: { type: "number" }, description: "Titik tengah barisan variasi [X, Y, Z] (default: [0, 5, 0])." },
          spacing: { type: "number", minimum: 3, maximum: 40, description: "Jarak antar variasi dalam stud (default: 10)." },
          scale: { type: "number", minimum: 0.1, maximum: 10 },
          intensity: { type: "number", minimum: 0.1, maximum: 10 },
          focus_camera: { type: "boolean", description: "Arahkan kamera ke seluruh variasi (default: true)." },
          preview: { type: "boolean", description: "Langsung picu preview saat dibuat (default: true)." },
          ...ROUTING_PROPS,
        },
        required: ["archetype", "name"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch("generate_vfx_variants", args.target || "", JSON.stringify(args), { placeId: args.placeId, studioId: args.studioId }),
  },
];
