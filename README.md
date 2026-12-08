# nvstudio-mcp 🚀

**nvstudio-mcp** (`v4.0.0`) adalah jembatan **Model Context Protocol (MCP)** lokal berlatensi rendah yang menghubungkan AI Coding Agent Anda (**Antigravity IDE**, **Cursor**, **Claude Desktop / Claude Code**, **Windsurf**, **Codex**, **OpenCode**) secara langsung ke **Roblox Studio**.

Dengan **63 MCP tools**, **7 MCP resources**, dan **5 workflow prompts**, AI dapat membaca/mem-patch skrip Luau secara aman, membangun hierarki UI/Instance secara massal, mengaudit backdoor aset Creator Store, melakukan rigging headless R6/R15/Weapon, membuat animasi `KeyframeSequence` & `CurveAnimation` (dengan physics & FACS), merakit koreografi VFX multi-tahap sebagai Instance konkret, serta memverifikasi hasilnya langsung di Viewport Roblox Studio.

Sistem ini menggunakan **Hybrid Architecture**:
- **Node.js MCP & Bridge Server (`src/`)**: Komunikasi MCP via `stdio`, WebSocket Duplex (`ws://127.0.0.1:3055/ws`) dengan fallback HTTP Long-Polling, Web Dashboard lokal, VFX Database persisten (`data/vfx/`), dan cache Roblox Creator Docs.
- **Roblox Studio Plugin (`studio-plugin/nvstudio_mcp.rbxmx`)**: Mengeksekusi seluruh perintah langsung di DataModel Studio lengkap dengan integrasi `ChangeHistoryService` (Undo/Ctrl+Z) dan self-test internal.
- **AI Agent Plugin (`agent-plugin/`)**: Menyediakan *skills* dan aturan standar desain GUI, animasi kinematis, rigging, dan struktur VFX konkret.

---

## 🌟 Fitur Utama

### 1. 🧠 Smart MCP Intelligence, Spatial 3D & Transaksi Atomik
- **Orientasi Scene 1-Panggilan (`get_scene_context`)**: Melaporkan mode Edit/Play, seleksi aktif, daftar rig (tipe R6/R15, jumlah motor, status polusi `C0`), kontainer VFX, dan status Undo.
- **Mata Spasial 3D (`spatial_query`)**: Raycast ke permukaan dunia, pemeriksaan bounding-box & tabrakan (`bounds_check`), serta perataan objek tepat ke lantai (`ground_snap`).
- **Camera Director (`focus_camera`)**: Framing kamera sinematik otomatis (`front`, `back`, `side`, `left`, `three_quarter`, `top`, `low_angle`, dan `orbit_preview` 360°).
- **Script Dependency & Remote Graph (`analyze_script_graph`)**: Memetakan seluruh `require()` (mendeteksi circular require & `ModuleScript` yatim) serta `RemoteEvent`/`RemoteFunction` (caller vs listener) dengan *time-sliced yielding* yang mampu memindai place besar (870.000+ descendants dalam <1 detik).
- **Transaksi Multi-Tool Atomik (`begin_transaction` / `end_transaction`) & `undo_last`**: Menggabungkan rangkaian perubahan menjadi **1 langkah Ctrl+Z** atau membatalkan semuanya secara atomik (`cancel`).
- **Isolated Module Test Runner (`run_module_test`)**: Menjalankan fungsi pada `ModuleScript` menggunakan clone terisolasi, menangkap log, dan otomatis rollback perubahan DataModel.
- **Studio Self-Test Suite (`run_self_tests`)**: Menjalankan **14 pengujian otomatis** langsung di dalam Roblox Studio (serializer, keamanan, IK, ROM, CurveAnimation, spring physics, FABRIK, blending, dan VFX sequence).

### 2. 📝 Safe Luau Scripting & Pre-Commit Validation
- **Edit Presisi & Patch Parsial (`update_script_source`, `patch_script_source`)**: Mendukung penggantian exact chunk (`target_content`) maupun rentang baris (`start_line`/`end_line`).
- **Pre-Commit Luau Syntax Validator**: Memvalidasi keseimbangan kurung, blok `if`/`elseif`/`end`/`repeat`/`until`, string multiline `[[ ]]`, interpolated string backtick `` `...{expr}...` ``, dan nested Luau `if`-expression sebelum kode ditulis ke Studio.
- **Backup & Rollback (`rollback_script`)**: Menyimpan snapshot otomatis di sesi Studio (hingga 15 versi per script) serta arsip lokal `.history/`.
- **Pencarian Kode Cepat (`script_grep`)**: Mencari string atau pola di seluruh skrip game dengan *time-sliced yielding*.

