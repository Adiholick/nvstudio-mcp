import fs from 'fs';
import path from 'path';
import { v4 as uuidv4 } from 'uuid';

export interface VfxStats {
  emitters: number;
  beams: number;
  trails: number;
  lights: number;
  sounds?: number;
  parts?: number;
}

export interface VfxIndexEntry {
  id: string;
  name: string;
  category: string;
  tags: string[];
  description?: string;
  author?: string;
  sourcePlaceId?: number;
  createdAt: string;
  nodeCount: number;
  stats: VfxStats;
  integrity: 'ok' | 'corrupt';
  corruptValues?: number;
  dominantColor?: string;
  estimatedPeakParticles?: number;
  uniqueTextures?: number;
}

export interface VfxItem extends VfxIndexEntry {
  data: any;
}

export interface VfxListFilter {
  category?: string;
  query?: string;
  color?: string;
  maxParticles?: number;
  includeCorrupt?: boolean;
  limit?: number;
  offset?: number;
}

export interface VfxIntegrityResult {
  integrity: 'ok' | 'corrupt';
  corruptValues: number;
  normalizedNodes: any[];
}

export interface VfxAnalysis {
  dominantColor: string;
  autoTags: string[];
  estimatedPeakParticles: number;
  textures: string[];
  stats: VfxStats;
}

