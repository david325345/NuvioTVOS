// Nuvio's entry point for StreamGram in the embedded Node.js: the built-in
// server test, "StreamGram (test)" in place of AIOStreams (AIOStreamsHost).
//
//   node streamgram-bootstrap.mjs
//
// with (from Nuvio):
//   NUVIO_SG_HOME         where the StreamGram versions live (versions.json)
//   NUVIO_SG_SOURCE       where StreamGram comes from: github:<owner>/<repo>,
//                         the portable package of its newest release (the
//                         default, github:ohadhaviv92/streamgram), or a
//                         package itself (https://…/….tar.gz or a file) for tests
//   NUVIO_SG_DATA         Nuvio's StreamGram folder: StreamGram's data/
//                         (config.json with the Telegram sessions) and the
//                         addon it exports are kept there
//   NUVIO_SG_REINSTALL=1  look for a newer release (Update)
//   NUVIO_STATE_FILE      the state Nuvio reads (installing, running, the addon…)
//   NUVIO_WAKE_FILE       written by Nuvio whenever it comes back from the Home screen
//   PORT, PUBLIC_URL      StreamGram's own
//   CIFRANTE_NATIVE=0     "Fast decryption" off: teleproto decrypts with
//                         cifrante's own JavaScript (cifrante's switch, also read here)
//
// StreamGram (github.com/ohadhaviv92/streamgram, GPL-3.0) runs as released.
// Its portable package (dist and node_modules, without symlinks or native
// binaries) is installed like an AIOStreams package (image-install.mjs), its
// SHA-256 checked against the release, and started as an embedded host
// (STREAMGRAM_EMBEDDED=1: dist/main.js gives the started app as `startup`,
// and a failed start rejects it instead of calling process.exit()). Then:
// - its port listens again after the Home screen (tvOS takes a suspended
//   app's ports away), as nuvio-main.mjs does for AIOStreams;
// - its addon: StreamGram writes its address to STREAMGRAM_ADDON_EXPORT_FILE,
//   it goes to the state file, and Nuvio adds the addon;
// - teleproto decrypts Telegram's data with Nuvio's AES (the binding
//   nuvio_cifrante, NuvioNodeCrypto.c) in cifrante's native addon slot:
//   checked against Node.js' AES first, and how fast it decrypts is
//   measured once StreamGram runs.
import fs from 'node:fs';
import path from 'node:path';
import net from 'node:net';
import crypto from 'node:crypto';
import { createRequire } from 'node:module';
import { fileURLToPath, pathToFileURL } from 'node:url';

const t0 = Number(process.env.NUVIO_T0_MS) || Date.now();
const here = path.dirname(fileURLToPath(import.meta.url));
const home = process.env.NUVIO_SG_HOME;
const source = (process.env.NUVIO_SG_SOURCE || '').trim() || 'github:ohadhaviv92/streamgram';
const dataFolder = process.env.NUVIO_SG_DATA;
const stateFile = process.env.NUVIO_STATE_FILE;
const wakeFile = process.env.NUVIO_WAKE_FILE || '';
const port = Number(process.env.PORT) || 8770;
// Every interface: StreamGram's setup page is opened from a phone or a computer.
const host = '0.0.0.0';
const reinstall = process.env.NUVIO_SG_REINSTALL === '1';
const seconds = (since) => Number(((Date.now() - since) / 1000).toFixed(2));
const mb = (bytes) => (bytes / 1048576).toFixed(1);

/** The release's own description of the package (streamgram-release.json). */
const RELEASE_FILE = 'streamgram-release.json';
/** The portable package among a release's assets. */
const PACKAGE_ASSET = /^streamgram-v?[\w.-]+-portable\.tar\.gz$/;

function log(message) {
  console.log(`[nuvio] ${message}`);
}

function writeState(update) {
  if (!stateFile) return;
  let state = {};
  try {
    state = JSON.parse(fs.readFileSync(stateFile, 'utf8'));
  } catch {}
  Object.assign(state, update, { updatedAt: new Date().toISOString() });
  fs.mkdirSync(path.dirname(stateFile), { recursive: true });
  fs.writeFileSync(`${stateFile}.tmp`, JSON.stringify(state, null, 2));
  fs.renameSync(`${stateFile}.tmp`, stateFile);
}

const message = (error) => (error && error.message) || String(error);

