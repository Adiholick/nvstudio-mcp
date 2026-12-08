# nvstudio-mcp 🚀

**nvstudio-mcp** adalah jembatan pintar (*Model Context Protocol Bridge*) yang menghubungkan Asisten AI Anda (seperti Antigravity IDE, Cursor, Claude Desktop, atau Windsurf) secara langsung ke dalam **Roblox Studio**. Dengan plugin ini, AI Anda dapat membaca dan mengedit skrip, membangun hierarki GUI massal, memindai keamanan model 3D, mencari dokumentasi engine resmi, men-generate terrain, dan berinteraksi dengan API Roblox Studio layaknya seorang asisten *Co-Pilot* sejati.

Sistem ini didesain menggunakan **Hybrid Architecture** yang memisahkan logika Engine (*Studio Plugin*) dan aturan anti-halusinasi (*Agent Plugin*).

---

## 🌟 Fitur Unggulan v3.0 (Smart MCP + Animation Engine v3 + VFX Engine v2)

- 🧠 **Smart MCP Intelligence Layer (`get_scene_context`, `undo_last`, `run_self_tests`, MCP Resources & Prompts)**:
  - **Orientasi 1-Panggilan**: `get_scene_context` melaporkan mode Edit/Play, seleksi aktif, daftar rig beserta klip & status polusi C0, kontainer VFX, serta status Undo.
  - **Undo Waypoint per Operasi AI**: Setiap operasi mutasi otomatis dibungkus `ChangeHistoryService:TryBeginRecording/FinishRecording` sehingga satu aksi AI = satu Ctrl+Z (atau `undo_last`).
  - **Pre-Dispatch Schema Validation & Smart Path Suggestions**: Validasi argumen sebelum ke Studio dan saran nama child terdekat (Levenshtein) saat path salah ketik.
  - **MCP Resources & Prompts**: Ekspos `nvstudio://joint-limits/R15`, `nvstudio://pose-library`, `nvstudio://vfx/catalog`, serta prompt workflow siap pakai.
- 🏗️ **NV-Rig Engine & Joint Kinematics (`inspect_rig`, `auto_rig`, `edit_rig_joint`, `weld_assembly`, `mirror_rig`, `reset_rig_pose`)**:
  - **Hukum Non-Dislokasi Poros**: Kompensasi otomatis $C_1 = C_{1\text{old}} \times \text{diff}$ dan pemulihan rest pose via `reset_rig_pose`.
- 🏃 **NV-Animation Engine v3 (`animate_character`, `solve_limb_ik`, `list_animations`, `inspect_animation`, `edit_animation`, `preview_animation`, `scrub_timeline`)**:
  - **Semantik `Pose.CFrame` = Delta `Motor6D.Transform`**: Bebas dislokasi dan non-destruktif terhadap `C0` rig.
  - **17 Aksi Berbasis Fase + Custom Semantik**: Mendukung base `pose`, `ik_goal` per-keyframe di atas FK evaluator murni, `look_at`, `weight`, `mirror`, `plant_feet`, `overlap`, `breathing`, dan penyisipan otomatis keyframe untuk `vfx_events`.
  - **ROM Clamp & Quality Report**: Penegakan batas sendi anatomis dan laporan terukur (`romViolations`, `footSliding`, `groundPenetration`, `maxAngularVelocityDegPerSec`).
- ✨ **NV-VFX Engine v2 (`compose_vfx`, `tune_vfx`, `preview_vfx`, `lint_vfx`, `bind_vfx_to_animation`, `scan_vfx`, `apply_vfx`, `list_vfx_database`, `get_vfx_details`)**:
  - **Concrete 5-Layer Composer**: 10 archetype VFX konkret di `ReplicatedStorage.VFX` (patuh Rule 11) dengan pustaka tekstur terverifikasi dan Attribute `EmitCount`/`EmitDelay`/`EmitDuration`.
  - **Serializer v2 & Database Per-Item (`data/vfx/`)**: Mendukung `ParticleEmitter`, `Beam`, `Trail`, `Light`, `Sound`, `Part`/`MeshPart`, `Highlight`, `Attributes`, auto-tagging warna & budget partikel, write atomik, dan proteksi anti-data-korup.
