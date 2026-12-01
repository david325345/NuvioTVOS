# CS3Bridge

CloudStream extensions (`.cs3`) on Apple TV, for Nuvio. Standalone; Nuvio comes later.

The plan follows SkyStream's `cs3_engine`, which runs `.cs3` extensions on iOS: an embedded
OpenJDK Zero VM (an interpreter, no JIT), DEX converted to JVM classes, Android's classes as
stand-ins, and a JSON protocol between the app and the engine. CS3Bridge brings that to tvOS.

## Status

1. **The VM for tvOS** (`vm/`, workflow `OpenJDK Zero for tvOS`): works, in the tvOS simulator
   and on an Apple TV.
2. **The engine** (`engine/`, workflow `CS3Bridge engine`): SkyStream's, built from source at
   the commit SkyStream pins, with CS3Bridge's patches (`engine/patches`).
3. **The test app** (`app/`, workflow `CS3Bridge test app`): works. It starts the VM and the
   engine, checks the browser, and runs the extensions in `app/Sources/Tests.json` (now the 61
   that asked for a browser in the bulk test, and two baselines), one line each on the screen; a computer on the same network sees the whole log at the address the screen shows
   (port 8080). The first one, Internet Archive, ran through hello → loadPlugin → search → load
   → loadLinks in 6.5 s on an Apple TV; of the 29, 13 gave links on the first run. The workflow
   builds the IPA; it runs the app in the tvOS simulator too when the commit message says
   `[sim]`.
4. **The bulk test** (`bulk/`, workflow `CS3Bridge bulk test`): every extension of the scan
   (`bulk/plugins.json`, 718) through the same engine on a desktop JVM, 16 jobs at once: each
   goes loadPlugin → the first title of its main page (or a search) → load → loadLinks. No
   browser there: an extension that asks for one says so. Out comes `results.csv`, with a
   verdict per extension (works, bridge, needs a browser, timeout, site or extension).
5. Nuvio: later.

## The VM

| Script | What |
|---|---|
| `vm/build_libffi.sh tvos\|tvsim` | libffi 3.5.2 for tvOS devices or the simulator |
| `vm/build_openjdk.sh tvos\|tvsim` | OpenJDK Mobile's Zero VM as static libraries |
| `vm/package_openjdk.sh tvos\|tvsim` | `OpenJDKRuntime.framework`, with the Java home in `lib/` |

The workflow joins the two frameworks into `OpenJDKRuntime.xcframework`. Everything is pinned
to what SkyStream pins: the openjdk/mobile commit, Mangatan's three patches and java.base class
image (release `embedded-openjdk-ios13-v16`), and ios-tools' symbol keeper.

What tvOS needs beyond iOS:
- the tvOS SDKs and target triples, and libffi built for them;
- `patches/cs3-tvos.patch`: what tvOS forbids outright and iOS doesn't:
  - `fork`, the `exec` family and `posix_spawn`: `Process.start` (and the launcher's and
    the debugger agent's own) fail with `ENOSYS` instead;
  - `task_set_exception_ports`: HotSpot leaves the task's exception ports as they are;
  - Mangatan's patches look the JDK's native functions up in the framework (`RTLD_DEFAULT`)
    only where `__ENVIRONMENT_IPHONE_OS_VERSION_MIN_REQUIRED__` is defined, which tvOS
    doesn't define: tvOS takes that path too. Without it the VM found no native function
    of the class libraries and died during start-up.

## The engine

| Patch | What |
|---|---|
| `01-compose-stable.patch` | Extensions built with the Compose compiler (Phisher's, among others) read `$stable`, Compose's stability mask, from CloudStream's classes too, which the engine's don't have: `NoSuchFieldError` as they load. The DEX converter reads it as 0; only Compose's runtime uses it. |
| `02-convert-progress.patch` | The converter reports how far it is (`convertProgress` events: classes done of all), for the app to show: on an Apple TV a big extension's first conversion takes minutes. |
| `03-big-methods.patch` | A method the converter can't convert (out of memory, too deep, over the JVM's 64 KB, or over 12 000 statements, which isn't tried) throws when called instead of losing its class: StreamPlay lost `StreamPlayExtractor`, a quarter of its code, to two methods of 16 000 and 17 000 statements. Big methods convert one at a time; loadPlugin's notes list the stubbed ones. |
| `04-opensubtitles-stand-in.patch` | CloudStream's `OpenSubtitlesApi` with its companion (constants and request headers, no API key): extensions that read them (3isk) failed on the engine's placeholder with `NoSuchFieldError`. |

## The browser

CloudStream extensions need a browser for bot checks (`CloudflareKiller`) and for
`WebViewResolver`. SkyStream's engine asks the app for one with `webRequest` events: `solve` (a
check to clear: the site's cookies and the browser's User-Agent come back), `resolve` (a hidden
page whose requests go back to the engine until it has the one it wants) and `fetch` (a request
sent from inside one of the site's pages). tvOS's SDK has no WebKit, but tvOS has it: the test app
loads it at run time and drives WKWebView through the Objective-C runtime (`CS3WebHost`), as
tvOS Browser does. That's private API: fine for an IPA installed by hand, not for the App Store.

WebKit tells an app nothing of a page's requests, so a resolve's page reports what its own
scripts can see: Resource Timing, fetch and XMLHttpRequest calls, and media and frame sources.

## Credits and licence

- SkyStream (https://github.com/akashdh11/skystream, GPL-3.0): the build and packaging these
  scripts adapt, `patches/cs3-ios-zero-rw-code-cache.patch`, the engine CS3Bridge runs, its
  iOS bridge (`CS3Engine.m`) and its page capture script (`CS3WebHost.m`).
- tvOS Browser (https://github.com/jvanakker/tvOSBrowser): the idea of loading WebKit at run
  time on tvOS.
- OpenJDK Mobile (GPL-2.0 with the Classpath Exception), Mangatan's patches and runtime,
  openjdk-mobile/ios-tools (`symbol_keeper.cpp`, AGPL-3.0).
- CS3Bridge is GPL-3.0 (`LICENSE`).
