# Color mixer

Mix red, green and blue and read the hex value.

Run from the project root:

```sh
./examples/build.sh colors
.build/examples/colors/app
```

**Try it:** Drag the sliders.

**How it works:** `slider` binds both ways: dragging writes the signal, and writing the signal moves the knob. `swatch` and the hex label both use the `rgb` function. Inspired by Red’s reactive color sliders.

**Limits:** The hex value is a label, so it can’t be edited or selected.