// ── Default Seed Presets (v1/v2 valid) ─────────────────────────────────────────
export const DEFAULT_PRESETS: Array<Omit<VfxItem, 'integrity'>> = [
  {
    id: 'preset-cyan-slash',
    name: 'Cyan Horizon Slash',
    category: 'Slash',
    tags: ['sword', 'cyan', 'combat', 'slash', 'beam'],
    description: 'High-speed sharp cybernetic slash effect with dual-layer brightness beams.',
    author: 'NVStudio',
    createdAt: '2026-01-01T00:00:00.000Z',
    nodeCount: 5,
    stats: { emitters: 0, beams: 2, trails: 0, lights: 0 },
    data: {
      version: 2,
      rootName: 'CyanHorizonSlash',
      rootClass: 'Folder',
      nodeCount: 5,
      stats: { emitters: 0, beams: 2, trails: 0, lights: 0 },
      nodes: [
        { class: 'Folder', name: 'CyanHorizonSlash', properties: { Name: 'CyanHorizonSlash' } },
        {
          parent: 1,
          class: 'Attachment',
          name: 'Att0',
          properties: {
            Name: 'Att0',
            Visible: false,
            CFrame: { t: 'CFrame', v: [2, 0.5, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1] },
          },
        },
        {
          parent: 1,
          class: 'Attachment',
          name: 'Att1',
          properties: {
            Name: 'Att1',
            Visible: false,
            CFrame: { t: 'CFrame', v: [-2, -0.5, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1] },
          },
        },
        {
          parent: 1,
          class: 'Beam',
          name: 'SlashCore',
          properties: {
            Name: 'SlashCore',
            Enabled: true,
            Attachment0: { t: 'Ref', v: 2 },
            Attachment1: { t: 'Ref', v: 3 },
            Brightness: 3000,
            LightEmission: 1,
            LightInfluence: 0,
            Width0: 1.2,
            Width1: 0.1,
            Texture: 'rbxassetid://85772363699785',
            TextureSpeed: 5,
            TextureLength: 1,
            Color: {
              t: 'ColorSequence',
              v: [
                [0, { t: 'Color3', v: [0, 0.8, 1] }],
                [1, { t: 'Color3', v: [0, 1, 0.8] }],
              ],
            },
            Transparency: {
              t: 'NumberSequence',
              v: [
                [0, 0, 0],
                [1, 1, 0],
              ],
            },
          },
        },
        {
          parent: 1,
          class: 'Beam',
          name: 'SlashGlow',
          properties: {
            Name: 'SlashGlow',
            Enabled: true,
            Attachment0: { t: 'Ref', v: 2 },
            Attachment1: { t: 'Ref', v: 3 },
            Brightness: 1500,
            LightEmission: 0.8,
            Width0: 2.5,
            Width1: 0.5,
            TextureSpeed: 3,
            Color: {
              t: 'ColorSequence',
              v: [
                [0, { t: 'Color3', v: [0.1, 0.5, 1] }],
                [1, { t: 'Color3', v: [0.2, 0.8, 1] }],
              ],
            },
            Transparency: {
              t: 'NumberSequence',
              v: [
                [0, 0.2, 0],
                [1, 1, 0],
              ],
            },
          },
        },
      ],
    },
  },
  {
    id: 'preset-solar-burst',
    name: 'Solar Flare Burst',
    category: 'Explosion',
    tags: ['fire', 'orange', 'explosion', 'particles', 'burst'],
    description: 'Radial fiery shockwave burst with expanding sparks and heat glow.',
    author: 'NVStudio',
    createdAt: '2026-01-01T00:00:01.000Z',
    nodeCount: 3,
    stats: { emitters: 1, beams: 0, trails: 0, lights: 1 },
    data: {
      version: 2,
      rootName: 'SolarFlareBurst',
      rootClass: 'Folder',
      nodeCount: 3,
      stats: { emitters: 1, beams: 0, trails: 0, lights: 1 },
      nodes: [
        { class: 'Folder', name: 'SolarFlareBurst', properties: { Name: 'SolarFlareBurst' } },
        {
          parent: 1,
          class: 'ParticleEmitter',
          name: 'Sparks',
          properties: {
            Name: 'Sparks',
            Enabled: true,
            Rate: 200,
            Speed: { t: 'NumberRange', v: [25, 45] },
            SpreadAngle: { t: 'Vector2', v: [180, 180] },
            Lifetime: { t: 'NumberRange', v: [0.4, 0.8] },
            LightEmission: 1,
            LightInfluence: 0,
            Brightness: 10,
            Size: {
              t: 'NumberSequence',
              v: [
                [0, 1.2, 0],
                [0.7, 0.4, 0],
                [1, 0, 0],
              ],
            },
            Color: {
              t: 'ColorSequence',
              v: [
                [0, { t: 'Color3', v: [1, 0.9, 0.5] }],
                [0.5, { t: 'Color3', v: [1, 0.4, 0] }],
                [1, { t: 'Color3', v: [0.8, 0.1, 0] }],
              ],
            },
            Transparency: {
              t: 'NumberSequence',
              v: [
                [0, 0, 0],
                [1, 1, 0],
              ],
            },
            Texture: 'rbxassetid://244221448',
          },
        },
        {
          parent: 1,
          class: 'PointLight',
          name: 'ExplosionLight',
          properties: {
            Name: 'ExplosionLight',
            Enabled: true,
            Brightness: 8,
            Range: 24,
            Color: { t: 'Color3', v: [1, 0.5, 0.1] },
            Shadows: false,
          },
        },
      ],
    },
  },
  {
    id: 'preset-dragon-aura',
    name: 'Azure Dragon Aura',
    category: 'Aura',
    tags: ['aura', 'magic', 'energy', 'cyan', 'blue'],
    description: 'Swirling ethereal flame aura for boss phases, charging states, and powerups.',
    author: 'NVStudio',
    createdAt: '2026-01-01T00:00:02.000Z',
    nodeCount: 2,
    stats: { emitters: 1, beams: 0, trails: 0, lights: 0 },
    data: {
      version: 2,
      rootName: 'AzureDragonAura',
      rootClass: 'Folder',
      nodeCount: 2,
      stats: { emitters: 1, beams: 0, trails: 0, lights: 0 },
      nodes: [
        { class: 'Folder', name: 'AzureDragonAura', properties: { Name: 'AzureDragonAura' } },
        {
          parent: 1,
          class: 'ParticleEmitter',
          name: 'FlameAura',
          properties: {
            Name: 'FlameAura',
            Enabled: true,
            Rate: 35,
            Speed: { t: 'NumberRange', v: [2, 5] },
            EmissionDirection: { t: 'EnumItem', e: 'NormalId', v: 'Top' },
            Lifetime: { t: 'NumberRange', v: [0.8, 1.4] },
            LightEmission: 0.9,
            LightInfluence: 0,
            Brightness: 5,
            Drag: 2,
            Acceleration: { t: 'Vector3', v: [0, 8, 0] },
            Size: {
              t: 'NumberSequence',
              v: [
                [0, 0.5, 0],
                [0.5, 2.5, 0],
                [1, 0.2, 0],
              ],
            },
            Color: {
              t: 'ColorSequence',
              v: [
                [0, { t: 'Color3', v: [0, 0.7, 1] }],
                [0.6, { t: 'Color3', v: [0.2, 0.2, 0.9] }],
                [1, { t: 'Color3', v: [0.05, 0, 0.4] }],
              ],
            },
            Transparency: {
              t: 'NumberSequence',
              v: [
                [0, 0.8, 0],
                [0.3, 0.2, 0],
                [1, 1, 0],
              ],
            },
            Texture: 'rbxassetid://258128463',
          },
        },
      ],
    },
  },
  {
    id: 'preset-arcane-rune',
    name: 'Arcane Summoning Circle',
    category: 'Magic',
    tags: ['magic', 'spell', 'circle', 'rune', 'purple'],
    description: 'Luminous spinning arcane circle with floating magical motes.',
    author: 'NVStudio',
    createdAt: '2026-01-01T00:00:03.000Z',
    nodeCount: 3,
    stats: { emitters: 1, beams: 0, trails: 0, lights: 1 },
    data: {
      version: 2,
      rootName: 'ArcaneSummoningCircle',
      rootClass: 'Folder',
      nodeCount: 3,
      stats: { emitters: 1, beams: 0, trails: 0, lights: 1 },
      nodes: [
        { class: 'Folder', name: 'ArcaneSummoningCircle', properties: { Name: 'ArcaneSummoningCircle' } },
        {
          parent: 1,
          class: 'ParticleEmitter',
          name: 'MagicSparks',
          properties: {
            Name: 'MagicSparks',
            Enabled: true,
            Rate: 40,
            Speed: { t: 'NumberRange', v: [1, 4] },
            Lifetime: { t: 'NumberRange', v: [1, 2] },
            LightEmission: 1,
            Size: {
              t: 'NumberSequence',
              v: [
                [0, 0.2, 0],
                [0.5, 0.6, 0],
                [1, 0, 0],
              ],
            },
            Color: {
              t: 'ColorSequence',
              v: [
                [0, { t: 'Color3', v: [0.8, 0.2, 1] }],
                [1, { t: 'Color3', v: [0.4, 0.8, 1] }],
              ],
            },
            Transparency: {
              t: 'NumberSequence',
              v: [
                [0, 0, 0],
                [1, 1, 0],
              ],
            },
            Texture: 'rbxassetid://244221448',
          },
        },
        {
          parent: 1,
          class: 'PointLight',
          name: 'RuneGlow',
          properties: {
            Name: 'RuneGlow',
            Enabled: true,
            Brightness: 4,
            Range: 16,
            Color: { t: 'Color3', v: [0.7, 0.2, 1] },
          },
        },
      ],
    },
  },
  {
    id: 'preset-emerald-beam',
    name: 'Emerald Laser Beam',
    category: 'Beam',
    tags: ['beam', 'laser', 'emerald', 'green', 'energy'],
    description: 'High-density focused energy beam with glowing outer edge.',
    author: 'NVStudio',
    createdAt: '2026-01-01T00:00:04.000Z',
    nodeCount: 4,
    stats: { emitters: 0, beams: 1, trails: 0, lights: 0 },
    data: {
      version: 2,
      rootName: 'EmeraldLaserBeam',
      rootClass: 'Folder',
      nodeCount: 4,
      stats: { emitters: 0, beams: 1, trails: 0, lights: 0 },
      nodes: [
        { class: 'Folder', name: 'EmeraldLaserBeam', properties: { Name: 'EmeraldLaserBeam' } },
        {
          parent: 1,
          class: 'Attachment',
          name: 'Origin',
          properties: { Name: 'Origin', CFrame: { t: 'CFrame', v: [0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1] } },
        },
        {
          parent: 1,
          class: 'Attachment',
          name: 'Target',
          properties: { Name: 'Target', CFrame: { t: 'CFrame', v: [0, 0, -30, 1, 0, 0, 0, 1, 0, 0, 0, 1] } },
        },
        {
          parent: 1,
          class: 'Beam',
          name: 'LaserCore',
          properties: {
            Name: 'LaserCore',
            Enabled: true,
            Attachment0: { t: 'Ref', v: 2 },
            Attachment1: { t: 'Ref', v: 3 },
            Brightness: 2500,
            LightEmission: 1,
            Width0: 1.5,
            Width1: 1.5,
            TextureSpeed: 8,
            Color: {
              t: 'ColorSequence',
              v: [
                [0, { t: 'Color3', v: [0.2, 1, 0.4] }],
                [1, { t: 'Color3', v: [0, 0.8, 0.2] }],
              ],
            },
            Transparency: {
              t: 'NumberSequence',
              v: [
                [0, 0.1, 0],
                [1, 0.1, 0],
              ],
            },
          },
        },
      ],
    },
  },
];

