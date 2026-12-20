# HTTP preview

Fetch a URL without freezing the window.

Run from the project root:

```sh
./examples/build.sh http
.build/examples/http/app
```

**Try it:** Click Fetch for example.com, or enter another URL. Cancel stops a request.

**How it works:** [native.c](native.c) wraps libcurl’s multi interface. The app polls it from `tick` every 50 ms while a request is active and waits for events when idle.

**Limits:** Shows the first 220 bytes as plain text. Responses over 1 MiB or 12 seconds fail. Redirects are not followed. The automated test uses a local server.
