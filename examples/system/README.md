# System snapshot

Show the kernel, architecture, CPU count and installed memory.

Run from the project root:

```sh
./examples/build.sh system
.build/examples/system/app
```

**Try it:** Launch it and compare with About This Mac.

**How it works:** [native.c](native.c) calls `uname`, `sysconf` and `sysctlbyname`. Zig declares the C function with one `extern` line.

**Limits:** macOS only. Reads local information and sends nothing.