export function normalizeVfxCategory(rawCategory?: string): string {
  if (!rawCategory || typeof rawCategory !== 'string') return 'Ambient';
  const trimmed = rawCategory.trim();
  if (!trimmed) return 'Ambient';
  return trimmed.charAt(0).toUpperCase() + trimmed.slice(1).toLowerCase();
}

export function normalizeNodesArray(nodes: any): any[] {
  if (Array.isArray(nodes)) return nodes;
  if (nodes && typeof nodes === 'object') {
    const entries = Object.entries(nodes)
      .filter(([k]) => /^\d+$/.test(k))
      .sort(([a], [b]) => Number(a) - Number(b));
    return entries.map(([, v]) => v);
  }
  return [];
}

export function checkVfxDataIntegrity(data: any): VfxIntegrityResult {
  const normalizedNodes = normalizeNodesArray(data?.nodes);
  let corruptValues = 0;

  const MAX_DEPTH = 64;
  const walk = (v: any, depth: number) => {
    if (depth > MAX_DEPTH) {
      corruptValues++;
      return;
    }
    if (typeof v === 'string') {
      if (v.startsWith('table: 0x')) corruptValues++;
    } else if (v && typeof v === 'object') {
      for (const val of Object.values(v)) walk(val, depth + 1);
    }
  };
  walk(normalizedNodes, 0);

  return {
    integrity: corruptValues > 0 || normalizedNodes.length === 0 ? 'corrupt' : 'ok',
    corruptValues,
    normalizedNodes,
  };
}

