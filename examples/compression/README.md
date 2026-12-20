# Compression lab

Compare the size of some text before and after zlib compression.

Run from the project root:

```sh
./examples/build.sh compression
.build/examples/compression/app
```

**Try it:** Click Repeating, then Sentence. Short varied text can get larger.

**How it works:** [app.zig](app.zig) declares zlib’s `compress2` directly. No C wrapper is needed.

**Limits:** Inputs up to 255 characters. Sizes include the zlib header and checksum.
