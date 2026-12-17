'use strict';
// StreamGram on Apple TV: cifrante (teleproto's cryptography) takes a native
// addon of its own, @cifrante/<platform>-<arch>, for AES-IGE and AES-CTR.
// Apple TV apps can't load addons, so streamgram-bootstrap.mjs puts this one
// there: it hands cifrante's calls to Nuvio's AES, linked into Node.js as the
// binding "nuvio_cifrante" (NuvioNodeCrypto.c). Without the binding,
// supported() is false and cifrante keeps its own JavaScript.
let binding = null;
try {
  binding = process._linkedBinding('nuvio_cifrante');
} catch {
  binding = null;
}

const linked = () => Boolean(binding && typeof binding.igeDecrypt === 'function');

module.exports = {
  supported: linked,
  encrypt: (key, iv, data, output) => binding.igeEncrypt(key, iv, data, output),
  decrypt: (key, iv, data, output) => binding.igeDecrypt(key, iv, data, output),
  // Quick enough to do at once: a promise only because cifrante awaits one.
  encryptAsync: async (key, iv, data, output) => binding.igeEncrypt(key, iv, data, output),
  decryptAsync: async (key, iv, data, output) => binding.igeDecrypt(key, iv, data, output),
  expand: (key, keys) => binding.ctrExpand(key, keys),
  ctr: (keys, state, data, output) => binding.ctr(keys, state, data, output),
};
