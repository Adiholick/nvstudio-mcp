import fs from 'fs';
import path from 'path';
import os from 'os';

const PLUGIN_DIR = path.join(process.cwd(), 'studio-plugin');
const OUTPUT_FILE = path.join(PLUGIN_DIR, 'nvstudio_mcp.rbxmx');

// Helper to escape XML special characters
function escapeXml(unsafe: string): string {
    return unsafe.replace(/[<>&'"]/g, function (c) {
        switch (c) {
            case '<': return '&lt;';
            case '>': return '&gt;';
            case '&': return '&amp;';
            case '\'': return '&apos;';
            case '"': return '&quot;';
            default: return c;
        }
    });
}

function buildRbxmx() {
    console.log('[Build] Memulai kompilasi nvstudio_mcp.rbxmx...');
    
    if (!fs.existsSync(PLUGIN_DIR)) {
        console.error(`[Build] Folder ${PLUGIN_DIR} tidak ditemukan.`);
        process.exit(1);
    }

    const files = fs.readdirSync(PLUGIN_DIR).filter(file => file.endsWith('.lua'));
    
    // RBXMX Header
    let xml = `<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">\n`;
    xml += `\t<External>null</External>\n\t<External>nil</External>\n`;
    
    // Main Folder
    xml += `\t<Item class="Folder" referent="RBX0497167F99814CA6A2096BB729707905">\n`;
    xml += `\t\t<Properties>\n`;
    xml += `\t\t\t<BinaryString name="AttributesSerialize"></BinaryString>\n`;
    xml += `\t\t\t<SecurityCapabilities name="Capabilities">0</SecurityCapabilities>\n`;
    xml += `\t\t\t<bool name="DefinesCapabilities">false</bool>\n`;
    xml += `\t\t\t<string name="Name">nvstudio_mcp</string>\n`;
    xml += `\t\t\t<int64 name="SourceAssetId">-1</int64>\n`;
    xml += `\t\t\t<BinaryString name="Tags"></BinaryString>\n`;
    xml += `\t\t</Properties>\n`;

    // Process files
    for (const file of files) {
        const filePath = path.join(PLUGIN_DIR, file);
        const source = fs.readFileSync(filePath, 'utf-8');
        const name = file.replace('.lua', '');
        
        // Main.server.lua is a Script, others are ModuleScripts
        const isMain = name === 'Main.server';
        const className = isMain ? 'Script' : 'ModuleScript';
        const scriptName = isMain ? 'Main' : name;
        
        // Use a clean referent
        const referent = `RBX_${scriptName.replace(/[^a-zA-Z0-9]/g, '_')}`;
        
        xml += `\t\t<Item class="${className}" referent="${referent}">\n`;
        xml += `\t\t\t<Properties>\n`;
        xml += `\t\t\t\t<BinaryString name="AttributesSerialize"></BinaryString>\n`;
        xml += `\t\t\t\t<SecurityCapabilities name="Capabilities">0</SecurityCapabilities>\n`;
        xml += `\t\t\t\t<bool name="DefinesCapabilities">false</bool>\n`;
        xml += `\t\t\t\t<bool name="Disabled">false</bool>\n`;
        xml += `\t\t\t\t<Content name="LinkedSource"><null></null></Content>\n`;
        xml += `\t\t\t\t<string name="Name">${scriptName}</string>\n`;
        xml += `\t\t\t\t<int64 name="SourceAssetId">-1</int64>\n`;
        xml += `\t\t\t\t<BinaryString name="Tags"></BinaryString>\n`;
        
        if (isMain) {
            xml += `\t\t\t\t<token name="RunContext">0</token>\n`;
        }
        
        // Wrap source in CDATA to avoid XML escaping issues for the code itself
        // Ensure no ]]> appears inside the CDATA
        const safeSource = source.replace(/\]\]>/g, ']]]]><![CDATA[>');
        xml += `\t\t\t\t<ProtectedString name="Source"><![CDATA[${safeSource}]]></ProtectedString>\n`;
        xml += `\t\t\t</Properties>\n`;
        xml += `\t\t</Item>\n`;
    }

    // Close Folder
    xml += `\t</Item>\n`;
    
    // Close Roblox root (No SharedStrings block needed when all Tags are empty)
    xml += `</roblox>\n`;

    fs.writeFileSync(OUTPUT_FILE, xml, 'utf-8');
    console.log(`[Build] Berhasil membuat ${OUTPUT_FILE}`);
    
    copyToRobloxPlugins();
}

