# My tasks

Add, complete, filter, page and delete tasks. Changes save automatically.

Run from the project root:

```sh
./examples/build.sh todo
.build/examples/todo/app
```

**Try it:** Type a task and press Return. Click its box to complete it, then switch between All, Active and Done. Quit and reopen to see the list restored.

**How it works:** [app.zig](app.zig) is the whole app. `tasks` is a [reactive collection](../../vid-components/collection.zig) that saves itself to `todos.json` after each batch of changes. `visible` is one page of the tasks that match the filter. Each visible row updates only when its own task changes. A Retry save button appears only after a failed save.

**Limits:** Six tasks per page, 255 characters per title. This list is separate from the earlier todo experiments.

Data is stored in `~/Library/Application Support/VID Examples/My tasks/`.
