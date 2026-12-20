// How elements look. A theme styles elements by name. Widgets hold references to
// shared LVGL styles, so switching themes rewrites the styles and redraws, and
// leaves the widgets and their state alone.
const std = @import("std");
const vid = @import("vid.zig");
const rx = @import("signals.zig");
const motion = @import("motion.zig");
const c = vid.c;
const Obj = *c.lv_obj_t;
const px = vid.px;
const alloc = std.heap.c_allocator;

extern fn vid_decode_image(data: *const anyopaque, len: usize, width: *c_int, height: *c_int) ?[*]u8;
extern fn vid_dark_windows(dark: bool) void;
const Box = extern struct {
    radius: i32 = 0,
    opacity: i32 = 0,
    color: c.lv_color_t = .{},
    gradient: c.lv_color_t = .{},
    alpha: i32 = 255, // Of everything, for elements that are fading.
    gradient_dir: i32 = c.LV_GRAD_DIR_NONE,
    image: ?*const anyopaque = null,
    tile: i32 = 0,
    border: i32 = 0,
    border_sides: u32 = c.LV_BORDER_SIDE_FULL,
    border_color: c.lv_color_t = .{},
    blur: i32 = 0,
    spread: i32 = 0,
    shadow_x: i32 = 0,
    shadow_y: i32 = 0,
    shadow_opacity: i32 = 0,
    shadow_color: c.lv_color_t = .{},
};
extern fn lv_event_get_layer(e: ?*c.lv_event_t) ?*anyopaque;
extern fn vid_draw_box(layer: ?*anyopaque, area: *const c.lv_area_t, box: *const Box) void;
extern fn vid_draw_line(layer: ?*anyopaque, x1: c_int, y1: c_int, x2: c_int, y2: c_int, color: c.lv_color_t, width: c_int, opacity: c_int) void;
extern fn vid_draw_triangle(layer: ?*anyopaque, points: *const [6]c_int, color: c.lv_color_t, opacity: c_int) void;
extern fn vid_draw_text(layer: ?*anyopaque, obj: Obj, text: [*:0]const u8, font: ?*const c.lv_font_t, area: *const c.lv_area_t, color: c.lv_color_t, opacity: c_int, one_line: bool, left: bool) void;
extern fn vid_font(data: *const anyopaque, len: usize, size: c_int, lower: c_int, fallback: *const c.lv_font_t) ?*c.lv_font_t;
extern fn vid_image(pixels: [*]u8, width: c_int, height: c_int, scale: c_int) *const anyopaque;

// --- Colors

// 0xRRGGBB, or a name from `colors` that each theme defines.
pub const Color = u32;
const named = 0x1000000;
pub const Palette = struct {
    window: ?Color = null,
    surface: ?Color = null, // Groups, inputs and pages.
    side: ?Color = null,
    bar: ?Color = null,
    ink: ?Color = null,
    muted: ?Color = null,
    accent: ?Color = null,
    on_accent: ?Color = null, // Text on accent, muted and danger.
    deep: ?Color = null, // A pressed button.
    soft: ?Color = null, // Low-key buttons.
    line: ?Color = null,
    danger: ?Color = null,
    track: ?Color = null,
    // Distinct text colors for telling things apart, such as people. See `tint`.
    tint_0: ?Color = null,
    tint_1: ?Color = null,
    tint_2: ?Color = null,
    tint_3: ?Color = null,
    tint_4: ?Color = null,
    tint_5: ?Color = null,
};
const names = std.meta.fieldNames(Palette);
const Names = blk: {
    var fields: [names.len]std.builtin.Type.StructField = undefined;
    for (names, &fields) |name, *field| field.* = .{ .name = name, .type = Color, .default_value_ptr = null, .is_comptime = false, .alignment = @alignOf(Color) };
    break :blk @Type(.{ .@"struct" = .{ .layout = .auto, .fields = &fields, .decls = &.{}, .is_tuple = false } });
};
pub const colors: Names = blk: {
    var all: Names = undefined;
    for (names, 0..) |name, i| @field(all, name) = named + i;
    break :blk all;
};
pub fn tint(n: usize) Color {
    return colors.tint_0 + @as(Color, @intCast(n % 6));
}

// --- Looks

// A typeface: one of `fonts`, a TrueType file, or embedded file contents. The
// fallback supplies characters it doesn't have, such as icons. `lower` moves
// characters down by a share of their size, to line icons up with text.
pub const Font = struct { file: ?[:0]const u8 = null, data: ?[]const u8 = null, fallback: ?*const Font = null, lower: f32 = 0 };
const mac = "/System/Library/Fonts/";
pub const fonts = struct {
    pub const montserrat = Font{}; // Built in, at 14, 16 and 24 pixels.
    pub const andale_mono = Font{ .file = mac ++ "Supplemental/Andale Mono.ttf" };
    pub const arial = Font{ .file = mac ++ "Supplemental/Arial.ttf" };
    pub const arial_bold = Font{ .file = mac ++ "Supplemental/Arial Bold.ttf" };
    pub const courier = Font{ .file = mac ++ "Supplemental/Courier New.ttf" };
    pub const tahoma_bold = Font{ .file = mac ++ "Supplemental/Tahoma Bold.ttf" };
    pub const microsoft = Font{ .file = mac ++ "Supplemental/Microsoft Sans Serif.ttf" };
    pub const monaco = Font{ .file = mac ++ "Monaco.ttf" };
    pub const comic = Font{ .file = mac ++ "Supplemental/Comic Sans MS.ttf" };
    pub const comic_bold = Font{ .file = mac ++ "Supplemental/Comic Sans MS Bold.ttf" };
};
// The contents of a PNG or JPEG, usually from @embedFile.
pub const Image = struct { data: []const u8, tile: bool = true };
pub const Border = struct { width: i32 = 1, color: Color = 0, sides: enum { all, top, bottom, left, right } = .all };
// A raised edge, lit from the top left. Swap the colors for a sunken one. The
// inner pair adds a second ring.
pub const Bevel = struct { top: Color = 0, bottom: Color = 0, width: i32 = 2, inner_top: ?Color = null, inner_bottom: ?Color = null };
pub const Outline = struct { width: i32 = 2, color: Color = 0, gap: i32 = 0 };
pub const Shadow = struct { color: Color = 0, opacity: u8 = 80, blur: i32 = 8, x: i32 = 0, y: i32 = 2, spread: i32 = 0 };
pub const TextShadow = struct { color: Color = 0, x: i32 = 1, y: i32 = 1 };
pub const Align = enum { left, center, right };
pub const Painter = *const fn (*Draw) void;

