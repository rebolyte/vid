const std = @import("std");
const c = @cImport({
    @cDefine("LV_CONF_INCLUDE_SIMPLE", "1");
    @cInclude("lvgl.h");
    @cInclude("raylib.h");
});
const width = 640;
const height = 640;
var pixels: [width * height * 4]u8 align(64) = undefined;
var texture: c.Texture2D = undefined;
var uploaded: usize = 0;
var mouse: c.lv_point_t = .{};
var down = false;

fn flush(display: ?*c.lv_display_t, area: [*c]const c.lv_area_t, data: [*c]u8) callconv(.c) void {
    defer c.lv_display_flush_ready(display);
    const w = area.*.x2 - area.*.x1 + 1;
    const h = area.*.y2 - area.*.y1 + 1;
    // LVGL partial buffers are packed XRGB8888. Raylib expects RGBA bytes.
    const n: usize = @intCast(w * h);
    for (0..n) |i| {
        const channel = data[i * 4];
        data[i * 4] = data[i * 4 + 2];
        data[i * 4 + 2] = channel;
        data[i * 4 + 3] = 255;
    }
    c.UpdateTextureRec(texture, .{ .x = @floatFromInt(area.*.x1), .y = @floatFromInt(area.*.y1), .width = @floatFromInt(w), .height = @floatFromInt(h) }, data);
    uploaded += n;
}

fn read(_: ?*c.lv_indev_t, data: [*c]c.lv_indev_data_t) callconv(.c) void {
    data.*.point = mouse;
    data.*.state = if (down) c.LV_INDEV_STATE_PRESSED else c.LV_INDEV_STATE_RELEASED;
}

const Obj = *c.lv_obj_t;
const Kind = enum { label, button, field, panel };
const Node = struct {
    key: u64,
    name: []const u8,
    kind: Kind,
    obj: Obj,
    used: bool = true,
    bg: u32 = 0,
    fg: u32 = 0,
};
var nodes: [96]?Node = .{null} ** 96;
var rootObj: Obj = undefined;
var device: ?*c.lv_indev_t = null;
var pending: ?Obj = null;
var key: u64 = 0;
var rowIndex: i32 = 0;
var tabX: i32 = 0;
var editor: Obj = undefined;
var submit = false;
var changed = false;
var updateFn: *const fn () void = undefined;
const ink = 0x182943;
const blue = 0x215dce;
const muted = 0x586d86;
const paper = 0xf5f7fc;
const white = 0xffffff;

