import assert from "node:assert/strict"
import { spawnSync } from "node:child_process"
import fs from "node:fs"
import os from "node:os"
import path from "node:path"
import test from "node:test"
import { fileURLToPath } from "node:url"

const __dirname = path.dirname(fileURLToPath(import.meta.url))
const PLUGIN_DIR = path.resolve(__dirname, "..")
const CTL_PATH = path.join(PLUGIN_DIR, "tunnelbear-ctl")
const PROFILES_DIR = path.join(PLUGIN_DIR, "profiles")

function makeIsolatedEnv(t, mockBins = {}) {
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), "tunnelbear-test-"))
  const homeDir = path.join(tmpDir, "home")
  const runtimeDir = path.join(tmpDir, "runtime")
  const binDir = path.join(tmpDir, "bin")

  fs.mkdirSync(homeDir, { recursive: true, mode: 0o700 })
  fs.mkdirSync(runtimeDir, { recursive: true, mode: 0o700 })
  fs.mkdirSync(binDir, { recursive: true, mode: 0o700 })

  for (const [name, script] of Object.entries(mockBins)) {
    const filePath = path.join(binDir, name)
    fs.writeFileSync(filePath, `#!/usr/bin/env bash\n${script}\n`, { mode: 0o755 })
  }

  t.after(() => {
    fs.rmSync(tmpDir, { recursive: true, force: true })
  })

  return {
    tmpDir,
    homeDir,
    runtimeDir,
    configDir: path.join(homeDir, ".config", "tunnelbear-vpn"),
    env: {
      ...process.env,
      HOME: homeDir,
      XDG_RUNTIME_DIR: runtimeDir,
      PATH: `${binDir}:${process.env.PATH || "/usr/bin:/bin"}`,
      LC_ALL: "C"
    }
  }
}

function runCtl(args, env) {
  return spawnSync("bash", [CTL_PATH, ...args], {
    env,
    encoding: "utf8",
    timeout: 15000
  })
}

test("manifest.json conforms to Omarchy plugin schema", () => {
  const manifest = JSON.parse(fs.readFileSync(path.join(PLUGIN_DIR, "manifest.json"), "utf8"))
  assert.equal(manifest.schemaVersion, 1)
  assert.equal(manifest.id, "io.github.damiaojr.tunnelbear")
  assert.match(manifest.version, /^\d+\.\d+\.\d+$/)
  assert.equal(manifest.license, "MIT")
  assert.ok(Array.isArray(manifest.kinds) && manifest.kinds.includes("bar-widget"))
  assert.ok(manifest.entryPoints && typeof manifest.entryPoints === "object")
  const entries = Object.entries(manifest.entryPoints)
  assert.ok(entries.length > 0, "entryPoints must not be empty")
  for (const [name, relPath] of entries) {
    assert.equal(typeof relPath, "string", `entryPoint ${name} must be a string`)
    assert.equal(fs.existsSync(path.join(PLUGIN_DIR, relPath)), true, `Missing entryPoint ${name}: ${relPath}`)
  }
})

test("i18n/en.json is valid JSON with non-empty keys and values", () => {
  const catalog = JSON.parse(fs.readFileSync(path.join(PLUGIN_DIR, "i18n", "en.json"), "utf8"))
  assert.ok(catalog && typeof catalog === "object" && !Array.isArray(catalog))
  const keys = Object.keys(catalog)
  assert.ok(keys.length > 0)
  for (const key of keys) {
    assert.ok(key.trim().length > 0)
    const val = catalog[key]
    if (typeof val === "string") {
      assert.ok(val.trim().length > 0, `Empty string value for ${key}`)
    } else {
      assert.ok(val && typeof val === "object" && !Array.isArray(val), `Invalid value for ${key}`)
      assert.ok(typeof val.one === "string" && val.one.trim().length > 0, `Missing .one for ${key}`)
      assert.ok(typeof val.other === "string" && val.other.trim().length > 0, `Missing .other for ${key}`)
    }
  }
})

test("bundled CA certificate exists and contains PEM headers", () => {
  const caPath = path.join(PROFILES_DIR, "openvpn-server-ca.crt")
  assert.equal(fs.existsSync(caPath), true, "Missing profiles/openvpn-server-ca.crt")
  const ca = fs.readFileSync(caPath, "utf8")
  assert.match(ca, /-----BEGIN CERTIFICATE-----/)
  assert.match(ca, /-----END CERTIFICATE-----/)
})

