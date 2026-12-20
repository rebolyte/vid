# Dashboard

A sales dashboard that looks and moves like [shadcn/ui](https://ui.shadcn.com), in light and dark.

![The dashboard changing period, opening settings, deleting data and switching to dark mode](dashboard.gif)

```sh
./examples/build.sh shadcn
.build/examples/shadcn/app
```

**Try it:** Switch between Day, Quarter and Year, and point at a bar. Open Settings, delete the sales data, then press Undo. Turn on dark mode.

## How it works

- [look.zig](look.zig) is the design: two [themes](../../docs/themes.md) and a few named styles. The dark one only lists what differs from the light one.
- [parts.zig](parts.zig) has the pieces VID doesn't include: a switch, a bar chart, counting numbers, a dialog, a message and a sliding highlight. Each one [eases a number](../../docs/motion.md) and draws or places itself from it.
- [app.zig](app.zig) puts them together and contains no animation code beyond saying what appears.
- [data.zig](data.zig) holds the sample figures. The totals are added up from the bars.

[How motion works](../../docs/motion.md)

## Limits

The data is made up, and nothing is saved when you quit. Text looks soft on Retina screens, like the rest of VID.

## Fonts

[deps.sh](deps.sh) downloads the fonts to `.build/fonts` on the first build, about 2 MB, and the app embeds them. They are [Inter](https://rsms.me/inter/) for text (SIL Open Font License) and [Lucide](https://lucide.dev) for icons (ISC and MIT). The macOS system font is a single variable file, which LVGL can only draw in its regular weight.