function rgbToColorName(r: number, g: number, b: number): string {
  const max = Math.max(r, g, b);
  const min = Math.min(r, g, b);
  const d = max - min;
  if (max < 0.2) return 'dark';
  if (d < 0.12) return max > 0.75 ? 'white' : 'gray';

  let h = 0;
  if (max === r) h = ((g - b) / d + (g < b ? 6 : 0)) * 60;
  else if (max === g) h = ((b - r) / d + 2) * 60;
  else h = ((r - g) / d + 4) * 60;

  if (h < 18 || h >= 342) return 'red';
  if (h < 45) return 'orange';
  if (h < 72) return 'yellow';
  if (h < 160) return 'green';
  if (h < 205) return 'cyan';
  if (h < 255) return 'blue';
  if (h < 305) return 'purple';
  return 'pink';
}

export function analyzeVfxData(data: any): VfxAnalysis {
  const nodes = normalizeNodesArray(data?.nodes);
  const stats: VfxStats = { emitters: 0, beams: 0, trails: 0, lights: 0, sounds: 0, parts: 0 };
  const textures = new Set<string>();
  const colorCounts = new Map<string, number>();
  let estimatedPeakParticles = 0;

  const tallyRgb = (rgb: any) => {
    if (Array.isArray(rgb) && rgb.length >= 3) {
      const name = rgbToColorName(Number(rgb[0]) || 0, Number(rgb[1]) || 0, Number(rgb[2]) || 0);
      colorCounts.set(name, (colorCounts.get(name) || 0) + 1);
    }
  };

  for (const node of nodes) {
    if (!node || typeof node !== 'object') continue;
    const cls = String(node.class || '');
    const props = node.properties || {};

    if (cls === 'ParticleEmitter') {
      stats.emitters++;
      const rate = Number(props.Rate) || 0;
      const lifeMax = Array.isArray(props.Lifetime?.v) ? Number(props.Lifetime.v[1] ?? props.Lifetime.v[0]) || 0 : 0;
      if (props.Enabled !== false) estimatedPeakParticles += rate * lifeMax;
      const emitAttr = Number(node.attributes?.EmitCount);
      if (emitAttr > 0) estimatedPeakParticles += emitAttr;
    } else if (cls === 'Beam') stats.beams++;
    else if (cls === 'Trail') stats.trails++;
    else if (cls.includes('Light')) stats.lights++;
    else if (cls === 'Sound') stats.sounds = (stats.sounds || 0) + 1;
    else if (cls === 'Part' || cls === 'MeshPart') stats.parts = (stats.parts || 0) + 1;

    if (typeof props.Texture === 'string' && props.Texture.startsWith('rbxassetid://')) {
      textures.add(props.Texture);
    }
    if (props.Color?.t === 'ColorSequence' && Array.isArray(props.Color.v)) {
      for (const kp of props.Color.v) {
        if (Array.isArray(kp) && kp[1]?.v) tallyRgb(kp[1].v);
      }
    } else if (props.Color?.t === 'Color3' && Array.isArray(props.Color.v)) {
      tallyRgb(props.Color.v);
    }
  }

  let dominantColor = 'neutral';
  let bestCount = 0;
  for (const [col, cnt] of colorCounts.entries()) {
    if (cnt > bestCount) {
      bestCount = cnt;
      dominantColor = col;
    }
  }

  const autoTags: string[] = [];
  if (dominantColor !== 'neutral') autoTags.push(dominantColor);
  if (stats.beams > stats.emitters && stats.beams > 0) autoTags.push('beam-heavy');
  if (stats.emitters >= 2) autoTags.push('particle-heavy');
  if (stats.trails > 0) autoTags.push('trail');
  if (stats.lights > 0) autoTags.push('lit');
  if ((stats.sounds || 0) > 0) autoTags.push('sfx');

  return {
    dominantColor,
    autoTags,
    estimatedPeakParticles: Math.round(estimatedPeakParticles),
    textures: Array.from(textures),
    stats,
  };
}

