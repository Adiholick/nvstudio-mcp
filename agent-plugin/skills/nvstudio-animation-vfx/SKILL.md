---
name: nvstudio-animation-vfx
description: Panduan AI Agent untuk membuat animasi karakter halus (Walk, Slash, Punch, Idle, Custom IK) menggunakan NV-Animation Engine dan mengelola efek visual lintas-proyek dengan NV-VFX Database di Roblox Studio.
---

# NVStudio Animation Engine & VFX Subsystem Guide

Panduan resmi untuk AI Agent dalam memanfaatkan kemampuan pembuatan animasi karakter manusiawi (*Human-like Motion Synthesis*) dan sistem efek visual portabel lintas-proyek.

---

## 1. Pembuatan & Iterasi Animasi Karakter (v4)

> **Prinsip Emas:** `Pose.CFrame` = delta `Motor6D.Transform` (C0 rig tidak pernah dimodifikasi). Jika rig lama tercemar, panggil `reset_rig_pose`.

### Tool Animasi Lengkap:
- **`animate_character`**: mendukung `format: "KeyframeSequence"` maupun native **`"CurveAnimation"`** (`EulerRotationCurve` + tangent Catmull-Rom + `MarkerCurve` + saluran **`FaceControls` FACS** via `expression: "auto" | "angry" | "battle_shout" | "focused" | "pain" | "shock" | "smirk" | "happy" | "blink"`), **Spring-Damper secondary physics baking** (`spring: true`), 17 resep aksi + `custom` semantik (`pose`, `angles`, `ik_goal`, `look_at`, `vfx_events`, `weight`, `mirror`, `plant_feet`, `overlap`, `breathing`, `limits_mode`).
- **`solve_limb_ik`**: analytical 2-link $O(1)$ atau multi-bone **`solver: "fabrik"`** (full-body reach & weapon-tip aiming via `tip_offset_local`).
- **`convert_animation_format`**: konversi dua arah `KeyframeSequence` ↔ `CurveAnimation`.
- **`blend_animations`**: gabungkan 2 clip dengan body-mask (`upper_body`, `lower_body`, `left_arm`, `right_arm`, `head`, `additive`) — misal `run_cycle` + `melee_slash` → `run_slash`.
- **`retarget_animation`**: konversi `R15` ↔ `R6` + kompensasi rasio tinggi karakter.
- **`play_preview`**: playback real-time 60fps di Edit Mode Viewport (animasi + FACS + pemicu VFX sinkron pada marker + framing kamera).
- **`list_animations`**, **`inspect_animation`**, **`edit_animation`**, **`preview_animation`**, **`scrub_timeline`**, **`reset_rig_pose`**.

### Kaidah Kinematika Manusiawi & Pencegahan Dislokasi (Human-Like Rules):
Saat menyusun pose kunci (`custom`) atau memilih parameter aksi, Anda WAJIB mematuhi kaidah biomekanik alami:
1. **Anti-Patah Tulang & Rentang Sudut Aman (ROM Limits)**:
   - **Siku (`LeftElbow`, `RightElbow`)**: Hinge joint (1-DOF). Hanya boleh menekuk pada sumbu Pitch ke depan/dalam ($0^\circ \dots 145^\circ$). **MUTLAK DILARANG SUDUT NEGATIF** ($< 0^\circ$) yang menyebabkan hiperekstensi siku / patah ke belakang. **DILARANG ROTASI ROLL ATAU YAW**.
   - **Lutut (`LeftKnee`, `RightKnee`)**: Hinge joint (1-DOF). Hanya boleh menekuk pada sumbu Pitch ke belakang ($0^\circ \dots 135^\circ$). **MUTLAK DILARANG SUDUT NEGATIF** ($< 0^\circ$) yang menyebabkan lutut patah ke depan. **DILARANG ROTASI ROLL ATAU YAW**.
   - **Bahu & Paha**: Batasi gerakan dalam rentang wajar manusia. Dilarang memutar lengan/kaki $> 180^\circ$ mendadak yang memelintir sendi atau menembus mesh torso/kepala (*clipping*).
   - **Leher & Kepala**: Pitch $-35^\circ \dots 45^\circ$, twist yaw $\le \pm 65^\circ$. DILARANG memutar leher melebihi $70^\circ$ yaw (seperti burung hantu/kesurupan).
2. **Isolasi Sendi & Efisiensi Gerak (Hanya Gerakkan Sendi yang Relevan)**:
   - **Intentional Movement**: Gerakkan HANYA sendi-sendi yang menjadi *Primary Movers* dari aksi tersebut.
   - **DILARANG Gerakan Acak / Spastik (*Anti-Spastic Flailing*)**: Jangan menggerakkan sendi tubuh yang tidak relevan secara serampangan. Misalnya saat animasi memukul dengan tangan kanan, sendi tangan kiri cukup berada pada pose bersiap (*guard pose*) tanpa mengejang, dan kedua kaki tetap menapak stabil.
   - **Foot-Planting & Kestabilan Titik Berat**: Kaki yang bertindak sebagai tumpuan lantai tidak boleh meluncur (*sliding*), melayang (*floating*), atau amblas ke tanah. Root bobbing dijaga wajar ($\pm 0.1 \dots 0.2$ stud).