test("bundled .ovpn profiles exist and contain required OpenVPN directives", () => {
  const files = fs.readdirSync(PROFILES_DIR).filter((f) => f.endsWith(".ovpn")).sort()
  assert.ok(files.length >= 1, "Expected bundled .ovpn profiles")
  assert.equal(files.length, 44, "Expected 44 bundled TunnelBear profiles")

  for (const file of files) {
    assert.match(file, /^TunnelBear .+\.ovpn$/, `Unexpected profile filename: ${file}`)
    const content = fs.readFileSync(path.join(PROFILES_DIR, file), "utf8")
    assert.match(content, /^client\r?$/m, `${file} missing client directive`)
    assert.match(content, /^remote\s+[A-Za-z0-9.-]+(?:\s+\d+)?(?:\s+[A-Za-z0-9-]+)?\r?$/m, `${file} missing valid remote directive`)
    assert.match(content, /^ca\s+openvpn-server-ca\.crt\r?$/m, `${file} missing CA reference`)
    assert.match(content, /^auth-user-pass\r?$/m, `${file} missing auth-user-pass directive`)
  }
})

test("BarWidget.qml uses plain-text rendering and avoids shell execution", () => {
  const qml = fs.readFileSync(path.join(PLUGIN_DIR, "BarWidget.qml"), "utf8")
  assert.equal(/\bsh\s*-c\b/.test(qml), false, "BarWidget.qml must not invoke sh -c")
  assert.match(qml, /tunnelbear-ctl/, "BarWidget.qml must reference tunnelbear-ctl")
  assert.equal(
    /^\s*property\s+\w+\s+(state|visible|enabled|width|opacity)\s*:/m.test(qml),
    false,
    "Must not shadow built-in QML Item properties"
  )

  const textBlocks = [...qml.matchAll(/\bText\s*\{/g)]
  assert.ok(textBlocks.length > 0, "Expected Text elements in BarWidget.qml")
  for (const match of textBlocks) {
    const snippet = qml.slice(match.index, match.index + 300)
    assert.match(snippet, /textFormat:\s*Text\.PlainText/, `Text block at offset ${match.index} must set textFormat: Text.PlainText`)
  }
})

test("tunnelbear-ctl passes bash -n syntax check", () => {
  const res = spawnSync("bash", ["-n", CTL_PATH], { encoding: "utf8" })
  assert.equal(res.status, 0, `bash -n failed: ${res.stderr}`)
})

test("tunnelbear-ctl rejects unknown subcommands and invalid country names", (t) => {
  const { env } = makeIsolatedEnv(t, {
    nmcli: "exit 1",
    ip: "exit 1"
  })

  const unknown = runCtl(["bogus-cmd"], env)
  assert.equal(unknown.status, 1)
  assert.match(unknown.stderr, /^Usage: /)

  for (const badCountry of ["", "../evil", "foo/bar", "a..b"]) {
    const res = runCtl(["connect", badCountry], env)
    assert.equal(res.status, 1, `Expected failure for country: ${JSON.stringify(badCountry)}`)
    assert.match(res.stderr, /Invalid country name/)
  }
})

test("tunnelbear-ctl status reports disconnected state, credentials checks, and pending cleanup in isolation", (t) => {
  const ctx = makeIsolatedEnv(t, {
    nmcli: `
if [[ "$*" == *"connection show --active"* ]]; then
  exit 0
fi
exit 1
`,
    ip: "exit 0"
  })

  // Missing credentials & clean state
  const cleanRes = runCtl(["status"], ctx.env)
  assert.equal(cleanRes.status, 0, cleanRes.stderr)
  const clean = JSON.parse(cleanRes.stdout)
  assert.equal(clean.connected, false)
  assert.equal(clean.country, "")
  assert.equal(clean.hasCredentials, false)
  assert.equal(clean.credentialsPermissionsOk, true)
  assert.equal(clean.pendingCleanup, false)
  assert.equal(clean.pendingCleanupCount, 0)
  assert.equal(clean.profiles.length, 44)
  assert.ok(clean.profiles.includes("Germany"))

  // Insecure 0644 credentials and synthetic pending cleanup journal
  fs.mkdirSync(ctx.configDir, { recursive: true, mode: 0o700 })
  const credsPath = path.join(ctx.configDir, "credentials")
  fs.writeFileSync(credsPath, "user@example.com\nsecret\n", { mode: 0o644 })
  fs.chmodSync(credsPath, 0o644)
  fs.writeFileSync(
    path.join(ctx.configDir, "pending-cleanup.json"),
    JSON.stringify({
      routes: [],
      remotes: [{ conn: "TunnelBear Germany", origRemote: "de.lazerpenguin.com:443" }],
      staleConns: []
    }),
    { mode: 0o600 }
  )

  const warnRes = runCtl(["status"], ctx.env)
  assert.equal(warnRes.status, 0, warnRes.stderr)
  const warn = JSON.parse(warnRes.stdout)
  assert.equal(warn.hasCredentials, false)
  assert.equal(warn.credentialsPermissionsOk, false)
  assert.equal(warn.pendingCleanup, true)
  assert.equal(warn.pendingCleanupCount, 1)

  // Tightened 0600 credentials
  fs.chmodSync(credsPath, 0o600)
  const okCredsRes = runCtl(["status"], ctx.env)
  assert.equal(okCredsRes.status, 0, okCredsRes.stderr)
  const okCreds = JSON.parse(okCredsRes.stdout)
  assert.equal(okCreds.hasCredentials, true)
  assert.equal(okCreds.credentialsPermissionsOk, true)
})

test("tunnelbear-ctl status detects mocked active TunnelBear connection", (t) => {
  const ctx = makeIsolatedEnv(t, {
    nmcli: `
if [[ "$*" == *"connection show --active"* ]]; then
  echo "TunnelBear Germany:vpn:activated"
  exit 0
fi
exit 1
`,
    ip: "exit 0"
  })

  const res = runCtl(["status"], ctx.env)
  assert.equal(res.status, 0, res.stderr)
  const parsed = JSON.parse(res.stdout)
  assert.equal(parsed.connected, true)
  assert.equal(parsed.country, "Germany")
})

test("tunnelbear-ctl cleanup is a no-op when clean, fails closed on lookup error, and clears resolved journal", (t) => {
  const ctx = makeIsolatedEnv(t, {
    nmcli: `
if [[ "$*" == *"-t -f NAME connection show"* && "$*" != *"--active"* ]]; then
  echo "TunnelBear Germany"
  exit 0
fi
if [[ "$*" == *"-t -f NAME,TYPE,STATE connection show --active"* ]]; then
  exit 0
fi
if [[ "$*" == *"-f vpn.data connection show TunnelBear Germany"* ]]; then
  echo "vpn.data: remote = de.lazerpenguin.com:443"
  exit 0
fi
exit 1
`,
    ip: `
if [[ "\${MOCK_IP_FAIL:-0}" == "1" ]]; then
  echo "mock ip lookup failure" >&2
  exit 1
fi
exit 0
`
  })

  // No journal present -> exit 0
  const noopRes = runCtl(["cleanup"], ctx.env)
  assert.equal(noopRes.status, 0, noopRes.stderr)
  const journalPath = path.join(ctx.configDir, "pending-cleanup.json")
  assert.equal(fs.existsSync(journalPath), false)

  // Write journal with a route, remote, and stale connection
  fs.mkdirSync(ctx.configDir, { recursive: true, mode: 0o700 })
  fs.writeFileSync(
    journalPath,
    JSON.stringify({
      routes: [{ dev: "wlan0", ip: "198.51.100.1", gw: "192.0.2.1", metric: 42555, spec: "198.51.100.1/32 192.0.2.1 42555" }],
      remotes: [{ conn: "TunnelBear Germany", origRemote: "de.lazerpenguin.com:443" }],
      staleConns: [{ replacement: "TunnelBear Germany", stale: "TunnelBear Brazil" }]
    }),
    { mode: 0o600 }
  )

  // Route lookup failure -> must fail closed and retain journal
  const failRes = runCtl(["cleanup"], { ...ctx.env, MOCK_IP_FAIL: "1" })
  assert.equal(failRes.status, 1)
  assert.match(failRes.stderr, /Cleanup incomplete/)
  assert.equal(fs.existsSync(journalPath), true)

  // Clean verification (route absent, remote already restored, stale inactive) -> clears journal
  const clearRes = runCtl(["cleanup"], { ...ctx.env, MOCK_IP_FAIL: "0" })
  assert.equal(clearRes.status, 0, clearRes.stderr)
  assert.equal(fs.existsSync(journalPath), false)
})
