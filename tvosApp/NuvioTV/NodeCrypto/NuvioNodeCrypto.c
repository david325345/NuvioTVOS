// Nuvio's AES for Node.js: AES-IGE and AES-CTR with Apple's AES (CommonCrypto),
// for StreamGram in the built-in server test (AIOStreamsHost, streamgram-bootstrap.mjs).
//
// StreamGram talks to Telegram with teleproto. Every byte from Telegram is
// decrypted with AES-IGE, which Node.js' own crypto does not have; without JIT
// and WebAssembly (as on Apple TV) JavaScript does it slowly, too slowly for
// video. Apple TV apps can't load Node.js addons, so this is linked into
// Node.js as a binding instead ("nuvio_cifrante", registered before
// node_start: NuvioNodeCryptoRegister), and streamgram-bootstrap.mjs hands
// teleproto's decryption to it:
// - teleproto from 1.237 decrypts through cifrante, which takes a native addon
//   of its own (@cifrante/<platform>-<arch>): streamgram-shims/cifrante-addon
//   goes in that slot and calls this binding;
// - older teleproto (StreamGram pins 1.229.1) decrypts in JavaScript of its
//   own (crypto/IGE.js): its IGE.prototype.decryptIge calls igeDecrypt.
// StreamGram, teleproto and cifrante stay as they are, and the binding is
// checked against Node.js' AES before it is used.
//
// The calls, as cifrante makes them (all arguments Uint8Arrays or Buffers):
//   igeEncrypt / igeDecrypt(key, iv, data, output) — iv: 32 bytes, the previous
//     ciphertext block then the previous plaintext block; data a whole number
//     of blocks; output may be data itself. iv is left as it is.
//   ctrExpand(key, keys) — keys: cifrante's 241 bytes for the key schedule,
//     only ever read by ctr: here the key's length, then the key.
//   ctr(keys, state, data, output) — state: 33 bytes, the counter (big-endian,
//     all 128 bits count, as OpenSSL), the current keystream block and how
//     much of it is used (16: none left); carried from call to call.
//
// N-API is ABI-stable: its few declarations are here (Node.js for tvOS ships
// no node_api.h), and its functions are looked up when the binding is linked,
// so a build without Node.js only goes without this.
//
// Tests (NUVIO_NODE_CRYPTO_TEST, on Linux with OpenSSL): the same code as an
// ordinary addon, checked against Node.js' own AES.

#if !defined(__APPLE__)
#define _GNU_SOURCE
#endif
#include "NuvioNodeCrypto.h"

#include <dlfcn.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>

// MARK: - N-API (node_api.h, ABI-stable)

typedef enum { napi_ok = 0 } napi_status;
typedef struct napi_env__ *napi_env;
typedef struct napi_value__ *napi_value;
typedef struct napi_callback_info__ *napi_callback_info;
typedef napi_value (*napi_callback)(napi_env env, napi_callback_info info);
typedef napi_value (*napi_addon_register_func)(napi_env env, napi_value exports);
typedef enum {
    napi_int8_array,
    napi_uint8_array,
    napi_uint8_clamped_array,
} napi_typedarray_type;
typedef struct napi_module {
    int nm_version;
    unsigned int nm_flags;
    const char *nm_filename;
    napi_addon_register_func nm_register_func;
    const char *nm_modname;
    void *nm_priv;
    void *reserved[4];
} napi_module;

static struct {
    napi_status (*get_cb_info)(napi_env, napi_callback_info, size_t *, napi_value *, napi_value *, void **);
    napi_status (*get_typedarray_info)(napi_env, napi_value, napi_typedarray_type *, size_t *, void **, napi_value *, size_t *);
    napi_status (*create_function)(napi_env, const char *, size_t, napi_callback, void *, napi_value *);
    napi_status (*set_named_property)(napi_env, napi_value, const char *, napi_value);
    napi_status (*throw_error)(napi_env, const char *, const char *);
    void (*module_register)(napi_module *);
} napi;