// Inside Nuvio, Node.js runs in the app's own process: exit() would close Nuvio.
// StreamGram started as an embedded host does not call it; anything else still might.
process.exit = (code) => {
  log(`StreamGram asked to exit (${code ?? 0}); Nuvio keeps running`);
  try { writeState({ status: 'stopped', exitCode: code ?? 0, error: `StreamGram stopped (${code ?? 0})` }); } catch {}
};
process.on('uncaughtException', (error) => log(`uncaught: ${error && error.stack ? error.stack : error}`));
process.on('unhandledRejection', (error) => log(`unhandled rejection: ${error && error.stack ? error.stack : error}`));

// MARK: install

/**
 * What to install: { url, tag, sha256 }. A GitHub repository gives its newest
 * release's portable package and the SHA-256 GitHub keeps for it; a package
 * gives itself (and the version next to it, if it says).
 */
async function newestRelease(installer, text) {
  const github = /^github:([\w.-]+\/[\w.-]+)$/i.exec(text);
  if (!github) return { url: text, tag: (await installer.latestVersion(text)).tag, sha256: null };
  const repository = github[1];
  const response = await fetch(`https://api.github.com/repos/${repository}/releases/latest`, {
    headers: { accept: 'application/vnd.github+json', 'user-agent': 'Nuvio-StreamGram' },
  });
  if (!response.ok) throw new Error(`${repository}: its newest release: HTTP ${response.status}`);
  const release = await response.json();
  const asset = (release.assets || []).find((entry) => PACKAGE_ASSET.test(entry.name || ''));
  if (!asset) throw new Error(`${repository} ${release.tag_name || ''}: no portable package (streamgram-<version>-portable.tar.gz) in the release`);
  const digest = /^sha256:([0-9a-f]{64})$/i.exec(asset.digest || '');
  return { url: asset.browser_download_url, tag: release.tag_name || null, sha256: digest ? digest[1].toLowerCase() : null };
}

async function installed() {
  const installer = await import(pathToFileURL(path.join(here, 'image-install.mjs')).href);
  const versions = installer.readVersions(home);
  const label = (name) => (versions.labels[name] && versions.labels[name].tag) || name;
  // image-install.mjs speaks of AIOStreams; here it installs StreamGram.
  const say = (text) => log(String(text).replace(/AIOStreams/g, 'StreamGram'));
  const have = installer.isInstalled(home, versions.current);
  // A package from before StreamGram's own releases (the fork's build) can't
  // be started inside Nuvio: it is replaced without asking.
  const released = have && fs.existsSync(path.join(home, versions.current, RELEASE_FILE));
  if (reinstall || !released) {
    try {
      writeState({ status: 'installing', installing: 'Looking for StreamGram…' });
      const release = await newestRelease(installer, source);
      if (released && release.tag && release.tag === label(versions.current)) {
        say(`StreamGram ${release.tag} is the newest release and is installed`);
      } else {
        say(`installing StreamGram ${release.tag || ''} from ${release.url}${release.sha256 ? '' : ' (the release gives no SHA-256)'}…`);
        const result = await installer.install({
          source: release.url,
          tag: release.tag,
          home,
          sha256: release.sha256 || undefined,
          shimsDir: path.join(here, 'shims'),
          log: say,
          onProgress: ({ phase, done, total }) => writeState({
            status: 'installing',
            installing: phase === 'download'
              ? `Downloading StreamGram ${release.tag || ''} — ${mb(done)}${total ? ` / ${mb(total)}` : ''} MB`
              : `Preparing StreamGram ${release.tag || ''}…`,
          }),
        });
        // The fork's old build can't start any more: not kept as the previous version.
        if (released && versions.current !== result.name) versions.previous = versions.current;
        versions.current = result.name;
        versions.labels[result.name] = { tag: result.tag, source: release.url, installedAt: new Date().toISOString() };
      }
    } catch (error) {
      if (!installer.isInstalled(home, versions.current)) throw error;
      log(`could not install StreamGram (${message(error)}): staying on ${label(versions.current)}`);
    }
  }
  installer.cleanUp(home, versions);
  installer.saveVersions(home, versions);
  const app = path.join(home, versions.current);
  let release = null;
  try { release = JSON.parse(fs.readFileSync(path.join(app, RELEASE_FILE), 'utf8')); } catch {}
  return {
    app,
    release,
    version: release && release.version ? `v${release.version}` : label(versions.current),
    commit: (release && release.commit) || '',
  };
}

// MARK: Nuvio's AES for teleproto

