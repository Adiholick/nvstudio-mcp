# PowerShell Installer untuk nvstudio-mcp
$ErrorActionPreference = "Stop"
$OriginalLocation = (Get-Location).Path

Write-Host "[*] Memulai instalasi nvstudio-mcp..." -ForegroundColor Cyan

# 1. Pengecekan Prasyarat
if (-not (Get-Command node -ErrorAction SilentlyContinue)) {
    Write-Host "[ERROR] Node.js tidak ditemukan! Silakan instal Node.js terlebih dahulu." -ForegroundColor Red
    exit 1
}
if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Write-Host "[ERROR] Git tidak ditemukan! Silakan instal Git terlebih dahulu." -ForegroundColor Red
    exit 1
}

# 2. Penentuan Direktori Instalasi Lokal
$InstallDir = Join-Path $HOME ".nvstudio-mcp"

if (Test-Path $InstallDir) {
    Write-Host "[*] Memperbarui nvstudio-mcp yang sudah ada di $InstallDir..." -ForegroundColor Yellow
    Set-Location $InstallDir
    git reset --hard HEAD
    git clean -fd
    git pull origin main
} else {
    Write-Host "[*] Mengunduh nvstudio-mcp..." -ForegroundColor Green
    git clone https://github.com/Adiholick/nvstudio-mcp.git $InstallDir
    Set-Location $InstallDir
}

# 3. Instalasi & Kompilasi Node.js
Write-Host "[*] Menghentikan instance nvstudio-mcp lama jika sedang berjalan..." -ForegroundColor Cyan
try {
    $existing = Get-CimInstance Win32_Process -Filter "Name = 'node.exe' AND CommandLine LIKE '%nvstudio-mcp%'" -ErrorAction SilentlyContinue
    foreach ($p in $existing) {
        if ($p.ProcessId -ne $PID) {
            Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue
        }
    }
} catch {}

Write-Host "[*] Menginstal dependensi Node.js..." -ForegroundColor Cyan
npm install

Write-Host "[*] Mengkompilasi TypeScript & Plugin..." -ForegroundColor Cyan
npm run build

# 4. Pemasangan Plugin Studio (.rbxmx / .rbxm)
Write-Host "[*] Memasang Plugin Roblox Studio..." -ForegroundColor Cyan
$PluginDir = Join-Path $env:LOCALAPPDATA "Roblox\Plugins"

if (-not (Test-Path $PluginDir)) {
    New-Item -ItemType Directory -Force -Path $PluginDir | Out-Null
}

$PluginSourceX = Join-Path $InstallDir "studio-plugin\nvstudio_mcp.rbxmx"
$PluginSourceM = Join-Path $InstallDir "studio-plugin\nvstudio_mcp.rbxm"

if (Test-Path $PluginSourceX) {
    Copy-Item -Force $PluginSourceX $PluginDir
    Write-Host "[OK] Plugin nvstudio_mcp.rbxmx berhasil dipasang ke: $PluginDir" -ForegroundColor Green
} elseif (Test-Path $PluginSourceM) {
    Copy-Item -Force $PluginSourceM $PluginDir
    Write-Host "[OK] Plugin nvstudio_mcp.rbxm berhasil dipasang ke: $PluginDir" -ForegroundColor Green
} else {
    Write-Host "[WARN] File nvstudio_mcp.rbxmx belum dicompile. Harap compile secara manual!" -ForegroundColor Yellow
}

# 5. Mengunduh Skill Eksternal Secara Global (Untuk Semua Agent)
Write-Host "[*] Mengunduh referensi skill eksternal (roblox-brain)..." -ForegroundColor Cyan
$ExternalDir = Join-Path $InstallDir "external"
$RobloxBrainDir = Join-Path $ExternalDir "roblox-brain"

if (Test-Path $RobloxBrainDir) {
    $currentLoc = Get-Location
    Set-Location $RobloxBrainDir
    git pull origin main --quiet
    Set-Location $currentLoc
} else {
    if (-not (Test-Path $ExternalDir)) { New-Item -ItemType Directory -Force -Path $ExternalDir | Out-Null }
    git clone https://github.com/TabooHarmony/roblox-brain.git $RobloxBrainDir --quiet
}

# 6. Hybrid AI Installer (Antigravity & Cursor)
Write-Host "[*] Menyiapkan AI Agent Plugin (Hybrid Method)..." -ForegroundColor Cyan
$AntigravityConfigDir = Join-Path $HOME ".gemini\config"
$AntigravityGlobalMcpFile = Join-Path $AntigravityConfigDir "mcp_config.json"

