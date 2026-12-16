// Nuvio's entry point for StreamGram in the embedded Node.js: the built-in
// server test, "StreamGram (test)" in place of AIOStreams (AIOStreamsHost).
//
//   node streamgram-bootstrap.mjs
//
// with (from Nuvio):
//   NUVIO_SG_HOME         where the StreamGram versions live (versions.json)
//   NUVIO_SG_SOURCE       the package: streamgram.tar.gz, StreamGram
//                         (github.com/ohadhaviv92/streamgram) built unchanged
//                         by the fork's workflow build-streamgram.yml
//   NUVIO_SG_DATA         StreamGram's working folder: its data/ (config.json
//                         with the Telegram sessions) is made there
//   NUVIO_SG_REINSTALL=1  download the package again (Update)
//   NUVIO_STATE_FILE      the state Nuvio reads (installing, running, the addon…)
//   NUVIO_WAKE_FILE       written by Nuvio whenever it comes back from the Home screen
//   PORT, PUBLIC_URL      StreamGram's own
//   CIFRANTE_NATIVE=0     "Fast decryption" off: teleproto decrypts in its own
//                         JavaScript (cifrante's switch, also read here)
//
// StreamGram is installed like an AIOStreams package (image-install.mjs),
// started as it is (dist/main.js) in NUVIO_SG_DATA, and watched:
// - its port listens again after the Home screen (tvOS takes a suspended
//   app's ports away), as nuvio-main.mjs does for AIOStreams;
// - process.exit() does not close Nuvio (Node.js runs inside it);
// - its addon: the first account's address, from data/config.json, goes to
//   the state file, and Nuvio adds the addon;
// - teleproto decrypts Telegram's data with Nuvio's AES (the binding
//   nuvio_cifrante, NuvioNodeCrypto.c; "Nuvio's AES for teleproto" below):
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
const source = process.env.NUVIO_SG_SOURCE || '';
const dataFolder = process.env.NUVIO_SG_DATA;
const stateFile = process.env.NUVIO_STATE_FILE;
const wakeFile = process.env.NUVIO_WAKE_FILE || '';
const port = Number(process.env.PORT) || 8770;
const reinstall = process.env.NUVIO_SG_REINSTALL === '1';
const seconds = (since) => Number(((Date.now() - since) / 1000).toFixed(2));
const mb = (bytes) => (bytes / 1048576).toFixed(1);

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
process.exit = (code) => {
  log(`StreamGram asked to exit (${code ?? 0}); Nuvio keeps running`);
  try { writeState({ status: 'stopped', exitCode: code ?? 0, error: `StreamGram stopped (${code ?? 0})` }); } catch {}
};
process.on('uncaughtException', (error) => log(`uncaught: ${error && error.stack ? error.stack : error}`));
process.on('unhandledRejection', (error) => log(`unhandled rejection: ${error && error.stack ? error.stack : error}`));

// MARK: install

async function installed() {
  const installer = await import(pathToFileURL(path.join(here, 'image-install.mjs')).href);
  const versions = installer.readVersions(home);
  const label = (name) => (versions.labels[name] && versions.labels[name].tag) || name;
  // image-install.mjs speaks of AIOStreams; here it installs StreamGram.
  const say = (text) => log(String(text).replace(/AIOStreams/g, 'StreamGram'));
  if (reinstall || !installer.isInstalled(home, versions.current)) {
    try {
      writeState({ status: 'installing', installing: 'Looking for StreamGram…' });
      const { tag } = await installer.latestVersion(source);
      say(`installing StreamGram ${tag || ''} from ${source}…`);
      const result = await installer.install({
        source,
        tag,
        home,
        shimsDir: path.join(here, 'shims'),
        log: say,
        onProgress: ({ phase, done, total }) => writeState({
          status: 'installing',
          installing: phase === 'download'
            ? `Downloading StreamGram ${tag || ''} — ${mb(done)}${total ? ` / ${mb(total)}` : ''} MB`
            : `Preparing StreamGram ${tag || ''}…`,
        }),
      });
      if (installer.isInstalled(home, versions.current) && versions.current !== result.name) versions.previous = versions.current;
      versions.current = result.name;
      versions.labels[result.name] = { tag: result.tag, source, installedAt: new Date().toISOString() };
    } catch (error) {
      if (!installer.isInstalled(home, versions.current)) throw error;
      log(`could not install StreamGram (${message(error)}): staying on ${label(versions.current)}`);
    }
  }
  installer.cleanUp(home, versions);
  installer.saveVersions(home, versions);
  const app = path.join(home, versions.current);
  let info = {};
  try { info = JSON.parse(fs.readFileSync(path.join(app, 'nuvio-package.json'), 'utf8')); } catch {}
  return { app, version: info.streamgram || label(versions.current), commit: info.commit || '' };
}

// MARK: Nuvio's AES for teleproto

// StreamGram talks to Telegram with teleproto. Every byte from Telegram is
// decrypted with AES-IGE, which Node.js' own crypto does not have, and
// without JIT and WebAssembly (as on Apple TV) JavaScript does it slowly.
// Nuvio's AES (the binding nuvio_cifrante, NuvioNodeCrypto.c) takes over:
// - teleproto from 1.237 decrypts through cifrante, which takes a native
//   addon of its own (@cifrante/<platform>-<arch>): the addon on Nuvio's AES
//   goes in that slot (streamgram-shims/cifrante-addon);
// - older teleproto (StreamGram pins 1.229.1) has AES-IGE decryption of its
//   own in JavaScript (crypto/IGE.js; encryption and AES-CTR are Node.js'
//   own already): IGE.prototype.decryptIge is replaced, once it gives the
//   same as teleproto's on random data.
// Nuvio's AES is first checked against Node.js' own; anything wrong, and
// teleproto stays as it is.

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