function writeJsonAtomic(filePath: string, payload: any) {
  const dir = path.dirname(filePath);
  if (!fs.existsSync(dir)) fs.mkdirSync(dir, { recursive: true });
  const tmpPath = `${filePath}.tmp.${process.pid}.${Date.now()}`;
  fs.writeFileSync(tmpPath, JSON.stringify(payload, null, 2), 'utf-8');
  fs.renameSync(tmpPath, filePath);
}

export class VfxDatabase {
  private readonly dataDir: string;
  private readonly vfxDir: string;
  private readonly indexFile: string;
  private readonly legacyFile: string;
  private readonly bundledVfxDir: string;
  private readonly bundledLegacyFile: string;
  private index: Map<string, VfxIndexEntry> = new Map();
  private itemCache: Map<string, VfxItem> = new Map();

  constructor(customDataDir?: string) {
    this.dataDir = customDataDir || path.join(process.cwd(), 'data');
    this.vfxDir = path.join(this.dataDir, 'vfx');
    this.indexFile = path.join(this.vfxDir, 'index.json');
    this.legacyFile = path.join(this.dataDir, 'vfx-database.json');
    const baseDir = typeof __dirname !== 'undefined' ? path.join(__dirname, '..') : process.cwd();
    this.bundledVfxDir = path.join(baseDir, 'data', 'vfx');
    this.bundledLegacyFile = path.join(baseDir, 'data', 'vfx-database.json');
    this.ensureDirectory();
    this.loadDatabase();
  }