### 3. 🏗️ NV-Rig Engine (Headless Rigging & Kinematics)
- **Inspeksi Topologi Rig (`inspect_rig`)**: Memeriksa `Motor6D`/`Weld`, circular dependency, status `Anchored`, dan posisi poros 3D.
- **Manipulasi Poros Anti-Dislokasi (`edit_rig_joint`)**: Menggeser atau memutar pivot `C0` dengan kompensasi `C1` simultan (`C1_new = C1_old * C0_old:ToObjectSpace(C0_new)`) agar part anak tidak bergeser.
- **Auto-Rigging 1-Klik (`auto_rig`)**: Membangun kerangka standar untuk **R6**, **R15**, atau menautkan **Weapon/Tool** ke limb karakter.
- **Assembly Welding & Symmetry (`weld_assembly`, `mirror_rig`, `reset_rig_pose`)**: Mengelas seluruh part prop/armor ke `PrimaryPart`, mencerminkan sendi Left ↔ Right, dan memulihkan rest pose bersih tanpa merusak `C0`.

### 4. 🏃 NV-Animation Engine v4
- **17 Resep Aksi Bawaan + Custom Semantic Poses (`animate_character`)**: `walk_cycle`, `run_cycle`, `idle_breath`, `crouch_idle`, `melee_slash`, `heavy_slash`, `punch`, `kick`, `combo_3hit`, `jump`, `dash`, `dodge_roll`, `block`, `cast_spell`, `hit_reaction`, `death`, `wave`, dan `custom`.
- **Native `CurveAnimation` & Ekspresi Wajah FACS (`convert_animation_format`)**: Mendukung konversi dua arah `KeyframeSequence` ↔ `CurveAnimation` dengan tangent Cubic Catmull-Rom, `MarkerCurve`, dan 9 preset ekspresi `FaceControls` (`neutral`, `angry`, `battle_shout`, `focused`, `pain`, `shock`, `smirk`, `happy`, `blink`).
- **Kinematika Manusiawi & Anti-Dislokasi**: Seluruh pose disimpan sebagai delta `Motor6D.Transform` (menjaga `C0` rig tetap utuh), penegakan batas anatomis sendi (ROM clamp siku/lutut 1-DOF), foot-planting, dan laporan kualitas otomatis.
- **Spring-Damper Secondary Physics & Multi-Bone FABRIK IK (`solve_limb_ik`)**: Bake overshoot/follow-through organik, solver analitik 2-link $O(1)$, dan multi-bone FABRIK untuk *full-body reach* atau *weapon-tip aiming*.
- **Editing, Blending, Retargeting & Real-Time 60fps Preview**: `list_animations`, `inspect_animation`, `edit_animation` (retime, scale intensity, mirror, loop, priority, easing, markers, splice combo), `blend_animations` (body-mask seperti `run_cycle` + `melee_slash` → `run_slash`), `retarget_animation` (`R15` ↔ `R6`), `scrub_timeline`, `preview_animation`, dan `play_preview` langsung di Viewport Edit Mode.

### 5. ✨ NV-VFX Engine v3 & Cross-Project VFX Database
- **Rakit VFX Konkret 5-Layer (`compose_vfx`)**: Membangun Instance Roblox konkret (bukan script `Instance.new` runtime) dari **10 archetype** (`slash`, `impact_burst`, `aura`, `projectile`, `explosion`, `charge_up`, `shockwave_ring`, `beam_laser`, `heal`, `lightning`), **9 tema elemen** (`fire`, `ice`, `lightning`, `void`, `holy`, `poison`, `wind`, `blood`, `cosmic`), harmoni warna otomatis (`complementary`, `triadic`, `analogous`), Flipbook, dan **5 Animated Mesh Layer** (`shockwave_dome`, `shockwave_ring`, `crescent_arc`, `ground_crater`, `pillar_beam`).
- **Multi-Stage Choreography & 3-Way Variant Studio (`compose_vfx_sequence`, `play_vfx_sequence`, `generate_vfx_variants`)**: Koreografi skill multi-tahap (Charge → Slash/Bloom → Shockwave/Crater → Impact) yang bisa diputar real-time sinkron dengan animasi karakter, serta generator 3 variasi berdampingan untuk perbandingan cepat.
- **Tuning, Linting, Preview & Animation Binding (`tune_vfx`, `lint_vfx`, `preview_vfx`, `bind_vfx_to_animation`)**: Geser hue/skala/intensitas/TimeScale, audit budget performa (skor 0–100 & estimasi puncak partikel), pratinjau deterministik, dan pengikatan VFX ke `KeyframeMarker` via `ModuleScript` binder tipis.
- **Database VFX Persisten Lintas-Proyek (`scan_vfx`, `apply_vfx`, `list_vfx_database`, `get_vfx_details`, `delete_vfx`)**: Serialisasi v2 bebas korupsi (`data/vfx/`), dilengkapi 5 preset bawaan, pencarian berbobot, filter warna/partikel, validasi integritas, dan *allowlist* class/properti pada deserializer.