/** teleproto's own AES-IGE decryption replaced by Nuvio's: 'ok' or why not. */
function replaceTeleprotoDecryption(IGE, binding) {
  if (typeof IGE?.prototype?.decryptIge !== 'function') return "teleproto's AES-IGE is not where it was";
  const own = IGE.prototype.decryptIge;
  const nuvio = function decryptIge(cipherText, output) {
    // Anything unusual (and its error) stays teleproto's own.
    if (!this.key || !this.iv || this.key.length !== 32 || this.iv.length !== 32 || !cipherText || cipherText.length % 16 !== 0) {
      return own.call(this, cipherText, output);
    }
    const target = output || Buffer.allocUnsafe(cipherText.length);
    binding.igeDecrypt(this.key, this.iv, cipherText, target);
    return target;
  };
  try {
    const key = crypto.randomBytes(32);
    const iv = crypto.randomBytes(32);
    const data = crypto.randomBytes(4096);
    const theirs = own.call(new IGE(key, iv), Buffer.from(data));
    const ours = nuvio.call(new IGE(key, iv), Buffer.from(data));
    if (!Buffer.from(theirs).equals(Buffer.from(ours))) return "Nuvio's AES differs from teleproto's own";
  } catch (error) {
    return `check failed (${message(error)})`;
  }
  IGE.prototype.decryptIge = nuvio;
  return 'ok';
}

/** Sets up how teleproto decrypts; returns what it uses, for the log, and its IGE class. */
function setUpDecryption(app) {
  const load = createRequire(path.join(app, 'package.json'));
  const teleproto = path.join(app, 'node_modules', 'teleproto');
  let IGE = null;
  try { IGE = load(path.join(teleproto, 'crypto', 'IGE.js')).IGE; } catch {}
  let throughCifrante = false;
  try {
    createRequire(path.join(teleproto, 'package.json')).resolve('cifrante');
    throughCifrante = true;
  } catch {}
  const own = throughCifrante ? "cifrante's JavaScript" : "teleproto's own JavaScript";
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
  if (throughCifrante) return { IGE, how: `Nuvio's AES, through cifrante's addon slot ${fillAddonSlot(app)}` };
  const replaced = replaceTeleprotoDecryption(IGE, binding);
  return { IGE, how: replaced === 'ok' ? "Nuvio's AES, in place of teleproto's AES-IGE decryption" : `${own} (${replaced})` };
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
      originalListen.call(server, port, '0.0.0.0', () => {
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

/** The first account's addon (data/config.json), in the state file whenever it changes. */
function watchAccounts() {
  const file = path.join(dataFolder, 'data', 'config.json');
  let last;
  const read = () => {
    let users = [];
    try {
      const config = JSON.parse(fs.readFileSync(file, 'utf8'));
      users = Object.values((config && config.users) || {})
        .filter((user) => user && typeof user.token === 'string' && user.token && user.sessionString)
        .sort((a, b) => (a.createdAt || 0) - (b.createdAt || 0));
    } catch {}
    const manifest = users.length ? `http://127.0.0.1:${port}/${encodeURIComponent(users[0].token)}/manifest.json` : '';
    const key = `${manifest}\n${users.length}`;
    if (key === last) return;
    last = key;
    writeState({ manifest, accounts: users.length });
    log(users.length ? `addon: the first of ${users.length} Telegram account${users.length === 1 ? '' : 's'}` : 'no Telegram account connected yet');
  };
  read();
  setInterval(read, 2000).unref();
}

// MARK: start

const originalListen = net.Server.prototype.listen;

try {
  if (!home || !dataFolder) throw new Error('NUVIO_SG_HOME or NUVIO_SG_DATA is not set');
  writeState({ status: 'starting', manifest: '', decryption: '' });
  log(`Node ${process.version} · ${process.platform}/${process.arch}`);
  const { app, version, commit } = await installed();
  writeState({ version });
  log(`StreamGram ${version}${commit ? ` (${commit.slice(0, 12)})` : ''} · data in ${dataFolder}`);

  const decryption = setUpDecryption(app);
  log(`decryption: ${decryption.how}`);

  fs.mkdirSync(dataFolder, { recursive: true });
  process.chdir(dataFolder);

  // StreamGram listens on every interface (its setup page from a computer);
  // its server is kept to listen again after the Home screen.
  let started = false;
  net.Server.prototype.listen = function (...args) {
    const asked = args[0] && typeof args[0] === 'object' ? args[0].port : args[0];
    if (!started && Number(asked) === port) {
      started = true;
      const server = this;
      server.on('error', (error) => log(`StreamGram's port ${port}: ${message(error)}`));
      server.once('listening', () => {
        const ready = seconds(t0);
        log(`StreamGram answers on port ${port}, ${ready} s after Node.js started`);
        writeState({ status: 'running', startupSeconds: ready });
        watchForWakeUps(server);
        watchAccounts();
        setInterval(() => writeState({ rssMB: Math.round(process.memoryUsage().rss / 1048576) }), 10000).unref();
        setTimeout(() => measureDecryption(decryption.IGE, decryption.how).catch((error) => log(`decryption not measured: ${message(error)}`)), 3000);
      });
    }
    return originalListen.apply(this, args);
  };

  await import(pathToFileURL(path.join(app, 'dist', 'main.js')).href);
} catch (error) {
  log(`StreamGram could not be started: ${error && error.stack ? error.stack : error}`);
  try { writeState({ status: 'failed', error: message(error).slice(0, 300) }); } catch {}
}
