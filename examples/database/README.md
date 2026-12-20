# Coffee shop database

Browse three SQLite tables in tabs. Built to show how components fit together.

Run from the project root:

```sh
./examples/build.sh database
.build/examples/database/app
```

**Try it:** Open a table from its card, sort by a column and turn the page. Switch tabs and come back: each table keeps its place. Resize the window to see the columns share the space.

**How it works:** The app is a tree of small components.

```text
tabs
├── Overview
│   └── Card × 3          props: table, description, tab to open
└── Table × 3             props: name    state: page, sort order
    ├── Heading           sorts the Table it was given
    └── Pager             from the library, shares the Table's page signal
```

- [app.zig](app.zig) has the tabs, the overview and its cards.
- [table.zig](table.zig) is the table viewer. `ui.dynamic` queries one page and builds its rows again when the page or sort order changes.
- [db.zig](db.zig) declares the SQLite functions it needs directly in Zig. No C wrapper is needed.
- [sample.sql](sample.sql) creates the data in memory each time the app starts.

**Limits:** Read-only, ascending sort, equal column widths. Long values end in dots.
