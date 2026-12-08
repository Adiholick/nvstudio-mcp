export const PROMPTS = [
  {
    name: "animate_attack_with_vfx",
    description: "Alur lengkap membuat animasi serangan + merakit VFX 5-layer konkret + menghubungkan keduanya lewat KeyframeMarker dan ModuleScript binder.",
    arguments: [
      { name: "rig_path", description: "Path rig karakter di Studio (contoh: Workspace.Dummy)", required: true },
      { name: "action", description: "Aksi animasi (melee_slash, heavy_slash, punch, kick, combo_3hit, cast_spell)", required: false },
      { name: "vfx_archetype", description: "Archetype VFX (slash, impact_burst, explosion, beam_laser, lightning)", required: false },
    ],
  },
  {
    name: "build_skill_vfx",
    description: "Merakit efek skill Roblox sebagai Instance konkret 5-layer (patuh Rule 11), audit performa via lint_vfx, preview, lalu simpan ke database.",
    arguments: [
      { name: "skill_name", description: "Nama efek skill (contoh: AzureCrescent)", required: true },
      { name: "archetype", description: "Archetype VFX (slash, aura, explosion, projectile, charge_up, shockwave_ring, beam_laser, heal, lightning)", required: true },
      { name: "color_theme", description: "Tema warna (contoh: cyan-putih, api-oranye, ungu-gelap)", required: false },
    ],
  },
  {
    name: "repair_rig",
    description: "Diagnostik dan perbaikan rig karakter (cek polusi C0, circular dependency, status anchor, lalu reset_rig_pose atau auto_rig).",
    arguments: [
      { name: "rig_path", description: "Path model karakter di Studio (contoh: Workspace.Dummy)", required: true },
    ],
  },
  {
    name: "port_vfx_between_places",
    description: "Memindahkan VFX dari Place A ke Place B secara higienis via scan_vfx → apply_vfx → lint_vfx.",
    arguments: [
      { name: "source_path", description: "Path VFX di Place sumber", required: true },
      { name: "target_path", description: "Path tujuan di Place target", required: true },
    ],
  },
  {
    name: "choreograph_ultimate_skill",
    description: "Koreografi skill ultimate v4.0 dalam 1 transaksi atomik: CurveAnimation + Spring Physics + FACS + Multi-Stage VFX Sequence + Real-Time Synchronized Playback.",
    arguments: [
      { name: "rig_path", description: "Path rig karakter di Studio (contoh: Workspace.Dummy)", required: true },
      { name: "skill_name", description: "Nama skill ultimate (contoh: AzureDomainSlash)", required: true },
      { name: "element", description: "Elemen VFX (fire, ice, lightning, void, holy, poison, wind, blood, cosmic)", required: false },
    ],
  },
];