if (Test-Path $AntigravityConfigDir) {
    Write-Host "   -> Terdeteksi Antigravity IDE. Memasang AI Agent Skills & mendaftarkan MCP Server..." -ForegroundColor Green
    
    # Pasang AI Agent Skills (nvstudio-mcp-guide, nvstudio-roblox-sync-guide, dsb.)
    $AntigravityPluginDir = Join-Path $AntigravityConfigDir "plugins\nvstudio-mcp"
    if (-not (Test-Path $AntigravityPluginDir)) {
        New-Item -ItemType Directory -Force -Path $AntigravityPluginDir | Out-Null
    }
    Copy-Item -Recurse -Force (Join-Path $InstallDir "agent-plugin\*") $AntigravityPluginDir
    
    $SourceBase = Join-Path $InstallDir "external\roblox-brain\skills"
    $TargetBase = Join-Path $AntigravityPluginDir "skills"
    if (-not (Test-Path $TargetBase)) { New-Item -ItemType Directory -Force -Path $TargetBase | Out-Null }

    $Categories = @("core", "design", "gameplay", "tools")
    foreach ($Category in $Categories) {
        $CategoryPath = Join-Path $SourceBase $Category
        if (Test-Path $CategoryPath) {
            $Skills = Get-ChildItem -Path $CategoryPath -Directory
            foreach ($Skill in $Skills) {
                $TargetLink = Join-Path $TargetBase $Skill.Name
                if (-not (Test-Path $TargetLink)) { cmd /c mklink /J "$TargetLink" "$($Skill.FullName)" | Out-Null }
            }
        }
    }
    
    $RulesDir = Join-Path $AntigravityPluginDir "rules"
    if (-not (Test-Path $RulesDir)) { New-Item -ItemType Directory -Force -Path $RulesDir | Out-Null }
    Copy-Item -Force (Join-Path $InstallDir "external\roblox-brain\AGENTS.md") (Join-Path $RulesDir "roblox-brain.md")
    Write-Host "   -> 29 Skill roblox-brain berhasil diintegrasikan ke Antigravity." -ForegroundColor Green

    $DistJs = (Join-Path $InstallDir "dist\index.js").Replace("\", "/")
    $PluginMcpFile = Join-Path $AntigravityPluginDir "mcp_config.json"

    # Gunakan Node.js agar kompatibel penuh dengan PowerShell 5.1 (tanpa -AsHashtable & tanpa UTF-8 BOM)
    # dan tidak pernah menimpa file konfigurasi pengguna bila JSON rusak.
    $MergeScript = @"
const fs = require('fs');
function upsertMcp(filePath, command, args) {
    let config = { mcpServers: {} };
    if (fs.existsSync(filePath)) {
        const raw = fs.readFileSync(filePath, 'utf8').replace(/^\uFEFF/, '').trim();
        if (raw.length > 0) {
            config = JSON.parse(raw);
        }
    }
    if (!config || typeof config !== 'object' || Array.isArray(config)) {
        throw new Error('Struktur JSON tidak valid di ' + filePath);
    }
    if (!config.mcpServers || typeof config.mcpServers !== 'object') {
        config.mcpServers = {};
    }
    config.mcpServers['nvstudio-mcp'] = { command, args };
    fs.writeFileSync(filePath, JSON.stringify(config, null, 2) + '\n', 'utf8');
}
upsertMcp(process.argv[1], 'node', [process.argv[3]]);
upsertMcp(process.argv[2], 'node', [process.argv[3]]);
"@
    node -e $MergeScript -- $PluginMcpFile $AntigravityGlobalMcpFile $DistJs
    Write-Host "[OK] NVStudio MCP & Skills berhasil dipasang ke Antigravity ($AntigravityPluginDir)" -ForegroundColor Green
} else {
    Write-Host "   -> Antigravity IDE tidak terdeteksi. Melewati instalasi bundle." -ForegroundColor Gray
}

# Injeksi Cursor mcp.json (cek di $HOME/.cursor dan direktori proyek awal)
$CursorCandidates = @((Join-Path $HOME ".cursor"), (Join-Path $OriginalLocation ".cursor")) | Select-Object -Unique
foreach ($CursorDir in $CursorCandidates) {
    if (Test-Path $CursorDir) {
        $CursorMcp = Join-Path $CursorDir "mcp.json"
        try {
            $CursorMergeScript = @"
const fs = require('fs');
const filePath = process.argv[1];
let config = { mcpServers: {} };
if (fs.existsSync(filePath)) {
    const raw = fs.readFileSync(filePath, 'utf8').replace(/^\uFEFF/, '').trim();
    if (raw.length > 0) {
        config = JSON.parse(raw);
    }
}
if (!config || typeof config !== 'object' || Array.isArray(config)) {
    throw new Error('Struktur JSON tidak valid di ' + filePath);
}
if (!config.mcpServers || typeof config.mcpServers !== 'object') {
    config.mcpServers = {};
}
config.mcpServers['nvstudio-mcp'] = { command: 'npx', args: ['-y', '@adiholick/nvstudio-mcp@latest'] };
fs.writeFileSync(filePath, JSON.stringify(config, null, 2) + '\n', 'utf8');
"@
            node -e $CursorMergeScript -- $CursorMcp
            Write-Host "[OK] Berhasil menginjeksi konfigurasi ke $CursorMcp" -ForegroundColor Green
            
            # Pasang Symlink Skills untuk Cursor
            $CursorSkillsDir = Join-Path $CursorDir "skills"
            if (-not (Test-Path $CursorSkillsDir)) { New-Item -ItemType Directory -Force -Path $CursorSkillsDir | Out-Null }
            $Categories = @("core", "design", "gameplay", "tools")
            foreach ($Category in $Categories) {
                $CategoryPath = Join-Path $RobloxBrainDir "skills\$Category"
                if (Test-Path $CategoryPath) {
                    $Skills = Get-ChildItem -Path $CategoryPath -Directory
                    foreach ($Skill in $Skills) {
                        $TargetLink = Join-Path $CursorSkillsDir $Skill.Name
                        if (-not (Test-Path $TargetLink)) { cmd /c mklink /J "$TargetLink" "$($Skill.FullName)" | Out-Null }
                    }
                }
            }
            Copy-Item -Force (Join-Path $RobloxBrainDir "AGENTS.md") (Join-Path $CursorDir "roblox-brain.md")
            Write-Host "   -> 29 Skill roblox-brain berhasil diintegrasikan ke Cursor ($CursorDir)." -ForegroundColor Green
        } catch {
            Write-Host "[WARN] Gagal menginjeksi Cursor ($CursorDir): $_" -ForegroundColor Yellow
        }
    }
}

# 7. Universal Skill Installer (Claude Code, Codex, OpenCode, Roo/Cline)
Write-Host "[*] Memindai AI Agent lain (Claude, Codex, OpenCode, dll)..." -ForegroundColor Cyan
$AgentPaths = @(
    (Join-Path $HOME ".claude"),
    (Join-Path $HOME ".codex"),
    (Join-Path $HOME ".opencode"),
    (Join-Path $OriginalLocation ".claude"),
    (Join-Path $OriginalLocation ".codex"),
    (Join-Path $OriginalLocation ".opencode")
) | Select-Object -Unique

foreach ($AgentPath in $AgentPaths) {
    if (Test-Path $AgentPath) {
        $AgentName = (Split-Path $AgentPath -Leaf).Replace(".", "")
        Write-Host "   -> Terdeteksi agent: $AgentName ($AgentPath)" -ForegroundColor Green
        
        $AgentSkillsDir = Join-Path $AgentPath "skills"
        if (-not (Test-Path $AgentSkillsDir)) { New-Item -ItemType Directory -Force -Path $AgentSkillsDir | Out-Null }
        
        $Categories = @("core", "design", "gameplay", "tools")
        foreach ($Category in $Categories) {
            $CategoryPath = Join-Path $RobloxBrainDir "skills\$Category"
            if (Test-Path $CategoryPath) {
                $Skills = Get-ChildItem -Path $CategoryPath -Directory
                foreach ($Skill in $Skills) {
                    $TargetLink = Join-Path $AgentSkillsDir $Skill.Name
                    if (-not (Test-Path $TargetLink)) { cmd /c mklink /J "$TargetLink" "$($Skill.FullName)" | Out-Null }
                }
            }
        }
        
        # Penautan AGENTS.md sebagai rule utama agent (menggunakan format nama umum agent)
        Copy-Item -Force (Join-Path $RobloxBrainDir "AGENTS.md") (Join-Path $AgentPath "roblox-brain.md")
        Write-Host "   -> [OK] Skill roblox-brain dipasang untuk $AgentName." -ForegroundColor Green
    }
}

# 8. Selesai
Write-Host ""
Write-Host "[SUCCESS] Instalasi nvstudio-mcp Selesai!" -ForegroundColor Green
Write-Host "=================================================================" -ForegroundColor Cyan
Write-Host "Status:"
Write-Host " - Roblox Studio Plugin : Terpasang di AppData\Local\Roblox\Plugins"
Write-Host " - MCP IDE Configuration: Terkonfigurasi untuk Antigravity / Cursor"
Write-Host "=================================================================" -ForegroundColor Cyan
Write-Host "Jangan lupa izinkan 'HTTP Requests' di Game Settings Roblox Studio!" -ForegroundColor Yellow