fn find(id: u64, name: []const u8) ?*Node {
    for (&nodes) |*slot| if (slot.*) |*n| {
        if (n.key == id and std.mem.eql(u8, n.name, name)) return n;
    };
    return null;
}
fn clicked(e: ?*c.lv_event_t) callconv(.c) void {
    pending = @ptrCast(@alignCast(c.lv_event_get_user_data(e)));
}
fn node(name: []const u8, kind: Kind, x: i32, y: i32, w: i32, h: i32) *Node {
    if (find(key, name)) |n| {
        n.used = true;
        if (c.lv_obj_get_x(n.obj) != x or c.lv_obj_get_y(n.obj) != y) c.lv_obj_set_pos(n.obj, x, y);
        return n;
    }
    for (&nodes) |*slot| if (slot.* == null) {
        const obj = (switch (kind) {
            .label => c.lv_label_create(rootObj),
            .button => c.lv_button_create(rootObj),
            .field => c.lv_textarea_create(rootObj),
            .panel => c.lv_obj_create(rootObj),
        }) orelse @panic("LVGL allocation");
        slot.* = .{ .key = key, .name = name, .kind = kind, .obj = obj };
        c.lv_obj_remove_flag(obj, c.LV_OBJ_FLAG_SCROLLABLE);
        c.lv_obj_set_style_text_font(obj, &c.lv_font_montserrat_16, 0);
        if (kind == .field) {
            editor = obj;
            c.lv_textarea_set_one_line(obj, true);
            c.lv_textarea_set_max_length(obj, 64);
            c.lv_obj_set_style_pad_all(obj, 12, 0);
            c.lv_obj_set_style_border_width(obj, 1, 0);
            c.lv_obj_set_style_border_color(obj, c.lv_color_hex(0xb6c8e5), 0);
            c.lv_obj_set_style_bg_color(obj, c.lv_color_hex(blue), c.LV_PART_CURSOR);
            c.lv_obj_set_style_bg_opa(obj, 255, c.LV_PART_CURSOR);
            c.lv_obj_set_style_width(obj, 2, c.LV_PART_CURSOR);
            c.lv_obj_set_style_text_color(obj, c.lv_color_hex(muted), c.LV_PART_TEXTAREA_PLACEHOLDER);
            c.lv_textarea_set_text(obj, "");
            _ = c.lv_obj_add_event_cb(obj, edited, c.LV_EVENT_VALUE_CHANGED, null);
        }
        c.lv_obj_set_size(obj, w, h);
        c.lv_obj_set_pos(obj, x, y);
        if (kind != .label) {
            c.lv_obj_set_style_radius(obj, 9, 0);
            c.lv_obj_set_style_bg_opa(obj, 255, 0);
        }
        if (kind == .button) {
            c.lv_obj_set_style_bg_opa(obj, 165, c.LV_STATE_PRESSED);
            const label = c.lv_label_create(obj);
            c.lv_obj_center(label);
            _ = c.lv_obj_add_event_cb(obj, clicked, c.LV_EVENT_CLICKED, obj);
        }
        if (kind == .panel) c.lv_obj_remove_flag(obj, c.LV_OBJ_FLAG_CLICKABLE);
        return &slot.*.?;
    };
    @panic("Too many visible widgets");
}
fn paint(n: *Node, bg: u32, fg: u32) void {
    if (n.bg != bg) {
        n.bg = bg;
        c.lv_obj_set_style_bg_color(n.obj, c.lv_color_hex(bg), 0);
    }
    if (n.fg != fg) {
        n.fg = fg;
        c.lv_obj_set_style_text_color(n.obj, c.lv_color_hex(fg), 0);
    }
}
fn caption(n: *Node, s: []const u8) void {
    const obj = if (n.kind == .button) c.lv_obj_get_child(n.obj, 0).? else n.obj;
    if (!std.mem.eql(u8, std.mem.span(c.lv_label_get_text(obj)), s)) {
        var buf: [256]u8 = undefined;
        c.lv_label_set_text(obj, (std.fmt.bufPrintZ(&buf, "{s}", .{s}) catch unreachable).ptr);
    }
}
pub fn heading(title: []const u8, comptime fmt: []const u8, args: anytype) void {
    const n = node("heading", .label, 28, 24, 300, 36);
    if (n.fg == 0) c.lv_obj_set_style_text_font(n.obj, &c.lv_font_montserrat_24, 0);
    paint(n, 0, ink);
    caption(n, title);
    const count = node("count", .label, 410, 31, 202, 28);
    if (count.fg == 0) c.lv_obj_set_style_text_align(count.obj, c.LV_TEXT_ALIGN_RIGHT, 0);
    paint(count, 0, muted);
    var buf: [80]u8 = undefined;
    caption(count, std.fmt.bufPrint(&buf, fmt, args) catch unreachable);
}
pub const Field = struct {
    buf: [65]u8 = .{0} ** 65,
    pub fn value(self: *const Field) []const u8 {
        return std.mem.sliceTo(&self.buf, 0);
    }
    pub fn clear(self: *Field) void {
        self.buf[0] = 0;
    }
};
var bound: *Field = undefined;
fn edited(_: ?*c.lv_event_t) callconv(.c) void {
    const s = std.mem.span(c.lv_textarea_get_text(editor));
    if (s.len > 64) return;
    @memcpy(bound.buf[0..s.len], s);
    bound.buf[s.len] = 0;
    changed = true;
}
pub fn input(field: *Field, placeholder: [:0]const u8) bool {
    bound = field;
    const n = node("input", .field, 28, 72, 478, 46);
    if (n.fg == 0) c.lv_textarea_set_placeholder_text(editor, placeholder.ptr);
    paint(n, white, ink);
    if (!std.mem.eql(u8, field.value(), std.mem.span(c.lv_textarea_get_text(editor)))) c.lv_textarea_set_text(editor, &field.buf);
    return submit;
}
fn control(name: []const u8, title: []const u8, x: i32, y: i32, w: i32, h: i32, bg: u32, fg: u32) bool {
    const n = node(name, .button, x, y, w, h);
    paint(n, bg, fg);
    caption(n, title);
    return n.obj == pending;
}
pub fn tabs(selection: anytype, comptime titles: []const []const u8) bool {
    var selected = false;
    inline for (std.meta.tags(@TypeOf(selection.*)), titles) |tag, title| {
        if (tab(title, selection.* == tag)) {
            selection.* = tag;
            selected = true;
        }
    }
    return selected;
}
fn tab(title: []const u8, selected: bool) bool {
    defer tabX += 94;
    return control(title, title, tabX, 134, 86, 34, if (selected) 0xdbe8ff else paper, if (selected) blue else muted);
}
pub fn row(id: u64) void {
    key = id;
    const panel = node("panel", .panel, 28, rowY(), 584, 56);
    paint(panel, white, ink);
}
fn rowY() i32 {
    return 184 + rowIndex * 62;
}
pub fn end() void {
    key = 0;
    rowIndex += 1;
}
pub fn check(value: *bool) bool {
    if (control("check", if (value.*) "x" else "", 42, rowY() + 15, 26, 26, if (value.*) blue else 0xdce5f3, white)) {
        value.* = !value.*;
        return true;
    }
    return false;
}
pub fn text(s: []const u8, done: bool) void {
    var size: c.lv_point_t = undefined;
    var buf: [65]u8 = undefined;
    const title = std.fmt.bufPrintZ(&buf, "{s}", .{s}) catch unreachable;
    c.lv_text_get_size(&size, title.ptr, &c.lv_font_montserrat_16, 0, 0, 418, 0);
    const n = node("task", .label, 84, rowY() + @max(0, @divTrunc(56 - size.y, 2)), 418, 56);
    paint(n, 0, if (done) muted else ink);
    caption(n, s);
}
pub fn button(title: []const u8, role: enum { primary, toolbar, back, forward, danger, warning }) bool {
    return switch (role) {
        .primary => control(title, title, 518, 72, 94, 46, blue, white),
        .danger => control(title, title, 518, rowY() + 10, 82, 36, white, 0xb33743),
        .warning => control("retry", title, 225, 605, 190, 30, 0xffe4e5, 0xb33743),
        .toolbar => control(title, title, 476, 134, 136, 34, paper, muted),
        .back, .forward => control(title, title, if (role == .forward) 502 else 28, 566, 110, 34, white, blue),
    };
}
pub fn empty(s: []const u8) void {
    const n = node("empty", .label, 28, 316, 584, 36);
    if (n.fg == 0) c.lv_obj_set_style_text_align(n.obj, c.LV_TEXT_ALIGN_CENTER, 0);
    paint(n, 0, muted);
    caption(n, s);
}
pub fn status(comptime fmt: []const u8, args: anytype) void {
    const n = node("page", .label, 218, 573, 204, 28);
    if (n.fg == 0) c.lv_obj_set_style_text_align(n.obj, c.LV_TEXT_ALIGN_CENTER, 0);
    paint(n, 0, muted);
    var buf: [80]u8 = undefined;
    caption(n, std.fmt.bufPrint(&buf, fmt, args) catch unreachable);
}
fn reconcile(view: fn () void) void {
    for (&nodes) |*slot| if (slot.*) |*n| {
        n.used = false;
    };
    rowIndex = 0;
    tabX = 28;
    key = 0;
    view();
}
fn update(app: type) void {
    const event = pending != null or submit;
    if (event) {
        reconcile(app.view);
        pending = null;
        submit = false;
        app.effect();
    }
    reconcile(app.view);
    for (&nodes) |*slot| if (slot.*) |n| {
        if (!n.used) {
            c.lv_obj_delete(n.obj);
            slot.* = null;
        }
    };
    changed = false;
}
fn insert(ch: u32) void {
    if (ch >= 32 and ch < 127) c.lv_textarea_add_char(editor, ch);
}
fn keyboard() void {
    const command = c.IsKeyDown(c.KEY_LEFT_SUPER) or c.IsKeyDown(c.KEY_RIGHT_SUPER) or c.IsKeyDown(c.KEY_LEFT_CONTROL);
    if (command and c.IsKeyPressed(c.KEY_V)) {
        if (c.GetClipboardText()) |p| for (std.mem.span(p)) |ch| insert(ch);
    }
    while (true) {
        const ch = c.GetCharPressed();
        if (ch == 0) break;
        if (!command) insert(@intCast(ch));
    }
    if (c.IsKeyPressed(c.KEY_BACKSPACE) or c.IsKeyPressedRepeat(c.KEY_BACKSPACE)) c.lv_textarea_delete_char(editor);
    if (c.IsKeyPressed(c.KEY_DELETE)) c.lv_textarea_delete_char_forward(editor);
    if (c.IsKeyPressed(c.KEY_LEFT) or c.IsKeyPressedRepeat(c.KEY_LEFT)) c.lv_textarea_cursor_left(editor);
    if (c.IsKeyPressed(c.KEY_RIGHT) or c.IsKeyPressedRepeat(c.KEY_RIGHT)) c.lv_textarea_cursor_right(editor);
    submit = c.IsKeyPressed(c.KEY_ENTER) or c.IsKeyPressed(c.KEY_KP_ENTER);
}
fn render(display: ?*c.lv_display_t) void {
    uploaded = 0;
    c.lv_refr_now(display);
    c.BeginDrawing();
    c.DrawTexture(texture, 0, 0, .{ .r = 255, .g = 255, .b = 255, .a = 255 });
    c.EndDrawing();
}