---

## 2. Kalkulasi Kinematika Lengan / Kaki (`solve_limb_ik`)

Gunakan tool `solve_limb_ik` untuk mengarahkan telapak tangan atau kaki karakter ke target koordinat 3D secara instan menggunakan solver analitis sudut tertutup $O(1)$ (Hukum Cosinus).

### Parameter:
- `target`: Path ke karakter rig (contoh: `"Workspace.Dummy"`).
- `limb`: Anggota tubuh (`"LeftArm"`, `"RightArm"`, `"LeftLeg"`, atau `"RightLeg"`).
- `goal`: Array posisi 3D `[X, Y, Z]` di world space.
- `pole`: Array arah tekukan siku/lutut `[X, Y, Z]` (opsional).
- `apply_to_rig`: Boolean apakah langsung diterapkan ke sendi karakter di Studio (default: `true`).

---

## 3. Scrubbing Timeline & Preview VFX (`scrub_timeline`)

Gunakan tool `scrub_timeline` untuk menggeser playhead waktu animasi dan memicu semburan (burst) partikel VFX pada timestamp tertentu langsung di Viewport Studio tanpa perlu memutar animasi secara penuh:

### Parameter:
- `target`: Path model karakter rig atau folder VFX (contoh: `"Workspace.Dummy"`).
- `time`: Posisi timestamp waktu dalam detik (contoh: `0.35`).
- `action`: Aksi animasi yang di-scrub (`"melee_slash"`, `"walk_cycle"`, `"punch"`, `"idle_breath"`).
- `emit_vfx`: Boolean apakah memicu semburan partikel pada frame waktu ini (default: `true`).
- `emit_count`: Jumlah partikel yang disemburkan (default: `20`).

---

## 4. Modifikasi Properti Partikel & VFX (`set_properties` / `batch_set_properties`)

Gunakan `set_properties` untuk mengubah properti partikel VFX secara granular, termasuk `ColorSequence`, `NumberSequence`, `NumberRange`, dan `Rate`:
```json
{
  "target": "Workspace.FlameBurst.ParticleEmitter",
  "properties": {
    "Rate": 50,
    "Speed": [15, 30],
    "Size": [
      [0, 1.5, 0],
      [1, 0.2, 0]
    ],
    "Color": [
      [0, [1, 0.8, 0.2]],
      [1, [0.8, 0.1, 0]]
    ]
  }
}
```

---

## 5. Pindai Efek Visual Lintas-Proyek (`scan_vfx`)

Gunakan tool `scan_vfx` pada Project A untuk mengekstrak seluruh hierarki partikel, beam, trail, dan light menjadi tabel data murni yang disimpan secara persisten di database MCP.

### Parameter:
- `target`: Path objek di Studio (contoh: `"Workspace.FireSpell"`).
- `name`: Nama efek visual di database (contoh: `"FlameBurst_Ultimate"`).
- `category`: Kategori efek (`"Slash"`, `"Explosion"`, `"Aura"`, `"Projectile"`, `"Magic"`, `"Impact"`, `"Beam"`, atau `"Ambient"`).
- `tags`: Array kata kunci (contoh: `["fire", "orange", "anime"]`).

---

## 6. Authoring, Choreography, Mesh Layers, Preview & Audit VFX (v3)

- **`compose_vfx`**: bangun template Instance konkret 5-layer di `ReplicatedStorage.VFX.<Category>` dari 10 archetype + 9 **Elemental Color Harmony** (`fire`, `ice`, `lightning`, `void`, `holy`, `poison`, `wind`, `blood`, `cosmic`) + 5 **Animated Mesh Layer** (`shockwave_dome`, `shockwave_ring`, `crescent_arc`, `ground_crater`, `pillar_beam`) + **Flipbook** + Attribute `EmitCount`/`EmitDelay`/`EmitDuration`.
- **`compose_vfx_sequence`** & **`play_vfx_sequence`**: rakit koreografi VFX multi-tahap (Charge → Slash/Mesh/Bloom Flash → Crater → Impact) dan putar secara real-time sinkron dengan rig animasi (`sync_rig`/`sync_clip`).
- **`generate_vfx_variants`**: buat 3 variasi VFX berdampingan di Workspace (Compact/Balanced/Cinematic atau 3 elemen berbeda) + framing kamera otomatis.
- **`tune_vfx`**, **`preview_vfx`**, **`lint_vfx`**, **`bind_vfx_to_animation`**, **`apply_vfx`**, **`get_vfx_details`**.

---

## 7. Dekomposisi Partikel Prosedural & Pembedahan Aset Creator Store (Asset Surgery)

