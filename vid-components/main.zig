const std = @import("std");
const app = @import("app.zig");
const ui = @import("forms.zig");
const rx = @import("signals.zig");
const c = ui.c;
var width: i32 = 640;
var height: i32 = 570;
var pixels: [640 * 570 * 4]u8 align(64) = undefined; // LVGL renders larger windows in strips.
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
    const mod = event.key.keysym.mod;
    if (event.key.keysym.sym == c.SDLK_TAB) {
        ui.nextInput(mod & c.KMOD_SHIFT != 0);
        return true;
    }
    const editor = ui.editor() orelse return true;
    switch (event.key.keysym.sym) {
        c.SDLK_RETURN, c.SDLK_KP_ENTER => ui.enter(),
        c.SDLK_BACKSPACE => c.lv_textarea_delete_char(editor),
        c.SDLK_DELETE => c.lv_textarea_delete_char_forward(editor),
        c.SDLK_LEFT => c.lv_textarea_cursor_left(editor),
        c.SDLK_RIGHT => c.lv_textarea_cursor_right(editor),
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
    if (ch >= 32 and ch < 127) c.lv_textarea_add_char(ui.editor() orelse return, ch);
}
// Scroll the innermost area under the pointer that can still move that way.
fn scroll(amount: i32) void {
    var point = c.lv_point_t{};
    _ = c.SDL_GetMouseState(&point.x, &point.y);
    var target = c.lv_indev_search_obj(c.lv_screen_active(), &point);
    while (target) |obj| : (target = c.lv_obj_get_parent(obj)) {
        if (!c.lv_obj_has_flag(obj, c.LV_OBJ_FLAG_SCROLLABLE)) continue;
        const room = if (amount > 0) c.lv_obj_get_scroll_top(obj) else c.lv_obj_get_scroll_bottom(obj);
        if (room <= 0) continue;
        return c.lv_obj_scroll_by_bounded(obj, 0, amount, false);
    }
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
        c.SDL_MOUSEWHEEL => scroll(event.wheel.y * 40),
        else => {},
    }
    return true;
}
fn present() void {
    refresh();
    if (c.SDL_RenderCopy(renderer, texture, null, null) != 0) @panic("Copy");
    c.SDL_RenderPresent(renderer);
}
fn resize(w: i32, h: i32) void {
    width = w;
    height = h;
    c.SDL_DestroyTexture(texture);
    texture = c.SDL_CreateTexture(renderer, c.SDL_PIXELFORMAT_RGB888, c.SDL_TEXTUREACCESS_STREAMING, w, h) orelse @panic("Texture");
    c.lv_display_set_resolution(c.lv_display_get_default(), w, h);
    c.lv_obj_invalidate(c.lv_screen_active());
}
// macOS blocks the event loop while the window is dragged larger, but still calls watchers.
fn watch(_: ?*anyopaque, event: [*c]c.SDL_Event) callconv(.c) c_int {
    if (event.*.type == c.SDL_WINDOWEVENT and event.*.window.event == c.SDL_WINDOWEVENT_SIZE_CHANGED) {
        resize(event.*.window.data1, event.*.window.data2);
        present();
    }
    return 1;
}
fn refresh() void {
    uploaded = 0;
    c.lv_refr_now(null);
}
// Tests can save the rendered form as a BMP for visual checks.
fn snapshot(variable: [:0]const u8) !void {
    const path = std.posix.getenv(variable) orelse return;
    const surface = c.SDL_CreateRGBSurfaceWithFormat(0, width, height, 32, c.SDL_PIXELFORMAT_ARGB8888) orelse return error.Snapshot;
    defer c.SDL_FreeSurface(surface);
    // A texture target holds any size, whatever the hidden window reports.
    const target = c.SDL_CreateTexture(renderer, c.SDL_PIXELFORMAT_ARGB8888, c.SDL_TEXTUREACCESS_TARGET, width, height) orelse return error.Snapshot;
    defer c.SDL_DestroyTexture(target);
    _ = c.SDL_SetRenderTarget(renderer, target);
    defer _ = c.SDL_SetRenderTarget(renderer, null);
    if (c.SDL_RenderCopy(renderer, texture, null, null) != 0 or
        c.SDL_RenderReadPixels(renderer, null, c.SDL_PIXELFORMAT_ARGB8888, surface.*.pixels, surface.*.pitch) != 0 or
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
    const window = c.SDL_CreateWindow(app.title, c.SDL_WINDOWPOS_CENTERED, c.SDL_WINDOWPOS_CENTERED, width, height, @intCast((if (testing) c.SDL_WINDOW_HIDDEN else c.SDL_WINDOW_SHOWN) | c.SDL_WINDOW_RESIZABLE)) orelse return error.Window;
    defer c.SDL_DestroyWindow(window);
    renderer = c.SDL_CreateRenderer(window, -1, 0) orelse return error.Renderer;
    defer c.SDL_DestroyRenderer(renderer);
    // Match Raylib’s default unsynchronized presentation for this comparison.
    if (c.SDL_RenderSetVSync(renderer, 0) != 0 and testing) std.debug.print("SDL vsync control unavailable\n", .{});
    texture = c.SDL_CreateTexture(renderer, c.SDL_PIXELFORMAT_RGB888, c.SDL_TEXTUREACCESS_STREAMING, width, height) orelse return error.Texture;
    defer c.SDL_DestroyTexture(texture); // The current one, after any resize.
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
    c.lv_indev_set_scroll_limit(device, 255); // Scroll with the wheel, not by dragging.
    const root = c.lv_screen_active();
    c.lv_obj_set_style_bg_color(root, c.lv_color_hex(0xf5f7fc), 0);
    c.lv_obj_set_style_bg_opa(root, 255, 0);
    if (@hasDecl(app, "init")) try app.init();
    defer if (@hasDecl(app, "deinit")) app.deinit();
    ui.start(app.title);
    defer ui.stop();
    app.view();
    const fitted = ui.finish();
    // Fit the content unless the app asks for a size. A taller form scrolls.
    if (@hasDecl(app, "size")) resize(app.size.width, app.size.height) else resize(width, @min(800, fitted));
    c.SDL_SetWindowSize(window, width, height);
    c.SDL_SetWindowMinimumSize(window, 460, 160);
    c.SDL_SetWindowPosition(window, c.SDL_WINDOWPOS_CENTERED, c.SDL_WINDOWPOS_CENTERED);
    c.SDL_AddEventWatch(watch, null);
    defer c.SDL_DelEventWatch(watch, null);
    refresh();
    if (testing) {
        try snapshot("VID_SNAPSHOT_START");
        try ui.checkFit();
        try @import("probe.zig").run();
        refresh();
        try snapshot("VID_SNAPSHOT_END");
        for ([_]i32{ 460, 1000 }) |w| {
            c.SDL_SetWindowSize(window, w, height);
            c.SDL_PumpEvents();
            if (width != w) return error.NotResized;
            try ui.checkFit();
        }
        try snapshot("VID_SNAPSHOT_WIDE");
        std.debug.print("{s} passed\n", .{app.title});
        return;
    }
    var event: c.SDL_Event = undefined;
    var last = c.SDL_GetTicks();
    while (true) {
        present();
        const received = if (@hasDecl(app, "tick") and app.running()) c.SDL_WaitEventTimeout(&event, 50) else c.SDL_WaitEvent(&event);
        const now = c.SDL_GetTicks();
        c.lv_tick_inc(now -% last);
        last = now;
        if (received != 0 and !handle(event)) break;
        if (@hasDecl(app, "tick")) app.tick();
    }
}