// Anything left null comes from the theme beneath.
pub const Look = struct {
    background: ?Color = null,
    background_opacity: ?u8 = null, // 0 to 255.
    gradient: ?Color = null, // The background blends down to this.
    gradient_across: ?bool = null, // Blend left to right instead.
    image: ?Image = null,
    border: ?Border = null,
    bevel: ?Bevel = null,
    outline: ?Outline = null,
    shadow: ?Shadow = null,
    radius: ?i32 = null,

    color: ?Color = null, // Of text.
    font: ?Font = null,
    size: ?i32 = null,
    text_align: ?Align = null,
    text_opacity: ?u8 = null,
    text_shadow: ?TextShadow = null,
    letter_space: ?i32 = null,
    line_space: ?i32 = null,
    underline: ?bool = null,

    pad_x: ?i32 = null,
    pad_y: ?i32 = null,
    gap: ?i32 = null,
    width: ?i32 = null, // Checkboxes, cursors and scrollbars.
    min_width: ?i32 = null,
    height: ?i32 = null,

    draw: ?Painter = null, // Paint the element yourself.
    fade: ?u16 = null, // Milliseconds to blend between states.
};
// A look that can change while the pointer or app puts the element in a state.
pub const Style = blk: {
    const look = @typeInfo(Look).@"struct".fields;
    var fields: [look.len + 4]std.builtin.Type.StructField = undefined;
    @memcpy(fields[0..look.len], look);
    for ([_][:0]const u8{ "hover", "pressed", "focused", "checked" }, fields[look.len..]) |name, *field|
        field.* = .{ .name = name, .type = Look, .default_value_ptr = &Look{}, .is_comptime = false, .alignment = @alignOf(Look) };
    break :blk @Type(.{ .@"struct" = .{ .layout = .auto, .fields = &fields, .decls = &.{}, .is_tuple = false } });
};

pub const Theme = struct {
    base: ?*const Theme = null, // What this one builds on. Otherwise the default.
    dark: ?bool = null, // Use dark title bars.
    colors: Palette = .{},

    window: Look = .{},
    container: Look = .{}, // Every row, column and grid. The four below build on it.
    group: Look = .{},
    card: Look = .{},
    page: Look = .{},
    side: Look = .{},
    bar: Look = .{},

    text: Look = .{}, // The four below build on it.
    label: Look = .{}, // Captions beside inputs and values.
    hint: Look = .{},
    heading: Look = .{},
    value: Look = .{},
    group_title: Look = .{},
    done: Style = .{}, // Added to the text of a checked item in a checklist.
    panel: Look = .{},

    button: Style = .{}, // The four below build on it.
    secondary: Style = .{},
    danger: Style = .{},
    quiet: Style = .{},
    tab: Style = .{},
    option: Style = .{},
    check: Style = .{},
    mark: Look = .{}, // The x in a checkbox.

    input: Style = .{},
    placeholder: Look = .{},
    cursor: Look = .{},
    slider: Style = .{},
    progress: Style = .{}, // The filled part of a slider.
    knob: Style = .{},
    swatch: Look = .{},
    scrollbar: Look = .{},
};
// The elements a theme can style, by field name.
pub const Element = blk: {
    var fields: []const std.builtin.Type.EnumField = &.{};
    for (@typeInfo(Theme).@"struct".fields) |f| if (f.type == Look or f.type == Style) {
        fields = fields ++ [_]std.builtin.Type.EnumField{.{ .name = f.name, .value = fields.len }};
    };
    break :blk @Type(.{ .@"enum" = .{ .tag_type = u8, .fields = fields, .decls = &.{}, .is_exhaustive = true } });
};
const elements = std.meta.tags(Element);
fn stateful(comptime element: Element) bool {
    return @FieldType(Theme, @tagName(element)) == Style;
}
fn parentOf(element: Element) ?Element {
    return switch (element) {
        .group, .card, .page, .side, .bar => .container,
        .label, .hint, .heading, .value, .group_title => .text,
        .secondary, .danger, .quiet, .tab => .button,
        else => null,
    };
}
fn partOf(element: Element) u32 {
    return switch (element) {
        .placeholder => c.LV_PART_TEXTAREA_PLACEHOLDER,
        .cursor => c.LV_PART_CURSOR,
        .progress => c.LV_PART_INDICATOR,
        .knob => c.LV_PART_KNOB,
        .scrollbar => c.LV_PART_SCROLLBAR,
        else => c.LV_PART_MAIN,
    };
}

