const std = @import("std");
const rx = @import("signals.zig");
pub const c = @cImport({
    @cDefine("LV_CONF_INCLUDE_SIMPLE", "1");
    @cInclude("lvgl.h");
    @cDefine("SDL_MAIN_HANDLED", "1");
    @cInclude("SDL.h");
});
const Obj = *c.lv_obj_t;

// Apps measure in points. LVGL measures in pixels, and Retina screens have two
// to a point. Set once, before the first window opens.
pub var scale: i32 = 1;
pub fn px(points: i32) i32 {
    return points * scale;
}
pub const Mode = enum { full, diff, subscribed };
pub var mode: Mode = .subscribed;
pub var visits: usize = 0;
pub var writes: usize = 0;

// The state is owned by the app. Components own and release their links.
pub fn Binding(comptime T: type) type {
    return struct {
        const Self = @This();
        signal: *rx.Signal(T),
        apply: *const fn (*Self, T) void,
        link: rx.Subscription = .{ .notify = notify },

        fn notify(link: *rx.Subscription) void {
            const self: *Self = @fieldParentPtr("link", link);
            self.sync();
        }
        pub fn sync(self: *Self) void {
            self.apply(self, self.signal.peek());
        }
        pub fn mount(self: *Self) void {
            self.signal.subscribe(&self.link);
            self.sync();
        }
        pub fn dispose(self: *Self) void {
            self.link.dispose();
        }
    };
}

pub const Text = struct {
    buf: [256]u8 = .{0} ** 256,
    pub fn from(s: []const u8) Text {
        var t = Text{};
        const n = @min(s.len, t.buf.len - 1);
        @memcpy(t.buf[0..n], s[0..n]);
        return t;
    }
    pub fn slice(self: *const Text) []const u8 {
        return std.mem.sliceTo(&self.buf, 0);
    }
};
pub const TextState = rx.Signal(Text);
pub fn textState(initial: []const u8) TextState {
    return rx.signal(Text, Text.from(initial));
}

const Cell = struct {
    obj: Obj,
    editable: bool,
    binding: Binding(Text),
    fn read(self: *const Cell) []const u8 {
        return std.mem.span(if (self.editable) c.lv_textarea_get_text(self.obj) else c.lv_label_get_text(self.obj));
    }
    fn sync(binding: *Binding(Text), value: Text) void {
        const self: *Cell = @fieldParentPtr("binding", binding);
        visits += 1;
        if (std.mem.eql(u8, self.read(), value.slice())) return;
        writes += 1;
        if (self.editable) c.lv_textarea_set_text(self.obj, &value.buf) else c.lv_label_set_text(self.obj, &value.buf);
    }
};
pub const Action = struct {
    target: *TextState,
    run: *const fn (*TextState) void,
};
pub fn clear(state: *TextState) Action {
    return .{ .target = state, .run = struct {
        fn reset(s: *TextState) void {
            s.set(.{});
        }
    }.reset };
}
const Button = struct { obj: Obj, action: Action };
var cells: [320]Cell = undefined;
var buttons: [64]Button = undefined;
var editors: [64]*Cell = undefined;
var nCells: usize = 0;
var nButtons: usize = 0;
var nEditors: usize = 0;
var focused: ?*Cell = null;
var origin: i32 = 0;
var x: i32 = 0;
var y: i32 = 0;
var spacing: i32 = 0;
var rows: i32 = 0;
var inputWidth: i32 = 0;
var outputWidth: i32 = 0;
var buttonWidth: i32 = 0;
const ink = 0x182e48;
const blue = 0x275eb3;
const white = 0xffffff;