### 6. ⚡ Batch Builder, DataModel & Terrain
- **Operasi Instance & Hierarki (`get_children`, `get_full_tree`, `get_properties`, `set_properties`, `create_instance`, `delete_instance`, `search_instance`)**: Eksplorasi dan modifikasi objek DataModel dengan guardrail anti-hapus service utama & proteksi `force: true` untuk objek ber-descendant >10.
- **Batch Builder (`batch_create_instances`, `batch_set_properties`)**: Membuat pohon hierarki UI/objek bersarang puluhan tingkat atau mengubah banyak properti sekaligus dalam 1 transaksi (mendukung `Vector3`, `Vector2`, `UDim`, `UDim2`, `Color3`, `CFrame`, `NumberRange`, `NumberSequence`, `ColorSequence`, `Rect`, `BrickColor`, `EnumItem`, dan relasi `Instance`).
- **Voxel Terrain (`generate_terrain`)**: Membuat blok voxel terrain di `Workspace.Terrain` berdasarkan material, posisi, dan ukuran.

### 7. 🛡️ Asset Security Scanner & Creator Store Tools
- **Audit Keamanan Heuristik (`scan_security`, `preview_asset`)**: Memindai skrip backdoor `require(<id>)`, `loadstring`, `getfenv`/`setfenv`, eksfiltrasi Discord webhook, IP logger (`webhook.site`, `grabify.link`, `iplogger`, `blasze`), forced Robux purchase/teleport, `string.char`/byte/hex obfuscation, off-screen whitespace hiding, dan nama skrip virus klasik.
- **Sanitasi Otomatis (`insert_asset`) & Pencarian Aset (`search_asset`)**: Memuat aset Creator Store secara aman dengan `strip_scripts = true` dan `scan_security = true` secara default, serta pencarian publik Model, Audio, Decal, dan Image.

### 8. 📚 Live Roblox Engine API Docs (`get_roblox_docs`)
- Mengambil dokumentasi resmi dari Roblox Creator Docs (`Classes`, `Datatypes`, `Enums`, `Libraries`) dengan filter member spesifik dan disk cache lokal (`.cache/roblox-docs/`) agar AI tidak berhalusinasi properti/API.

### 9. 🖥️ Dual-Mode Transport, Multi-Studio Routing & Web Dashboard
- **WebSocket Duplex (`<1ms`) + Fallback Long-Polling**: Plugin Studio otomatis terhubung via WebSocket native dan beralih ke HTTP Long-Polling bila perlu, dengan auto-recovery peer cepat saat heartbeat `pong` diterima.
- **Multi-Studio Routing (`list_connected_studios`)**: Mendukung banyak jendela Roblox Studio sekaligus dengan routing spesifik via parameter `placeId` atau `studioId`.
- **Bridge Web Dashboard (`http://127.0.0.1:3055`)**:
  - **Activity Log**: Stream log real-time dengan filter kategori (`Task`, `Batch`, `Security`, `Docs`, `Patch`, `Luau`, `Error`, `System`).
  - **Session Diagnostics & Studios**: Statistik tugas, uptime, dan tabel sesi Roblox Studio aktif.
  - **NV-VFX Database & Library**: Jelajah preset/hasil scan, filter kategori, Scan dari Studio, Apply ke Studio, Inspeksi Data JSON lengkap, dan hapus item.
  - **Roblox Docs Explorer**: Pencarian dokumentasi engine langsung dari browser + tombol salin Markdown.

---

## 🛠️ Katalog Lengkap MCP Tools (63 Tools)