// StreamGram talks to Telegram with teleproto. Every byte from Telegram is
// decrypted with AES-IGE, which Node.js' own crypto does not have, and
// without JIT and WebAssembly (as on Apple TV) JavaScript does it slowly.
// teleproto decrypts through cifrante, which takes a native addon of its own
// (@cifrante/<platform>-<arch>; StreamGram's package carries none): the addon
// on Nuvio's AES (the binding nuvio_cifrante, NuvioNodeCrypto.c,
// streamgram-shims/cifrante-addon) goes in that slot, once Nuvio's AES gives
// the same as Node.js' own. Anything wrong, and cifrante stays as it is.

function nuvioBinding() {
  try {
    return process._linkedBinding('nuvio_cifrante');
  } catch {
    return null;
  }
}

/** cifrante's native addon slot (@cifrante/<platform>-<arch>) gets the addon on Nuvio's AES. */
function fillAddonSlot(app) {
  const base = `${process.platform}-${process.arch}`;
  const names = process.platform === 'linux' ? [`${base}-gnu`, `${base}-musl`] : [base];
  for (const name of names) {
    const slot = path.join(app, 'node_modules', '@cifrante', name);
    fs.rmSync(slot, { recursive: true, force: true });
    fs.mkdirSync(path.dirname(slot), { recursive: true });
    fs.cpSync(path.join(here, 'streamgram-shims', 'cifrante-addon'), slot, { recursive: true });
  }
  return `@cifrante/${names[0]}`;
}

/** AES-IGE as Telegram does it, block by block with Node.js' own AES (the reference). */
function referenceIge(key, iv, data, decrypt) {
  const ecb = (decrypt ? crypto.createDecipheriv : crypto.createCipheriv)('aes-256-ecb', key, null);
  ecb.setAutoPadding(false);
  const output = Buffer.alloc(data.length);
  let previousCipher = Buffer.from(iv.subarray(0, 16));
  let previousPlain = Buffer.from(iv.subarray(16, 32));
  for (let offset = 0; offset < data.length; offset += 16) {
    const input = Buffer.from(data.subarray(offset, offset + 16));
    const before = decrypt ? previousPlain : previousCipher;
    const after = decrypt ? previousCipher : previousPlain;
    const mixed = Buffer.alloc(16);
    for (let i = 0; i < 16; i++) mixed[i] = input[i] ^ before[i];
    const block = ecb.update(mixed);
    for (let i = 0; i < 16; i++) block[i] ^= after[i];
    block.copy(output, offset);
    if (decrypt) { previousCipher = input; previousPlain = block; } else { previousCipher = block; previousPlain = input; }
  }
  return output;
}

/** Nuvio's AES against Node.js' own: 'ok' or what is wrong. */
function checkNuvioAES(binding) {
  try {
    const key = crypto.randomBytes(32);
    const iv = crypto.randomBytes(32);
    const data = new Uint8Array(crypto.randomBytes(4096));
    for (const decrypt of [true, false]) {
      const output = new Uint8Array(data.length);
      (decrypt ? binding.igeDecrypt : binding.igeEncrypt)(key, iv, data, output);
      if (!Buffer.from(output).equals(referenceIge(key, iv, data, decrypt))) return `gives wrong AES-IGE ${decrypt ? 'decryption' : 'encryption'}`;
    }
    const counter = crypto.randomBytes(16);
    const keys = new Uint8Array(241);
    const state = new Uint8Array(33);
    binding.ctrExpand(key, keys);
    state.set(counter);
    state[32] = 16;
    const stream = new Uint8Array(3001);
    for (const [from, to] of [[0, 7], [7, 1000], [1000, 1001], [1001, 3001]]) {
      binding.ctr(keys, state, data.subarray(from, to), stream.subarray(from, to));
    }
    const expected = crypto.createCipheriv('aes-256-ctr', key, counter).update(data.subarray(0, 3001));
    if (!Buffer.from(stream).equals(expected)) return 'gives wrong AES-CTR';
    return 'ok';
  } catch (error) {
    return `failed (${message(error)})`;
  }
}

/** Sets up how teleproto decrypts; returns what it uses, for the log, and teleproto's IGE class. */
function setUpDecryption(app) {
  const teleproto = path.join(app, 'node_modules', 'teleproto');
  let IGE = null;
  try { IGE = createRequire(path.join(app, 'package.json'))(path.join(teleproto, 'crypto', 'IGE.js')).IGE; } catch {}
  try {
    createRequire(path.join(teleproto, 'package.json')).resolve('cifrante');
  } catch {
    return { IGE, how: "teleproto's own JavaScript (it does not decrypt through cifrante: Nuvio's AES has no place)" };
  }
  const own = "cifrante's JavaScript";
  if (process.env.CIFRANTE_NATIVE === '0') return { IGE, how: `${own} (fast decryption off)` };
  const binding = nuvioBinding();
  if (!binding) {
    process.env.CIFRANTE_NATIVE = '0';
    return { IGE, how: `${own} (Nuvio's AES is not linked)` };
  }
  const check = checkNuvioAES(binding);
  if (check !== 'ok') {
    process.env.CIFRANTE_NATIVE = '0';
    return { IGE, how: `${own} (Nuvio's AES ${check})` };
  }
  return { IGE, how: `Nuvio's AES, in cifrante's addon slot ${fillAddonSlot(app)}` };
}

