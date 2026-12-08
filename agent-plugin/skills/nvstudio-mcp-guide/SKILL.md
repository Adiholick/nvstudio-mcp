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

## Orientasi Spasial, Graf Skrip, Transaksi & Verifikasi Mandiri (v4.0)
- **`get_scene_context`**: orientasi scene dalam 1 panggilan (mode Edit/Play, seleksi aktif, daftar rig + clip + status polusi C0, kontainer VFX, dan status Undo).
- **`spatial_query`** & **`focus_camera`**: raycast 3D, cek bounding box & tabrakan (`bounds_check`), tempel lantai otomatis (`ground_snap`), dan arahkan kamera Studio ke objek kerja.
- **`analyze_script_graph`**: peta `require()`, deteksi circular require & module yatim, serta peta `RemoteEvent`/`RemoteFunction` (caller vs listener).
- **`begin_transaction`** / **`end_transaction`** & **`undo_last`**: gabungkan beberapa operasi AI ke dalam 1 langkah Ctrl+Z atomik (atau rollback penuh).
- **`run_module_test`** & **`run_self_tests`**: jalankan test `ModuleScript` terisolasi (auto-rollback) dan 12 suite self-test Luau di dalam Studio.
- **MCP Resources & Prompts**: `nvstudio://joint-limits/{R15|R6}`, `nvstudio://pose-library`, `nvstudio://vfx/catalog`, serta prompt `choreograph_ultimate_skill`, `animate_attack_with_vfx`, `build_skill_vfx`, `repair_rig`, `port_vfx_between_places`.

## Rigging, Animasi Karakter v4 & Efek Visual v3 (v4.0)
1. **NV-Rig Engine**: `inspect_rig`, `auto_rig`, `edit_rig_joint`, `weld_assembly`, `mirror_rig`, `reset_rig_pose`.
2. **NV-Animation Engine v4**: `animate_character` (mendukung `KeyframeSequence` & native `CurveAnimation`, 17 resep + custom semantik `ik_goal`/`look_at`/`pose`, `spring` secondary physics baking, ekspresi FACS `FaceControls`, ROM clamp, foot planting, quality report), `solve_limb_ik` (analytical 2-link & multi-bone `fabrik` + `tip_offset_local`), `convert_animation_format`, `blend_animations` (body-mask), `retarget_animation` (`R15`↔`R6`), `play_preview` (real-time 60fps + sinkron VFX), `list_animations`, `inspect_animation`, `edit_animation`, `preview_animation`, `scrub_timeline`.
3. **NV-VFX Engine v3**: `compose_vfx` (10 archetype + 9 elemental color harmony + 5 Animated Mesh Layer + Flipbook), `compose_vfx_sequence` & `play_vfx_sequence` (koreografi multi-tahap + Bloom flash + sinkron rig), `generate_vfx_variants` (3 variasi berdampingan), `tune_vfx`, `preview_vfx`, `lint_vfx`, `bind_vfx_to_animation`, `scan_vfx`, `apply_vfx`, `list_vfx_database`, `get_vfx_details`, `delete_vfx`.