| Kategori | Jumlah | Daftar Tools |
| :--- | :---: | :--- |
| **Core, DataModel & Terrain** | 11 | `execute_luau`, `get_children`, `get_full_tree`, `get_properties`, `set_properties`, `create_instance`, `delete_instance`, `search_instance`, `generate_terrain`, `batch_create_instances`, `batch_set_properties` |
| **Scripting & Luau Sync** | 5 | `get_script_source`, `update_script_source`, `patch_script_source`, `rollback_script`, `script_grep` |
| **Assets & Security Audit** | 4 | `preview_asset`, `scan_security`, `insert_asset`, `search_asset` |
| **NV-Rig Engine** | 6 | `inspect_rig`, `edit_rig_joint`, `auto_rig`, `weld_assembly`, `mirror_rig`, `reset_rig_pose` |
| **NV-Animation Engine v4** | 11 | `animate_character`, `solve_limb_ik`, `scrub_timeline`, `list_animations`, `inspect_animation`, `edit_animation`, `preview_animation`, `convert_animation_format`, `blend_animations`, `retarget_animation`, `play_preview` |
| **NV-VFX Engine v3 & DB** | 13 | `scan_vfx`, `apply_vfx`, `list_vfx_database`, `get_vfx_details`, `delete_vfx`, `compose_vfx`, `tune_vfx`, `preview_vfx`, `lint_vfx`, `bind_vfx_to_animation`, `compose_vfx_sequence`, `play_vfx_sequence`, `generate_vfx_variants` |
| **Context, Spatial, Graph, Test & Docs** | 13 | `get_scene_context`, `undo_last`, `run_self_tests`, `spatial_query`, `focus_camera`, `analyze_script_graph`, `begin_transaction`, `end_transaction`, `run_module_test`, `get_logs`, `list_connected_studios`, `get_roblox_docs`, `call_mcp_tool` |

### 📦 MCP Resources & Prompts
- **Static Resources (6):** `nvstudio://guide/animation`, `nvstudio://guide/rig`, `nvstudio://joint-limits/R15`, `nvstudio://joint-limits/R6`, `nvstudio://pose-library`, `nvstudio://vfx/catalog`
- **Resource Template (1):** `nvstudio://vfx/{id}`
- **Workflow Prompts (5):** `animate_attack_with_vfx`, `build_skill_vfx`, `repair_rig`, `port_vfx_between_places`, `choreograph_ultimate_skill`

---

## 🔒 Arsitektur Keamanan Bridge

- **Loopback-Only Binding**: Server bridge mengikat ketat ke `127.0.0.1:3055` (tidak terekspos ke jaringan LAN/Wi-Fi).
- **Anti DNS Rebinding, CSRF & CSWSH**: Setiap request HTTP dan upgrade WebSocket `/ws` memvalidasi header `Host` loopback; request cross-origin (`Origin` non-loopback / `Sec-Fetch-Site: cross-site`) dan upgrade `/ws` dari browser ditolak (`403 Forbidden`).
- **Autentikasi Token Lokal & CSRF Dashboard**:
  - Endpoint forwarding antar-proses `POST /api/tasks/enqueue` mewajibkan header `X-NVStudio-Token` dari file token lokal (`~/.nvstudio-mcp/.bridge-token`, permission `0600`, dapat di-override via env `NVSTUDIO_BRIDGE_TOKEN`).
  - Endpoint mutasi dashboard (`/api/vfx*`) mewajibkan token CSRF per sesi (`X-NVStudio-CSRF`) atau token bridge.
- **Anti Path Traversal & Deserializer Allowlist**: Query `get_roblox_docs` divalidasi dengan allowlist identifier ketat (`/^[A-Za-z0-9_-]+$/`) + cek batas direktori cache, sedangkan `nv_vfx_serializer` menolak class/properti di luar daftar VFX (mencegah injeksi `Script`/`LocalScript`/`ModuleScript` lewat data VFX).
- **Proteksi Proses Port `3055`**: Pembersihan proses zombie hanya menghentikan proses Node.js yang terverifikasi sebagai `nvstudio-mcp` (tidak mematikan aplikasi lain yang memakai port `3055`).

---

## 📥 Instalasi

### Prasyarat
- **Node.js** (disarankan v20+ / v22+)
- **Git**
- **Roblox Studio**

> 💡 **Apakah perlu memasang plugin Roblox Studio secara manual?**
> **Tidak perlu** jika Anda menjalankan installer otomatis di bawah ini — skrip installer otomatis mengompilasi dan menyalin `nvstudio_mcp.rbxmx` langsung ke folder Plugins Roblox Studio Anda.

### Langkah 1: Jalankan Installer Otomatis (Direkomendasikan)

**Windows (PowerShell — kompatibel PowerShell 5.1 & 7+):**
```powershell
irm https://raw.githubusercontent.com/Adiholick/nvstudio-mcp/main/install.ps1 | iex
```

