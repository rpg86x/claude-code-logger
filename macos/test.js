// Run with node macos/test.js on macOS. Uses an isolated home and synthetic data.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { spawn } = require("node:child_process");
const { once } = require("node:events");
const { mkdtempSync, mkdirSync, writeFileSync } = fs;

async function test() {
  assert.equal(process.platform, "darwin");
  const home = mkdtempSync(path.join(require("node:os").tmpdir(), "logger-"));
  const projects = path.join(home, ".claude/projects/example");
  const archive = path.join(home, "Library/Application Support/Claude Code Logger/archive.json");
  const transcript = path.join(projects, "session.jsonl");
  const start = async () => {
    const child = spawn(process.execPath, [path.resolve(__dirname, "../server.js"), "--no-open", "--ready"],
      { env: { HOME: home, PORT: "24317" }, stdio: ["ignore", "pipe", "inherit"] });
    const [data] = await Promise.race([once(child.stdout, "data"), once(child, "exit").then(() => { throw Error("Startup failed"); })]);
    assert.ok(data.toString().startsWith("READY"));
    return child;
  };
  const stop = async child => { const done = once(child, "exit"); child.kill(); await done; };
  const get = async suffix => (await fetch("http://127.0.0.1:24317/api/data" + suffix)).json();
  let child;
  try {
    child = await start();
    assert.equal((await get("")).prompts.length, 0);
    mkdirSync(projects, { recursive: true });
    const entry = JSON.stringify({ type: "user", uuid: "1", timestamp: new Date().toISOString(),
      cwd: "/Users/example/Example Project", message: { content: "sample" } });
    writeFileSync(transcript, entry + "\n" + entry);
    assert.ok((await get("?demo")).prompts.length > 1);
    assert.ok(!fs.existsSync(archive));
    const { prompts } = await get("");
    assert.equal(prompts.length, 1);
    assert.equal(prompts[0].project, "Example Project");
    assert.equal(fs.statSync(archive).mode & 0o777, 0o600);
    await stop(child);
    fs.unlinkSync(transcript);
    child = await start();
    assert.deepEqual((await get("")).prompts, prompts);
    console.log("macOS smoke test passed");
  } finally {
    if (child && child.exitCode === null && !child.signalCode) await stop(child);
    fs.rmSync(home, { recursive: true, force: true });
  }
}
test().catch(error => { console.error(error); process.exitCode = 1; });