pub const default = Theme{
    .dark = false,
    .colors = .{
        .window = 0xf5f7fc,
        .surface = 0xffffff,
        .side = 0xe6edf7,
        .bar = 0xd3deee,
        .ink = 0x1c3350,
        .muted = 0x526987,
        .accent = 0x245bc1,
        .on_accent = 0xffffff,
        .deep = 0x18385d,
        .soft = 0xd8e3f5,
        .line = 0xb4c8e6,
        .danger = 0x9b3c50,
        .track = 0xdbe4f2,
        .tint_0 = 0x245bc1,
        .tint_1 = 0x9b3c50,
        .tint_2 = 0x1f7a5c,
        .tint_3 = 0x8a5a12,
        .tint_4 = 0x6b3fa0,
        .tint_5 = 0x0f6f86,
    },
    .window = .{ .background = colors.window, .color = colors.ink, .font = fonts.montserrat, .size = 14, .pad_x = 24, .pad_y = 24, .gap = 12, .radius = 0 },
    .container = .{ .gap = 10, .radius = 5 },
    .group = .{ .background = colors.surface, .pad_x = 14, .pad_y = 14 },
    .card = .{ .background = colors.surface, .pad_x = 14, .pad_y = 14 },
    .page = .{ .background = colors.surface, .pad_x = 14, .pad_y = 14, .radius = 0 },
    .side = .{ .background = colors.side, .pad_x = 12, .pad_y = 12, .radius = 0 },
    .bar = .{ .background = colors.bar, .pad_x = 9, .pad_y = 9, .radius = 0 },
    .hint = .{ .color = colors.muted },
    .group_title = .{ .color = colors.muted },
    .heading = .{ .size = 24 },
    .value = .{ .color = colors.accent },
    .done = .{ .checked = .{ .color = colors.muted } },
    .panel = .{ .background = colors.surface, .radius = 5, .pad_x = 14, .pad_y = 14, .line_space = 5, .height = 154 },
    .button = .{ .background = colors.accent, .color = colors.on_accent, .radius = 5, .pad_x = 14, .height = 30, .pressed = .{ .background = colors.deep } },
    .secondary = .{ .background = colors.muted },
    .danger = .{ .background = colors.danger },
    .quiet = .{ .background = colors.soft, .color = colors.ink, .pad_x = 7, .pressed = .{ .background = colors.line } },
    .tab = .{ .background = colors.muted, .checked = .{ .background = colors.accent } },
    .option = .{
        .color = colors.ink,
        .radius = 5,
        .pad_x = 10,
        .height = 30,
        .checked = .{ .background = colors.accent, .color = colors.on_accent },
        .pressed = .{ .background = colors.line },
    },
    .check = .{
        .background = colors.soft,
        .color = colors.on_accent,
        .radius = 5,
        .width = 30,
        .height = 30,
        .checked = .{ .background = colors.accent },
        .pressed = .{ .background = colors.deep },
    },
    .input = .{
        .background = colors.surface,
        .radius = 5,
        .border = .{ .width = 1, .color = colors.line },
        .pad_x = 6,
        .pad_y = 5,
        .height = 30,
        .focused = .{ .border = .{ .width = 1, .color = colors.accent } },
    },
    .placeholder = .{ .color = colors.muted },
    .cursor = .{ .background = colors.accent, .width = 2 },
    .slider = .{ .background = colors.track, .radius = 5, .height = 10 },
    .progress = .{ .background = colors.accent, .radius = 5 },
    .knob = .{ .background = colors.ink, .pad_x = 5, .pad_y = 5 },
    .swatch = .{ .radius = 5, .height = 120 },
    .scrollbar = .{ .background = colors.muted, .background_opacity = 120, .radius = 3, .width = 6 },
};

// --- Compiled themes

// Higher values win when an element is in several states. The pairs keep a
// selected or focused element recognizable under the pointer.
const selectors = [_]struct { state: u32, from: ?[]const u8 }{
    .{ .state = 0, .from = null },
    .{ .state = c.LV_STATE_CHECKED, .from = "checked" },
    .{ .state = c.LV_STATE_FOCUSED, .from = "focused" },
    .{ .state = c.LV_STATE_HOVERED, .from = "hover" },
    .{ .state = c.LV_STATE_CHECKED | c.LV_STATE_HOVERED, .from = "checked" },
    .{ .state = c.LV_STATE_FOCUSED | c.LV_STATE_HOVERED, .from = "focused" },
    .{ .state = c.LV_STATE_PRESSED, .from = "pressed" },
};
const Sheet = [selectors.len]c.lv_style_t;
const Face = struct { font: Font, size: i32 };

// A named variation on an element. Made by `style`.
pub const Custom = struct { element: Element, parent: ?*const Custom, style: Style };
// Like VID's `style`: build on an element such as .button, or on another style.
pub fn style(comptime parent: anytype, comptime look: Style) Custom {
    return if (@typeInfo(@TypeOf(parent)) == .pointer)
        .{ .element = parent.element, .parent = parent, .style = look }
    else
        .{ .element = parent, .parent = null, .style = look };
}