- ⚡ **Batch Instance Builder (`batch_create_instances`, `batch_set_properties`)**:
  - Membangun hierarki objek/UI bersarang puluhan tingkat secara instan dalam 1 putaran request (mengeliminasi 10–20 latency roundtrips).
  - Pembaruan properti massal secara atomik dengan dukungan penuh tipe data Roblox (`UDim`, `UDim2`, `Vector2`, `Vector3`, `NumberRange`, `Rect`, dll).
- 🛡️ **Asset Security Scanner (`preview_asset`, `scan_security`, safe `insert_asset`)**:
  - Audit 10 jenis ancaman berbahaya (backdoor `require`, bytecode/hex obfuscation, `loadstring`, Discord webhook loggers, IP stealer, fake gamepass prompt, off-screen hidden padding).
  - Pratinjau aset terisolasi sebelum dimasukkan ke game dan auto-sanitasi skrip (`strip_scripts = true` secara default).
- 📚 **Live Roblox Engine API & Docs Lookup (`get_roblox_docs`)**:
  - Mengambil dokumentasi resmi terverifikasi langsung dari Roblox Creator Docs (Class, Datatype, Enum, Library, dan Service).
  - Dilengkapi filter nama member spesifik dan caching disk lokal super cepat (~2 ms) untuk mencegah halusinasi kode Luau.
