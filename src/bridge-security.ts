import crypto from 'crypto';
import fs from 'fs';
import os from 'os';
import path from 'path';

const TOKEN_DIR = path.join(os.homedir(), '.nvstudio-mcp');
const TOKEN_FILE = path.join(TOKEN_DIR, '.bridge-token');

let cachedBridgeToken: string | null = null;
const dashboardCsrfToken = crypto.randomBytes(24).toString('hex');

export function getDashboardCsrfToken(): string {
    return dashboardCsrfToken;
}

/**
 * Buat dan simpan token rahasia lokal (mode 0600) saat server bridge bertindak sebagai host.
 */
export function initBridgeAuthToken(): string {
    if (process.env.NVSTUDIO_BRIDGE_TOKEN && process.env.NVSTUDIO_BRIDGE_TOKEN.trim().length >= 16) {
        cachedBridgeToken = process.env.NVSTUDIO_BRIDGE_TOKEN.trim();
    } else {
        cachedBridgeToken = crypto.randomBytes(32).toString('hex');
    }

    try {
        if (!fs.existsSync(TOKEN_DIR)) {
            fs.mkdirSync(TOKEN_DIR, { recursive: true, mode: 0o700 });
        }
        fs.writeFileSync(TOKEN_FILE, cachedBridgeToken, { encoding: 'utf8', mode: 0o600 });
        try { fs.chmodSync(TOKEN_FILE, 0o600); } catch {}
    } catch (err) {
        console.error('[BridgeSecurity] Gagal menulis file token lokal:', err);
    }

    return cachedBridgeToken;
}

/**
 * Ambil token bridge yang sedang aktif (dari memori host, env, atau file lokal).
 */
export function getBridgeAuthToken(): string | null {
    if (cachedBridgeToken) return cachedBridgeToken;
    if (process.env.NVSTUDIO_BRIDGE_TOKEN && process.env.NVSTUDIO_BRIDGE_TOKEN.trim().length >= 16) {
        return process.env.NVSTUDIO_BRIDGE_TOKEN.trim();
    }
    try {
        if (fs.existsSync(TOKEN_FILE)) {
            const raw = fs.readFileSync(TOKEN_FILE, 'utf8').trim();
            if (raw.length >= 16) return raw;
        }
    } catch {
        // ignore read error
    }
    return null;
}

/**
 * Perbandingan token tahan timing-attack.
 */
export function safeTokenEqual(provided: string | undefined | null, expected: string | undefined | null): boolean {
    if (!provided || !expected) return false;
    const a = Buffer.from(provided, 'utf8');
    const b = Buffer.from(expected, 'utf8');
    if (a.length !== b.length) return false;
    return crypto.timingSafeEqual(a, b);
}

/**
 * Validasi header Host agar hanya menerima loopback pada port bridge (anti DNS rebinding).
 */
export function isAllowedLoopbackHost(hostHeader: string | undefined, port: number): boolean {
    if (!hostHeader || typeof hostHeader !== 'string') return false;
    const normalized = hostHeader.trim().toLowerCase();
    return (
        normalized === `localhost:${port}` ||
        normalized === `127.0.0.1:${port}` ||
        normalized === `[::1]:${port}`
    );
}

/**
 * Validasi header Origin untuk request browser (anti CSRF / anti CSWSH).
 */
export function isAllowedLoopbackOrigin(originHeader: string | undefined, port: number): boolean {
    if (!originHeader || typeof originHeader !== 'string') return false;
    const normalized = originHeader.trim().toLowerCase();
    return (
        normalized === `http://localhost:${port}` ||
        normalized === `http://127.0.0.1:${port}` ||
        normalized === `http://[::1]:${port}`
    );
}