pub const Skin = struct {
    theme: *const Theme,
    arena: std.heap.ArenaAllocator = .init(alloc),
    rgb: [names.len]Color = .{0} ** names.len,
    sheets: [elements.len]Sheet = undefined,
    faces: [elements.len]Face = undefined,
    text: [names.len]c.lv_style_t = undefined, // One style per named color, so
    fill: [names.len]c.lv_style_t = undefined, // overrides follow the theme too.
    customs: std.AutoArrayHashMapUnmanaged(*const Custom, *Sheet) = .empty,

    fn create(theme: *const Theme) *Skin {
        const self = alloc.create(Skin) catch @panic("Out of memory");
        self.* = .{ .theme = theme };
        for (&self.sheets) |*sheet| for (sheet) |*s| c.lv_style_init(s);
        for (&self.text) |*s| c.lv_style_init(s);
        for (&self.fill) |*s| c.lv_style_init(s);
        self.compile();
        return self;
    }
    fn compile(self: *Skin) void {
        _ = self.arena.reset(.retain_capacity);
        var chain_: [8]*const Theme = undefined;
        const layers = chain(self.theme, &chain_);
        for (layers) |layer| inline for (names, 0..) |name, i| {
            if (@field(layer.colors, name)) |value| self.rgb[i] = self.resolve(value);
        };
        for (&self.text, &self.fill, self.rgb) |*text, *fill, rgb| {
            c.lv_style_reset(text);
            c.lv_style_reset(fill);
            c.lv_style_set_text_color(text, c.lv_color_hex(rgb));
            c.lv_style_set_bg_color(fill, c.lv_color_hex(rgb));
            c.lv_style_set_bg_grad_dir(fill, c.LV_GRAD_DIR_NONE);
            c.lv_style_set_bg_opa(fill, 255);
        }
        inline for (elements) |element| {
            const sheet = &self.sheets[@intFromEnum(element)];
            var face: Face = if (element == .window) .{ .font = fonts.montserrat, .size = 14 } else self.faces[@intFromEnum(Element.window)];
            for (sheet) |*s| c.lv_style_reset(s);
            if (comptime parentOf(element)) |parent| for (layers) |layer| self.write(sheet, &face, @field(layer, @tagName(parent)));
            for (layers) |layer| self.write(sheet, &face, @field(layer, @tagName(element)));
            self.faces[@intFromEnum(element)] = face;
        }
        slim(&self.sheets[@intFromEnum(Element.cursor)][0]);
        for (self.customs.keys(), self.customs.values()) |custom, sheet| self.compileCustom(custom, sheet);
    }
    // LVGL's cursor covers a whole letter. Draw a narrow one as a left edge.
    fn slim(s: *c.lv_style_t) void {
        var wide: c.lv_style_value_t = undefined;
        var color: c.lv_style_value_t = undefined;
        if (c.lv_style_get_prop(s, c.LV_STYLE_WIDTH, &wide) != c.LV_STYLE_RES_FOUND or wide.num > px(3)) return;
        if (c.lv_style_get_prop(s, c.LV_STYLE_BG_COLOR, &color) != c.LV_STYLE_RES_FOUND) return;
        c.lv_style_set_bg_opa(s, 0);
        c.lv_style_set_border_side(s, c.LV_BORDER_SIDE_LEFT);
        c.lv_style_set_border_width(s, wide.num);
        c.lv_style_set_border_color(s, color.color);
        c.lv_style_set_pad_all(s, -wide.num); // Keeps the edge on the letter.
    }
    fn compileCustom(self: *Skin, custom: *const Custom, sheet: *Sheet) void {
        for (sheet) |*s| c.lv_style_reset(s);
        var face = self.faces[@intFromEnum(custom.element)];
        self.writeCustom(custom, sheet, &face);
    }
    fn writeCustom(self: *Skin, custom: *const Custom, sheet: *Sheet, face: *Face) void {
        if (custom.parent) |parent| self.writeCustom(parent, sheet, face);
        self.write(sheet, face, custom.style);
    }
    fn sheetOf(self: *Skin, custom: *const Custom) *Sheet {
        const slot = self.customs.getOrPut(alloc, custom) catch @panic("Out of memory");
        if (!slot.found_existing) {
            slot.value_ptr.* = alloc.create(Sheet) catch @panic("Out of memory");
            for (slot.value_ptr.*) |*s| c.lv_style_init(s);
            self.compileCustom(custom, slot.value_ptr.*);
        }
        return slot.value_ptr.*;
    }
    pub fn resolve(self: *const Skin, value: Color) Color {
        return if (value & named != 0) self.rgb[value - named] else value;
    }
    fn hex(self: *const Skin, value: Color) c.lv_color_t {
        return c.lv_color_hex(self.resolve(value));
    }
    fn keep(self: *Skin, value: anytype) *@TypeOf(value) {
        const ptr = self.arena.allocator().create(@TypeOf(value)) catch @panic("Out of memory");
        ptr.* = value;
        return ptr;
    }
    // Add a Look or Style over whatever the sheet already holds.
    fn write(self: *Skin, sheet: *Sheet, face: *Face, from: anytype) void {
        inline for (selectors, sheet) |selector, *s| {
            if (selector.from) |state| {
                if (@TypeOf(from) != Style) continue;
                var own = face.*;
                self.writeLook(s, &own, @field(from, state));
            } else self.writeLook(s, face, from);
        }
    }
    fn writeLook(self: *Skin, s: *c.lv_style_t, face: *Face, look: anytype) void {
        if (look.background) |v| {
            c.lv_style_set_bg_color(s, self.hex(v));
            c.lv_style_set_bg_grad_dir(s, c.LV_GRAD_DIR_NONE);
            c.lv_style_set_bg_opa(s, 255);
        }
        if (look.gradient) |v| {
            c.lv_style_set_bg_grad_color(s, self.hex(v));
            c.lv_style_set_bg_grad_dir(s, if (look.gradient_across orelse false) c.LV_GRAD_DIR_HOR else c.LV_GRAD_DIR_VER);
            c.lv_style_set_bg_opa(s, 255);
        }
        if (look.background_opacity) |v| c.lv_style_set_bg_opa(s, v);
        if (look.image) |v| {
            c.lv_style_set_bg_image_src(s, bitmap(v));
            c.lv_style_set_bg_image_tiled(s, v.tile);
        }
        if (look.border) |v| {
            c.lv_style_set_border_width(s, px(v.width));
            c.lv_style_set_border_color(s, self.hex(v.color));
            c.lv_style_set_border_side(s, sides(v));
        }
        if (look.outline) |v| {
            c.lv_style_set_outline_width(s, px(v.width));
            c.lv_style_set_outline_color(s, self.hex(v.color));
            c.lv_style_set_outline_pad(s, px(v.gap));
        }
        if (look.shadow) |v| {
            c.lv_style_set_shadow_color(s, self.hex(v.color));
            c.lv_style_set_shadow_opa(s, v.opacity);
            c.lv_style_set_shadow_width(s, px(v.blur));
            c.lv_style_set_shadow_offset_x(s, px(v.x));
            c.lv_style_set_shadow_offset_y(s, px(v.y));
            c.lv_style_set_shadow_spread(s, px(v.spread));
        }
        if (look.radius) |v| c.lv_style_set_radius(s, px(v));
        if (look.color) |v| c.lv_style_set_text_color(s, self.hex(v));
        if (look.font != null or look.size != null) {
            face.* = .{ .font = look.font orelse face.font, .size = look.size orelse face.size };
            c.lv_style_set_text_font(s, typeface(face.*));
        }
        if (look.text_align) |v| c.lv_style_set_text_align(s, switch (v) {
            .left => c.LV_TEXT_ALIGN_LEFT,
            .center => c.LV_TEXT_ALIGN_CENTER,
            .right => c.LV_TEXT_ALIGN_RIGHT,
        });
        if (look.text_opacity) |v| c.lv_style_set_text_opa(s, v);
        if (look.letter_space) |v| c.lv_style_set_text_letter_space(s, px(v));
        if (look.line_space) |v| c.lv_style_set_text_line_space(s, px(v));
        if (look.underline) |v| c.lv_style_set_text_decor(s, if (v) c.LV_TEXT_DECOR_UNDERLINE else c.LV_TEXT_DECOR_NONE);
        if (look.pad_x) |v| c.lv_style_set_pad_hor(s, px(v));
        if (look.pad_y) |v| c.lv_style_set_pad_ver(s, px(v));
        if (look.gap) |v| c.lv_style_set_pad_gap(s, px(v));
        if (look.width) |v| c.lv_style_set_width(s, px(v));
        if (look.min_width) |v| c.lv_style_set_min_width(s, px(v));
        if (look.height) |v| c.lv_style_set_height(s, px(v));
        if (look.fade) |v| {
            const fade = self.keep(@as(c.lv_style_transition_dsc_t, undefined));
            c.lv_style_transition_dsc_init(fade, &faded, c.lv_anim_path_ease_out, v, 0, null);
            c.lv_style_set_transition(s, fade);
        }
        if (look.bevel) |v| set(s, prop_bevel, self.keep(v));
        if (look.text_shadow) |v| set(s, prop_text_shadow, self.keep(v));
        if (look.draw) |v| set(s, prop_draw, v);
    }
};
const faded = [_]c.lv_style_prop_t{ c.LV_STYLE_BG_COLOR, c.LV_STYLE_BG_OPA, c.LV_STYLE_BORDER_COLOR, c.LV_STYLE_OUTLINE_COLOR, c.LV_STYLE_SHADOW_OPA, c.LV_STYLE_TEXT_COLOR, 0 };
fn sides(border: Border) c_uint {
    return switch (border.sides) {
        .all => c.LV_BORDER_SIDE_FULL,
        .top => c.LV_BORDER_SIDE_TOP,
        .bottom => c.LV_BORDER_SIDE_BOTTOM,
        .left => c.LV_BORDER_SIDE_LEFT,
        .right => c.LV_BORDER_SIDE_RIGHT,
    };
}
// Themes from the default up to this one.
fn chain(theme: *const Theme, buf: *[8]*const Theme) []const *const Theme {
    var n: usize = buf.len;
    var next: ?*const Theme = theme;
    while (next) |t| : (next = t.base) {
        if (t == &default) break;
        if (n == 1) @panic("Themes build on each other too deeply");
        n -= 1;
        buf[n] = t;
    }
    n -= 1;
    buf[n] = &default;
    return buf[n..];
}

