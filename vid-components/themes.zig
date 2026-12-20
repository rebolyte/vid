// Complete themes. Copy one to start your own. Anything a theme leaves out comes
// from the default in theme.zig.
const looks = @import("theme.zig");
const Theme = looks.Theme;
const Bevel = looks.Bevel;
const Draw = looks.Draw;
const colors = looks.colors;
const fonts = looks.fonts;

pub const Name = enum { Default, Dark, Terminal, @"Windows 95", @"REBOL 2" };
pub fn named(name: Name) *const Theme {
    return switch (name) {
        .Default => &looks.default,
        .Dark => &dark,
        .Terminal => &terminal,
        .@"Windows 95" => &windows95,
        .@"REBOL 2" => &rebol2,
    };
}

// Mostly new colors, with softer shapes and states that fade.
pub const dark = Theme{
    .dark = true,
    .colors = .{
        .window = 0x16181d,
        .surface = 0x20232b,
        .side = 0x1b1e25,
        .bar = 0x101216,
        .ink = 0xe4e7ee,
        .muted = 0x9aa3b5,
        .accent = 0x7c6cf2,
        .on_accent = 0xffffff,
        .deep = 0x5b4bd0,
        .soft = 0x2d313c,
        .line = 0x3c4250,
        .danger = 0xb8405e,
        .track = 0x333845,
        .tint_0 = 0x8fb4ff,
        .tint_1 = 0xff9db0,
        .tint_2 = 0x7fdcb5,
        .tint_3 = 0xf2c879,
        .tint_4 = 0xcba6f7,
        .tint_5 = 0x7fd6e8,
    },
    .container = .{ .radius = 10 },
    .value = .{ .color = colors.tint_0 },
    .panel = .{ .radius = 10 },
    .button = .{ .radius = 8, .fade = 140, .hover = .{ .background = 0x9385ff } },
    .secondary = .{ .background = 0x454b5b, .hover = .{ .background = 0x555c6f } },
    .danger = .{ .hover = .{ .background = 0xd4516f } },
    .quiet = .{ .hover = .{ .background = colors.line } },
    .tab = .{ .background = colors.soft, .color = colors.muted, .hover = .{ .background = colors.line, .color = colors.ink }, .checked = .{ .color = colors.on_accent } },
    .option = .{ .radius = 8, .fade = 140, .hover = .{ .background = colors.soft } },
    .check = .{ .radius = 8, .fade = 140, .hover = .{ .background = colors.line } },
    .input = .{ .background = colors.window, .radius = 8, .hover = .{ .border = .{ .width = 1, .color = colors.muted } } },
    .knob = .{ .radius = 100, .pad_x = 4, .pad_y = 4 },
};

// One color, square corners and a fixed-width font.
pub const terminal = Theme{
    .dark = true,
    .colors = .{
        .window = 0x031006,
        .surface = 0x031006,
        .side = 0x031006,
        .bar = 0x0d3a18,
        .ink = 0x4dff7c,
        .muted = 0x2ba64c,
        .accent = 0x4dff7c,
        .on_accent = 0x031006,
        .deep = 0x2ba64c,
        .soft = 0x0d3a18,
        .line = 0x2ba64c,
        .danger = 0xffb000,
        .track = 0x0d3a18,
        .tint_0 = 0x4dff7c,
        .tint_1 = 0xffb000,
        .tint_2 = 0x7df9ff,
        .tint_3 = 0xfff27a,
        .tint_4 = 0xff8ad8,
        .tint_5 = 0xb9ffca,
    },
    .window = .{ .font = fonts.monaco, .size = 12 },
    .container = .{ .radius = 0 },
    .group = .{ .border = .{ .color = colors.line } },
    .side = .{ .border = .{ .color = colors.line } },
    .page = .{ .border = .{ .color = colors.line } },
    .heading = .{ .size = 20 },
    .panel = .{ .radius = 0, .border = .{ .color = colors.line } },
    .button = .{
        .background = colors.window,
        .color = colors.ink,
        .border = .{ .color = colors.ink },
        .radius = 0,
        .hover = .{ .background = colors.soft },
        .pressed = .{ .background = colors.ink, .color = colors.window },
    },
    .secondary = .{ .background = colors.window, .border = .{ .color = colors.line }, .color = colors.muted },
    .danger = .{ .background = colors.window, .border = .{ .color = colors.danger }, .color = colors.danger },
    .tab = .{ .background = colors.window, .color = colors.muted, .checked = .{ .color = colors.on_accent } },
    .option = .{ .radius = 0, .hover = .{ .background = colors.soft } },
    .check = .{ .background = colors.window, .border = .{ .color = colors.ink }, .radius = 0, .width = 22, .height = 22, .checked = .{ .background = colors.window, .color = colors.ink } },
    .mark = .{ .color = colors.ink },
    .input = .{ .radius = 0, .pad_y = 6 },
    .cursor = .{ .width = 8 },
    .slider = .{ .height = 16, .draw = segments },
    .swatch = .{ .radius = 0 },
    .scrollbar = .{ .radius = 0, .background_opacity = 255, .pad_x = 1, .pad_y = 1 },
};
fn segments(d: *Draw) void {
    const lit: i32 = @intFromFloat(d.value * @as(f32, @floatFromInt(d.width)));
    var x: i32 = 0;
    while (x + 6 <= d.width) : (x += 9) d.fill(x, 2, 6, d.height - 4, if (x < lit) colors.ink else colors.track);
}

