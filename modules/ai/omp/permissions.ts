import { readFileSync } from "node:fs";
import type { ExtensionAPI } from "@oh-my-pi/pi-coding-agent";

type Action = "allow" | "ask" | "deny";
type Rules = Record<Action, string[]>;

const rules: Record<"read" | "mcp" | "webFetch", Rules> = JSON.parse(
  readFileSync("@rules@", "utf8"),
);

function globMatches(pattern: string, value: string): boolean {
  const escaped = pattern
    .split("*")
    .map((part) => part.replace(/[\\^$+?.()|[\]{}]/g, "\\$&"))
    .join(".*");
  return new RegExp(`^${escaped}$`, "s").test(value);
}

// Deny is absolute. Between ask and allow the longer pattern wins, so
// "*.env.example" can be allowed despite "*.env.*" being set to ask.
function decide(set: Rules, value: string): Action {
  const longest = (action: Action) =>
    Math.max(
      -1,
      ...set[action].filter((p) => globMatches(p, value)).map((p) => p.length),
    );
  if (longest("deny") >= 0) return "deny";
  return longest("allow") > longest("ask") ? "allow" : "ask";
}

function strictest(actions: Action[]): Action {
  if (actions.includes("deny")) return "deny";
  return actions.includes("ask") ? "ask" : "allow";
}

// Mirrors omp's MCP tool name minting (mcp/tool-bridge.ts)
function mcpToolName(pattern: string): string {
  const sanitize = (s: string) =>
    s
      .toLowerCase()
      .replace(/[^a-z0-9_*]+/g, "_")
      .replace(/_+/g, "_")
      .replace(/^_+|_+$/g, "");
  const match = /^([a-zA-Z0-9-]+)_(.*)$/.exec(pattern);
  if (!match) return pattern;
  const server = sanitize(match[1]);
  let tool = sanitize(match[2]);
  if (tool.startsWith(`${server}_`)) tool = tool.slice(server.length + 1);
  const name = `mcp__${server}_${tool}`;
  if (name.length <= 64) return name;
  const hash = Bun.hash(name).toString(36).slice(0, 8);
  return `${name.slice(0, 64 - hash.length - 1)}_${hash}`;
}

const mapRules = (set: Rules, fn: (pattern: string) => string): Rules => ({
  allow: set.allow.map(fn),
  ask: set.ask.map(fn),
  deny: set.deny.map(fn),
});

const mcpRules = mapRules(rules.mcp, mcpToolName);
const domainRules = mapRules(rules.webFetch, (p) =>
  p.replace(/^domain:/, "").toLowerCase(),
);

function urlHost(target: string): string | undefined {
  if (!/^(?:https?:\/|www\.)/i.test(target)) return undefined;
  const url = /^www\./i.test(target)
    ? `https://${target}`
    : target.replace(/^(https?):\/+/i, "$1://");
  try {
    return new URL(url).hostname;
  } catch {
    return "";
  }
}

function decideTarget(target: string): Action {
  const host = urlHost(target);
  if (host !== undefined) return decide(domainRules, host);
  // Path lists and selectors (":10-20", ":raw", "?q=") are part of the path argument
  const paths = [target, ...target.split(/[;,\s]+/)].filter(Boolean);
  return strictest(
    paths.flatMap((p) => {
      const embeddedHost = urlHost(p);
      if (embeddedHost !== undefined)
        return [decide(domainRules, embeddedHost)];
      const bare = p.replace(/\?q=.*$/s, "").replace(/(?::[^/:]*)+$/, "");
      return [decide(rules.read, p), decide(rules.read, bare || p)];
    }),
  );
}

const pathTools = new Set(["read", "grep", "ast_grep", "ast_edit"]);

export default function (pi: ExtensionAPI) {
  pi.setLabel("Shared permissions");
  const sessionAllowed = new Set<string>();

  pi.on("tool_call", async (event, ctx) => {
    let action: Action = "allow";
    let subject = event.toolName;

    if (event.toolName.startsWith("mcp__")) {
      action = decide(mcpRules, event.toolName);
    } else if (pathTools.has(event.toolName)) {
      const input = event.input as Record<string, unknown>;
      const targets = [input.path, input.paths]
        .flat()
        .filter((t): t is string => typeof t === "string" && t !== "");
      action = strictest(targets.map(decideTarget));
      subject = `${event.toolName}: ${targets.join(", ")}`;
    }

    if (action === "allow" || (action === "ask" && sessionAllowed.has(subject)))
      return;
    if (action === "deny")
      return {
        block: true,
        reason: `Denied by shared permissions (${subject})`,
      };
    if (!ctx.hasUI) {
      return {
        block: true,
        reason: `Approval required, but no UI is available (${subject})`,
      };
    }

    const details = event.toolName.startsWith("mcp__")
      ? `\n${JSON.stringify(event.input, null, 2).slice(0, 2000)}`
      : "";
    const choice = await ctx.ui.select(`Allow ${subject}?${details}`, [
      "Allow once",
      "Allow for this session",
      "Deny",
    ]);
    if (choice === "Allow for this session") sessionAllowed.add(subject);
    else if (choice !== "Allow once")
      return { block: true, reason: `Denied by user (${subject})` };
  });
}