// --- Looks LVGL doesn't have, carried as style properties of our own

var prop_draw: c.lv_style_prop_t = 0;
var prop_bevel: c.lv_style_prop_t = 0;
var prop_text_shadow: c.lv_style_prop_t = 0;
fn set(s: *c.lv_style_t, prop: c.lv_style_prop_t, value: *const anyopaque) void {
    c.lv_style_set_prop(s, prop, .{ .ptr = value });
}
fn get(comptime T: type, obj: Obj, prop: c.lv_style_prop_t) ?T {
    return @ptrCast(@alignCast(c.lv_obj_get_style_prop(obj, c.LV_PART_MAIN, prop).ptr));
}

const Opened = struct { font: Font, size: i32, face: *c.lv_font_t };
var opened: std.ArrayListUnmanaged(Opened) = .empty;
fn typeface(face: Face) *const c.lv_font_t {
    const built_in: *const c.lv_font_t = if (vid.scale == 1)
        (if (face.size >= 20) &c.lv_font_montserrat_24 else if (face.size >= 16) &c.lv_font_montserrat_16 else &c.lv_font_montserrat_14)
    else if (face.size >= 20) &c.lv_font_montserrat_48 else if (face.size >= 16) &c.lv_font_montserrat_32 else &c.lv_font_montserrat_28;
    if (face.font.file == null and face.font.data == null) return built_in;
    for (opened.items) |item| if (item.size == face.size and std.meta.eql(item.font, face.font)) return item.face;
    const data = face.font.data orelse mapped(face.font.file.?) catch |err| {
        std.debug.print("Can't open font {s}: {s}\n", .{ face.font.file.?, @errorName(err) });
        return built_in;
    };
    const fallback = if (face.font.fallback) |other| typeface(.{ .font = other.*, .size = face.size }) else built_in;
    const lower: c_int = @intFromFloat(@round(face.font.lower * @as(f32, @floatFromInt(px(face.size)))));
    const font = vid_font(data.ptr, data.len, px(face.size), lower, fallback) orelse {
        std.debug.print("Not a TrueType font: {s}\n", .{face.font.file orelse "embedded data"});
        return built_in;
    };
    opened.append(alloc, .{ .font = face.font, .size = face.size, .face = font }) catch @panic("Out of memory");
    return font;
}
var maps: std.StringHashMapUnmanaged([]const u8) = .empty;
fn mapped(path: [:0]const u8) ![]const u8 {
    if (maps.get(path)) |data| return data;
    const file = try std.fs.openFileAbsolute(path, .{});
    defer file.close();
    const data = try std.posix.mmap(null, (try file.stat()).size, std.posix.PROT.READ, .{ .TYPE = .PRIVATE }, file.handle, 0);
    try maps.put(alloc, path, data);
    return data;
}
var bitmaps: std.AutoHashMapUnmanaged([*]const u8, *const anyopaque) = .empty;
fn bitmap(image: Image) ?*const anyopaque {
    if (bitmaps.get(image.data.ptr)) |found| return found;
    var w: c_int = 0;
    var h: c_int = 0;
    const pixels = vid_decode_image(image.data.ptr, image.data.len, &w, &h) orelse {
        std.debug.print("A theme's image isn't a PNG or JPEG\n", .{});
        return null;
    };
    const dsc = vid_image(pixels, w, h, vid.scale);
    bitmaps.put(alloc, image.data.ptr, dsc) catch @panic("Out of memory");
    return dsc;
}

