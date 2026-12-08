import { Tool } from "@modelcontextprotocol/sdk/types.js";
import { ToolModule } from "./types";
import { coreTools } from "./core";
import { scriptTools } from "./scripts";
import { assetTools } from "./assets";
import { rigTools } from "./rig";
import { animationTools } from "./animation";
import { vfxTools } from "./vfx";
import { contextTools } from "./context";

export const ALL_TOOL_MODULES: ToolModule[] = [
  ...coreTools,
  ...scriptTools,
  ...assetTools,
  ...rigTools,
  ...animationTools,
  ...vfxTools,
  ...contextTools,
];

export const TOOLS: Tool[] = ALL_TOOL_MODULES.map((m) => m.definition);

export const TOOL_MAP: Map<string, ToolModule> = new Map(
  ALL_TOOL_MODULES.map((m) => [m.definition.name, m])
);
