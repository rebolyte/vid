# Split a bill

Work out each person’s share, including the tip.

Run from the project root:

```sh
./examples/build.sh bill
.build/examples/bill/app
```

**Try it:** Change the bill, tip or party size. Set People to `0` to see the validation message.

**How it works:** One `derived` result tracks three independent fields.

**Limits:** Shares are rounded to the nearest cent, so they may not add up exactly to the total.