// --- The app's theme, and themes used by parts of it

pub var main: *Skin = undefined;
var current = rx.signal(*const Theme, &default);
var scoped: std.AutoArrayHashMapUnmanaged(*const Theme, *Skin) = .empty;

pub fn start(theme: *const Theme) void {
    prop_draw = c.lv_style_register_prop(c.LV_STYLE_PROP_FLAG_NONE);
    prop_bevel = c.lv_style_register_prop(c.LV_STYLE_PROP_FLAG_NONE);
    prop_text_shadow = c.lv_style_register_prop(c.LV_STYLE_PROP_FLAG_INHERITABLE | c.LV_STYLE_PROP_FLAG_EXT_DRAW_UPDATE);
    main = Skin.create(theme);
    current.set(theme);
    vid_dark_windows(isDark(theme));
}
fn isDark(theme: *const Theme) bool {
    var next: ?*const Theme = theme;
    while (next) |t| : (next = t.base) if (t.dark) |dark| return dark;
    return false;
}
// The app's theme. Live: functions that read it run again when it changes.
pub fn currentTheme() *const Theme {
    return current.get();
}
// Change the look of every open window. Also applies edits to a theme in a variable.
pub fn useTheme(theme: *const Theme) void {
    motion.finish(); // Or they would end on the old theme's colors.
    main.theme = theme;
    main.compile();
    if (scoped.get(theme)) |skin| skin.compile();
    vid_dark_windows(isDark(theme));
    c.lv_obj_report_style_change(null);
    current.set(theme);
}
pub fn skinFor(theme: *const Theme) *Skin {
    const slot = scoped.getOrPut(alloc, theme) catch @panic("Out of memory");
    if (!slot.found_existing) slot.value_ptr.* = Skin.create(theme);
    return slot.value_ptr.*;
}

// --- Dressing widgets

var wanted: ?*const Custom = null;
// Use a style for the next element of the kind it builds on.
pub fn styled(custom: *const Custom) void {
    wanted = custom;
}
// The waiting style, if it builds on one of these elements.
pub fn take(kinds: []const Element) ?*const Custom {
    const custom = wanted orelse return null;
    if (std.mem.indexOfScalar(Element, kinds, custom.element) == null) return null;
    wanted = null;
    return custom;
}
// Give a widget an element's look.
pub fn apply(obj: Obj, skin: *Skin, element: Element) void {
    const sheet = &skin.sheets[@intFromEnum(element)];
    switch (element) {
        inline else => |e| attachSheet(obj, sheet, partOf(e), comptime stateful(e)),
    }
    if (take(&.{element})) |custom| applyCustom(obj, skin, custom);
}
pub fn applyCustom(obj: Obj, skin: *Skin, custom: *const Custom) void {
    attachSheet(obj, skin.sheetOf(custom), partOf(custom.element), true);
}
fn attachSheet(obj: Obj, sheet: *Sheet, part: u32, states: bool) void {
    for (selectors, sheet) |selector, *s| {
        if (selector.state != 0 and !states) break;
        c.lv_obj_add_style(obj, s, part | selector.state);
    }
}
// Let a widget show painters, bevels and text shadows.
pub fn hook(obj: Obj, skin: *Skin) void {
    _ = c.lv_obj_add_event_cb(obj, Hook.event, c.LV_EVENT_ALL | c.LV_EVENT_PREPROCESS, skin);
}
pub fn textColor(obj: Obj, skin: *Skin, color: Color) void {
    if (color & named != 0) c.lv_obj_add_style(obj, &skin.text[color - named], 0) else c.lv_obj_set_style_text_color(obj, c.lv_color_hex(color), 0);
}
pub fn background(obj: Obj, skin: *Skin, color: Color) void {
    if (color & named != 0) return c.lv_obj_add_style(obj, &skin.fill[color - named], 0);
    c.lv_obj_set_style_bg_color(obj, c.lv_color_hex(color), 0);
    c.lv_obj_set_style_bg_grad_dir(obj, c.LV_GRAD_DIR_NONE, 0);
    c.lv_obj_set_style_bg_opa(obj, 255, 0);
}
// Keep a one-line label as tall as its font, whatever the theme makes that.
const one_line = c.LV_OBJ_FLAG_USER_1;
pub fn oneLine(obj: Obj) void {
    c.lv_label_set_long_mode(obj, c.LV_LABEL_LONG_MODE_DOTS);
    c.lv_obj_add_flag(obj, one_line);
    fitLine(obj);
}
fn fitLine(obj: Obj) void {
    const height = c.lv_font_get_line_height(c.lv_obj_get_style_text_font(obj, 0)) + px(2);
    if (c.lv_obj_get_style_height(obj, 0) != height) c.lv_obj_set_height(obj, height);
}

// Let children, such as a slider's knob or a shadow, stick out of a container a little.
const overhang = 14;
pub fn allowOverhang(obj: Obj) void {
    c.lv_obj_add_flag(obj, c.LV_OBJ_FLAG_OVERFLOW_VISIBLE);
    c.lv_obj_refresh_ext_draw_size(obj);
}

