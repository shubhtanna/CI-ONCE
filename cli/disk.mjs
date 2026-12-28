// Reads a checked-out repo from disk in the shape planRepo expects.
import { existsSync, readdirSync, readFileSync } from "node:fs";
import path from "node:path";

export function readRepo(rootDir) {
  // Normalise first: on Windows, git prints C:/dir while node's path functions build C:\dir.
  const root = path.resolve(rootDir);
  const dir = path.join(root, ".github/workflows");
  const workflows = {};
  if (existsSync(dir)) {
    for (const f of readdirSync(dir).sort()) {
      if (/\.ya?ml$/.test(f))
        workflows[`.github/workflows/${f}`] = readFileSync(path.join(dir, f), "utf8");
    }
  }
  return {
    workflows,
    read: (p) => {
      const full = path.resolve(root, p);
      return full.startsWith(root + path.sep) && existsSync(full)
        ? readFileSync(full, "utf8")
        : null;
    },
    files: (d) => (existsSync(path.join(root, d)) ? readdirSync(path.join(root, d)) : []),
  };
}
