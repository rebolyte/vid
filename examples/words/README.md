# Writing meter

Count words and the characters left in a 140-character post.

Run from the project root:

```sh
./examples/build.sh words
.build/examples/words/app
```

**Try it:** Type past 140 characters, then click Clear.

**How it works:** Two derived values share a field. A named action clears it.

**Limits:** One line of printable ASCII, up to 255 characters.
