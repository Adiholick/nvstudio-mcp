#!/usr/bin/env node
import { Server } from "@modelcontextprotocol/sdk/server/index.js";
import { StdioServerTransport } from "@modelcontextprotocol/sdk/server/stdio.js";
import {
  CallToolRequestSchema,
  GetPromptRequestSchema,
  ListPromptsRequestSchema,
  ListResourcesRequestSchema,
  ListResourceTemplatesRequestSchema,
  ListToolsRequestSchema,
  ReadResourceRequestSchema,
} from "@modelcontextprotocol/sdk/types.js";
import fs from "fs";
import path from "path";
import {
  startBridgeServer,
  isBridgeHosting,
  setMcpConnected,
  isStudioConnected,
  bridgeReadyPromise,
  getConnectedStudios,
} from "./roblox-bridge";
import { addTaskToQueue } from "./task-queue";
import { TOOLS, TOOL_MAP } from "./tools";
import { ToolContext } from "./tools/types";
import { validateToolArgs, truncateOutput } from "./schema-validator";
import { STATIC_RESOURCES, RESOURCE_TEMPLATES, readResourceContent } from "./resources";
import { PROMPTS, renderPrompt } from "./prompts";
import { getBridgeAuthToken } from "./bridge-security";

const HISTORY_DIR = path.join(__dirname, "..", ".history");
if (!fs.existsSync(HISTORY_DIR)) {
  fs.mkdirSync(HISTORY_DIR, { recursive: true });
}

function backupScript(target: string, code: string) {
  const timestamp = new Date().toISOString().replace(/[:.]/g, "-");
  const safeTargetName = target.replace(/[^a-zA-Z0-9]/g, "_");
  const fileName = `${safeTargetName}_${timestamp}.luau`;
  fs.writeFileSync(path.join(HISTORY_DIR, fileName), code);
}

const isDaemon = process.argv.includes("--daemon") || process.argv.includes("-d");

// 1. Jalankan server Express lokal di port 3055
startBridgeServer(3055, isDaemon);

// 2. Inisialisasi server MCP (tools + resources + prompts)
const pkg = require("../package.json");
const server = new Server(
  {
    name: "nvstudio-mcp",
    version: pkg.version,
  },
  {
    capabilities: {
      tools: {},
      resources: {},
      prompts: {},
    },
  }
);

// 3. Dispatcher pusat menuju Roblox Studio
async function dispatchTaskToStudio(
  command: string,
  target: string,
  data?: string,
  options?: { placeId?: number; studioId?: string }
): Promise<any> {
  const placeId = options?.placeId;
  const studioId = options?.studioId;

  if (isBridgeHosting) {
    if (!isStudioConnected({ placeId, studioId })) {
      for (let i = 0; i < 10; i++) {
        await new Promise((r) => setTimeout(r, 50));
        if (isStudioConnected({ placeId, studioId })) break;
      }
      if (!isStudioConnected({ placeId, studioId })) {
        const errorMsg =
          placeId !== undefined
            ? `Roblox Studio dengan Place ID ${placeId} tidak terdeteksi aktif. Studio yang terhubung: ${JSON.stringify(getConnectedStudios())}`
            : "Roblox Studio tidak terdeteksi aktif. Pastikan Roblox Studio dibuka, place telah dimuat, dan plugin nvstudio-mcp terhubung.";
        throw new Error(errorMsg);
      }
    }
    return await addTaskToQueue(command, target, data, { placeId, studioId });
  }

  let forwardedToBridge = false;
  try {
    const controller = new AbortController();
    const timeoutId = setTimeout(() => controller.abort(), 35000);
    const headers: Record<string, string> = { "Content-Type": "application/json" };
    const bridgeToken = getBridgeAuthToken();
    if (bridgeToken) {
      headers["X-NVStudio-Token"] = bridgeToken;
    }
    const bridgeRes = await fetch("http://127.0.0.1:3055/api/tasks/enqueue", {
      method: "POST",
      headers,
      body: JSON.stringify({ command, target, data, placeId, studioId }),
      signal: controller.signal,
    });
    clearTimeout(timeoutId);

    if (bridgeRes.ok) {
      forwardedToBridge = true;
      const bridgeJson = (await bridgeRes.json()) as any;
      if (bridgeJson.status === "error") {
        throw new Error(bridgeJson.error);
      }
      return bridgeJson.result;
    }
    throw new Error(`Bridge server returned HTTP ${bridgeRes.status}`);
  } catch (err: any) {
    if (forwardedToBridge) throw err;
    throw new Error("Gagal menghubungi server Bridge. Pastikan server daemon berjalan di port 3055.");
  }
}

