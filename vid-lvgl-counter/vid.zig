const std = @import("std");
const c = @cImport({
    @cDefine("LV_CONF_INCLUDE_SIMPLE", "1");
    @cInclude("lvgl.h");
    @cInclude("raylib.h");
});
const width = 360;
const height = 200;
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
        const blue = data[i * 4];
        data[i * 4] = data[i * 4 + 2];
        data[i * 4 + 2] = blue;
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
const Layout = struct { gap: u16 = 0, center: bool = false };
const Kind = enum { column, row, text, button };
const Node = struct { kind: Kind, obj: Obj, parent: Obj, options: Layout };
var nodes: [128]Node = undefined;
var stack: [32]Obj = undefined;
var depth: usize = 0;
var cursor: usize = 0;
var mounted = false;
var total: usize = 0;
var pending: ?Obj = null;

// Stable declaration order supplies identity for this fixed-tree prototype.
fn slot(kind: Kind, options: Layout) *Node {
    if (cursor >= nodes.len) @panic("VID node limit");
    const node = &nodes[cursor];
    cursor += 1;
    const parent = stack[depth];
    if (mounted) {
        if (cursor > total or node.kind != kind or node.parent != parent or !std.meta.eql(node.options, options))
            @panic("VID expects stable layout");
    } else {
        const obj = switch (kind) {
            .column, .row => c.lv_obj_create(parent),
            .text => c.lv_label_create(parent),
            .button => c.lv_button_create(parent),
        };
        node.* = .{ .obj = obj orelse @panic("LVGL allocation"), .parent = parent, .kind = kind, .options = options };
    }
    return node;
}

pub fn column(options: Layout) void {
    begin(.column, options);
}
pub fn row(options: Layout) void {
    begin(.row, options);
}
pub fn end() void {
    if (depth == 0) @panic("Unmatched end");
    depth -= 1;
}
fn begin(kind: Kind, options: Layout) void {
    const obj = slot(kind, options).obj;
    if (!mounted) {
        if (depth == 0) c.lv_obj_set_size(obj, width, height) else c.lv_obj_set_size(obj, c.LV_SIZE_CONTENT, c.LV_SIZE_CONTENT);
        c.lv_obj_set_flex_flow(obj, if (kind == .column) c.LV_FLEX_FLOW_COLUMN else c.LV_FLEX_FLOW_ROW);
        c.lv_obj_set_style_pad_gap(obj, options.gap, 0);
        if (options.center) c.lv_obj_set_flex_align(obj, c.LV_FLEX_ALIGN_CENTER, c.LV_FLEX_ALIGN_CENTER, c.LV_FLEX_ALIGN_CENTER);
    }
    if (depth + 1 >= stack.len) @panic("VID nesting limit");
    depth += 1;
    stack[depth] = obj;
}

fn content(obj: Obj) []const u8 {
    return std.mem.span(c.lv_label_get_text(obj));
}
pub fn text(comptime fmt: []const u8, args: anytype) void {
    const obj = slot(.text, .{}).obj;
    if (!mounted) {
        c.lv_obj_set_style_text_font(obj, &c.lv_font_montserrat_24, 0);
        c.lv_obj_set_style_text_color(obj, c.lv_color_hex(0x17223d), 0);
    }
    var buf: [512]u8 = undefined;
    const value = std.fmt.bufPrintZ(&buf, fmt, args) catch @panic("Label too long");
    if (!std.mem.eql(u8, content(obj), value)) c.lv_label_set_text(obj, value.ptr);
}
fn clicked(e: ?*c.lv_event_t) callconv(.c) void {
    pending = @ptrCast(@alignCast(c.lv_event_get_user_data(e)));
}
pub fn button(title: []const u8) bool {
    const obj = slot(.button, .{}).obj;
    if (!mounted) {
        c.lv_obj_set_size(obj, c.LV_SIZE_CONTENT, c.LV_SIZE_CONTENT);
        c.lv_obj_set_style_pad_hor(obj, 16, 0);
        c.lv_obj_set_style_pad_ver(obj, 9, 0);
        c.lv_obj_set_style_radius(obj, 8, 0);
        c.lv_obj_set_style_bg_opa(obj, 255, 0);
        c.lv_obj_set_style_bg_color(obj, c.lv_color_hex(0x2858be), 0);
        c.lv_obj_set_style_bg_color(obj, c.lv_color_hex(0x153987), c.LV_STATE_PRESSED);
        c.lv_obj_set_style_text_font(obj, &c.lv_font_montserrat_16, 0);
        c.lv_obj_set_style_text_color(obj, c.lv_color_hex(0xffffff), 0);
        _ = c.lv_label_create(obj);
        _ = c.lv_obj_add_event_cb(obj, clicked, c.LV_EVENT_CLICKED, obj);
    }
    const label = c.lv_obj_get_child(obj, 0).?;
    if (!std.mem.eql(u8, content(label), title)) {
        var buf: [512]u8 = undefined;
        const value = std.fmt.bufPrintZ(&buf, "{s}", .{title}) catch @panic("Button title too long");
        c.lv_label_set_text(label, value.ptr);
    }
    return pending == obj;
}
fn update(view: fn () void) void {
    cursor = 0;
    view();
    if (depth != 0 or (mounted and cursor != total)) @panic("Unbalanced or changing VID tree");
    total = cursor;
    mounted = true;
    if (pending != null) {
        pending = null;
        update(view);
    }
}
fn find(title: ?[]const u8) !Obj {
    for (nodes[0..total]) |n| {
        if (title) |s| {
            if (n.kind == .button and std.mem.eql(u8, content(c.lv_obj_get_child(n.obj, 0).?), s)) return n.obj;
        } else if (n.kind == .text) return n.obj;
    }
    return error.MissingWidget;
}
fn render(display: ?*c.lv_display_t) void {
    uploaded = 0;
    c.lv_refr_now(display);
    c.BeginDrawing();
    c.DrawTexture(texture, 0, 0, .{ .r = 255, .g = 255, .b = 255, .a = 255 });
    c.EndDrawing();
}