const Hook = struct {
    fn event(e: ?*c.lv_event_t) callconv(.c) void {
        const code = c.lv_event_get_code(e);
        switch (code) {
            c.LV_EVENT_DRAW_MAIN, c.LV_EVENT_DRAW_MAIN_END, c.LV_EVENT_COVER_CHECK, c.LV_EVENT_REFR_EXT_DRAW_SIZE, c.LV_EVENT_STYLE_CHANGED => {},
            else => return,
        }
        const obj: Obj = @ptrCast(@alignCast(c.lv_event_get_current_target(e).?));
        const skin: *Skin = @ptrCast(@alignCast(c.lv_event_get_user_data(e).?));
        const is_label = c.lv_obj_check_type(obj, &c.lv_label_class);
        switch (code) {
            c.LV_EVENT_STYLE_CHANGED => if (c.lv_obj_has_flag(obj, one_line)) fitLine(obj),
            c.LV_EVENT_COVER_CHECK => if (get(Painter, obj, prop_draw) != null) {
                // A painter may leave gaps, so draw what is behind it too.
                c.lv_event_set_cover_res(e, c.LV_COVER_RES_NOT_COVER);
                c.lv_event_stop_processing(e);
            },
            c.LV_EVENT_REFR_EXT_DRAW_SIZE => {
                if (c.lv_obj_has_flag(obj, c.LV_OBJ_FLAG_OVERFLOW_VISIBLE)) c.lv_event_set_ext_draw_size(e, px(overhang));
                if (is_label) if (get(*const TextShadow, obj, prop_text_shadow)) |shadow|
                    c.lv_event_set_ext_draw_size(e, px(@intCast(@max(@abs(shadow.x), @abs(shadow.y)) + 2)));
            },
            c.LV_EVENT_DRAW_MAIN => {
                if (get(Painter, obj, prop_draw)) |paint| {
                    var draw = Draw.init(e, obj, skin);
                    paint(&draw);
                    c.lv_event_stop_processing(e);
                } else if (is_label) castShadow(e, obj, skin);
            },
            c.LV_EVENT_DRAW_MAIN_END => if (get(*const Bevel, obj, prop_bevel)) |edge| {
                const draw = Draw.init(e, obj, skin);
                draw.bevel(0, 0, draw.width, draw.height, edge.*);
            },
            else => {},
        }
    }
    fn castShadow(e: ?*c.lv_event_t, obj: Obj, skin: *Skin) void {
        const shadow = get(*const TextShadow, obj, prop_text_shadow) orelse return;
        if (shadow.x == 0 and shadow.y == 0) return;
        var area: c.lv_area_t = undefined;
        c.lv_obj_get_content_coords(obj, &area);
        c.lv_area_move(&area, px(shadow.x), px(shadow.y));
        vid_draw_text(lv_event_get_layer(e), obj, c.lv_label_get_text(obj), null, &area, skin.hex(shadow.color), -1, c.lv_obj_get_style_width(obj, 0) == c.LV_SIZE_CONTENT, false);
    }
};

// --- Painting