  private ensureDirectory() {
    if (!fs.existsSync(this.vfxDir)) {
      fs.mkdirSync(this.vfxDir, { recursive: true });
    }
  }

  private itemPath(id: string): string {
    const safeId = id.replace(/[^a-zA-Z0-9_-]/g, '_');
    if (!safeId || safeId.toLowerCase() === 'index') {
      throw new Error(`ID VFX tidak valid atau menggunakan nama tercadang: '${id}'`);
    }
    return path.join(this.vfxDir, `${safeId}.json`);
  }

  private saveIndex() {
    const entries = Array.from(this.index.values());
    writeJsonAtomic(this.indexFile, entries);
  }

  private loadDatabase() {
    // 1. Jika format v2 (data/vfx/index.json) sudah ada, langsung muat metadata saja (cepat)
    if (fs.existsSync(this.indexFile)) {
      try {
        const list: VfxIndexEntry[] = JSON.parse(fs.readFileSync(this.indexFile, 'utf-8'));
        for (const entry of list) {
          entry.category = normalizeVfxCategory(entry.category);
          this.index.set(entry.id, entry);
        }
        return;
      } catch (err) {
        console.error('[VfxDatabase] Gagal membaca data/vfx/index.json, rebuild dari legacy/preset:', err);
      }
    }

    // 1b. Jika cwd belum punya data/vfx/index.json, salin dari bundled data/vfx/
    const bundledIndex = path.join(this.bundledVfxDir, 'index.json');
    if (
      this.dataDir === path.join(process.cwd(), 'data') &&
      this.bundledVfxDir !== this.vfxDir &&
      fs.existsSync(bundledIndex)
    ) {
      try {
        const list: VfxIndexEntry[] = JSON.parse(fs.readFileSync(bundledIndex, 'utf-8'));
        for (const entry of list) {
          const srcItem = path.join(this.bundledVfxDir, `${entry.id.replace(/[^a-zA-Z0-9_-]/g, '_')}.json`);
          if (fs.existsSync(srcItem)) {
            const full: VfxItem = JSON.parse(fs.readFileSync(srcItem, 'utf-8'));
            this.saveVfx(full);
          }
        }
        if (this.index.size > 0) return;
      } catch (err) {
        console.error('[VfxDatabase] Gagal memuat bundled data/vfx:', err);
      }
    }

    // 2. Migrasi dari legacy vfx-database.json (hapus item korup, pertahankan yang valid)
    const legacySrc = fs.existsSync(this.legacyFile)
      ? this.legacyFile
      : (this.dataDir === path.join(process.cwd(), 'data') && fs.existsSync(this.bundledLegacyFile)
        ? this.bundledLegacyFile
        : null);

    if (legacySrc) {
      try {
        const rawList: any[] = JSON.parse(fs.readFileSync(legacySrc, 'utf-8'));
        let kept = 0;
        let droppedCorrupt = 0;
        for (const raw of rawList) {
          const check = checkVfxDataIntegrity(raw.data);
          if (check.integrity === 'corrupt') {
            droppedCorrupt++;
            continue;
          }
          const normalizedData = { ...raw.data, nodes: check.normalizedNodes };
          this.saveVfx({ ...raw, data: normalizedData });
          kept++;
        }
        if (droppedCorrupt > 0) {
          console.error(`[VfxDatabase] Migrasi v2: ${kept} item valid dimigrasi, ${droppedCorrupt} item korup dibuang.`);
        }
      } catch (err) {
        console.error('[VfxDatabase] Gagal migrasi legacy vfx-database.json:', err);
      }
    }

    // 3. Pastikan preset bawaan tersedia bila DB masih kosong
    if (this.index.size === 0) {
      for (const preset of DEFAULT_PRESETS) {
        this.saveVfx(preset);
      }
    }
  }

