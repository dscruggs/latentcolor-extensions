import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { access, mkdtemp, readFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { parseArgs } from 'node:util';

const { values } = parseArgs({ options: { cli: { type: 'string' } } });
const root = resolve(fileURLToPath(new URL('..', import.meta.url)));
const pluginRoot = resolve(root, 'plugins/latentcolor');
const installation = 'https://latentcolor.com/docs/cli/installation/';
const marketplaces = [
  '.agents/plugins/marketplace.json',
  '.claude-plugin/marketplace.json',
  '.cursor-plugin/marketplace.json',
];
for (const path of marketplaces) {
  const marketplace = JSON.parse(await readFile(resolve(root, path), 'utf8'));
  if (
    marketplace.name !== 'latentcolor' ||
    !Array.isArray(marketplace.plugins) ||
    marketplace.plugins.length === 0
  ) {
    throw new Error(`${path} must declare the latentcolor marketplace.`);
  }
  for (const plugin of marketplace.plugins) {
    const pluginSource =
      typeof plugin.source === 'string'
        ? plugin.source
        : plugin.source?.source === 'local' && typeof plugin.source.path === 'string'
          ? plugin.source.path
          : null;
    if (
      plugin.name !== 'latentcolor' ||
      !pluginSource ||
      resolve(root, pluginSource) !== pluginRoot
    ) {
      throw new Error(`${path} has an invalid plugin entry.`);
    }
  }
}

const manifests = {};
for (const client of ['claude', 'codex', 'cursor']) {
  const path = resolve(pluginRoot, `.${client}-plugin/plugin.json`);
  const plugin = JSON.parse(await readFile(path, 'utf8'));
  assert.equal(plugin.name, 'latentcolor');
  // Claude Code and Cursor use the default skills directory.
  assert.equal(resolve(pluginRoot, plugin.skills ?? 'skills'), resolve(pluginRoot, 'skills'));
  manifests[client] = plugin;
}
assert.equal(manifests.claude.documentationUrl, installation);

// Antigravity installs the repository and resolves paths from its root.
const manifest = JSON.parse(await readFile(resolve(root, '.antigravity-plugin/plugin.json'), 'utf8'));
for (const [client, plugin] of Object.entries(manifests)) {
  for (const key of ['name', 'version', 'description', 'author', 'homepage', 'repository']) {
    assert.deepEqual(manifest[key], plugin[key], `Antigravity and ${client} disagree on ${key}.`);
  }
  if (plugin.license) assert.equal(manifest.license, plugin.license);
  if (plugin.interface?.displayName) assert.equal(manifest.displayName, plugin.interface.displayName);
  assert.deepEqual(new Set(manifest.keywords), new Set(plugin.keywords), `Check ${client} keywords.`);
}
if (
  !manifest.displayName ||
  resolve(root, manifest.logo) !== resolve(pluginRoot, 'assets/logo.png') ||
  !Array.isArray(manifest.skills) ||
  manifest.skills.length !== 1 ||
  resolve(root, manifest.skills[0]) !== resolve(pluginRoot, 'skills')
) {
  throw new Error('The Antigravity manifest must describe the shared Latentcolor plugin.');
}
await readFile(resolve(root, manifest.logo));

for (const path of ['README.md', 'docs/install.md', 'plugins/latentcolor/README.md']) {
  const markdown = await readFile(resolve(root, path), 'utf8');
  assert.ok(markdown.includes(`](${installation})`), `${path} must link to the installation guide.`);
}

const skill = await readFile(resolve(pluginRoot, 'skills/latentcolor/SKILL.md'), 'utf8');
assert.ok(skill.includes(`](${installation})`), 'The skill must link to the installation guide.');
assert.deepEqual(skill.match(/`latentcolor [^`]+`/g), ['`latentcolor guide`']);

const shell = await readFile(resolve(root, 'install.sh'), 'utf8');
if (!shell.includes('releases/latest/download/version.txt')) {
  throw new Error('install.sh must resolve the current version before download.');
}
if (shell.includes('latentcolor-${os}-${arch}.tar.gz')) {
  throw new Error('install.sh must download only versioned archive names.');
}
const powershell = await readFile(resolve(root, 'install.ps1'), 'utf8');
if (!powershell.includes('releases/latest/download/version.txt')) {
  throw new Error('install.ps1 must resolve the current version before download.');
}
console.log('Marketplace metadata and installers are valid.');

// A release candidate can be checked offline before it becomes the public download.
if (values.cli !== undefined) {
  const binary = resolve(values.cli);
  const directory = await mkdtemp(resolve(tmpdir(), 'latentcolor-plugin-'));
  const runtime = resolve(directory, 'unused');
  const invoke = (...args) => execFileSync(binary, [...args, '--runtime-dir', runtime], {
    cwd: directory,
    encoding: 'utf8',
    timeout: 15000,
  });
  const protocol = 'latentcolor.local-session/2';
  const read = (command) => {
    const response = JSON.parse(invoke(command, '--json'));
    assert.equal(response.ok, true);
    assert.equal(response.protocolVersion, protocol);
    return response.result;
  };
  try {
    const { version, protocolVersion } = read('version');
    assert.equal(protocolVersion, protocol);
    assert.match(version, /^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$/);
    const [major, minor] = version.split('.').map(Number);
    assert.ok(major > 0 || minor >= 4, 'The plugin requires CLI 0.4.0 or later.');

    const guide = invoke('guide');
    assert.ok(guide.trim(), 'The installed guide must contain instructions.');
    assert.deepEqual(read('guide'), { guide, version });
    const help = read('--help');
    assert.equal(help.level, 'root');
    assert.equal(help.version, version);
    assert.ok(help.topLevelCommands.some(({ command }) => command === 'guide'));
    await assert.rejects(access(runtime), { code: 'ENOENT' });
    console.log(`CLI ${version} provides the offline editing guide and command reference.`);
  } finally {
    await rm(directory, { recursive: true, force: true });
  }
}