// What a painter draws with. Positions are points from the element's top left,
// and drawing is clipped to the element.
pub const Draw = struct {
    width: i32,
    height: i32,
    hovered: bool,
    pressed: bool,
    focused: bool,
    checked: bool,
    value: f32 = 0, // A slider's position, from 0 to 1.
    pointer: ?c.lv_point_t = null, // While over the element. Moves redraw `ui.paint` only.
    opacity: i32,
    right: i32, // Its far edges in pixels, which may fall between points.
    bottom: i32,
    x: i32,
    y: i32,
    obj: Obj,
    owner: *anyopaque, // The Skin. Naming its type would make Theme contain itself.
    layer: ?*anyopaque,
    event: ?*c.lv_event_t,

    pub fn init(e: ?*c.lv_event_t, obj: Obj, look: *Skin) Draw {
        var bounds: c.lv_area_t = undefined;
        c.lv_obj_get_coords(obj, &bounds);
        var self = Draw{
            .width = @divTrunc(c.lv_area_get_width(&bounds), vid.scale),
            .height = @divTrunc(c.lv_area_get_height(&bounds), vid.scale),
            .right = bounds.x2,
            .bottom = bounds.y2,
            .hovered = c.lv_obj_has_state(obj, c.LV_STATE_HOVERED),
            .pressed = c.lv_obj_has_state(obj, c.LV_STATE_PRESSED),
            .focused = c.lv_obj_has_state(obj, c.LV_STATE_FOCUSED),
            .checked = c.lv_obj_has_state(obj, c.LV_STATE_CHECKED),
            .x = bounds.x1,
            .y = bounds.y1,
            .obj = obj,
            .owner = look,
            .layer = lv_event_get_layer(e),
            .event = e,
            .opacity = c.lv_obj_get_style_opa_recursive(obj, 0),
        };
        if (self.hovered) {
            var at: c.lv_point_t = undefined;
            var device = c.lv_indev_get_next(null); // Each window has one.
            while (c.lv_indev_get_display(device) != c.lv_obj_get_display(obj)) device = c.lv_indev_get_next(device);
            c.lv_indev_get_point(device, &at);
            self.pointer = .{ .x = @divFloor(at.x - bounds.x1, vid.scale), .y = @divFloor(at.y - bounds.y1, vid.scale) };
        }
        if (c.lv_obj_check_type(obj, &c.lv_slider_class)) {
            const low: f32 = @floatFromInt(c.lv_slider_get_min_value(obj));
            const high: f32 = @floatFromInt(c.lv_slider_get_max_value(obj));
            self.value = (@as(f32, @floatFromInt(c.lv_slider_get_value(obj))) - low) / (high - low);
        }
        return self;
    }
    fn skin(self: *const Draw) *Skin {
        return @ptrCast(@alignCast(self.owner));
    }
    // Paint what the element would show without a painter.
    pub fn original(self: *const Draw) void {
        _ = c.lv_obj_event_base(null, self.event);
    }
    fn area(self: *const Draw, left: i32, top: i32, w: i32, h: i32) c.lv_area_t {
        return .{
            .x1 = self.x + px(left),
            .y1 = self.y + px(top),
            .x2 = if (left + w == self.width) self.right else self.x + px(left + w) - 1,
            .y2 = if (top + h == self.height) self.bottom else self.y + px(top + h) - 1,
        };
    }
    pub fn fill(self: *const Draw, left: i32, top: i32, w: i32, h: i32, color: Color) void {
        self.box(left, top, w, h, .{ .background = color });
    }
    // A rectangle with a look: background, gradient, image, border, bevel, shadow and radius.
    pub fn box(self: *const Draw, left: i32, top: i32, w: i32, h: i32, look: Look) void {
        if (w <= 0 or h <= 0) return;
        var out = Box{ .radius = px(look.radius orelse 0), .alpha = self.opacity };
        out.opacity = look.background_opacity orelse if (look.background != null or look.gradient != null) 255 else 0;
        if (look.background) |v| out.color = self.skin().hex(v);
        if (look.gradient) |v| {
            out.gradient = self.skin().hex(v);
            out.gradient_dir = if (look.gradient_across orelse false) c.LV_GRAD_DIR_HOR else c.LV_GRAD_DIR_VER;
        }
        if (look.image) |v| {
            out.image = bitmap(v);
            out.tile = @intFromBool(v.tile);
        }
        if (look.border) |v| {
            out.border = px(v.width);
            out.border_color = self.skin().hex(v.color);
            out.border_sides = sides(v);
        }
        if (look.shadow) |v| {
            out.shadow_color = self.skin().hex(v.color);
            out.shadow_opacity = v.opacity;
            out.blur = px(v.blur);
            out.spread = px(v.spread);
            out.shadow_x = px(v.x);
            out.shadow_y = px(v.y);
        }
        const where = self.area(left, top, w, h);
        vid_draw_box(self.layer, &where, &out);
        if (look.bevel) |v| self.bevel(left, top, w, h, v);
    }
    pub fn bevel(self: *const Draw, left: i32, top: i32, w: i32, h: i32, edge: Bevel) void {
        self.ring(left, top, w, h, edge.width, edge.top, edge.bottom);
        if (edge.inner_top == null and edge.inner_bottom == null) return;
        const in = edge.width;
        self.ring(left + in, top + in, w - 2 * in, h - 2 * in, in, edge.inner_top orelse edge.top, edge.inner_bottom orelse edge.bottom);
    }
    fn ring(self: *const Draw, left: i32, top: i32, w: i32, h: i32, thick: i32, light: Color, dark: Color) void {
        var i: i32 = 0;
        while (i < thick) : (i += 1) {
            self.fill(left + i, top + i, w - 2 * i - 1, 1, light);
            self.fill(left + i, top + i, 1, h - 2 * i - 1, light);
            self.fill(left + i, top + h - 1 - i, w - 2 * i, 1, dark);
            self.fill(left + w - 1 - i, top + i, 1, h - 2 * i, dark);
        }
    }
    pub fn line(self: *const Draw, x1: i32, y1: i32, x2: i32, y2: i32, color: Color, thick: i32) void {
        vid_draw_line(self.layer, self.x + px(x1), self.y + px(y1), self.x + px(x2), self.y + px(y2), self.skin().hex(color), px(thick), self.opacity);
    }
    pub fn triangle(self: *const Draw, points: [3][2]i32, color: Color) void {
        var at: [6]c_int = undefined;
        for (points, 0..) |point, i| {
            at[2 * i] = self.x + px(point[0]);
            at[2 * i + 1] = self.y + px(point[1]);
        }
        vid_draw_triangle(self.layer, &at, self.skin().hex(color), self.opacity);
    }
    // One line of text, in the element's font unless the look names another.
    pub fn text(self: *const Draw, left: i32, top: i32, words: [:0]const u8, look: Look) void {
        const font = self.fontOf(look);
        const color = if (look.color) |v| self.skin().hex(v) else c.lv_obj_get_style_text_color(self.obj, 0);
        const x = self.x + px(left);
        const y = self.y + px(top);
        const where = c.lv_area_t{ .x1 = x, .y1 = y, .x2 = x + px(4096), .y2 = y + c.lv_font_get_line_height(font) + 1 };
        vid_draw_text(self.layer, self.obj, words.ptr, font, &where, color, @divTrunc(@as(i32, look.text_opacity orelse 255) * self.opacity, 255), true, true);
    }
    fn fontOf(self: *const Draw, look: Look) *const c.lv_font_t {
        const face = self.skin().faces[@intFromEnum(Element.window)];
        if (look.font == null and look.size == null) return c.lv_obj_get_style_text_font(self.obj, 0).?;
        return typeface(.{ .font = look.font orelse face.font, .size = look.size orelse face.size });
    }
    // How wide that text will be, for centering it.
    pub fn textWidth(self: *const Draw, words: [:0]const u8, look: Look) i32 {
        var size: c.lv_point_t = undefined;
        c.lv_text_get_size(&size, words.ptr, self.fontOf(look), c.lv_obj_get_style_text_letter_space(self.obj, 0), 0, c.LV_COORD_MAX, c.LV_TEXT_FLAG_EXPAND);
        return @divTrunc(size.x + vid.scale - 1, vid.scale);
    }
    // The text of a label, such as a heading, for painters that replace it.
    pub fn caption(self: *const Draw) [:0]const u8 {
        return if (c.lv_obj_check_type(self.obj, &c.lv_label_class)) std.mem.span(c.lv_label_get_text(self.obj)) else "";
    }
};