  public saveVfx(
    item: Omit<VfxItem, 'id' | 'createdAt' | 'integrity'> & {
      id?: string;
      createdAt?: string;
      integrity?: 'ok' | 'corrupt';
    }
  ): VfxItem {
    if (!item || typeof item !== 'object') {
      throw new Error('Payload item VFX tidak valid.');
    }
    if (typeof item.name !== 'string' || item.name.trim().length === 0) {
      throw new Error("Field 'name' pada VFX wajib berupa string non-kosong.");
    }
    const rawId = item.id !== undefined ? String(item.id).trim() : `vfx-${uuidv4().slice(0, 8)}`;
    const id = rawId.replace(/[^a-zA-Z0-9_-]/g, '_');
    if (!id || id.toLowerCase() === 'index') {
      throw new Error(`ID VFX tidak valid atau menggunakan nama tercadang: '${rawId}'`);
    }
    const createdAt = item.createdAt || new Date().toISOString();
    const category = normalizeVfxCategory(item.category);

    const check = checkVfxDataIntegrity(item.data);
    const normalizedData = item.data
      ? { ...item.data, nodes: check.normalizedNodes, nodeCount: check.normalizedNodes.length }
      : item.data;

    const analysis = analyzeVfxData(normalizedData);
    const userTags = Array.isArray(item.tags) ? item.tags.map(t => String(t).toLowerCase()) : [category.toLowerCase()];
    const mergedTags = Array.from(new Set([...userTags, ...analysis.autoTags]));

    const entry: VfxIndexEntry = {
      id,
      name: item.name,
      category,
      tags: mergedTags,
      description: item.description,
      author: item.author,
      sourcePlaceId: item.sourcePlaceId,
      createdAt,
      nodeCount: check.normalizedNodes.length || item.nodeCount || 1,
      stats: analysis.stats,
      integrity: check.integrity,
      corruptValues: check.corruptValues || undefined,
      dominantColor: analysis.dominantColor,
      estimatedPeakParticles: analysis.estimatedPeakParticles,
      uniqueTextures: analysis.textures.length,
    };

    const fullItem: VfxItem = { ...entry, data: normalizedData };
    this.index.set(id, entry);
    this.itemCache.set(id, fullItem);

    writeJsonAtomic(this.itemPath(id), fullItem);
    this.saveIndex();
    return fullItem;
  }

  public getVfx(id: string): VfxItem | undefined {
    const cached = this.itemCache.get(id);
    if (cached) return cached;
    if (!this.index.has(id)) return undefined;
    const filePath = this.itemPath(id);
    if (!fs.existsSync(filePath)) return undefined;
    try {
      const parsed: VfxItem = JSON.parse(fs.readFileSync(filePath, 'utf-8'));
      this.itemCache.set(id, parsed);
      return parsed;
    } catch {
      return undefined;
    }
  }

  public getVfxSummary(id: string) {
    const item = this.getVfx(id);
    if (!item) return undefined;
    const analysis = analyzeVfxData(item.data);
    const nodes = normalizeNodesArray(item.data?.nodes);
    const layers = nodes.slice(0, 40).map((n: any, idx: number) => ({
      index: idx + 1,
      class: n.class,
      name: n.name,
      parent: n.parent,
      enabled: n.properties?.Enabled,
      texture: n.properties?.Texture,
    }));
    return {
      id: item.id,
      name: item.name,
      category: item.category,
      tags: item.tags,
      description: item.description,
      integrity: item.integrity,
      nodeCount: item.nodeCount,
      stats: analysis.stats,
      dominantColor: analysis.dominantColor,
      estimatedPeakParticles: analysis.estimatedPeakParticles,
      textures: analysis.textures,
      layersTruncated: nodes.length > 40,
      layers,
    };
  }