pub const Layout = struct { left: i32, top: i32, pitch: i32, input_width: i32, output_width: i32, button_width: i32 };
pub fn layout(opts: Layout) void {
    origin = opts.left;
    y = opts.top;
    spacing = opts.pitch;
    inputWidth = opts.input_width;
    outputWidth = opts.output_width;
    buttonWidth = opts.button_width;
}
pub fn place(obj: Obj, left: i32, top: i32, w: i32, h: i32) void {
    c.lv_obj_set_pos(obj, left, top);
    c.lv_obj_set_size(obj, w, h);
    c.lv_obj_set_style_text_font(obj, &c.lv_font_montserrat_14, 0);
    c.lv_obj_set_style_text_color(obj, c.lv_color_hex(ink), 0);
}
pub fn surface(obj: Obj, bg: u32) void {
    c.lv_obj_set_style_radius(obj, 5, 0);
    c.lv_obj_set_style_bg_opa(obj, 255, 0);
    c.lv_obj_set_style_bg_color(obj, c.lv_color_hex(bg), 0);
}
pub fn label(s: [:0]const u8, left: i32, top: i32, w: i32) Obj {
    const obj = c.lv_label_create(c.lv_screen_active()).?;
    place(obj, left, top, w, 24);
    c.lv_label_set_text(obj, s.ptr);
    return obj;
}
pub fn row(number: usize) void {
    if (rows != 0) y += spacing;
    rows += 1;
    x = origin;
    var buf: [24]u8 = undefined;
    const n = label(std.fmt.bufPrintZ(&buf, "{d:0>2}", .{number}) catch unreachable, x, y + 5, 30);
    c.lv_obj_set_style_text_color(n, c.lv_color_hex(0x637993), 0);
    x += 32;
}
fn focus(cell: *Cell) void {
    if (focused) |old| {
        if (old == cell) return;
        c.lv_obj_set_style_bg_opa(old.obj, 0, c.LV_PART_CURSOR);
        c.lv_obj_set_style_border_color(old.obj, c.lv_color_hex(0xb4c8e6), 0);
    }
    focused = cell;
    c.lv_obj_set_style_bg_opa(cell.obj, 255, c.LV_PART_CURSOR);
    c.lv_obj_set_style_border_color(cell.obj, c.lv_color_hex(blue), 0);
}
fn select(e: ?*c.lv_event_t) callconv(.c) void {
    focus(@ptrCast(@alignCast(c.lv_event_get_user_data(e).?)));
}
fn edited(e: ?*c.lv_event_t) callconv(.c) void {
    const cell: *Cell = @ptrCast(@alignCast(c.lv_event_get_user_data(e).?));
    cell.binding.signal.set(Text.from(cell.read()));
}
fn add(obj: Obj, s: *TextState, editable: bool) *Cell {
    if (nCells == cells.len) @panic("VID field capacity");
    const cell = &cells[nCells];
    nCells += 1;
    cell.* = .{ .obj = obj, .editable = editable, .binding = .{ .signal = s, .apply = Cell.sync } };
    cell.binding.mount();
    return cell;
}
pub fn input(s: *TextState) void {
    _ = fieldAt(s, x, y, inputWidth, 32);
    x += inputWidth + 10;
}
pub fn fieldAt(s: *TextState, left: i32, top: i32, w: i32, limit: u32) Obj {
    const obj = c.lv_textarea_create(c.lv_screen_active()).?;
    c.lv_textarea_set_one_line(obj, true);
    c.lv_textarea_set_max_length(obj, @min(255, limit));
    c.lv_textarea_set_text(obj, "");
    place(obj, left, top, w, 26);
    surface(obj, white);
    c.lv_obj_set_style_pad_hor(obj, 6, 0);
    c.lv_obj_set_style_pad_ver(obj, 4, 0);
    c.lv_obj_set_style_border_width(obj, 1, 0);
    c.lv_obj_set_style_border_color(obj, c.lv_color_hex(0xb4c8e6), 0);
    c.lv_obj_set_style_bg_color(obj, c.lv_color_hex(blue), c.LV_PART_CURSOR);
    c.lv_obj_set_style_width(obj, 2, c.LV_PART_CURSOR);
    const cell = add(obj, s, true);
    if (nEditors == editors.len) @panic("VID input capacity");
    editors[nEditors] = cell;
    nEditors += 1;
    _ = c.lv_obj_add_event_cb(obj, select, c.LV_EVENT_PRESSED, cell);
    _ = c.lv_obj_add_event_cb(obj, edited, c.LV_EVENT_VALUE_CHANGED, cell);
    if (focused == null) focus(cell);
    return obj;
}
pub fn bindLabel(obj: Obj, s: *TextState) void {
    _ = add(obj, s, false);
}
pub fn hasEditor() bool {
    return focused != null;
}
pub fn output(s: *TextState) void {
    const obj = label("", x, y, outputWidth);
    surface(obj, if (@mod(rows, 2) == 1) white else 0xe6edf7);
    c.lv_obj_set_style_pad_hor(obj, 5, 0);
    c.lv_obj_set_style_pad_ver(obj, 5, 0);
    c.lv_obj_set_height(obj, 26);
    c.lv_label_set_long_mode(obj, c.LV_LABEL_LONG_MODE_CLIP);
    _ = add(obj, s, false);
    x += outputWidth + 5;
}
fn clicked(e: ?*c.lv_event_t) callconv(.c) void {
    const b: *Button = @ptrCast(@alignCast(c.lv_event_get_user_data(e).?));
    b.action.run(b.action.target);
}
pub fn button(title: [:0]const u8, action: Action) void {
    if (nButtons == buttons.len) @panic("VID button capacity");
    const obj = c.lv_button_create(c.lv_screen_active()).?;
    place(obj, x + 5, y, buttonWidth, 26);
    surface(obj, blue);
    c.lv_obj_set_style_bg_color(obj, c.lv_color_hex(0x123a85), c.LV_STATE_PRESSED);
    c.lv_obj_set_style_text_color(obj, c.lv_color_hex(white), 0);
    const caption = c.lv_label_create(obj).?;
    c.lv_label_set_text(caption, title.ptr);
    c.lv_obj_center(caption);
    const b = &buttons[nButtons];
    nButtons += 1;
    b.* = .{ .obj = obj, .action = action };
    _ = c.lv_obj_add_event_cb(obj, clicked, c.LV_EVENT_CLICKED, b);
    x += buttonWidth + 10;
}
pub fn setMode(next: Mode) void {
    mode = next;
    for (cells[0..nCells]) |*cell| {
        cell.binding.dispose();
        if (next == .subscribed) cell.binding.mount() else cell.binding.sync();
    }
}
pub fn commit() void {
    if (mode != .subscribed) for (cells[0..nCells]) |*cell| cell.binding.sync();
    if (mode == .full) c.lv_obj_invalidate(c.lv_screen_active());
}
pub fn unmount() void {
    for (cells[0..nCells]) |*cell| cell.binding.dispose();
    focused = null;
    nCells = 0;
    nEditors = 0;
    nButtons = 0;
    rows = 0;
}
pub fn editor() Obj {
    return focused.?.obj;
}
pub fn nextInput(reverse: bool) void {
    for (editors[0..nEditors], 0..) |cell, i| if (cell == focused) {
        focus(editors[(i + if (reverse) nEditors - 1 else @as(usize, 1)) % nEditors]);
        return;
    };
}
pub fn inputAt(i: usize) Obj {
    return editors[i].obj;
}
pub fn buttonAt(i: usize) Obj {
    return buttons[i].obj;
}
pub fn valueAt(i: usize) []const u8 {
    return cells[i].read();
}