- 🎨 **Standarisasi Desain GUI & Smart Responsive Scaling**:
  - Panduan baku UI modern (*Dark Modern Theme* #1C1C1E, #191919, aksen Cyan #00AAFF).
  - Deteksi perangkat responsif pintar (`GetDeviceType` memisahkan PC, Phone, Tablet, dan Console secara terisolasi).
- 🔄 **Real-Time Polling Stream & Visual Dashboard**:
  - Komunikasi sub-detik yang sangat stabil dan bebas latensi. Buka [http://localhost:3055](http://localhost:3055) di browser Anda untuk memantau antrean perintah, status koneksi Studio, dan log eksekusi.
- 🧹 **Anti-Zombie Port & Auto-Connect**:
  - Port `3055` dibersihkan secara otomatis jika terjadi force-close, dan plugin Studio otomatis terhubung tanpa perlu menekan tombol manual.

---

## 📥 Instalasi

Langkah instalasi dirancang **sangat mudah dan otomatis!**

> 💡 **Apakah perlu install plugin Roblox secara manual?**
> **TIDAK PERLU.** Jika Anda menjalankan skrip installer di bawah (Langkah 1), installer akan **secara otomatis menyalin plugin (`nvstudio_mcp.rbxmx`)** langsung ke folder plugin Roblox Studio di sistem operasi Anda.

---

### Langkah 1: Jalankan Installer (Otomatis & Direkomendasikan)

Pilih perintah sesuai terminal yang Anda gunakan:

**Windows (PowerShell):**
```powershell
irm https://raw.githubusercontent.com/Adiholick/nvstudio-mcp/main/install.ps1 | iex
```

**macOS / Linux / Git Bash:**
```bash
curl -fsSL https://raw.githubusercontent.com/Adiholick/nvstudio-mcp/main/install.sh | bash
```

**Apa saja yang dilakukan installer ini secara otomatis?**
1. 📦 Mengunduh source code, memasang dependensi Node.js, dan mengkompilasi TypeScript (*Bridge Server*).
2. 🧩 **Memasang Plugin Roblox Studio (`nvstudio_mcp.rbxmx`) otomatis** ke folder sistem Roblox Studio Anda (`%LOCALAPPDATA%\Roblox\Plugins` di Windows atau `~/Documents/ROBLOX/Plugins` di macOS).
3. 🧠 **Universal AI Skill Installer**: Menginjeksi skill pemandu (*nvstudio-mcp-guide*, *nvstudio-gui-standards*, *nvstudio-animation-vfx*, *nvstudio-rig-engine*, *nvstudio-assets-terrain-guide*, *nvstudio-roblox-sync-guide*) dan aturan anti-halusinasi langsung ke struktur editor AI Anda (**Antigravity IDE**, **Cursor**, **Claude Code**, **Codex**, **OpenCode**, dan **Windsurf**).
4. ⚙️ Melakukan auto-konfigurasi registrasi MCP server pada editor yang terdeteksi.

---

### Langkah 2: Mengaktifkan Izin di Roblox Studio (Wajib)

Karena pembatasan keamanan bawaan Roblox Studio, akses HTTP harus diizinkan sekali per place/game:
1. Buka game/place Anda di **Roblox Studio**.
2. Di toolbar atas, buka tab **Home** ➔ **Game Settings** ➔ pilih menu **Security**.
3. Centang (aktifkan) **`Allow HTTP Requests`**, lalu klik **Save**.
4. **Auto-Detect Aktif!** Plugin Roblox Studio akan otomatis terhubung (*Connected*) segera setelah server bridge aktif.

---

### 📂 Alternatif: Instalasi Plugin Secara Manual (Opsional)

Jika Anda **tidak** menggunakan skrip installer otomatis di atas (misalnya hanya menambahkan server via `npx` di klien AI), pasang file plugin Roblox Studio secara manual:
1. Ambil file `nvstudio_mcp.rbxmx` dari folder `studio-plugin/nvstudio_mcp.rbxmx`.
2. Pindahkan/salin file tersebut ke direktori plugin Roblox di komputer Anda:
   - **Windows:** `%LOCALAPPDATA%\Roblox\Plugins`
   - **macOS:** `~/Documents/ROBLOX/Plugins`
3. Buka atau buka kembali Roblox Studio. Plugin akan muncul di tab **Plugins**.

---

## 🔌 Cara Menggunakan (Konfigurasi MCP Klien AI)

### Klien Berbasis NPM (Cursor, Claude Desktop, Windsurf)
Tambahkan konfigurasi berikut ke file `mcp.json` Anda:
```json
{
  "mcpServers": {
    "nvstudio-mcp": {
      "command": "npx",
      "args": [
        "-y",
        "@adiholick/nvstudio-mcp@latest"
      ]
    }
  }
}
```

### Klien Berbasis Instalasi Lokal (Antigravity IDE)
Jika Anda menggunakan instalasi lokal via installer di `%USERPROFILE%\.nvstudio-mcp`, tambahkan ke `~/.gemini/config/mcp_config.json`:
```json
{
  "mcpServers": {
    "nvstudio-mcp": {
      "command": "node",
      "args": [
        "C:/Users/<Username>/.nvstudio-mcp/dist/index.js"
      ]
    }
  }
}
```

---

## 🗑️ Cara Uninstall (Mencopot Pemasangan)

Jika Anda ingin membersihkan `nvstudio-mcp` dari sistem Anda secara menyeluruh:

1. **Hapus Plugin dari Roblox Studio:**
   - Hapus file `nvstudio_mcp.rbxmx` dari `%LOCALAPPDATA%\Roblox\Plugins` (Windows) atau `~/Documents/ROBLOX/Plugins` (macOS).
2. **Hapus AI Plugin Antigravity:**
   ```bash
   rm -rf ~/.gemini/config/plugins/nvstudio-mcp
   ```
3. **Hapus Direktori Instalasi Node.js:**
   ```bash
   rm -rf ~/.nvstudio-mcp
   ```
4. **Hapus Konfigurasi MCP:**
   Hapus blok `"nvstudio-mcp"` dari file konfigurasi `mcp.json` editor AI Anda.

---

**Selamat Menciptakan Game Impian Anda dengan AI! 🎮🤖**