const raised = Bevel{ .top = 0xffffff, .bottom = 0x000000, .width = 1, .inner_top = 0xdfdfdf, .inner_bottom = 0x808080 };
const sunken = Bevel{ .top = 0x808080, .bottom = 0xffffff, .width = 1, .inner_top = 0x000000, .inner_bottom = 0xdfdfdf };
const held = Bevel{ .top = 0x000000, .bottom = 0xffffff, .width = 1, .inner_top = 0x808080, .inner_bottom = 0xdfdfdf };
const etched = Bevel{ .top = 0x808080, .bottom = 0xffffff, .width = 1, .inner_top = 0xffffff, .inner_bottom = 0x808080 };
pub const windows95 = Theme{
    .dark = false,
    .colors = .{
        .window = 0xc0c0c0,
        .surface = 0xc0c0c0,
        .side = 0xffffff,
        .bar = 0xc0c0c0,
        .ink = 0x000000,
        .muted = 0x404040,
        .accent = 0x000080,
        .on_accent = 0xffffff,
        .deep = 0xc0c0c0,
        .soft = 0xc0c0c0,
        .line = 0x808080,
        .danger = 0xc0c0c0,
        .track = 0xc0c0c0,
    },
    .window = .{ .font = fonts.microsoft, .size = 12 },
    .container = .{ .radius = 0 },
    .group = .{ .bevel = etched },
    .card = .{ .background = 0xffffff, .bevel = sunken },
    .side = .{ .bevel = sunken },
    .page = .{ .background = 0xffffff, .bevel = sunken },
    .bar = .{ .bevel = .{ .top = 0x808080, .bottom = 0xffffff, .width = 1 } },
    // Headings look like a title bar.
    .heading = .{ .font = fonts.tahoma_bold, .size = 13, .background = 0x000080, .gradient = 0x1084d0, .gradient_across = true, .color = 0xffffff, .pad_x = 6, .pad_y = 4 },
    .panel = .{ .background = 0xffffff, .radius = 0, .bevel = sunken },
    .button = .{ .background = 0xc0c0c0, .color = 0x000000, .radius = 0, .bevel = raised, .height = 25, .min_width = 75, .pressed = .{ .bevel = held } },
    .secondary = .{ .background = 0xc0c0c0 },
    .quiet = .{ .min_width = 0, .pressed = .{ .background = 0xc0c0c0 } },
    .tab = .{ .background = 0xc0c0c0, .checked = .{ .background = 0xdfdfdf, .bevel = held, .font = fonts.tahoma_bold, .size = 12 } },
    .option = .{ .radius = 0, .height = 22, .pad_x = 6, .pressed = .{ .background = 0x000080, .color = 0xffffff } },
    .check = .{ .background = 0xffffff, .radius = 0, .width = 17, .height = 17, .draw = tick },
    .mark = .{ .text_opacity = 0 },
    .input = .{ .background = 0xffffff, .radius = 0, .border = .{ .width = 0 }, .bevel = sunken, .height = 26, .focused = .{ .border = .{ .width = 0 } } },
    .cursor = .{ .background = 0x000000, .width = 1 },
    .slider = .{ .height = 24, .draw = trackbar },
    .swatch = .{ .radius = 0, .bevel = sunken },
    .scrollbar = .{ .background = 0x808080, .background_opacity = 255, .radius = 0, .width = 8, .pad_x = 2, .pad_y = 2 },
};
fn tick(d: *Draw) void {
    d.box(0, 0, d.width, d.height, .{ .background = if (d.pressed) 0xc0c0c0 else 0xffffff, .bevel = sunken });
    if (!d.checked) return;
    const x = @divTrunc(d.width, 2);
    const y = @divTrunc(d.height, 2);
    for ([_]i32{ 0, 1, 2 }) |i| {
        d.line(x - 3, y - 1 + i, x - 1, y + 1 + i, 0x000000, 1);
        d.line(x - 1, y + 1 + i, x + 3, y - 3 + i, 0x000000, 1);
    }
}
fn trackbar(d: *Draw) void {
    d.box(0, @divTrunc(d.height, 2) - 2, d.width, 4, .{ .background = 0xffffff, .bevel = sunken });
    const x: i32 = @intFromFloat(d.value * @as(f32, @floatFromInt(d.width - 11)));
    d.box(x, 0, 11, d.height, .{ .background = 0xc0c0c0, .bevel = raised });
}

