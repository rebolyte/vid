# Temperature

Convert Celsius to Fahrenheit and Kelvin while you type.

Run from the project root:

```sh
./examples/build.sh temperature
.build/examples/temperature/app
```

**Try it:** Enter `100`, then `-300`, then a word.

**How it works:** Two `derived` readings depend on one `field`. Reading the field inside each function creates the subscription.

**Limits:** Invalid input and temperatures below absolute zero show a message instead of a number.