function copyToRobloxPlugins() {
    let pluginsDir = '';
    
    if (process.platform === 'win32') {
        const localAppData = process.env.LOCALAPPDATA;
        if (localAppData) {
            pluginsDir = path.join(localAppData, 'Roblox', 'Plugins');
        }
    } else if (process.platform === 'darwin') {
        pluginsDir = path.join(os.homedir(), 'Documents', 'Roblox', 'Plugins');
    }

    if (pluginsDir) {
        if (!fs.existsSync(pluginsDir)) {
            console.log(`[Build] Folder plugin Roblox tidak ditemukan di ${pluginsDir}. Melewati penyalinan otomatis.`);
            return;
        }

        const targetFile = path.join(pluginsDir, 'nvstudio_mcp.rbxmx');
        try {
            fs.copyFileSync(OUTPUT_FILE, targetFile);
            console.log(`[Build] ✅ Berhasil menyalin nvstudio_mcp.rbxmx ke ${targetFile}`);
        } catch (err: any) {
            console.error(`[Build] Gagal menyalin ke ${targetFile}:`, err.message);
        }
    } else {
        console.log(`[Build] Platform ${process.platform} tidak didukung untuk auto-copy plugin.`);
    }

    // Also update ~/.nvstudio-mcp/studio-plugin/nvstudio_mcp.rbxmx if present (skip self-copy)
    const homeClonePlugin = path.join(os.homedir(), '.nvstudio-mcp', 'studio-plugin', 'nvstudio_mcp.rbxmx');
    if (fs.existsSync(path.dirname(homeClonePlugin)) && path.resolve(OUTPUT_FILE) !== path.resolve(homeClonePlugin)) {
        try {
            fs.copyFileSync(OUTPUT_FILE, homeClonePlugin);
            console.log(`[Build] ✅ Berhasil memperbarui ${homeClonePlugin}`);
        } catch {}
    }

    // Auto-sync dist, package.json, and agent-plugin to ~/.nvstudio-mcp & Antigravity
    syncRuntimeAndPlugins();
}

function syncRuntimeAndPlugins() {
    const homeDir = os.homedir();
    const nvRuntimeDir = path.join(homeDir, '.nvstudio-mcp');
    const antigravityPluginDir = path.join(homeDir, '.gemini', 'config', 'plugins', 'nvstudio-mcp');
    const rootDir = process.cwd();

    // Sync to ~/.nvstudio-mcp (lewati jika build dijalankan langsung di dalam ~/.nvstudio-mcp)
    if (fs.existsSync(nvRuntimeDir) && path.resolve(rootDir) !== path.resolve(nvRuntimeDir)) {
        try {
            const distSrc = path.join(rootDir, 'dist');
            const distDest = path.join(nvRuntimeDir, 'dist');
            if (fs.existsSync(distSrc)) {
                fs.cpSync(distSrc, distDest, { recursive: true, force: true });
            }

            const pkgSrc = path.join(rootDir, 'package.json');
            const pkgDest = path.join(nvRuntimeDir, 'package.json');
            if (fs.existsSync(pkgSrc)) {
                fs.copyFileSync(pkgSrc, pkgDest);
            }

            const pluginSrc = path.join(rootDir, 'studio-plugin');
            const pluginDest = path.join(nvRuntimeDir, 'studio-plugin');
            if (fs.existsSync(pluginSrc)) {
                fs.cpSync(pluginSrc, pluginDest, { recursive: true, force: true });
            }

            const srcSrc = path.join(rootDir, 'src');
            const srcDest = path.join(nvRuntimeDir, 'src');
            if (fs.existsSync(srcSrc)) {
                fs.cpSync(srcSrc, srcDest, { recursive: true, force: true });
            }

            const publicSrc = path.join(rootDir, 'public');
            const publicDest = path.join(nvRuntimeDir, 'public');
            if (fs.existsSync(publicSrc)) {
                fs.cpSync(publicSrc, publicDest, { recursive: true, force: true });
            }

            const dataSrc = path.join(rootDir, 'data');
            const dataDest = path.join(nvRuntimeDir, 'data');
            if (fs.existsSync(dataSrc)) {
                fs.cpSync(dataSrc, dataDest, { recursive: true, force: true });
                // Hapus file legacy vfx-database.json jika DB sudah migrasi ke data/vfx/
                const legacyDest = path.join(dataDest, 'vfx-database.json');
                if (!fs.existsSync(path.join(dataSrc, 'vfx-database.json')) && fs.existsSync(legacyDest)) {
                    fs.unlinkSync(legacyDest);
                }
            }

            console.log(`[Build] ✅ Berhasil menyinkronkan runtime ${nvRuntimeDir} (dist, public, studio-plugin, src, data)`);
        } catch (err: any) {
            console.warn(`[Build] Gagal menyinkronkan ke ~/.nvstudio-mcp: ${err.message}`);
        }
    }

    // Sync to ~/.gemini/config/plugins/nvstudio-mcp
    if (fs.existsSync(antigravityPluginDir)) {
        try {
            const agentPluginSrc = path.join(rootDir, 'agent-plugin');
            if (fs.existsSync(agentPluginSrc) && path.resolve(agentPluginSrc) !== path.resolve(antigravityPluginDir)) {
                fs.cpSync(agentPluginSrc, antigravityPluginDir, { recursive: true, force: true });
                console.log(`[Build] ✅ Berhasil menyinkronkan agent-plugin ke ${antigravityPluginDir}`);
            }
        } catch (err: any) {
            console.warn(`[Build] Gagal menyinkronkan ke agent-plugin Antigravity: ${err.message}`);
        }
    }
}

buildRbxmx();
