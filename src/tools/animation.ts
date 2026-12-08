import { ToolModule, ROUTING_PROPS } from "./types";

export const ANIMATION_ACTIONS = [
  "walk_cycle", "run_cycle", "idle_breath", "crouch_idle",
  "melee_slash", "heavy_slash", "punch", "kick", "combo_3hit",
  "jump", "dash", "dodge_roll", "block", "cast_spell",
  "hit_reaction", "death", "wave", "custom",
] as const;

export const animationTools: ToolModule[] = [
  {
    definition: {
      name: "animate_character",
      description: "Buat animasi karakter resmi (KeyframeSequence di AnimSaves) menggunakan NV-Animation Engine v3: Pose.CFrame berisi delta Motor6D.Transform (C0 rig tidak tercemar), penegakan batas sendi ROM, foot planting via FK+LimbIK, 17 resep aksi + custom semantik (pose, angles, ik_goal, look_at), KeyframeMarker vfx_events, dan laporan kualitas terukur.",
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path model karakter rig R6/R15/Motor6D di Studio (contoh: 'Workspace.Dummy')." },
          action: {
            type: "string",
            enum: [...ANIMATION_ACTIONS],
            description: "Jenis aksi animasi atau 'custom' untuk menyusun key_poses sendiri.",
          },
          parameters: {
            type: "object",
            description: "Opsi kustomisasi: { duration, intensity, speed, weight ('light'|'normal'|'heavy'), easing ('CubicV2'|'Linear'|'Elastic'|'Bounce'|'Constant'), ease_direction ('In'|'Out'|'InOut'), loop, priority ('Idle'|'Movement'|'Action'|'Action2'|'Action3'|'Action4'), clipName, mirror, plant_feet, overlap, breathing, limits_mode ('clamp'|'warn'|'off'), vfx_events: [{ time, marker_name, value }], apply_preview }.",
          },
          key_poses: {
            type: "array",
            description: "Untuk action='custom': [{ time, pose?, ease?, ease_direction?, markers?, plant_feet?, poses: { MotorName: { angles:[X,Y,Z], pos?:[X,Y,Z] }, RightHand: { ik_goal:[X,Y,Z], space?:'root'|'world', pole?:[X,Y,Z] }, Head: { look_at:[X,Y,Z], space?:'root'|'world' } } }].",
          },
          ...ROUTING_PROPS,
        },
        required: ["target", "action"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch(
        "animate_character",
        String(args.target),
        JSON.stringify({
          action: String(args.action),
          parameters: args.parameters || {},
          key_poses: args.key_poses,
        }),
        { placeId: args.placeId, studioId: args.studioId }
      ),
  },
  {
    definition: {
      name: "solve_limb_ik",
      description: "Hitung dan terapkan rotasi delta Motor6D.Transform (2-link analytical LimbIK O(1)) menuju koordinat 3D secara non-destruktif tanpa mengubah C0 rig, lengkap dengan cek ROM dan jangkauan.",
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path model karakter rig R6 atau R15 di Studio." },
          limb: { type: "string", enum: ["LeftArm", "RightArm", "LeftLeg", "RightLeg"], description: "Anggota tubuh target." },
          goal: { type: "array", minItems: 3, maxItems: 3, items: { type: "number" }, description: "Koordinat sasaran 3D [X, Y, Z]." },
          pole: { type: "array", minItems: 3, maxItems: 3, items: { type: "number" }, description: "Arah tekukan siku/lutut [X, Y, Z] (opsional)." },
          space: { type: "string", enum: ["world", "root"], description: "Ruang koordinat goal/pole (default: 'world')." },
          soft_percent: { type: "number", minimum: 50, maximum: 100, description: "Persentase SoftIK anti-snap (default: 97)." },
          limits_mode: { type: "string", enum: ["clamp", "warn", "off"], description: "Mode penegakan batas ROM (default: 'clamp')." },
          apply_to_rig: { type: "boolean", description: "Terapkan ke Motor6D.Transform rig di Studio (default: true)." },
          ...ROUTING_PROPS,
        },
        required: ["target", "limb", "goal"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch(
        "solve_limb_ik",
        String(args.target),
        JSON.stringify({
          limb: String(args.limb),
          goal: args.goal,
          pole: args.pole,
          space: args.space || "world",
          soft_percent: args.soft_percent,
          limits_mode: args.limits_mode || "clamp",
          apply_to_rig: args.apply_to_rig !== false,
        }),
        { placeId: args.placeId, studioId: args.studioId }
      ),
  },
  {
    definition: {
      name: "scrub_timeline",
      description: "Scrub playhead animasi (membaca clip tersimpan di AnimSaves atau resep aksi) secara non-destruktif via Motor6D.Transform dan memicu burst VFX pada timestamp t.",
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path objek target di Studio (Model karakter atau kontainer VFX)." },
          time: { type: "number", minimum: 0, description: "Posisi waktu playhead dalam detik (contoh: 0.35)." },
          clip: { type: "string", description: "Nama KeyframeSequence di AnimSaves yang di-scrub (prioritas utama bila tersedia)." },
          action: { type: "string", description: "Fallback nama resep aksi bila belum ada clip tersimpan." },
          emit_vfx: { type: "boolean", description: "Picu burst partikel pada frame ini (default: true)." },
          emit_count: { type: "number", minimum: 1, description: "Jumlah partikel default bila emitter tidak punya Attribute EmitCount." },
          enabled: { type: "boolean", description: "Paksa status Enabled pada Beam/Trail." },
          ...ROUTING_PROPS,
        },
        required: ["target", "time"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch(
        "scrub_timeline",
        String(args.target),
        JSON.stringify({
          time: args.time,
          clip: args.clip,
          action: args.action,
          emit_vfx: args.emit_vfx !== false,
          emit_count: args.emit_count,
          enabled: args.enabled,
        }),
        { placeId: args.placeId, studioId: args.studioId }
      ),
  },
  {
    definition: {
      name: "list_animations",
      description: "Lihat daftar seluruh klip KeyframeSequence yang tersimpan pada AnimSaves suatu rig (durasi, loop, priority, keyframeCount, markers).",
      annotations: { readOnlyHint: true, idempotentHint: true },
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path Model rig karakter di Studio (contoh: 'Workspace.Dummy')." },
          ...ROUTING_PROPS,
        },
        required: ["target"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch("list_animations", String(args.target), "", { placeId: args.placeId, studioId: args.studioId }),
  },
  {
    definition: {
      name: "inspect_animation",
      description: "Baca balik isi KeyframeSequence tersimpan sebagai JSON delta-angles, markers, dan laporan kualitas (ROM, foot sliding, ground penetration) untuk iterasi animasi.",
      annotations: { readOnlyHint: true, idempotentHint: true },
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path Model rig atau langsung path ke KeyframeSequence." },
          clip: { type: "string", description: "Nama clip di AnimSaves (opsional bila target langsung KeyframeSequence)." },
          ...ROUTING_PROPS,
        },
        required: ["target"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch(
        "inspect_animation",
        String(args.target),
        JSON.stringify({ clip: args.clip }),
        { placeId: args.placeId, studioId: args.studioId }
      ),
  },
  {
    definition: {
      name: "edit_animation",
      description: "Ubah clip KeyframeSequence yang sudah ada: retime (durasi/speed), scale_intensity, mirror (kidal), set_loop, set_priority, set_easing, add_marker, remove_marker, plant_feet, atau splice_clips (gabung beberapa clip menjadi combo).",
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path Model rig di Studio." },
          operation: {
            type: "string",
            enum: ["retime", "scale_intensity", "mirror", "set_loop", "set_priority", "set_easing", "add_marker", "remove_marker", "plant_feet", "splice_clips"],
            description: "Operasi edit yang dijalankan.",
          },
          clip: { type: "string", description: "Nama clip sumber di AnimSaves." },
          clips: { type: "array", items: { type: "string" }, description: "Daftar nama clip untuk operasi 'splice_clips'." },
          output_clip: { type: "string", description: "Nama clip output (opsional; default menimpa clip sumber)." },
          duration: { type: "number", minimum: 0.05, description: "Durasi baru (detik) untuk 'retime'." },
          speed: { type: "number", minimum: 0.1, description: "Faktor kecepatan untuk 'retime'." },
          intensity: { type: "number", minimum: 0.1, description: "Faktor skala sudut untuk 'scale_intensity'." },
          loop: { type: "boolean", description: "Status loop untuk 'set_loop' atau 'splice_clips'." },
          priority: { type: "string", enum: ["Core", "Idle", "Movement", "Action", "Action2", "Action3", "Action4"], description: "Prioritas animasi." },
          easing: { type: "string", description: "Gaya easing untuk 'set_easing' (CubicV2, Linear, Elastic, Bounce, Constant)." },
          ease_direction: { type: "string", enum: ["In", "Out", "InOut"], description: "Arah easing." },
          time: { type: "number", minimum: 0, description: "Timestamp (detik) untuk 'add_marker'." },
          marker_name: { type: "string", description: "Nama KeyframeMarker untuk 'add_marker'/'remove_marker'." },
          value: { type: "string", description: "Nilai KeyframeMarker untuk 'add_marker'." },
          transition_time: { type: "number", minimum: 0, description: "Jeda transisi antar clip untuk 'splice_clips' (default: 0.08)." },
          limits_mode: { type: "string", enum: ["clamp", "warn", "off"], description: "Mode batas ROM (default: 'clamp')." },
          ...ROUTING_PROPS,
        },
        required: ["target", "operation"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch("edit_animation", String(args.target), JSON.stringify(args), { placeId: args.placeId, studioId: args.studioId }),
  },
  {
    definition: {
      name: "preview_animation",
      description: "Terapkan pose clip KeyframeSequence pada waktu tertentu ke Motor6D.Transform (non-destruktif, C0 utuh) dan kembalikan koordinat 3D tangan/kaki/kepala.",
      annotations: { idempotentHint: true },
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path Model rig di Studio." },
          clip: { type: "string", description: "Nama clip di AnimSaves (opsional, default clip pertama)." },
          time: { type: "number", minimum: 0, description: "Waktu dalam detik." },
          normalized_time: { type: "number", minimum: 0, maximum: 1, description: "Alternatif: waktu ternormalisasi 0.0 s/d 1.0." },
          ...ROUTING_PROPS,
        },
        required: ["target"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch(
        "preview_animation",
        String(args.target),
        JSON.stringify({ clip: args.clip, time: args.time, normalized_time: args.normalized_time }),
        { placeId: args.placeId, studioId: args.studioId }
      ),
  },
];