**macOS / Linux / Git Bash / WSL:**
```bash
curl -fsSL https://raw.githubusercontent.com/Adiholick/nvstudio-mcp/main/install.sh | bash
```

**Yang dilakukan installer secara otomatis:**
1. Mengunduh/memperbarui repositori di `~/.nvstudio-mcp`, menginstal dependensi Node.js, dan menjalankan `npm run build`.
2. Memasang `nvstudio_mcp.rbxmx` ke `%LOCALAPPDATA%\Roblox\Plugins` (Windows) atau `~/Documents/ROBLOX/Plugins` (macOS).
3. Mengintegrasikan AI Agent Skills & Rules ke editor yang terdeteksi (**Antigravity IDE**, **Cursor**, **Claude Code**, **Codex**, **OpenCode**).
4. Menggabungkan entri `"nvstudio-mcp"` secara aman ke file konfigurasi MCP tanpa menghapus konfigurasi server lain Anda.

### Langkah 2: Aktifkan Izin HTTP di Roblox Studio (Wajib)
1. Buka place/game Anda di **Roblox Studio**.
2. Buka **Home** ➔ **Game Settings** ➔ **Security**.
3. Aktifkan **`Allow HTTP Requests`**, lalu klik **Save**.
4. Restart Roblox Studio jika plugin baru saja dipasang/diperbarui — plugin akan otomatis terhubung ke `127.0.0.1:3055`.

### Alternatif: Instalasi Plugin Manual
Jika Anda hanya menjalankan server via `npx` tanpa skrip installer:
1. Ambil file `studio-plugin/nvstudio_mcp.rbxmx`.
2. Salin ke folder Plugins Roblox Studio:
   - **Windows:** `%LOCALAPPDATA%\Roblox\Plugins`
   - **macOS:** `~/Documents/ROBLOX/Plugins`
3. Restart Roblox Studio.

---

## 🔌 Konfigurasi MCP Klien AI

### Cursor, Claude Desktop, Windsurf (via `npx`)
Tambahkan ke `mcp.json` / konfigurasi MCP klien Anda:
```json
{
  "mcpServers": {
    "nvstudio-mcp": {
      "command": "npx",
      "args": ["-y", "@adiholick/nvstudio-mcp@latest"]
    }
  }
}
```

### Antigravity IDE (Instalasi Lokal)
Tambahkan ke `~/.gemini/config/mcp_config.json`:
```json
{
  "mcpServers": {
    "nvstudio-mcp": {
      "command": "node",
      "args": ["C:/Users/<Username>/.nvstudio-mcp/dist/index.js"]
    }
  }
}
```

### Mode Daemon (Opsional)
Untuk menjalankan Bridge Server & Web Dashboard di latar belakang secara terpisah (misal untuk multi-client MCP yang berbagi satu koneksi Studio di port `3055`):
```bash
node dist/index.js --daemon
```
Lalu buka dashboard di [http://127.0.0.1:3055](http://127.0.0.1:3055).

---

## 🧪 Pengembangan & Pengujian

```bash
# Jalankan kompilasi TypeScript + seluruh unit test (Luau validator, schema, registry, VFX DB, security)
npm test

# Kompilasi TypeScript + build studio-plugin/nvstudio_mcp.rbxmx (+ auto-sync lokal)
npm run build

# Hanya kompilasi ulang plugin .rbxmx
npm run build:plugin
```

Untuk verifikasi end-to-end di dalam Roblox Studio aktif, panggil tool MCP **`run_self_tests`** dari AI Agent Anda (menjalankan 14 suite uji Luau dengan pembersihan otomatis).

---

## 🗑️ Cara Uninstall

1. **Hapus Plugin Roblox Studio:**
   Hapus `nvstudio_mcp.rbxmx` dari `%LOCALAPPDATA%\Roblox\Plugins` (Windows) atau `~/Documents/ROBLOX/Plugins` (macOS).
2. **Hapus AI Plugin Antigravity (jika terpasang):**
   ```bash
   rm -rf ~/.gemini/config/plugins/nvstudio-mcp
   ```
3. **Hapus Direktori Instalasi Lokal:**
   ```bash
   rm -rf ~/.nvstudio-mcp
   ```
4. **Hapus Konfigurasi MCP:**
   Hapus entri `"nvstudio-mcp"` dari file konfigurasi `mcp.json` / `mcp_config.json` klien AI Anda.

---

**Selamat membangun game Roblox dengan AI Co-Pilot Anda! 🎮🤖**
