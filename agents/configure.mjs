import { copyFileSync, chmodSync, lstatSync, mkdirSync, mkdtempSync, readFileSync, realpathSync, renameSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { homedir } from 'node:os';
import { basename, dirname, join } from 'node:path';
import { pathToFileURL } from 'node:url';
import { isDeepStrictEqual } from 'node:util';

const [, , client, workspace, browserOption] = process.argv;
const skipBrowser = browserOption === '--no-browser';
const browserServers = new Set(['Chrome DevTools', 'Playwright', 'Agent Browser', 'chrome-devtools', 'playwright', 'agent-browser']);
const require = createRequire(join(workspace, 'package.json'));
const home = homedir();
const pending = [];

function readSource(path) {
  return readFileSync(new URL(path, import.meta.url), 'utf8');
}

function readJsonSource(path, comments = false) {
  return parseJson(readSource(path), comments);
}

function parseJson(text, comments) {
  const { parse } = require('jsonc-parser');
  const errors = [];
  const config = parse(text, errors, { disallowComments: !comments, allowTrailingComma: comments });
  if (errors.length) throw new Error(`invalid JSON at offset ${errors[0].offset}`);
  return object(config, 'configuration');
}

function object(value, name) {
  if (!isTable(value)) {
    throw new Error(`${name} must be an object`);
  }
  return value;
}

function isTable(value) {
  if (value === null || typeof value !== 'object') return false;
  const prototype = Object.getPrototypeOf(value);
  return prototype === Object.prototype || prototype === null;
}

function array(value, name) {
  if (!Array.isArray(value)) throw new Error(`${name} must be an array`);
  return value;
}

function stage(path, transform, initial = '') {
  const entry = lstatSync(path, { throwIfNoEntry: false });
  const target = entry ? realpathSync(path) : path;
  const stat = entry && statSync(target);
  if (stat && !stat.isFile()) throw new Error(`${path} must be a regular file`);
  const before = stat ? readFileSync(target, 'utf8') : undefined;
  try {
    const after = transform(before ?? initial);
    if (after !== before) pending.push({ path, target, before, after, mode: stat?.mode ?? 0o600 });
  } catch (error) {
    throw new Error(`${path}: ${error.message}`);
  }
}

function writeConfig({ path, target, before, after, mode }) {
  mkdirSync(dirname(target), { recursive: true });
  const tempDir = mkdtempSync(join(dirname(target), '.dotfiles-'));
  const tempFile = join(tempDir, basename(target));
  try {
    writeFileSync(tempFile, after, { mode: 0o600 });
    chmodSync(tempFile, mode & 0o777);
    const current = lstatSync(path, { throwIfNoEntry: false });
    if ((current && realpathSync(path) !== target) || (current ? readFileSync(path, 'utf8') : undefined) !== before) {
      throw new Error(`${path} changed while configuration was being prepared. Run configure.sh again.`);
    }
    if (before !== undefined) {
      copyFileSync(target, `${target}.bak.${Date.now()}.${basename(tempDir).slice('.dotfiles-'.length)}`);
    }
    renameSync(tempFile, target);
  } finally {
    rmSync(tempDir, { recursive: true, force: true });
  }
  console.log(`Configured ${path}`);
}

function stageJson(path, configure, { comments = false, allowBlank = false } = {}) {
  const { applyEdits, modify } = require('jsonc-parser');
  stage(path, (current) => {
    let result = allowBlank && !current.trim() ? '{}\n' : current;
    const config = parseJson(result, comments);
    const formattingOptions = { insertSpaces: true, tabSize: 2, eol: current.includes('\r\n') ? '\r\n' : '\n' };
    const edit = (keys, value, options = {}) => {
      const previous = keys.reduce((parent, key) => parent?.[key], config);
      if (options.isArrayInsertion || !isDeepStrictEqual(previous, value)) {
        result = applyEdits(result, modify(result, keys, value, { formattingOptions, ...options }));
      }
    };
    configure(config, edit);
    return result;
  }, '{}\n');
}

function mergeSettings(config, defaults, edit, keys = []) {
  const merged = Object.assign(Object.create(Object.getPrototypeOf(config)), config);
  for (const [key, value] of Object.entries(defaults)) {
    const path = [...keys, key];
    if (isTable(value) && Object.hasOwn(config, key) && config[key] !== null) {
      merged[key] = mergeSettings(object(config[key], path.join('.')), value, edit, path);
    } else {
      merged[key] = value;
      edit?.(path, value);
    }
  }
  return merged;
}

function selectServers(servers) {
  return skipBrowser ? Object.fromEntries(Object.entries(servers).filter(([name]) => !browserServers.has(name))) : servers;
}

function mergeServers(config, defaults, edit, key) {
  const servers = selectServers(defaults);
  if (!Object.hasOwn(config, key) || config[key] === null) {
    edit([key], servers);
    return;
  }
  object(config[key], key);
  for (const [name, value] of Object.entries(servers)) edit([key, name], value);
}

function stageInstructions(path, source) {
  const start = '<!-- dotfiles instructions -->';
  const end = '<!-- end dotfiles instructions -->';
  const content = readSource(source).trimEnd();
  const block = `${start}\n${content}\n${end}`;
  stage(path, (current) => {
    const begin = current.indexOf(start);
    const finish = current.indexOf(end);
    if (begin !== -1 && finish > begin) {
      return `${current.slice(0, begin)}${block}${current.slice(finish + end.length)}`;
    }
    if (begin !== -1 || finish !== -1) throw new Error('incomplete dotfiles instructions block');
    if (!current.trim() || current.trimEnd() === content) return `${block}\n`;
    return `${block}\n\n${current}`;
  });
}

function claude() {
  const root = process.env.CLAUDE_CONFIG_DIR || join(home, '.claude');
  const mcpPath = process.env.CLAUDE_CONFIG_DIR ? join(root, '.claude.json') : join(home, '.claude.json');
  stageJson(join(root, 'settings.json'), (config, edit) => mergeSettings(config, readJsonSource('claude/settings.json'), edit));
  stageJson(mcpPath, (config, edit) => mergeServers(config, readJsonSource('claude/mcp.json').mcpServers, edit, 'mcpServers'));
  stageInstructions(join(root, 'CLAUDE.md'), 'claude/CLAUDE.md');
}

async function codex() {
  const root = process.env.CODEX_HOME || join(home, '.codex');
  const { parse, patch } = await import(pathToFileURL(require.resolve('@decimalturn/toml-patch')).href);
  const source = readSource('codex/config.toml');
  const { mcp_servers: servers, ...settings } = parse(source);
  stage(join(root, 'config.toml'), (current) => {
    if (!current.trim() && !skipBrowser) return source;
    let config;
    try {
      config = parse(current);
    } catch {
      throw new Error('invalid TOML');
    }
    const updated = mergeSettings(config, settings);
    if (servers) updated.mcp_servers = Object.assign(Object.create(null), object(config.mcp_servers ?? {}, 'mcp_servers'), selectServers(servers));
    if (isDeepStrictEqual(config, updated)) return current;
    const result = patch(current, updated);
    if (!isDeepStrictEqual(parse(result), updated)) throw new Error('could not merge the TOML configuration');
    return result;
  });
  stageInstructions(join(root, 'AGENTS.md'), 'shared/AGENTS.md');
}

function opencode() {
  const root = join(process.env.XDG_CONFIG_HOME || join(home, '.config'), 'opencode');
  const json = join(root, 'opencode.json');
  const jsonc = join(root, 'opencode.jsonc');
  const path = lstatSync(jsonc, { throwIfNoEntry: false }) || !lstatSync(json, { throwIfNoEntry: false }) ? jsonc : json;
  const { mcp, permissions, plugins, ...settings } = readJsonSource('opencode/opencode.jsonc', true);
  stageJson(path, (config, edit) => {
    mergeSettings(config, settings, edit);
    mergeServers(config, mcp, edit, 'mcp');

    if (Object.hasOwn(config, 'permissions')) {
      const localRules = array(config.permissions, 'permissions');
      const missing = permissions.filter((rule) => !localRules.some((existing) => isDeepStrictEqual(existing, rule)));
      missing.forEach((rule, index) => edit(['permissions', index], rule, { isArrayInsertion: true }));
    } else {
      edit(['permissions'], permissions);
    }

    if (Object.hasOwn(config, 'plugins')) {
      const localPlugins = array(config.plugins, 'plugins');
      for (const plugin of plugins) {
        const index = localPlugins.findIndex((entry) => {
          const name = typeof entry === 'string' ? entry : entry?.package;
          return typeof name === 'string' && (name === plugin.package || name.startsWith(`${plugin.package}@`));
        });
        if (index < 0) edit(['plugins', -1], plugin, { isArrayInsertion: true });
        else if (typeof localPlugins[index] === 'object') mergeSettings(localPlugins[index], { options: plugin.options }, edit, ['plugins', index]);
        else edit(['plugins', index], { ...plugin, package: localPlugins[index] });
      }
    } else {
      edit(['plugins'], plugins);
    }
  }, { comments: true });
  stageInstructions(join(root, 'AGENTS.md'), 'shared/AGENTS.md');
}

function cursor() {
  stageJson(join(home, '.cursor', 'mcp.json'), (config, edit) => mergeServers(config, readJsonSource('cursor/mcp.json').mcpServers, edit, 'mcpServers'), { comments: true });
}

function t3() {
  const root = (process.env.T3CODE_HOME || join(home, '.t3')).replace(/^~(?=\/|$)/, home);
  let addedKey = false;
  stageJson(join(root, 'userdata', 'settings.json'), (config, edit) => {
    const { providerInstances } = mergeSettings(config, readJsonSource('t3/settings.json'), edit);
    const name = 'OPENCODE_API_KEY';
    const environment = array(providerInstances.opencode.environment ?? [], 'providerInstances.opencode.environment');
    // T3 blanks saved values and marks them valueRedacted, so a saved key is never overwritten here.
    if (environment.some((entry) => entry?.name === name && (entry.value || entry.valueRedacted || entry.secret))) return;
    const value = process.env[name];
    if (!value) {
      console.warn(`${name} is not set, so T3 Code's OpenCode provider has no key. Export it and run configure.sh t3 again.`);
      return;
    }
    edit(['providerInstances', 'opencode', 'environment'], [...environment.filter((entry) => entry?.name !== name), { name, value, sensitive: true }]);
    addedKey = true;
  }, { allowBlank: true });
  if (addedKey) pending.at(-1).mode = 0o600;
}

const clients = { claude, codex, opencode, cursor, t3 };
try {
  for (const configure of client === 'all' ? Object.values(clients) : [clients[client]]) await configure();
  for (const config of pending) writeConfig(config);
  if (!pending.length) console.log('Agent configuration is up to date.');

  if (client !== 't3') {
    const envVars = ['HF_TOKEN', 'GITHUB_MCP_PAT', 'ALPHAXIV_API_KEY'];
    const missing = envVars.filter((name) => !process.env[name]);
    if (missing.length) console.warn(`Set these MCP environment variables before starting the client: ${missing.join(', ')}`);
  }
} catch (error) {
  console.error(error.message);
  process.exitCode = 1;
}
