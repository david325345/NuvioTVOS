// Apple TV runs no other programs: tvOS forbids fork and exec. AIOStreams
// starts some anyway (since 2.39.0 its engine program and impersonate, ffprobe …). This
// answers every such start the way Node.js answers a program that isn't
// installed (ENOENT), without asking libuv, so AIOStreams goes on without the
// program, as it does on a server that lacks it.
//
// Why not let Node.js try: on tvOS libuv's uv_spawn returns ENOSYS before it
// sets up the process handle, and Node.js then closes that handle, which
// aborts in uv_close (core.c, "Assertion failed: (0)") and takes Nuvio down
// with it. Node.js for tvOS (node-tvos-v24.20.0-0-r3, tvos_patch.py) sets the
// handle up first; this file keeps AIOStreams on the path it handles, for
// a program that isn't there.
//
// Install before AIOStreams is imported. The ffprobe bridge (ffprobe-bridge.mjs)
// goes on top of it: its program goes to Nuvio, any other one ends here.
import { createRequire, syncBuiltinESMExports } from 'node:module';
import { EventEmitter } from 'node:events';
import { PassThrough } from 'node:stream';
import util from 'node:util';

const ENOENT = -2;

/** What Node.js gives for a program that isn't installed. */
export function notInstalled(file, args = [], syscall = 'spawn') {
  const name = String(file);
  return Object.assign(new Error(`${syscall} ${name} ENOENT`), {
    errno: ENOENT,
    code: 'ENOENT',
    syscall: `${syscall} ${name}`,
    path: name,
    spawnargs: args,
  });
}

/**
 * A child process that never ran: 'error' (ENOENT) and then 'close' on the
 * next tick, with stdio streams that end at once, as Node.js does when the
 * program isn't found.
 */
export class ProgramNotRun extends EventEmitter {
  constructor(file, args = [], syscall = 'spawn') {
    super();
    this.pid = undefined;
    this.exitCode = null;
    this.signalCode = null;
    this.killed = false;
    this.connected = false;
    this.spawnfile = String(file);
    this.spawnargs = [String(file), ...args];
    this.stdin = new PassThrough();
    this.stdout = new PassThrough();
    this.stderr = new PassThrough();
    this.stdio = [this.stdin, this.stdout, this.stderr];
    this.channel = undefined;
    this.error = notInstalled(file, args, syscall);
    // Writes to stdin go nowhere, as to a pipe whose reader is gone; a write
    // after it ended is no reason to stop the app.
    this.stdin.resume();
    this.stdin.on('error', () => {});
    process.nextTick(() => {
      this.emit('error', this.error);
      this.stdin.end();
      this.stdout.end();
      this.stderr.end();
      this.emit('close', ENOENT, null);
    });
  }

  kill() { return false; }
  ref() {}
  unref() {}
  disconnect() {}
  send(_message, ...rest) {
    const callback = rest.find((value) => typeof value === 'function');
    if (callback) process.nextTick(callback, new Error('Channel closed'));
    return false;
  }
}

function splitArgs(rest) {
  let args = [];
  let options = {};
  let callback;
  for (const value of rest) {
    if (Array.isArray(value)) args = value;
    else if (typeof value === 'function') callback = value;
    else if (value && typeof value === 'object') options = value;
  }
  return { args, options, callback };
}

/**
 * From now on child_process starts no programs: spawn, execFile, exec and fork
 * give a process that never ran, the *Sync ones fail as for a missing program.
 * `log` hears each program once.
 */
export function installNoProcesses(log = () => {}) {
  const childProcess = createRequire(import.meta.url)('node:child_process');
  if (childProcess.spawn.nuvioNoProcesses) return false;
  const told = new Set();
  const tell = (file) => {
    const name = String(file);
    if (told.has(name)) return;
    told.add(name);
    log(`"${name}" not started: Apple TV runs no other programs (AIOStreams goes on without it)`);
  };

  const spawn = function spawn(file, ...rest) {
    const { args } = splitArgs(rest);
    tell(file);
    return new ProgramNotRun(file, args);
  };
  const fork = function fork(modulePath, ...rest) {
    const { args } = splitArgs(rest);
    tell(process.execPath);
    return new ProgramNotRun(process.execPath, [String(modulePath), ...args]);
  };
  const execFile = function execFile(file, ...rest) {
    const { args, callback } = splitArgs(rest);
    tell(file);
    const child = new ProgramNotRun(file, args);
    // execFile's callback has the error; 'error' on the child only with a listener.
    const emit = child.emit.bind(child);
    child.emit = (event, ...values) => (event === 'error' && child.listenerCount('error') === 0 ? false : emit(event, ...values));
    if (callback) process.nextTick(() => callback(Object.assign(child.error, { stdout: '', stderr: '' }), '', ''));
    return child;
  };
  const exec = function exec(command, ...rest) {
    const { callback } = splitArgs(rest);
    return execFile('/bin/sh', ['-c', String(command)], callback || (() => {}));
  };
  const rejecting = (file, args) => {
    tell(file);
    return Promise.reject(Object.assign(notInstalled(file, args), { stdout: '', stderr: '' }));
  };
  execFile[util.promisify.custom] = (file, args) => rejecting(file, Array.isArray(args) ? args : []);
  exec[util.promisify.custom] = (command) => rejecting('/bin/sh', ['-c', String(command)]);

  const spawnSync = function spawnSync(file, ...rest) {
    const { args } = splitArgs(rest);
    tell(file);
    const error = notInstalled(file, args, 'spawnSync');
    return { pid: 0, output: [null, null, null], stdout: null, stderr: null, status: null, signal: null, error };
  };
  const execFileSync = function execFileSync(file, ...rest) {
    const { args } = splitArgs(rest);
    tell(file);
    throw notInstalled(file, args, 'spawnSync');
  };
  const execSync = function execSync(command) {
    tell('/bin/sh');
    throw notInstalled('/bin/sh', ['-c', String(command)], 'spawnSync');
  };

  for (const replacement of [spawn, fork, execFile, exec, spawnSync, execFileSync, execSync]) {
    replacement.nuvioNoProcesses = true;
  }
  Object.assign(childProcess, { spawn, fork, execFile, exec, spawnSync, execFileSync, execSync });
  syncBuiltinESMExports();
  return true;
}