pub fn run(view: fn () void, clicks: []const []const u8) !void {
    const testing = std.posix.getenv("VID_COUNTER_TEST") != null;
    c.SetTraceLogLevel(c.LOG_ERROR);
    c.SetConfigFlags(if (testing) c.FLAG_WINDOW_HIDDEN else c.FLAG_WINDOW_HIGHDPI);
    c.InitWindow(width, height, "VID • Option D + LVGL");
    if (!c.IsWindowReady()) return error.WindowFailed;
    defer c.CloseWindow();
    texture = c.LoadTextureFromImage(.{ .width = width, .height = height, .mipmaps = 1, .format = c.PIXELFORMAT_UNCOMPRESSED_R8G8B8A8, .data = &pixels });
    defer c.UnloadTexture(texture);
    c.lv_init();
    defer c.lv_deinit();
    const display = c.lv_display_create(width, height);
    c.lv_display_set_buffers(display, &pixels, null, pixels.len, c.LV_DISPLAY_RENDER_MODE_PARTIAL);
    c.lv_display_set_flush_cb(display, flush);
    const input = c.lv_indev_create();
    c.lv_indev_set_type(input, c.LV_INDEV_TYPE_POINTER);
    c.lv_indev_set_read_cb(input, read);
    const root = c.lv_screen_active();
    c.lv_obj_set_style_bg_color(root, c.lv_color_hex(0xf5f7fc), 0);
    c.lv_obj_set_style_bg_opa(root, 255, 0);
    stack[0] = root.?;
    update(view);
    if (testing) {
        const out = std.io.getStdOut().writer();
        render(display);
        const label = try find(null);
        try out.print("{s}\n", .{c.lv_label_get_text(label)});
        update(view);
        render(display);
        if (uploaded != 0) return error.UnnecessaryRedraw;
        for (clicks) |title| {
            const obj = try find(title);
            var box: c.lv_area_t = undefined;
            c.lv_obj_get_coords(obj, &box);
            mouse = .{ .x = @divTrunc(box.x1 + box.x2, 2), .y = @divTrunc(box.y1 + box.y2, 2) };
            for ([_]bool{ true, false }) |pressed| {
                down = pressed;
                c.lv_indev_read(input);
                update(view);
                render(display);
                std.debug.print("Updated {d} of 72000 pixels\n", .{uploaded});
                if (uploaded == 0 or uploaded >= width * height) return error.ExpectedPartialUpdate;
            }
            if (try find(null) != label or try find(title) != obj) return error.ReplacedWidget;
            try out.print("{s}\n", .{c.lv_label_get_text(label)});
        }
        return;
    }
    c.EnableEventWaiting();
    while (!c.WindowShouldClose()) {
        render(display);
        mouse = .{ .x = c.GetMouseX(), .y = c.GetMouseY() };
        down = c.IsMouseButtonDown(c.MOUSE_BUTTON_LEFT);
        c.lv_tick_inc(@intFromFloat(c.GetFrameTime() * 1000));
        c.lv_indev_read(input);
        update(view);
    }
}