pub fn run(app: type, testFn: fn ([]const u8) anyerror!void) !void {
    const scenario = std.posix.getenv("VID_TODO_TEST");
    const testing = scenario != null;
    c.SetTraceLogLevel(c.LOG_ERROR);
    c.SetConfigFlags(if (testing) c.FLAG_WINDOW_HIDDEN else c.FLAG_WINDOW_HIGHDPI);
    c.InitWindow(width, height, "VID • My tasks");
    if (!c.IsWindowReady()) return error.WindowFailed;
    defer c.CloseWindow();
    texture = c.LoadTextureFromImage(.{ .width = width, .height = height, .mipmaps = 1, .format = c.PIXELFORMAT_UNCOMPRESSED_R8G8B8A8, .data = &pixels });
    defer c.UnloadTexture(texture);
    c.lv_init();
    defer c.lv_deinit();
    const display = c.lv_display_create(width, height);
    c.lv_display_set_buffers(display, &pixels, null, pixels.len, c.LV_DISPLAY_RENDER_MODE_PARTIAL);
    c.lv_display_set_flush_cb(display, flush);
    device = c.lv_indev_create();
    c.lv_indev_set_type(device, c.LV_INDEV_TYPE_POINTER);
    c.lv_indev_set_read_cb(device, read);
    const root = c.lv_screen_active();
    c.lv_obj_set_style_bg_color(root, c.lv_color_hex(0xf5f7fc), 0);
    c.lv_obj_set_style_bg_opa(root, 255, 0);
    rootObj = root.?;
    updateFn = &struct {
        fn refresh() void {
            update(app);
        }
    }.refresh;
    updateFn();
    if (scenario) |s| {
        render(display);
        updateFn();
        render(display);
        if (uploaded != 0) return error.RedrewUnchangedTree;
        try testFn(s);
        return;
    }
    c.EnableEventWaiting();
    while (!c.WindowShouldClose()) {
        render(display);
        mouse = .{ .x = c.GetMouseX(), .y = c.GetMouseY() };
        down = c.IsMouseButtonDown(c.MOUSE_BUTTON_LEFT);
        c.lv_tick_inc(@intFromFloat(c.GetFrameTime() * 1000));
        c.lv_indev_read(device);
        keyboard();
        if (changed or pending != null or submit) updateFn();
    }
}
pub fn widget(id: u64, name: []const u8) !Obj {
    return (find(id, name) orelse return error.MissingWidget).obj;
}
pub fn expect(id: u64, name: []const u8, want: []const u8) !void {
    const actual = std.mem.span(c.lv_label_get_text(try widget(id, name)));
    if (!std.mem.eql(u8, actual, want)) {
        std.debug.print("Expected {s}, got {s}\n", .{ want, actual });
        return error.WrongLabel;
    }
}
pub fn typeText(s: []const u8, enter: bool) void {
    for (s) |ch| insert(ch);
    submit = enter;
    updateFn();
    render(null);
}
pub fn click(id: u64, name: []const u8) !void {
    const obj = try widget(id, name);
    var box: c.lv_area_t = undefined;
    c.lv_obj_get_coords(obj, &box);
    mouse = .{ .x = @divTrunc(box.x1 + box.x2, 2), .y = @divTrunc(box.y1 + box.y2, 2) };
    down = true;
    c.lv_indev_read(device);
    render(null);
    down = false;
    c.lv_indev_read(device);
    if (pending != obj) {
        std.debug.print("Click failed: {s}\n", .{name});
        return error.ClickFailed;
    }
    updateFn();
    render(null);
}
