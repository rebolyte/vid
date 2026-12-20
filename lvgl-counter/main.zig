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

var count: usize = 0;
var label: ?*c.lv_obj_t = null;
fn clicked(e: ?*c.lv_event_t) callconv(.c) void {
    count = if (c.lv_event_get_user_data(e) == null) 0 else count + 1;
    var buf: [48]u8 = undefined;
    const text = std.fmt.bufPrintZ(&buf, "Count: {d}", .{count}) catch unreachable;
    c.lv_label_set_text(label, text.ptr);
}

fn button(parent: ?*c.lv_obj_t, title: [*:0]const u8, x: i32, w: i32, increment: bool) ?*c.lv_obj_t {
    const obj = c.lv_button_create(parent);
    c.lv_obj_set_size(obj, w, 36);
    c.lv_obj_align(obj, c.LV_ALIGN_CENTER, x, 20);
    c.lv_obj_set_style_radius(obj, 8, 0);
    c.lv_obj_set_style_bg_opa(obj, 255, 0);
    c.lv_obj_set_style_bg_color(obj, c.lv_color_hex(0x2858be), 0);
    c.lv_obj_set_style_bg_color(obj, c.lv_color_hex(0x153987), c.LV_STATE_PRESSED);
    c.lv_obj_set_style_text_font(obj, &c.lv_font_montserrat_16, 0);
    c.lv_obj_set_style_text_color(obj, c.lv_color_hex(0xffffff), 0);
    const title_label = c.lv_label_create(obj);
    c.lv_label_set_text(title_label, title);
    c.lv_obj_center(title_label);
    _ = c.lv_obj_add_event_cb(obj, clicked, c.LV_EVENT_CLICKED, if (increment) &count else null);
    return obj;
}

fn render(display: ?*c.lv_display_t) void {
    uploaded = 0;
    c.lv_refr_now(display);
    c.BeginDrawing();
    c.DrawTexture(texture, 0, 0, .{ .r = 255, .g = 255, .b = 255, .a = 255 });
    c.EndDrawing();
}

export fn main() c_int {
    run() catch |err| {
        std.debug.print("{s}\n", .{@errorName(err)});
        return 1;
    };
    return 0;
}

fn run() !void {
    const testing = std.posix.getenv("VID_COUNTER_TEST") != null;
    c.SetTraceLogLevel(c.LOG_ERROR);
    c.SetConfigFlags(if (testing) c.FLAG_WINDOW_HIDDEN else c.FLAG_WINDOW_HIGHDPI);
    c.InitWindow(width, height, "VID • Zig + LVGL");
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
    label = c.lv_label_create(root);
    c.lv_obj_set_style_text_font(label, &c.lv_font_montserrat_24, 0);
    c.lv_obj_set_style_text_color(label, c.lv_color_hex(0x17223d), 0);
    c.lv_label_set_text(label, "Count: 0");
    c.lv_obj_align(label, c.LV_ALIGN_CENTER, 0, -26);
    const inc = button(root, "Increment", -44, 124, true);
    const reset = button(root, "Reset", 66, 80, false);

    if (testing) {
        const out = std.io.getStdOut().writer();
        render(display);
        const image = c.LoadImageFromTexture(texture);
        defer c.UnloadImage(image);
        if (!c.IsImageValid(image)) return error.ReadbackFailed;
        const bg = c.GetImageColor(image, 5, 5);
        const fill = c.GetImageColor(image, 86, 120);
        if (bg.r != 245 or bg.b != 252 or fill.r != 40 or fill.b != 190) return error.UnexpectedColors;
        try out.print("{s}\n", .{c.lv_label_get_text(label)});
        render(display);
        if (uploaded != 0) return error.UnnecessaryRedraw;
        for ([_]?*c.lv_obj_t{ inc, inc, reset }) |obj| {
            var box: c.lv_area_t = undefined;
            c.lv_obj_get_coords(obj, &box);
            mouse = .{ .x = @divTrunc(box.x1 + box.x2, 2), .y = @divTrunc(box.y1 + box.y2, 2) };
            for ([_]bool{ true, false }) |pressed| {
                down = pressed;
                c.lv_indev_read(input);
                render(display);
                std.debug.print("Updated {d} of 72000 pixels\n", .{uploaded});
                if (uploaded == 0 or uploaded >= width * height) return error.ExpectedPartialUpdate;
            }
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
    }
}