async function handleSearchAsset(keyword: string, category: string = "Model") {
  const encodedKeyword = encodeURIComponent(keyword || "");
  let assetType = "10";
  if (category === "Audio") assetType = "9";
  else if (category === "Decal" || category === "Image") assetType = "13";

  const url = `https://catalog.roblox.com/v1/search/items?category=All&keyword=${encodedKeyword}&limit=10&itemTypes=Asset&assetTypes=${assetType}`;
  const controller = new AbortController();
  const timeoutId = setTimeout(() => controller.abort(), 10000);
  try {
    const res = await fetch(url, { signal: controller.signal });
    if (!res.ok) {
      throw new Error(`Roblox Catalog API mengembalikan HTTP ${res.status}`);
    }
    const jsonRes = (await res.json()) as any;
    return jsonRes.data || jsonRes;
  } finally {
    clearTimeout(timeoutId);
  }
}

async function getConnectedStudiosList(): Promise<any[]> {
  if (isBridgeHosting) return getConnectedStudios();
  try {
    const statsRes = await fetch("http://127.0.0.1:3055/api/stats");
    const statsJson = (await statsRes.json()) as any;
    return statsJson.connectedStudios || [];
  } catch {
    return [];
  }
}

const toolCtx: ToolContext = {
  dispatch: dispatchTaskToStudio,
  backupScript,
  searchAsset: handleSearchAsset,
  getConnectedStudiosList,
};

// 4. Handlers: Tools, Resources, Prompts
server.setRequestHandler(ListToolsRequestSchema, async () => ({ tools: TOOLS }));

server.setRequestHandler(CallToolRequestSchema, async (request) => {
  await bridgeReadyPromise;
  const toolName = request.params.name;
  const args = (request.params.arguments || {}) as Record<string, any>;

  try {
    const mod = TOOL_MAP.get(toolName);
    if (!mod) {
      throw new Error(`Tool tidak dikenali: '${toolName}'. Panggil ListTools untuk melihat daftar tool aktif.`);
    }

    const check = validateToolArgs(mod.definition, args);
    if (!check.valid) {
      throw new Error(`Argumen tidak valid untuk '${toolName}': ${check.errors.join(" ")}`);
    }

    const result = await mod.handler(args, toolCtx);
    const { text } = truncateOutput(result);
    return { content: [{ type: "text", text }] };
  } catch (err: any) {
    return {
      content: [
        {
          type: "text",
          text: JSON.stringify({
            status: "error",
            tool: toolName,
            error: err?.message || String(err),
          }),
        },
      ],
      isError: true,
    };
  }
});

server.setRequestHandler(ListResourcesRequestSchema, async () => ({
  resources: STATIC_RESOURCES,
}));

server.setRequestHandler(ListResourceTemplatesRequestSchema, async () => ({
  resourceTemplates: RESOURCE_TEMPLATES,
}));

server.setRequestHandler(ReadResourceRequestSchema, async (request) => ({
  contents: [readResourceContent(request.params.uri)],
}));

server.setRequestHandler(ListPromptsRequestSchema, async () => ({
  prompts: PROMPTS,
}));

server.setRequestHandler(GetPromptRequestSchema, async (request) =>
  renderPrompt(request.params.name, (request.params.arguments || {}) as Record<string, string>)
);

// 5. Jalankan koneksi MCP Stdio (bukan mode daemon)
async function main() {
  const transport = new StdioServerTransport();
  await server.connect(transport);
  console.error(`[nvstudio-mcp] MCP Server v${pkg.version} aktif melalui StdioServerTransport (${TOOLS.length} tools).`);

  setMcpConnected(true);

  let isShuttingDown = false;
  const shutdown = () => {
    if (isShuttingDown) return;
    isShuttingDown = true;
    setMcpConnected(false);
    console.error("[nvstudio-mcp] Koneksi ditutup oleh IDE. Mematikan server...");
    process.exit(0);
  };

  process.stdin.on("close", shutdown);
  process.stdin.on("end", shutdown);
  process.stdin.on("error", shutdown);
}

if (isDaemon) {
  console.error("[nvstudio-mcp] Berjalan dalam mode DAEMON (Background Bridge Server di port 3055).");
  process.on("SIGINT", () => process.exit(0));
  process.on("SIGTERM", () => process.exit(0));
} else {
  main().catch((err) => {
    console.error("[nvstudio-mcp] Gagal menjalankan MCP server:", err);
    process.exit(1);
  });
}