static bool resolveNapi(void) {
    if (napi.module_register) return true;
#define NUVIO_NAPI(field, name) *(void **)(&napi.field) = dlsym(RTLD_DEFAULT, name)
    NUVIO_NAPI(get_cb_info, "napi_get_cb_info");
    NUVIO_NAPI(get_typedarray_info, "napi_get_typedarray_info");
    NUVIO_NAPI(create_function, "napi_create_function");
    NUVIO_NAPI(set_named_property, "napi_set_named_property");
    NUVIO_NAPI(throw_error, "napi_throw_error");
    NUVIO_NAPI(module_register, "napi_module_register");
#undef NUVIO_NAPI
    if (!napi.get_cb_info || !napi.get_typedarray_info || !napi.create_function
        || !napi.set_named_property || !napi.throw_error || !napi.module_register) {
        memset(&napi, 0, sizeof napi);
        return false;
    }
    return true;
}

// MARK: - AES blocks (ECB)

#if defined(__APPLE__)
#include <CommonCrypto/CommonCryptor.h>

typedef CCCryptorRef NuvioAES;

static bool aesOpen(NuvioAES *aes, const uint8_t *key, size_t length, bool decrypt) {
    return CCCryptorCreate(decrypt ? kCCDecrypt : kCCEncrypt, kCCAlgorithmAES, kCCOptionECBMode,
                           key, length, NULL, aes) == kCCSuccess;
}

/// `count` whole blocks; in and out may be the same.
static bool aesBlocks(NuvioAES aes, const uint8_t *in, uint8_t *out, size_t count) {
    size_t moved = 0;
    return CCCryptorUpdate(aes, in, count * 16, out, count * 16, &moved) == kCCSuccess && moved == count * 16;
}

static void aesClose(NuvioAES aes) { CCCryptorRelease(aes); }
#else
#include <openssl/evp.h>

typedef EVP_CIPHER_CTX *NuvioAES;

static bool aesOpen(NuvioAES *aes, const uint8_t *key, size_t length, bool decrypt) {
    const EVP_CIPHER *cipher = length == 16 ? EVP_aes_128_ecb() : length == 24 ? EVP_aes_192_ecb() : EVP_aes_256_ecb();
    *aes = EVP_CIPHER_CTX_new();
    if (!*aes) return false;
    if (EVP_CipherInit_ex(*aes, cipher, NULL, key, NULL, decrypt ? 0 : 1) != 1) {
        EVP_CIPHER_CTX_free(*aes);
        return false;
    }
    EVP_CIPHER_CTX_set_padding(*aes, 0);
    return true;
}

static bool aesBlocks(NuvioAES aes, const uint8_t *in, uint8_t *out, size_t count) {
    int moved = 0;
    return EVP_CipherUpdate(aes, out, &moved, in, (int)(count * 16)) == 1 && (size_t)moved == count * 16;
}

static void aesClose(NuvioAES aes) { EVP_CIPHER_CTX_free(aes); }
#endif

static bool validKeyLength(size_t length) { return length == 16 || length == 24 || length == 32; }

// MARK: - Arguments

typedef struct {
    uint8_t *bytes;
    size_t length;
} Bytes;

/// The arguments as byte arrays (Uint8Array or Buffer); false after throwing.
static bool arguments(napi_env env, napi_callback_info info, Bytes *out, size_t count) {
    napi_value values[4];
    size_t given = 4;
    if (napi.get_cb_info(env, info, &given, values, NULL, NULL) != napi_ok || given < count) {
        napi.throw_error(env, NULL, "nuvio_cifrante: missing arguments");
        return false;
    }
    for (size_t index = 0; index < count; index++) {
        napi_typedarray_type type;
        void *data = NULL;
        size_t length = 0;
        if (napi.get_typedarray_info(env, values[index], &type, &length, &data, NULL, NULL) != napi_ok
            || (type != napi_uint8_array && type != napi_int8_array && type != napi_uint8_clamped_array)) {
            napi.throw_error(env, NULL, "nuvio_cifrante: arguments must be Uint8Arrays");
            return false;
        }
        out[index].bytes = data;
        out[index].length = length;
    }
    return true;
}

