import { ToolModule, ROUTING_PROPS } from "./types";

export const rigTools: ToolModule[] = [
  {
    definition: {
      name: "inspect_rig",
      description: "Inspeksi topologi dan hierarki rig karakter/objek di Studio (Motor6D, Weld, circular dependency, status anchor, posisi poros 3D).",
      annotations: { readOnlyHint: true, idempotentHint: true },
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path objek Model karakter atau objek di Studio (contoh: 'Workspace.Dummy')." },
          ...ROUTING_PROPS,
        },
        required: ["target"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch("edit_rig", String(args.target), JSON.stringify({ action: "inspect" }), { placeId: args.placeId, studioId: args.studioId }),
  },
  {
    definition: {
      name: "edit_rig_joint",
      description: "Operasi sendi NV-Rig Engine: buat Motor6D/Weld baru, geser pivot tanpa mendislokasi part anak, putar poros, reset, selaraskan, atau hapus sendi.",
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path Model karakter/objek di Studio." },
          action: {
            type: "string",
            enum: ["create_joint", "create_weld", "edit_pivot", "rotate_pivot", "reset_pivot", "align_joint", "remove_joint"],
            description: "Aksi manipulasi sendi.",
          },
          joint_name: { type: "string", description: "Nama sendi yang ingin diedit/dihapus." },
          part0: { type: "string", description: "Nama part induk (Part0) untuk create_joint/create_weld." },
          part1: { type: "string", description: "Nama part anak (Part1) untuk create_joint/create_weld." },
          delta_world: { type: "array", minItems: 3, maxItems: 3, items: { type: "number" }, description: "Pergeseran poros dunia [X, Y, Z]." },
          target_world: { type: "array", minItems: 3, maxItems: 3, items: { type: "number" }, description: "Posisi absolut poros dunia [X, Y, Z]." },
          rotate_euler_deg: { type: "array", minItems: 3, maxItems: 3, items: { type: "number" }, description: "Rotasi poros [Pitch, Yaw, Roll] derajat." },
          align_to: { type: "string", enum: ["Part0", "Part1"], description: "Penyelarasan orientasi poros." },
          reanchor: { type: "boolean", description: "Setel Part1 ke Anchored=true saat menghapus sendi." },
          ...ROUTING_PROPS,
        },
        required: ["target", "action"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch(
        "edit_rig",
        String(args.target),
        JSON.stringify({
          action: String(args.action),
          joint_name: args.joint_name,
          part0: args.part0,
          part1: args.part1,
          delta_world: args.delta_world,
          target_world: args.target_world,
          rotate_euler_deg: args.rotate_euler_deg,
          align_to: args.align_to,
          reanchor: args.reanchor,
        }),
        { placeId: args.placeId, studioId: args.studioId }
      ),
  },
  {
    definition: {
      name: "auto_rig",
      description: "Auto-rigging 1-klik untuk Avatar R6, R15, atau Penautan Senjata (Weapon/Tool) dengan kompensasi spasial otomatis.",
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path Model karakter di Studio." },
          rig_type: { type: "string", enum: ["R6", "R15", "Weapon"], description: "Tipe rig yang ingin dibangun." },
          weapon_target: { type: "string", description: "Path objek senjata jika rig_type='Weapon'." },
          target_limb: { type: "string", description: "Bagian tubuh tempat senjata dipasang (contoh: 'RightHand' atau 'Right Arm')." },
          ...ROUTING_PROPS,
        },
        required: ["target", "rig_type"],
      },
    },
    handler: async (args, ctx) => {
      const rigType = String(args.rig_type);
      const action = rigType === "R6" ? "auto_rig_r6" : rigType === "Weapon" ? "rig_weapon" : "auto_rig_r15";
      return ctx.dispatch(
        "edit_rig",
        String(args.target),
        JSON.stringify({ action, weapon_target: args.weapon_target, target_limb: args.target_limb }),
        { placeId: args.placeId, studioId: args.studioId }
      );
    },
  },
  {
    definition: {
      name: "weld_assembly",
      description: "Las (Weld) seluruh komponen BasePart pada sebuah model (aksesori, armor, prop, kendaraan) ke PrimaryPart dengan unanchor aman.",
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path Model atau Folder yang ingin dilas." },
          primary_part: { type: "string", description: "Nama part utama jangkar (opsional)." },
          ...ROUTING_PROPS,
        },
        required: ["target"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch(
        "edit_rig",
        String(args.target),
        JSON.stringify({ action: "weld_assembly", primary_part: args.primary_part }),
        { placeId: args.placeId, studioId: args.studioId }
      ),
  },
  {
    definition: {
      name: "mirror_rig",
      description: "Cerminkan sambungan sendi bilateral (Left <-> Right) sepanjang sumbu simetri X secara matematis.",
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path Model karakter di Studio." },
          source_side: { type: "string", enum: ["Left", "Right"], description: "Sisi sumber yang dicerminkan (default: 'Left')." },
          ...ROUTING_PROPS,
        },
        required: ["target"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch(
        "edit_rig",
        String(args.target),
        JSON.stringify({ action: "mirror", source_side: args.source_side || "Left" }),
        { placeId: args.placeId, studioId: args.studioId }
      ),
  },
  {
    definition: {
      name: "reset_rig_pose",
      description: "Pulihkan rig ke pose rest bersih: kosongkan Motor6D.Transform dan pulihkan C0/C1 yang tercemar dari Attribute NV_RestC0, RigAttachment R15, atau default R6.",
      annotations: { idempotentHint: true },
      inputSchema: {
        type: "object",
        properties: {
          target: { type: "string", description: "Path Model karakter rig di Studio (contoh: 'Workspace.Dummy')." },
          restore_c0: { type: "boolean", description: "Pulihkan C0/C1 dari sumber rest pose (default: true)." },
          ...ROUTING_PROPS,
        },
        required: ["target"],
      },
    },
    handler: async (args, ctx) =>
      ctx.dispatch(
        "reset_rig_pose",
        String(args.target),
        JSON.stringify({ restore_c0: args.restore_c0 !== false }),
        { placeId: args.placeId, studioId: args.studioId }
      ),
  },
];