  public listVfx(filter?: VfxListFilter): VfxIndexEntry[] {
    let entries = Array.from(this.index.values());

    if (!filter?.includeCorrupt) {
      entries = entries.filter(e => e.integrity !== 'corrupt');
    }

    if (filter?.category && filter.category !== 'All' && filter.category !== 'Semua') {
      const catLower = filter.category.toLowerCase();
      entries = entries.filter(e => e.category.toLowerCase() === catLower);
    }

    if (filter?.color) {
      const col = filter.color.toLowerCase().trim();
      entries = entries.filter(e =>
        e.dominantColor?.toLowerCase() === col || e.tags.some(t => t.toLowerCase() === col)
      );
    }

    if (typeof filter?.maxParticles === 'number') {
      entries = entries.filter(e => (e.estimatedPeakParticles ?? 0) <= filter.maxParticles!);
    }

    if (filter?.query && filter.query.trim()) {
      const q = filter.query.toLowerCase().trim();
      const scored: Array<{ entry: VfxIndexEntry; score: number }> = [];
      for (const e of entries) {
        let score = 0;
        const nameLower = String(e.name || '').toLowerCase();
        if (nameLower === q) score += 10;
        else if (nameLower.startsWith(q)) score += 7;
        else if (nameLower.includes(q)) score += 5;

        const tags = Array.isArray(e.tags) ? e.tags : [];
        if (tags.some(t => String(t).toLowerCase() === q)) score += 6;
        else if (tags.some(t => String(t).toLowerCase().includes(q))) score += 4;

        if (String(e.category || '').toLowerCase().includes(q)) score += 3;
        if (e.description && String(e.description).toLowerCase().includes(q)) score += 2;

        if (score > 0) scored.push({ entry: e, score });
      }
      scored.sort((a, b) => b.score - a.score || new Date(b.entry.createdAt).getTime() - new Date(a.entry.createdAt).getTime());
      entries = scored.map(s => s.entry);
    } else {
      entries.sort((a, b) => new Date(b.createdAt).getTime() - new Date(a.createdAt).getTime());
    }

    const offset = Math.max(0, filter?.offset || 0);
    const limit = filter?.limit && filter.limit > 0 ? filter.limit : undefined;
    if (offset > 0 || limit !== undefined) {
      entries = entries.slice(offset, limit !== undefined ? offset + limit : undefined);
    }
    return entries;
  }

  public deleteVfx(id: string): boolean {
    const deleted = this.index.delete(id);
    this.itemCache.delete(id);
    if (deleted) {
      const filePath = this.itemPath(id);
      if (fs.existsSync(filePath)) {
        try { fs.unlinkSync(filePath); } catch {}
      }
      this.saveIndex();
    }
    return deleted;
  }

  public purgeCorrupt(): number {
    let removed = 0;
    for (const [id, entry] of Array.from(this.index.entries())) {
      if (entry.integrity === 'corrupt') {
        this.deleteVfx(id);
        removed++;
      }
    }
    return removed;
  }

  public getCategories(): { name: string; count: number }[] {
    const counts = new Map<string, number>();
    for (const item of this.index.values()) {
      if (item.integrity === 'corrupt') continue;
      const cat = normalizeVfxCategory(item.category);
      counts.set(cat, (counts.get(cat) || 0) + 1);
    }
    return Array.from(counts.entries())
      .map(([name, count]) => ({ name, count }))
      .sort((a, b) => b.count - a.count);
  }
}

let instance: VfxDatabase | null = null;
export function getVfxDatabase(): VfxDatabase {
  if (!instance) {
    instance = new VfxDatabase();
  }
  return instance;
}