export function renderPrompt(name: string, args: Record<string, string> = {}) {
  switch (name) {
    case "animate_attack_with_vfx": {
      const rig = args.rig_path || "Workspace.Dummy";
      const action = args.action || "melee_slash";
      const arch = args.vfx_archetype || "slash";
      return {
        description: `Buat animasi ${action} + VFX ${arch} pada ${rig}`,
        messages: [
          {
            role: "user" as const,
            content: {
              type: "text" as const,
              text: [
                `Buat animasi '${action}' lengkap dengan VFX '${arch}' untuk rig '${rig}'. Ikuti alur verifikasi ini:`,
                `1. Panggil get_scene_context untuk memastikan rig valid dan tidak ada C0 tercemar (bila pollutedMotors > 0, panggil reset_rig_pose dulu).`,
                `2. Panggil animate_character pada '${rig}' dengan action='${action}', lalu periksa objek 'quality' (romViolations, footSliding, groundPenetration, warnings). Perbaiki bila ada warning via edit_animation.`,
                `3. Panggil compose_vfx dengan archetype='${arch}' (Instance konkret di ReplicatedStorage.VFX, dilarang hardcoded script) dan cek lint.score >= 85.`,
                `4. Panggil bind_vfx_to_animation untuk memasang KeyframeMarker pada frame puncak serangan dan membuat ModuleScript binder tipis.`,
                `5. Uji visual dengan preview_animation pada frame impact dan preview_vfx pada template VFX.`,
              ].join("\n"),
            },
          },
        ],
      };
    }

    case "build_skill_vfx": {
      const skill = args.skill_name || "CustomSkillVFX";
      const arch = args.archetype || "explosion";
      const color = args.color_theme || "cyan";
      return {
        description: `Rakit VFX konkret '${skill}' (${arch}, tema ${color})`,
        messages: [
          {
            role: "user" as const,
            content: {
              type: "text" as const,
              text: [
                `Rakit efek skill '${skill}' menggunakan archetype '${arch}' dengan palet warna tema '${color}':`,
                `1. Gunakan compose_vfx agar hasilnya berupa Instance konkret di ReplicatedStorage.VFX (dilarang script Instance.new runtime).`,
                `2. Jika perlu penyesuaian rona/skala/intensitas, gunakan tune_vfx.`,
                `3. Jalankan lint_vfx: pastikan 0 issues dan estimasi peakParticles < 400.`,
                `4. Jalankan preview_vfx untuk memverifikasi burst & durasi.`,
                `5. Opsional: simpan ke database lintas-proyek via scan_vfx.`,
              ].join("\n"),
            },
          },
        ],
      };
    }

    case "repair_rig": {
      const rig = args.rig_path || "Workspace.Dummy";
      return {
        description: `Audit dan perbaiki rig '${rig}'`,
        messages: [
          {
            role: "user" as const,
            content: {
              type: "text" as const,
              text: [
                `Audit dan perbaiki rig '${rig}':`,
                `1. Panggil inspect_rig pada '${rig}' untuk memeriksa circular dependency, part Anchored yang seharusnya false, dan daftar Motor6D.`,
                `2. Panggil get_scene_context untuk mengecek apakah ada Motor6D.C0 tercemar (pollutedMotors).`,
                `3. Jika C0 tercemar, panggil reset_rig_pose. Jika sendi belum lengkap, gunakan auto_rig atau edit_rig_joint.`,
                `4. Verifikasi kembali dengan inspect_rig hingga 0 masalah.`,
              ].join("\n"),
            },
          },
        ],
      };
    }

    case "port_vfx_between_places": {
      const src = args.source_path || "Workspace.VFX";
      const dst = args.target_path || "ReplicatedStorage.VFX";
      return {
        description: `Port VFX dari '${src}' ke '${dst}'`,
        messages: [
          {
            role: "user" as const,
            content: {
              type: "text" as const,
              text: [
                `Pindahkan VFX dari '${src}' ke '${dst}' secara higienis:`,
                `1. Panggil list_connected_studios untuk mendapatkan placeId sumber dan tujuan.`,
                `2. Jalankan scan_security pada '${src}' untuk memastikan bebas skrip backdoor.`,
                `3. Panggil scan_vfx pada '${src}' (placeId sumber) dan pastikan integritas='ok'.`,
                `4. Panggil apply_vfx dengan ID hasil scan ke '${dst}' (placeId tujuan).`,
                `5. Jalankan lint_vfx dan preview_vfx pada hasil di tujuan.`,
              ].join("\n"),
            },
          },
        ],
      };
    }

    case "choreograph_ultimate_skill": {
      const rig = args.rig_path || "Workspace.Dummy";
      const skill = args.skill_name || "UltimateSkill";
      const el = args.element || "lightning";
      return {
        description: `Koreografi ultimate skill '${skill}' (${el}) pada ${rig}`,
        messages: [
          {
            role: "user" as const,
            content: {
              type: "text" as const,
              text: [
                `Bangun skill ultimate '${skill}' (elemen '${el}') untuk '${rig}' dengan alur v4.0:`,
                `1. Panggil begin_transaction(name="${skill}") agar seluruh pembuatan menjadi 1 langkah Ctrl+Z.`,
                `2. Panggil animate_character pada '${rig}' dengan action='heavy_slash' (atau 'cast_spell'), format='CurveAnimation', spring=true, expression='battle_shout', plant_feet=true.`,
                `3. Panggil compose_vfx_sequence dengan 4 tahap (charge_up -> slash + crescent_arc + flash_bloom -> shockwave_ring + ground_crater -> impact_burst) memakai element='${el}'.`,
                `4. Panggil bind_vfx_to_animation untuk menautkan sequence ke marker animasi.`,
                `5. Panggil end_transaction(action="commit"), lalu jalankan play_vfx_sequence dengan sync_rig='${rig}' dan focus_camera agar langsung terlihat real-time di Viewport!`,
              ].join("\n"),
            },
          },
        ],
      };
    }

    default:
      throw new Error(`Prompt tidak dikenal: ${name}`);
  }
}