/** How fast teleproto decrypts Telegram's data here (AES-IGE), as StreamGram will. */
async function measureDecryption(IGE, how) {
  if (typeof IGE !== 'function') {
    log("decryption not measured: teleproto's AES-IGE is not where it was");
    return;
  }
  const chunk = crypto.randomBytes(256 * 1024);
  const begin = performance.now();
  let bytes = 0;
  while (performance.now() - begin < 1500 && bytes < 128 << 20) {
    const ige = new IGE(crypto.randomBytes(32), crypto.randomBytes(32));
    ige.decryptIge(chunk);
    ige.dispose?.();
    bytes += chunk.length;
    await new Promise((resolve) => setImmediate(resolve));
  }
  const speed = bytes / 1048576 / ((performance.now() - begin) / 1000);
  const text = `${speed.toFixed(speed < 10 ? 1 : 0)} MB/s, ${how}`;
  log(`decryption (AES-IGE, as Telegram's data): ${text}`);
  writeState({ decryption: text });
}

// MARK: the port, after the Home screen

const originalListen = net.Server.prototype.listen;

function listenAgain(server, attempt = 0) {
  try { server.closeIdleConnections?.(); } catch {}
  try { server.close(); } catch {}
  setImmediate(() => {
    const retry = (error) => {
      if (attempt < 10) setTimeout(() => listenAgain(server, attempt + 1), 500);
      else log(`StreamGram could not listen on port ${port} again: ${message(error)}`);
    };
    server.once('error', retry);
    try {
      originalListen.call(server, port, host, () => {
        server.removeListener('error', retry);
        if (attempt > 0) log(`StreamGram listens on port ${port} again`);
      });
    } catch (error) {
      server.removeListener('error', retry);
      retry(error);
    }
  });
}

/** Whether the port refuses connections (nobody listens). */
function refuses() {
  return new Promise((resolve) => {
    const socket = net.connect({ port, host: '127.0.0.1' });
    let done = false;
    const finish = (refused) => {
      if (done) return;
      done = true;
      socket.destroy();
      resolve(refused);
    };
    socket.once('connect', () => finish(false));
    socket.once('error', (error) => finish(error && (error.code === 'ECONNREFUSED' || error.code === 'ECONNRESET')));
    socket.setTimeout(1500, () => finish(false));
  });
}

let wakeUps = 0;

function watchForWakeUps(server) {
  let busy = false;
  let quietUntil = 0;
  let lastTick = Date.now();
  const check = (why) => {
    if (busy || Date.now() < quietUntil) return;
    busy = true;
    refuses()
      .then((refused) => {
        if (!refused) return;
        wakeUps++;
        quietUntil = Date.now() + 3000;
        log(`${why}: the port was gone, listening again`);
        listenAgain(server);
        try { writeState({ wakeUps, lastWakeUp: new Date().toISOString() }); } catch {}
      })
      .catch(() => {})
      .finally(() => { busy = false; });
  };
  const watchWakeFile = () => {
    const watcher = fs.watch(wakeFile, { persistent: false }, (event) => {
      check('Nuvio is back from the Home screen');
      if (event === 'rename') {
        watcher.close();
        setTimeout(() => { try { watchWakeFile(); } catch {} }, 200);
      }
    });
    watcher.on('error', () => {});
  };
  if (wakeFile) {
    try {
      if (!fs.existsSync(wakeFile)) fs.writeFileSync(wakeFile, '');
      watchWakeFile();
    } catch (error) {
      log(`Nuvio can't wake Node.js up (${message(error)})`);
    }
  }
  // Node.js' timers don't run while it is suspended: a late tick means it slept.
  setInterval(() => {
    const now = Date.now();
    const asleep = now - lastTick;
    lastTick = now;
    if (asleep > 2500) check(`back after ${Math.round(asleep / 1000)} s asleep`);
  }, 1000).unref();
}

// MARK: the addon