// MARK: - AES-IGE

static napi_value ige(napi_env env, napi_callback_info info, bool decrypt) {
    Bytes args[4];
    if (!arguments(env, info, args, 4)) return NULL;
    Bytes key = args[0], iv = args[1], data = args[2], output = args[3];
    if (!validKeyLength(key.length) || iv.length < 32 || data.length % 16 != 0 || output.length < data.length) {
        napi.throw_error(env, NULL, "nuvio_cifrante: AES-IGE needs a 16/24/32-byte key, a 32-byte iv and whole blocks");
        return NULL;
    }
    NuvioAES aes;
    if (!aesOpen(&aes, key.bytes, key.length, decrypt)) {
        napi.throw_error(env, NULL, "nuvio_cifrante: AES could not start");
        return NULL;
    }
    // Encrypting: c = E(p ^ c_prev) ^ p_prev. Decrypting: p = D(c ^ p_prev) ^ c_prev.
    uint8_t previousCipher[16], previousPlain[16], input[16], block[16];
    memcpy(previousCipher, iv.bytes, 16);
    memcpy(previousPlain, iv.bytes + 16, 16);
    bool ok = true;
    for (size_t offset = 0; offset < data.length; offset += 16) {
        memcpy(input, data.bytes + offset, 16); // output may be data itself
        const uint8_t *before = decrypt ? previousPlain : previousCipher;
        const uint8_t *after = decrypt ? previousCipher : previousPlain;
        for (int i = 0; i < 16; i++) block[i] = input[i] ^ before[i];
        if (!aesBlocks(aes, block, block, 1)) {
            ok = false;
            break;
        }
        for (int i = 0; i < 16; i++) block[i] ^= after[i];
        memcpy(output.bytes + offset, block, 16);
        if (decrypt) {
            memcpy(previousCipher, input, 16);
            memcpy(previousPlain, block, 16);
        } else {
            memcpy(previousCipher, block, 16);
            memcpy(previousPlain, input, 16);
        }
    }
    aesClose(aes);
    memset(block, 0, sizeof block);
    memset(input, 0, sizeof input);
    memset(previousPlain, 0, sizeof previousPlain);
    if (!ok) napi.throw_error(env, NULL, "nuvio_cifrante: AES failed");
    return NULL;
}

static napi_value igeEncrypt(napi_env env, napi_callback_info info) { return ige(env, info, false); }
static napi_value igeDecrypt(napi_env env, napi_callback_info info) { return ige(env, info, true); }

// MARK: - AES-CTR

static napi_value ctrExpand(napi_env env, napi_callback_info info) {
    Bytes args[2];
    if (!arguments(env, info, args, 2)) return NULL;
    Bytes key = args[0], keys = args[1];
    if (!validKeyLength(key.length) || keys.length < 1 + key.length) {
        napi.throw_error(env, NULL, "nuvio_cifrante: AES-CTR needs a 16/24/32-byte key");
        return NULL;
    }
    keys.bytes[0] = (uint8_t)key.length;
    memcpy(keys.bytes + 1, key.bytes, key.length);
    return NULL;
}

static void nextCounter(uint8_t counter[16]) {
    for (int i = 15; i >= 0; i--) {
        if (++counter[i] != 0) break;
    }
}

