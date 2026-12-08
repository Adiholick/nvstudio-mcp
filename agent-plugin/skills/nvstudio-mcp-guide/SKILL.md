---
name: nvstudio-mcp-guide
description: Panduan umum untuk berinteraksi dengan Roblox Studio menggunakan MCP nvstudio-mcp.
---
# nvstudio-mcp-guide

Gunakan skill ini sebagai referensi umum saat bekerja dengan Roblox Studio via `nvstudio-mcp`.

## Dasar Pemanggilan
1. Jika target path tidak diketahui, gunakan perintah eksplorasi seperti `get_children` atau `search_instance` (khusus pencarian berdasarkan nama) terlebih dahulu.
2. Tentukan target path string yang valid (misalnya `game.Workspace.Model.Part`). LLM/Agent tidak bisa berinteraksi menggunakan reference Luau langsung.
3. Gunakan native semantic tools yang tersedia (`execute_luau`, `batch_create_instances`, `get_roblox_docs`, dll.) atau gunakan legacy dispatcher `call_mcp_tool` untuk kompatibilitas.

## Batch Instance Builder (`batch_create_instances` & `batch_set_properties`)
Saat membuat banyak instance (terutama struktur GUI seperti `MainFrame`, `UICorner`, `UIStroke`, `UIListLayout`, `UIPadding`, `ScrollingFrame`, `Spacer`), **JANGAN** membuat instance satu per satu dengan `create_instance`. Gunakan `batch_create_instances`:
- **Mode `tree` (Rekomendasi Utama UI):**
  Membangun seluruh hierarki bersarang dalam 1 roundtrip:
  ```json
  {
    "target": "StarterGui.NVMenu",
    "tree": {
      "className": "Frame",
      "name": "MainFrame",
      "properties": {
        "Size": [0.5, 0, 0.6, 0],
        "Position": [0.5, 0, 0.5, 0],
        "AnchorPoint": [0.5, 0.5],
        "BackgroundColor3": [28, 28, 30]
      },
      "children": [
        { "className": "UICorner", "name": "UICorner", "properties": { "CornerRadius": [0, 10] } },
        { "className": "UIStroke", "name": "UIStroke", "properties": { "Color": [63, 63, 63], "Thickness": 1 } },
        { "className": "UIListLayout", "name": "UIListLayout", "properties": { "SortOrder": "LayoutOrder" } },
        { "className": "UIPadding", "name": "UIPadding", "properties": { "PaddingTop": [0, 10] } }
      ]
    }
  }
  ```
- **Mode `instances` (Flat Array):**
  Membuat banyak objek di berbagai parent berbeda sekaligus:
  ```json
  {
    "instances": [
      { "className": "Part", "name": "LightA", "parent": "Workspace.Lights", "properties": { "Anchored": true } },
      { "className": "Part", "name": "LightB", "parent": "Workspace.Lights", "properties": { "Anchored": true } }
    ]
  }
  ```
- **Pembaruan Massal (`batch_set_properties`):**
  Untuk mengubah properti banyak instance secara atomik dalam 1 pemanggilan:
  ```json
  {
    "updates": [
      { "target": "Workspace.PartA", "properties": { "Transparency": 0.5, "CanCollide": false } },
      { "target": "Workspace.PartB", "properties": { "Color": [255, 0, 0] } }
    ]
  }
  ```

## Verifikasi Dokumentasi Engine Resmi (`get_roblox_docs`)
Sebelum menulis skrip Luau atau menggunakan API/Service yang belum pasti nama properti atau method-nya, **selalu panggil `get_roblox_docs`**:
- **Format Panggilan:**
  - `query`: Nama class, service, datatype, enum, atau library (contoh: `"TweenService"`, `"CanvasGroup"`, `"UDim2"`, `"EasingStyle"`, `"task"`).
  - `member` *(opsional)*: Untuk menghemat token, tentukan nama method atau properti spesifik (contoh: `query: "CanvasGroup", member: "GroupTransparency"`).
- **Keunggulan:** Tool ini membaca data resmi terverifikasi dari Creator Docs dengan caching lokal berkecepatan tinggi (~2 ms) untuk mencegah halusinasi kode Luau.

## Modifikasi Skrip Cerdas (`patch_script_source`)
- Jika hanya ingin mengubah sebagian baris kode tanpa menimpa seluruh file skrip, gunakan `patch_script_source` dengan parameter `search` dan `replacement`.
- Untuk penggantian skrip utuh, gunakan `update_script_source` (otomatis dicek oleh AST Validator di Node.js untuk mencegah syntax error fatal).

## Orientasi, Undo & Verifikasi Mandiri (v3.0)
- **`get_scene_context`**: orientasi scene dalam 1 panggilan (mode Edit/Play, seleksi aktif, daftar rig + clip + status polusi C0, kontainer VFX, dan status Undo).
- **`undo_last`**: setiap operasi mutasi otomatis dibungkus 1 waypoint `ChangeHistoryService`; panggil `undo_last` untuk Ctrl+Z satu langkah.
- **`run_self_tests`**: jalankan suite self-test Luau otomatis langsung di Roblox Studio untuk memverifikasi engine animasi, IK, ROM, dan VFX serializer.
- **MCP Resources & Prompts**: baca `nvstudio://joint-limits/R15`, `nvstudio://pose-library`, `nvstudio://vfx/catalog` atau gunakan prompt `animate_attack_with_vfx`, `build_skill_vfx`, `repair_rig`, `port_vfx_between_places`.

## Rigging, Animasi Karakter & Efek Visual (v3.0)
nvstudio-mcp dilengkapi dengan rangkaian modular tripartit:
1. **NV-Rig Engine** (lihat skill `nvstudio-rig-engine`):
   - `inspect_rig`, `auto_rig`, `edit_rig_joint`, `weld_assembly`, `mirror_rig`, `reset_rig_pose`.
2. **NV-Animation Engine v3** (lihat skill `nvstudio-animation-vfx`):
   - `animate_character` (17 aksi + custom semantik dengan `ik_goal`/`look_at`/`pose`, ROM clamp, foot planting, quality report), `solve_limb_ik`, `list_animations`, `inspect_animation`, `edit_animation`, `preview_animation`, `scrub_timeline`.
3. **NV-VFX Engine v2** (lihat skill `nvstudio-animation-vfx`):
   - `compose_vfx` (10 archetype 5-layer konkret), `tune_vfx`, `preview_vfx`, `lint_vfx`, `bind_vfx_to_animation`, `scan_vfx`, `apply_vfx`, `list_vfx_database`, `get_vfx_details`, `delete_vfx`.
