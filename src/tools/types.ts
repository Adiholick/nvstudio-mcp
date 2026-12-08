import { Tool } from "@modelcontextprotocol/sdk/types.js";

export interface DispatchOptions {
  placeId?: number;
  studioId?: string;
}

export interface ToolContext {
  dispatch: (
    command: string,
    target: string,
    data?: string,
    options?: DispatchOptions
  ) => Promise<any>;
  backupScript: (target: string, code: string) => void;
  searchAsset: (keyword: string, category?: string) => Promise<any>;
  getConnectedStudiosList: () => Promise<any[]>;
}

export interface ToolModule {
  definition: Tool;
  handler: (args: Record<string, any>, ctx: ToolContext) => Promise<any>;
}

export const ROUTING_PROPS = {
  placeId: {
    type: "number",
    description: "Target Place ID untuk multi-Studio routing.",
  },
  studioId: {
    type: "string",
    description: "Target Studio session ID.",
  },
} as const;
