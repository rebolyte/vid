// The look: shadcn/ui's neutral palette, Inter, hairline borders and soft shadows.
const ui = @import("forms.zig");
const colors = ui.colors;

pub const icon = struct {
    pub const overview = "\u{e1c1}";
    pub const settings = "\u{e154}";
    pub const copy = "\u{e09e}";
    pub const trash = "\u{e18e}";
    pub const moon = "\u{e11e}";
    pub const dollar = "\u{e0b1}";
    pub const cart = "\u{e15c}";
    pub const users = "\u{e1a4}";
    pub const activity = "\u{e038}";
    pub const check = "\u{e06c}";
    pub const inbox = "\u{e0f7}";
};
const icons = ui.Font{ .data = @embedFile("lucide.ttf"), .lower = 0.14 };
const regular = ui.Font{ .data = @embedFile("inter-regular.ttf"), .fallback = &icons };
const medium = ui.Font{ .data = @embedFile("inter-medium.ttf"), .fallback = &icons };
pub const semibold = ui.Font{ .data = @embedFile("inter-semibold.ttf"), .fallback = &icons };

const hairline = ui.Look{ .border = .{ .color = colors.line } };
const lift = @FieldType(ui.Look, "shadow");
const small: lift = .{ .opacity = 18, .blur = 4, .y = 1 };
const none: lift = .{ .opacity = 0, .blur = 0 };

pub const light = ui.Theme{
    .dark = false,
    .colors = .{
        .window = 0xffffff,
        .surface = 0xffffff,
        .side = 0xfafafa,
        .ink = 0x09090b,
        .muted = 0x71717a,
        .accent = 0x18181b,
        .on_accent = 0xfafafa,
        .deep = 0x3f3f46,
        .soft = 0xf4f4f5,
        .line = 0xe4e4e7,
        .danger = 0xdc2626,
        .track = 0xe4e4e7,
    },
    .window = .{ .font = regular, .size = 14 },
    .container = .{ .gap = 8 },
    .card = .{ .border = hairline.border, .radius = 10, .shadow = small, .pad_x = 20, .pad_y = 20, .gap = 16 },
    .side = .{ .border = .{ .color = colors.line, .sides = .right }, .pad_x = 12, .pad_y = 16 },
    .heading = .{ .font = semibold, .size = 24 },
    .label = .{ .font = medium },
    .value = .{ .font = medium, .color = colors.ink },
    .button = .{
        .font = medium,
        .radius = 6,
        .height = 36,
        .pad_x = 16,
        .shadow = small,
        .fade = 150,
        .hover = .{ .background = 0x2f2f33 },
    },
    .secondary = .{
        .background = colors.surface,
        .color = colors.ink,
        .border = hairline.border,
        .hover = .{ .background = colors.soft },
        .pressed = .{ .background = colors.line },
    },
    .danger = .{ .color = 0xffffff, .hover = .{ .background = 0xb91c1c }, .pressed = .{ .background = 0x991b1b } },
    .tab = .{
        .background_opacity = 0,
        .color = colors.muted,
        .shadow = none,
        .height = 28,
        .pad_x = 0,
        .hover = .{ .background_opacity = 0, .color = colors.ink },
        .pressed = .{ .background_opacity = 0 },
        .checked = .{ .background_opacity = 0, .color = colors.ink },
    },
    .option = .{
        .font = medium,
        .color = colors.muted,
        .height = 36,
        .radius = 6,
        .fade = 150,
        .hover = .{ .color = colors.ink },
        .pressed = .{ .background_opacity = 0 },
        .checked = .{ .background_opacity = 0, .color = colors.ink },
    },
    .input = .{
        .radius = 6,
        .height = 36,
        .pad_x = 12,
        .pad_y = 8,
        .border = hairline.border,
        .outline = .{ .width = 3, .color = colors.surface },
        .fade = 150,
        .focused = .{ .border = .{ .color = 0xa1a1aa }, .outline = .{ .width = 3, .color = colors.line } },
    },
    .cursor = .{ .background = colors.ink, .width = 1 },
    .slider = .{ .height = 6, .radius = 3 },
    .progress = .{ .radius = 3 },
    .knob = .{ .background = colors.window, .radius = 99, .pad_x = 5, .pad_y = 5, .border = .{ .color = colors.accent }, .shadow = small },
};
pub const dark = ui.Theme{
    .base = &light,
    .dark = true,
    .colors = .{
        .window = 0x09090b,
        .surface = 0x131316,
        .side = 0x0f0f11,
        .ink = 0xfafafa,
        .muted = 0xa1a1aa,
        .accent = 0xfafafa,
        .on_accent = 0x18181b,
        .deep = 0xa1a1aa,
        .soft = 0x27272a,
        .line = 0x2a2a2e,
        .danger = 0xb91c1c,
        .track = 0x3f3f46,
    },
    .button = .{ .hover = .{ .background = 0xd4d4d8 } },
    .secondary = .{ .hover = .{ .background = colors.soft } },
    .danger = .{ .hover = .{ .background = 0xdc2626 } },
    .input = .{ .focused = .{ .border = .{ .color = 0x71717a } } },
};

pub const outline = ui.style(.secondary, .{});
pub const segments = ui.style(.container, .{ .background = colors.soft, .radius = 8, .pad_x = 4, .pad_y = 4 });
pub const segment = ui.style(.container, .{ .background = colors.window, .radius = 6, .shadow = .{ .opacity = 35, .blur = 4, .y = 1 } });
pub const pill = ui.style(.container, .{ .background = colors.soft, .radius = 6 });
pub const scrim = ui.style(.page, .{ .background = 0x000000, .background_opacity = 130, .pad_x = 0, .pad_y = 0 });
pub const raised = ui.style(.card, .{ .background = colors.surface, .gap = 8, .shadow = .{ .opacity = 60, .blur = 24, .y = 8 } });
pub const title = ui.style(.heading, .{ .size = 16 });
pub const big = ui.style(.heading, .{ .size = 24 });