static napi_value ctr(napi_env env, napi_callback_info info) {
    Bytes args[4];
    if (!arguments(env, info, args, 4)) return NULL;
    Bytes keys = args[0], state = args[1], data = args[2], output = args[3];
    size_t keyLength = keys.length > 0 ? keys.bytes[0] : 0;
    if (!validKeyLength(keyLength) || keys.length < 1 + keyLength || state.length < 33 || output.length < data.length) {
        napi.throw_error(env, NULL, "nuvio_cifrante: AES-CTR state is not as expected");
        return NULL;
    }
    NuvioAES aes;
    if (!aesOpen(&aes, keys.bytes + 1, keyLength, false)) {
        napi.throw_error(env, NULL, "nuvio_cifrante: AES could not start");
        return NULL;
    }
    uint8_t *counter = state.bytes;
    uint8_t *keystream = state.bytes + 16;
    size_t used = state.bytes[32] > 16 ? 16 : state.bytes[32];
    size_t offset = 0;
    bool ok = true;
    // What is left of the current keystream block.
    while (offset < data.length && used < 16) {
        output.bytes[offset] = data.bytes[offset] ^ keystream[used];
        offset++;
        used++;
    }
    // Whole blocks: up to 64 counters through AES at once.
    enum { BATCH = 64 };
    uint8_t stream[BATCH * 16];
    while (ok && data.length - offset >= 16) {
        size_t count = (data.length - offset) / 16;
        if (count > BATCH) count = BATCH;
        for (size_t block = 0; block < count; block++) {
            memcpy(stream + block * 16, counter, 16);
            nextCounter(counter);
        }
        if (!aesBlocks(aes, stream, stream, count)) {
            ok = false;
            break;
        }
        for (size_t i = 0; i < count * 16; i++) output.bytes[offset + i] = data.bytes[offset + i] ^ stream[i];
        offset += count * 16;
        memcpy(keystream, stream + (count - 1) * 16, 16);
        used = 16;
    }
    // The rest: one more keystream block, partly used.
    if (ok && offset < data.length) {
        memcpy(keystream, counter, 16);
        nextCounter(counter);
        if (aesBlocks(aes, keystream, keystream, 1)) {
            used = 0;
            while (offset < data.length) {
                output.bytes[offset] = data.bytes[offset] ^ keystream[used];
                offset++;
                used++;
            }
        } else {
            ok = false;
        }
    }
    state.bytes[32] = (uint8_t)used;
    aesClose(aes);
    memset(stream, 0, sizeof stream);
    if (!ok) napi.throw_error(env, NULL, "nuvio_cifrante: AES failed");
    return NULL;
}

// MARK: - The binding

static napi_value initBinding(napi_env env, napi_value exports) {
    static const struct {
        const char *name;
        napi_callback callback;
    } functions[] = {
        {"igeEncrypt", igeEncrypt},
        {"igeDecrypt", igeDecrypt},
        {"ctrExpand", ctrExpand},
        {"ctr", ctr},
    };
    for (size_t index = 0; index < sizeof functions / sizeof functions[0]; index++) {
        napi_value function;
        if (napi.create_function(env, functions[index].name, strlen(functions[index].name), functions[index].callback, NULL, &function) != napi_ok
            || napi.set_named_property(env, exports, functions[index].name, function) != napi_ok) {
            return NULL;
        }
    }
    return exports;
}

int NuvioNodeCryptoRegister(void) {
    static napi_module module = {
        1, // NAPI_MODULE_VERSION
        0,
        "NuvioNodeCrypto.c",
        initBinding,
        "nuvio_cifrante",
        NULL,
        {NULL, NULL, NULL, NULL},
    };
    static int registered = 0;
    if (registered) return 2;
    if (!resolveNapi()) return 0;
    napi.module_register(&module);
    registered = 1;
    return 1;
}

#ifdef NUVIO_NODE_CRYPTO_TEST
// An ordinary addon for the tests: require('./nuvio_cifrante.node').
napi_value napi_register_module_v1(napi_env env, napi_value exports) {
    if (!resolveNapi()) return exports;
    return initBinding(env, exports);
}
#endif
