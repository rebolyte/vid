# My tasks

Add, complete, filter, page and delete tasks. Changes save automatically.

Run from the project root:

```sh
./examples/build.sh todo
.build/examples/todo/app
```

**Try it:** Type a task and press Return. Click its box to complete it, then switch between All, Active and Done. Quit and reopen to see the list restored.

**How it works:** [app.zig](app.zig) only names the controls and their actions. [list.zig](list.zig) holds the filter, page and derived rows. [tasks.zig](../../reactive/tasks.zig) saves whenever the collection changes. Each visible row subscribes to its own value. A Retry save button appears only after a failed save.

**Limits:** Six tasks per page, 64 characters per title. This list is separate from the earlier todo experiments.

Data is stored in `~/Library/Application Support/VID Examples/My tasks/`.
