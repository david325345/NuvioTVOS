# CS3Bridge

CloudStream extensions (`.cs3`) on Apple TV, for Nuvio. Standalone; Nuvio comes later.

The plan follows SkyStream's `cs3_engine`, which runs `.cs3` extensions on iOS: an embedded
OpenJDK Zero VM (an interpreter, no JIT), DEX converted to JVM classes, Android's classes as
stand-ins, and a JSON protocol between the app and the engine. CS3Bridge brings that to tvOS.

## Status

1. **The VM for tvOS** (`vm/`, workflow `OpenJDK Zero for tvOS`): in progress.
2. A tvOS test app that starts the VM and the engine, and loads a real `.cs3`: next.
3. Nuvio: later.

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

## Credits and licence

- SkyStream (https://github.com/akashdh11/skystream, GPL-3.0): the build and packaging these
  scripts adapt, `patches/cs3-ios-zero-rw-code-cache.patch`, and the engine CS3Bridge will run.
- OpenJDK Mobile (GPL-2.0 with the Classpath Exception), Mangatan's patches and runtime,
  openjdk-mobile/ios-tools (`symbol_keeper.cpp`, AGPL-3.0).
- CS3Bridge is GPL-3.0 (`LICENSE`).