### Aturan Wajib: VFX Berupa Instance Konkret (Bukan Script Hardcoded)
- **MUTLAK:** Seluruh efek visual (`ParticleEmitter`, `Beam`, `Trail`, `Attachment`, `PointLight`, `Sound`) WAJIB dibuat sebagai **Roblox Instance konkret di dalam DataModel** (misalnya di dalam folder template `ReplicatedStorage.VFX.<Kategori>.<NamaEfek>`, `Workspace`, atau Attachment rig karakter), menggunakan tool MCP (`batch_create_instances`, `create_instance`, `set_properties`, atau `apply_vfx`).
- **DILARANG KERAS** membuat script Luau hardcoded yang memuat puluhan/ratusan baris `Instance.new("ParticleEmitter")`, tabel konfigurasi properti masif di dalam script runtime, atau loop script generator partikel lewat kode.
- **Peran Script Luau Terbatas pada Runtime Controller / Trigger**: Script Luau (Server/Client) HANYA bertindak untuk meng-clone template dari `ReplicatedStorage.VFX`, menempatkannya ke target/Attachment, memanggil `:Emit(count)` atau mengaktifkan `Enabled = true/false` sementara, dan membersihkan via `Debris:AddItem`. Script dilarang merakit struktur partikel dari nol!

DILARANG mengambil free model mentah dari Creator Store untuk efek skill/kemampuan game. Seluruh efek wajib dirakit secara prosedural atau dibedah secara higienis melalui alur berikut:

### A. Blueprint 5-Layer Prosedural Wajib:
1. **Core Anchor**: Objek bola neon (`Ball`, `Neon`, transparansi $0.2-0.4$) atau `Attachment` pusat gravitasi.
2. **Rotational Emitters**: `ParticleEmitter` berkecepatan putar tinggi (`RotSpeed = [400, 700]`) dengan akselerasi inward (menyedot ke pusat).
3. **Ribbons & Blades**: 4 `Beam` atau `ParticleEmitter` silang (*X-Shape*) untuk membentuk bilah energi berputar.
4. **Atmosphere & Shockwave**: `PointLight` dinamis (Range: 12, Brightness: 3, Color Cyan/Orange) + partikel cincin gelombang kejut (*Ring Wave*).
5. **Acoustic SFX**: Objek `Sound` (Charge whine frekuensi tinggi + Burst explosion impact).

### B. Pengambilan Aset Creator Store yang Sah & Higienis:
- **`Images` (Decals/Textures)**: Cari aset visual 2D (seperti *wind swirl*, *energy blade*, *magic ring*, *lightning sprite*). Salin `Texture` ID dan gunakan langsung di properti `Texture` dari `ParticleEmitter` atau `Beam`.
- **`Visual Effects` (Sub-kategori `Particle Effects`)**: Jika mengimpor preset partikel kompleks:
  1. Jalankan `scan_security` untuk memastikan 100% bebas script backdoor dan `require(id)`.
  2. Ekstrak hanya instance visual (`ParticleEmitter`, `Beam`, sequences).
  3. Hapus model pembungkus asli dan seluruh script bawaan.
  4. Rakit ulang ke rig karakter via `batch_create_instances`.
  5. Simpan ke NV-VFX Database via `scan_vfx`.

### C. Contoh Blueprint Perakitan Prosedural (`batch_create_instances`):
```json
{
  "instances": [
    {
      "className": "Attachment",
      "parent": "Workspace.Dummy.RightHand",
      "name": "RasenAnchor",
      "properties": {
        "Position": [0, -1.2, 0]
      },
      "children": [
        {
          "className": "Part",
          "name": "CoreOrb",
          "properties": {
            "Shape": "Ball",
            "Size": [1.2, 1.2, 1.2],
            "Material": "Neon",
            "Color": [0, 0.85, 1],
            "Transparency": 0.25,
            "CanCollide": false,
            "Anchored": false
          }
        },
        {
          "className": "ParticleEmitter",
          "name": "InwardSwirl",
          "properties": {
            "Rate": 60,
            "Lifetime": [0.3, 0.5],
            "Speed": [1, 3],
            "RotSpeed": [400, 800],
            "Acceleration": [0, 0, 0],
            "Color": [
              [0, [0.4, 0.9, 1]],
              [1, [0.9, 1, 1]]
            ],
            "Size": [
              [0, 1.8, 0],
              [1, 0.2, 0]
            ],
            "Transparency": [
              [0, 0.8, 0],
              [0.5, 0.1, 0],
              [1, 1, 0]
            ]
          }
        },
        {
          "className": "PointLight",
          "name": "AmbientGlow",
          "properties": {
            "Color": [0, 0.8, 1],
            "Range": 14,
            "Brightness": 3.5,
            "Shadows": true
          }
        },
        {
          "className": "Sound",
          "name": "ChargeSFX",
          "properties": {
            "Volume": 0.85,
            "Looped": true,
            "PlaybackSpeed": 1.15
          }
        }
      ]
    }
  ]
}
```


