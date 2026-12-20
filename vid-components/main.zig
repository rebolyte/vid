const std = @import("std");
const app = @import("app.zig");
const forms = @import("forms.zig");
const ui = @import("vid.zig");
const rx = @import("signals.zig");
const c = ui.c;
const width = 640;
const height = 570;
var pixels: [width * height * 4]u8 align(64) = undefined;
var texture: *c.SDL_Texture = undefined;
var renderer: *c.SDL_Renderer = undefined;
var uploaded: usize = 0;
var mouse: c.lv_point_t = .{};
var down = false;
var device: ?*c.lv_indev_t = null;
fn flush(display: ?*c.lv_display_t, area: [*c]const c.lv_area_t, data: [*c]u8) callconv(.c) void {
    defer c.lv_display_flush_ready(display);
    const w = area.*.x2 - area.*.x1 + 1;
    const h = area.*.y2 - area.*.y1 + 1;
    const rect = c.SDL_Rect{ .x = area.*.x1, .y = area.*.y1, .w = w, .h = h };
    if (c.SDL_UpdateTexture(texture, &rect, data, w * 4) != 0) @panic("Texture upload");
    uploaded += @intCast(w * h);
}
fn read(_: ?*c.lv_indev_t, data: [*c]c.lv_indev_data_t) callconv(.c) void {
    data.*.point = mouse;
    data.*.state = if (down) c.LV_INDEV_STATE_PRESSED else c.LV_INDEV_STATE_RELEASED;
}
fn key(event: c.SDL_Event) bool {
    if (event.key.keysym.sym == c.SDLK_ESCAPE) return false;
    if (!ui.hasEditor()) return true;
    const mod = event.key.keysym.mod;
    switch (event.key.keysym.sym) {
        c.SDLK_TAB => ui.nextInput(mod & c.KMOD_SHIFT != 0),
        c.SDLK_RETURN, c.SDLK_KP_ENTER => forms.enter(),
        c.SDLK_BACKSPACE => c.lv_textarea_delete_char(ui.editor()),
        c.SDLK_DELETE => c.lv_textarea_delete_char_forward(ui.editor()),
        c.SDLK_LEFT => c.lv_textarea_cursor_left(ui.editor()),
        c.SDLK_RIGHT => c.lv_textarea_cursor_right(ui.editor()),
        c.SDLK_v => if (mod & (c.KMOD_GUI | c.KMOD_CTRL) != 0) {
            if (c.SDL_GetClipboardText()) |p| {
                defer c.SDL_free(p);
                for (std.mem.span(p)) |ch| insert(ch);
            }
        },
        else => {},
    }
    return true;
}
fn insert(ch: u8) void {
    if (ui.hasEditor() and ch >= 32 and ch < 127) c.lv_textarea_add_char(ui.editor(), ch);
}
fn handle(event: c.SDL_Event) bool {
    // A paste or multi-character SDL event should publish just the final value.
    rx.beginBatch();
    defer rx.endBatch();
    switch (event.type) {
        c.SDL_QUIT => return false,
        c.SDL_MOUSEBUTTONDOWN, c.SDL_MOUSEBUTTONUP => if (event.button.button == c.SDL_BUTTON_LEFT) {
            mouse = .{ .x = event.button.x, .y = event.button.y };
            down = event.type == c.SDL_MOUSEBUTTONDOWN;
            c.lv_indev_read(device);
        },
        c.SDL_MOUSEMOTION => if (down) {
            mouse = .{ .x = event.motion.x, .y = event.motion.y };
            c.lv_indev_read(device);
        } else return true,
        c.SDL_TEXTINPUT => for (event.text.text) |ch| {
            if (ch == 0) break;
            insert(@bitCast(ch));
        },
        c.SDL_KEYDOWN => if (!key(event)) return false,
        else => return true,
    }
    ui.commit();
    return true;
}
fn refresh() void {
    uploaded = 0;
    c.lv_refr_now(null);
}
// Tests can save the rendered form as a BMP for visual checks.
fn snapshot(visible: *const c.SDL_Rect, variable: [:0]const u8) !void {
    const path = std.posix.getenv(variable) orelse return;
    const surface = c.SDL_CreateRGBSurfaceWithFormat(0, visible.w, visible.h, 32, c.SDL_PIXELFORMAT_ARGB8888) orelse return error.Snapshot;
    defer c.SDL_FreeSurface(surface);
    if (c.SDL_RenderCopy(renderer, texture, visible, visible) != 0 or
        c.SDL_RenderReadPixels(renderer, visible, c.SDL_PIXELFORMAT_ARGB8888, surface.*.pixels, surface.*.pitch) != 0 or
        c.SDL_SaveBMP_RW(surface, c.SDL_RWFromFile(path.ptr, "wb"), 1) != 0) return error.Snapshot;
}
export fn main(argc: c_int, argv: [*][*:0]u8) c_int {
    run(argc > 1 and std.mem.eql(u8, std.mem.span(argv[1]), "--test")) catch |err| {
        std.debug.print("{s}: {s}\n", .{ app.title, @errorName(err) });
        return 1;
    };
    return 0;
}
fn run(testing: bool) !void {
    if (testing and std.posix.getenv("VID_EXAMPLE_DIR") == null) return error.TestDirectoryRequired;
    c.SDL_SetMainReady();
    _ = c.SDL_SetHint("SDL_NO_SIGNAL_HANDLERS", "1");
    if (c.SDL_Init(c.SDL_INIT_VIDEO) != 0) return error.SDLInit;
    defer c.SDL_Quit();
    const window = c.SDL_CreateWindow(app.title, c.SDL_WINDOWPOS_CENTERED, c.SDL_WINDOWPOS_CENTERED, width, height, if (testing) c.SDL_WINDOW_HIDDEN else c.SDL_WINDOW_SHOWN) orelse return error.Window;
    defer c.SDL_DestroyWindow(window);
    renderer = c.SDL_CreateRenderer(window, -1, 0) orelse return error.Renderer;
    defer c.SDL_DestroyRenderer(renderer);
    // Match Raylib’s default unsynchronized presentation for this comparison.
    if (c.SDL_RenderSetVSync(renderer, 0) != 0 and testing) std.debug.print("SDL vsync control unavailable\n", .{});
    texture = c.SDL_CreateTexture(renderer, c.SDL_PIXELFORMAT_RGB888, c.SDL_TEXTUREACCESS_STREAMING, width, height) orelse return error.Texture;
    defer c.SDL_DestroyTexture(texture);
    c.SDL_StartTextInput();
    defer c.SDL_StopTextInput();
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
    if (@hasDecl(app, "init")) try app.init();
    defer if (@hasDecl(app, "deinit")) app.deinit();
    forms.start(app.title);
    app.view();
    const visible = c.SDL_Rect{ .x = 0, .y = 0, .w = width, .h = forms.finish() };
    c.SDL_SetWindowSize(window, width, visible.h);
    c.SDL_SetWindowPosition(window, c.SDL_WINDOWPOS_CENTERED, c.SDL_WINDOWPOS_CENTERED);
    defer forms.stop();
    refresh();
    if (testing) {
        try snapshot(&visible, "VID_SNAPSHOT_START");
        try @import("probe.zig").run();
        refresh();
        try snapshot(&visible, "VID_SNAPSHOT_END");
        std.debug.print("{s} passed\n", .{app.title});
        return;
    }
    var event: c.SDL_Event = undefined;
    var last = c.SDL_GetTicks();
    while (true) {
        refresh();
        if (c.SDL_RenderCopy(renderer, texture, &visible, null) != 0) return error.Copy;
        c.SDL_RenderPresent(renderer);
        const received = if (@hasDecl(app, "tick") and app.running()) c.SDL_WaitEventTimeout(&event, 50) else c.SDL_WaitEvent(&event);
        const now = c.SDL_GetTicks();
        c.lv_tick_inc(now -% last);
        last = now;
        if (received != 0 and !handle(event)) break;
        if (@hasDecl(app, "tick")) app.tick();
    }
}