// REBOL/View's VID, with colors sampled from the screenshots in its guide:
// https://www.rebol.com/docs/view-guide.html
const up = Bevel{ .top = 0xa3b2c1, .bottom = 0x383d42 };
const down = Bevel{ .top = 0x383d42, .bottom = 0xa3b2c1 };
const groove = Bevel{ .top = 0x414141, .bottom = 0xbfbfbf };
const cast = 0x474037; // Text shadows.
pub const rebol2 = Theme{
    .dark = false,
    .colors = .{
        .window = 0x8e806e,
        .surface = 0x8e806e,
        .side = 0x8e806e,
        .bar = 0x7b6e5e,
        .ink = 0x000000,
        .muted = 0xf0f0f0,
        .accent = 0x4278c0,
        .on_accent = 0xffffff,
        .deep = 0x2e5287,
        .soft = 0x808080,
        .line = 0x383d42,
        .danger = 0xa8321e,
        .track = 0x646464,
        .tint_0 = 0x0b2350,
        .tint_1 = 0x5c0d08,
        .tint_2 = 0x06361a,
        .tint_3 = 0x432c00,
        .tint_4 = 0x3c0a55,
        .tint_5 = 0x003a42,
    },
    .window = .{ .font = fonts.arial, .size = 12, .pad_x = 20, .pad_y = 20, .gap = 8 },
    .container = .{ .radius = 0, .gap = 8 },
    .group = .{ .bevel = down },
    .card = .{ .background = 0xf0f0f0, .bevel = down },
    .page = .{ .background = 0xa5988a, .bevel = down }, // Dark enough for light headings.
    .side = .{ .bevel = up },
    .bar = .{ .bevel = up },
    .label = .{ .font = fonts.arial_bold, .color = 0xffffff, .text_shadow = .{ .color = cast }, .text_align = .right },
    .hint = .{ .text_shadow = .{ .color = cast } },
    .heading = .{ .font = fonts.arial_bold, .size = 24, .color = 0xfad700, .text_shadow = .{ .color = cast, .x = 3, .y = 3 } },
    .value = .{ .font = fonts.arial_bold, .color = 0xffffff, .text_shadow = .{ .color = cast } },
    .group_title = .{ .font = fonts.arial_bold, .size = 16, .color = 0xffffff, .text_shadow = .{ .color = cast, .x = 2, .y = 2 } },
    .done = .{ .checked = .{ .color = 0x5c5245 } },
    .panel = .{ .background = 0xf0f0f0, .radius = 0, .bevel = down, .pad_x = 6, .pad_y = 6 },
    .button = .{
        .background = 0x4278c0,
        .gradient = 0x2e5287,
        .bevel = up,
        .radius = 0,
        .height = 24,
        .min_width = 100,
        .font = fonts.arial_bold,
        .text_shadow = .{ .color = 0x1a3050 },
        .pressed = .{ .background = 0x2e5287, .gradient = 0x4278c0, .bevel = down },
    },
    .secondary = .{ .background = 0x4278c0, .gradient = 0x2e5287 },
    .danger = .{ .gradient = 0x6e1c10, .text_shadow = .{ .color = 0x4a1008 } },
    .quiet = .{ .background = 0x808080, .gradient = 0x646464, .color = 0xffffff, .min_width = 0, .text_shadow = .{ .color = 0x383d42 }, .pressed = .{ .background = 0x646464 } },
    .tab = .{
        .background = 0x4278c0,
        .gradient = 0x2e5287,
        .min_width = 0,
        .checked = .{ .background = 0x2e5287, .gradient = 0x24406a, .bevel = down, .color = 0xffcd28 },
    },
    .option = .{ .radius = 0, .height = 22, .pad_x = 5, .checked = .{ .background = 0xf0f040, .color = 0x000000 }, .pressed = .{ .background = 0xbfbfbf } },
    .check = .{ .width = 16, .height = 16, .draw = cross },
    .mark = .{ .text_opacity = 0 },
    .input = .{ .background = 0xf0f0f0, .radius = 0, .border = .{ .width = 0 }, .bevel = down, .height = 24, .focused = .{ .border = .{ .width = 0 }, .background = 0xffffff } },
    .placeholder = .{ .color = 0x646464 },
    .cursor = .{ .background = 0x000000, .width = 1 },
    .slider = .{ .height = 16, .draw = scroller },
    .swatch = .{ .radius = 0, .bevel = down },
    .scrollbar = .{ .background = 0x646464, .background_opacity = 255, .radius = 0, .width = 8, .pad_x = 2, .pad_y = 2 },
};
fn cross(d: *Draw) void {
    d.box(0, 0, d.width, d.height, .{ .background = 0xf0f0f0, .bevel = down });
    if (!d.checked) return;
    d.line(4, 4, d.width - 5, d.height - 5, 0x000000, 2);
    d.line(d.width - 5, 4, 4, d.height - 5, 0x000000, 2);
}
fn scroller(d: *Draw) void {
    d.box(0, 0, d.width, d.height, .{ .background = 0x646464, .bevel = groove });
    const x: i32 = @intFromFloat(d.value * @as(f32, @floatFromInt(d.width - 24)));
    d.box(x + 2, 2, 20, d.height - 4, .{ .background = 0x808080, .bevel = .{ .top = 0xbfbfbf, .bottom = 0x414141, .width = 1 } });
}
