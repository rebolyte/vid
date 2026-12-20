# Pocket note

Keep one short note in a plain text file.

Run from the project root:

```sh
./examples/build.sh notes
.build/examples/notes/app
```

**Try it:** Type a note and click Save. Click Clear editor, then Reload.

**How it works:** Zig’s standard library writes a temporary file, syncs it and renames it over the old note. Errors returned by an action appear in the status line.

**Limits:** One line of printable ASCII. Saving replaces the previous note.

Data is stored in `~/Library/Application Support/VID Examples/Pocket note/`.
