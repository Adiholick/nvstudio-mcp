import fs from "fs";
import path from "path";
import { getVfxDatabase } from "./vfx-database";
import { ANIMATION_ACTIONS } from "./tools/animation";
import { VFX_ARCHETYPES } from "./tools/vfx";

const DOCS_DIR = path.join(typeof __dirname !== "undefined" ? path.join(__dirname, "..") : process.cwd(), "docs");

const JOINT_LIMITS = {
  R15: {
    note: "Delta sudut XYZ lokal Motor6D.Transform (derajat). Siku menekuk ke depan (+X), lutut menekuk ke belakang (-X).",
    joints: {
      Root: { x: [-35, 35], y: [-180, 180], z: [-25, 25], maxPosStuds: 1.5 },
      Waist: { x: [-30, 40], y: [-45, 45], z: [-20, 20] },
      Neck: { x: [-40, 45], y: [-65, 65], z: [-25, 25] },
      LeftShoulder: { x: [-150, 175], y: [-85, 85], z: [-110, 110] },
      RightShoulder: { x: [-150, 175], y: [-85, 85], z: [-110, 110] },
      LeftElbow: { x: [0, 145], y: [-5, 5], z: [-5, 5] },
      RightElbow: { x: [0, 145], y: [-5, 5], z: [-5, 5] },
      LeftWrist: { x: [-55, 55], y: [-35, 35], z: [-40, 40] },
      RightWrist: { x: [-55, 55], y: [-35, 35], z: [-40, 40] },
      LeftHip: { x: [-105, 120], y: [-45, 45], z: [-50, 35] },
      RightHip: { x: [-105, 120], y: [-45, 45], z: [-35, 50] },
      LeftKnee: { x: [-135, 0], y: [-5, 5], z: [-5, 5] },
      RightKnee: { x: [-135, 0], y: [-5, 5], z: [-5, 5] },
      LeftAnkle: { x: [-45, 40], y: [-20, 20], z: [-25, 25] },
      RightAnkle: { x: [-45, 40], y: [-20, 20], z: [-25, 25] },
    },
  },
  R6: {
    note: "Delta sudut XYZ lokal Motor6D.Transform R6 (derajat). Ayunan maju/mundur lengan/kaki berada pada sumbu Z lokal.",
    joints: {
      RootJoint: { x: [-35, 35], y: [-25, 25], z: [-180, 180], maxPosStuds: 1.5 },
      Neck: { x: [-40, 45], y: [-25, 25], z: [-65, 65] },
      "Left Shoulder": { x: [-110, 110], y: [-85, 85], z: [-160, 175] },
      "Right Shoulder": { x: [-110, 110], y: [-85, 85], z: [-160, 175] },
      "Left Hip": { x: [-50, 50], y: [-45, 45], z: [-110, 110] },
      "Right Hip": { x: [-50, 50], y: [-45, 45], z: [-110, 110] },
    },
  },
};

const POSE_LIBRARY_INFO = {
  namedPoses: ["t_pose", "a_pose", "relaxed", "guard", "sword_ready", "crouch", "cast_ready"],
  animationActions: [...ANIMATION_ACTIONS],
  facsExpressions: ["neutral", "angry", "battle_shout", "focused", "pain", "shock", "smirk", "happy", "blink"],
  vfxArchetypes: [...VFX_ARCHETYPES],
  vfxElements: ["fire", "ice", "lightning", "void", "holy", "poison", "wind", "blood", "cosmic"],
  vfxMeshLayers: ["shockwave_dome", "shockwave_ring", "crescent_arc", "ground_crater", "pillar_beam"],
};

export const STATIC_RESOURCES = [
  {
    uri: "nvstudio://guide/animation",
    name: "Panduan NV-Animation & VFX Engine",
    description: "Referensi ground truth untuk Animation Engine v3, Pose.CFrame = delta Transform, ROM limits, dan VFX v2.",
    mimeType: "text/markdown",
  },
  {
    uri: "nvstudio://guide/rig",
    name: "Panduan NV-Rig Engine",
    description: "Referensi C0/C1 kinematics, non-dislocation pivot, dan auto-rigging R6/R15/Weapon.",
    mimeType: "text/markdown",
  },
  {
    uri: "nvstudio://joint-limits/R15",
    name: "Batas Sudut Sendi R15 (ROM)",
    description: "Rentang derajat aman lokal Motor6D.Transform untuk setiap sendi R15.",
    mimeType: "application/json",
  },
  {
    uri: "nvstudio://joint-limits/R6",
    name: "Batas Sudut Sendi R6 (ROM)",
    description: "Rentang derajat aman lokal Motor6D.Transform untuk setiap sendi R6.",
    mimeType: "application/json",
  },
  {
    uri: "nvstudio://pose-library",
    name: "Katalog Pose, Aksi Animasi & Archetype VFX",
    description: "Daftar named poses, 17 aksi animasi bawaan, dan 10 archetype VFX Composer.",
    mimeType: "application/json",
  },
  {
    uri: "nvstudio://vfx/catalog",
    name: "Katalog Database VFX NVStudio",
    description: "Ringkasan seluruh item VFX sehat di database persisten MCP (metadata, warna, budget partikel).",
    mimeType: "application/json",
  },
];

export const RESOURCE_TEMPLATES = [
  {
    uriTemplate: "nvstudio://vfx/{id}",
    name: "Detail Item VFX",
    description: "Ringkasan layer, warna dominan, tekstur, dan estimasi partikel untuk satu ID VFX di database.",
    mimeType: "application/json",
  },
];

export function readResourceContent(uri: string): { uri: string; mimeType: string; text: string } {
  if (uri === "nvstudio://guide/animation") {
    const p = path.join(DOCS_DIR, "NV_ANIMATION_AND_VFX_GUIDE.md");
    const text = fs.existsSync(p) ? fs.readFileSync(p, "utf-8") : "# NVStudio Animation & VFX Guide tidak ditemukan.";
    return { uri, mimeType: "text/markdown", text };
  }
  if (uri === "nvstudio://guide/rig") {
    const p = path.join(DOCS_DIR, "NV_RIG_ENGINE_GUIDE.md");
    const text = fs.existsSync(p) ? fs.readFileSync(p, "utf-8") : "# NVStudio Rig Engine Guide tidak ditemukan.";
    return { uri, mimeType: "text/markdown", text };
  }
  if (uri === "nvstudio://joint-limits/R15") {
    return { uri, mimeType: "application/json", text: JSON.stringify(JOINT_LIMITS.R15, null, 2) };
  }
  if (uri === "nvstudio://joint-limits/R6") {
    return { uri, mimeType: "application/json", text: JSON.stringify(JOINT_LIMITS.R6, null, 2) };
  }
  if (uri === "nvstudio://pose-library") {
    return { uri, mimeType: "application/json", text: JSON.stringify(POSE_LIBRARY_INFO, null, 2) };
  }
  if (uri === "nvstudio://vfx/catalog") {
    const db = getVfxDatabase();
    return {
      uri,
      mimeType: "application/json",
      text: JSON.stringify({ categories: db.getCategories(), items: db.listVfx() }, null, 2),
    };
  }
  if (uri.startsWith("nvstudio://vfx/")) {
    const id = decodeURIComponent(uri.slice("nvstudio://vfx/".length));
    const summary = getVfxDatabase().getVfxSummary(id);
    if (!summary) throw new Error(`Resource VFX tidak ditemukan: '${id}'.`);
    return { uri, mimeType: "application/json", text: JSON.stringify(summary, null, 2) };
  }
  throw new Error(`Resource URI tidak dikenal: ${uri}`);
}
