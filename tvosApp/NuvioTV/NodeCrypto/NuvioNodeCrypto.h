#ifndef NUVIO_NODE_CRYPTO_H
#define NUVIO_NODE_CRYPTO_H

// Nuvio's AES for Node.js (NuvioNodeCrypto.c): AES-IGE and AES-CTR with
// Apple's AES, as the linked binding "nuvio_cifrante", for teleproto's
// decryption in StreamGram, the built-in server test (streamgram-bootstrap.mjs).

#ifdef __cplusplus
extern "C" {
#endif

/// Links the binding into Node.js: call before node_start (once Node.js runs
/// a binding can no longer be linked). 1: linked now, 2: linked already,
/// 0: Node.js' N-API is not in this build.
int NuvioNodeCryptoRegister(void);

#ifdef __cplusplus
}
#endif

#endif
