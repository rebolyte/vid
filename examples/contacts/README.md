# Contact directory

Save and look up email addresses by name.

Run from the project root:

```sh
./examples/build.sh contacts
.build/examples/contacts/app
```

**Try it:** Enter a name and email and click Save. Change the email, then click Find to load the saved one.

**How it works:** [native.c](native.c) uses the system SQLite library with bound parameters, so names such as `O’Neil` are safe. Use a plain apostrophe when typing.

**Limits:** Exact name match, ignoring ASCII case. No list or delete.

Data is stored in `~/Library/Application Support/VID Examples/Contact directory/`.