/** The Telegram accounts StreamGram can stream with (data/config.json), oldest first. */
function connectedAccounts() {
  try {
    const config = JSON.parse(fs.readFileSync(path.join(dataFolder, 'data', 'config.json'), 'utf8'));
    // createdAt: an ISO date (or a number in older configs).
    const created = (user) => Date.parse(user.createdAt) || Number(user.createdAt) || 0;
    return Object.values((config && config.users) || {})
      .filter((user) => user && typeof user.token === 'string' && user.token && user.sessionString)
      .sort((a, b) => created(a) - created(b));
  } catch {
    return [];
  }
}

/** The addon's address on this Apple TV, whatever address StreamGram gave it. */
function localManifest(address) {
  try {
    const url = new URL(address);
    return `http://127.0.0.1:${port}${url.pathname}`;
  } catch {
    return '';
  }
}

/**
 * The addon StreamGram exports, in the state file whenever it changes. With
 * more than one Telegram account StreamGram waits for one to be chosen
 * (selection-required): Nuvio takes the first one connected, as before.
 */
function watchAddon(exportFile) {
  let last;
  const read = () => {
    let exported = {};
    try { exported = JSON.parse(fs.readFileSync(exportFile, 'utf8')) || {}; } catch {}
    const accounts = connectedAccounts();
    const status = typeof exported.status === 'string' ? exported.status : 'none';
    let manifest = '';
    if (status === 'ready' && exported.manifestUrl) manifest = localManifest(exported.manifestUrl);
    else if (status === 'selection-required' && accounts.length) manifest = `http://127.0.0.1:${port}/${encodeURIComponent(accounts[0].token)}/manifest.json`;
    const key = `${status}\n${manifest}\n${accounts.length}`;
    if (key === last) return;
    last = key;
    writeState({ manifest, accounts: accounts.length, addonStatus: status });
    if (manifest) log(accounts.length > 1 ? `addon: the first of ${accounts.length} Telegram accounts (${status})` : 'addon: the Telegram account');
    else log(status === 'no-account' ? 'no Telegram account connected yet' : `no addon yet (${status})`);
  };
  read();
  setInterval(read, 2000).unref();
}

// MARK: start

try {
  if (!home || !dataFolder) throw new Error('NUVIO_SG_HOME or NUVIO_SG_DATA is not set');
  writeState({ status: 'starting', manifest: '', addonStatus: '', decryption: '' });
  log(`Node ${process.version} · ${process.platform}/${process.arch}`);
  const { app, release, version, commit } = await installed();
  writeState({ version });
  log(`StreamGram ${version}${commit ? ` (${commit.slice(0, 12)})` : ''} · data in ${dataFolder}`);
  // Only StreamGram's own packages (v1.0.1 on) start as an embedded host.
  if (!release) throw new Error(`StreamGram ${version} is not one of StreamGram's releases: use Update`);

  const decryption = setUpDecryption(app);
  log(`decryption: ${decryption.how}`);

  fs.mkdirSync(dataFolder, { recursive: true });
  process.chdir(dataFolder);
  const exportFile = path.join(dataFolder, 'nuvio-addon.json');
  Object.assign(process.env, {
    STREAMGRAM_EMBEDDED: '1',
    DATA_DIR: path.join(dataFolder, 'data'),
    STREAMGRAM_ADDON_EXPORT_FILE: exportFile,
    HOST: host,
    PORT: String(port),
  });

  const main = await import(pathToFileURL(path.join(app, 'dist', 'main.js')).href);
  const startup = main.startup ?? (main.default && main.default.startup);
  if (!startup || typeof startup.then !== 'function') throw new Error(`StreamGram ${version} gives no embedded start (dist/main.js startup)`);
  const nest = await startup;
  const server = nest.getHttpServer();
  server.on('error', (error) => log(`StreamGram's port ${port}: ${message(error)}`));
  const ready = seconds(t0);
  log(`StreamGram answers on port ${port}, ${ready} s after Node.js started`);
  writeState({ status: 'running', startupSeconds: ready });
  watchForWakeUps(server);
  watchAddon(exportFile);
  setInterval(() => writeState({ rssMB: Math.round(process.memoryUsage().rss / 1048576) }), 10000).unref();
  setTimeout(() => measureDecryption(decryption.IGE, decryption.how).catch((error) => log(`decryption not measured: ${message(error)}`)), 3000);
} catch (error) {
  log(`StreamGram could not be started: ${error && error.stack ? error.stack : error}`);
  try { writeState({ status: 'failed', error: message(error).slice(0, 300) }); } catch {}
}
