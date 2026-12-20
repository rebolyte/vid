const std = @import("std");
const app = @import("app.zig");
const ui = @import("vid.zig");
const rx = @import("signals.zig");
const c = ui.c;
const width = 1140;
const height = 716;
var pixels: [width * height * 4]u8 align(64) = undefined;
var texture: *c.SDL_Texture = undefined;
var renderer: *c.SDL_Renderer = undefined;
var uploaded: usize = 0;
var mouse: c.lv_point_t = .{};
var down = false;
var device: ?*c.lv_indev_t = null;
var badge: *c.lv_obj_t = undefined;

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
fn mode(m: ui.Mode) void {
    ui.setMode(m);
    c.lv_label_set_text(badge, switch (m) {
        .full => "1   Full screen",
        .diff => "2   Check all, redraw changes",
        .subscribed => "3   Direct subscriptions",
    });
}
fn mount() void {
    const title = ui.label("Signal grid", 20, 12, 240);
    c.lv_obj_set_style_text_font(title, &c.lv_font_montserrat_24, 0);
    c.lv_obj_set_height(title, 32);
    _ = ui.label("Tab moves between inputs.   F1 / F2 / F3 switches update mode.", 215, 19, 580);
    badge = ui.label("", 810, 19, 310);
    c.lv_obj_set_style_text_align(badge, c.LV_TEXT_ALIGN_RIGHT, 0);
    c.lv_obj_set_style_text_color(badge, c.lv_color_hex(0x275eb3), 0);
    _ = ui.label("Input", 52, 54, 130);
    for (0..9) |i| {
        var buf: [32]u8 = undefined;
        _ = ui.label(std.fmt.bufPrintZ(&buf, "Copy {d}", .{i + 1}) catch unreachable, @intCast(196 + i * 94), 54, 89);
    }
    ui.layout(.{ .left = 20, .top = 78, .pitch = 31, .input_width = 130, .output_width = 89, .button_width = 74 });
    app.view();
    mode(.subscribed);
}
fn key(event: c.SDL_Event) bool {
    const mod = event.key.keysym.mod;
    switch (event.key.keysym.sym) {
        c.SDLK_ESCAPE => return false,
        c.SDLK_F1 => mode(.full),
        c.SDLK_F2 => mode(.diff),
        c.SDLK_F3 => mode(.subscribed),
        c.SDLK_TAB, c.SDLK_RETURN, c.SDLK_KP_ENTER => ui.nextInput(mod & c.KMOD_SHIFT != 0),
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
    if (ch >= 32 and ch < 127) c.lv_textarea_add_char(ui.editor(), ch);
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
fn click(obj: *c.lv_obj_t) void {
    var box: c.lv_area_t = undefined;
    c.lv_obj_get_coords(obj, &box);
    mouse = .{ .x = @divTrunc(box.x1 + box.x2, 2), .y = @divTrunc(box.y1 + box.y2, 2) };
    down = true;
    c.lv_indev_read(device);
    down = false;
    c.lv_indev_read(device);
    ui.commit();
    refresh();
}
fn verify(row: usize, expected: []const u8) !void {
    for (0..200) |i| {
        const want = if (i / 10 == row) expected else "";
        if (!std.mem.eql(u8, ui.valueAt(i), want)) {
            std.debug.print("Field {d} expected '{s}', got '{s}'\n", .{ i, want, ui.valueAt(i) });
            return error.MirrorMismatch;
        }
    }
}
// Time one text event per refresh. Keep display pacing and validation outside the timer.
fn bench() !void {
    refresh();
    for ([_]ui.Mode{ .full, .diff, .subscribed }) |m| {
        mode(m);
        refresh();
        // Keep a second row populated while resetting the first.
        click(ui.inputAt(19));
        insert('z');
        ui.commit();
        click(ui.inputAt(0));
        insert('a');
        ui.commit();
        click(ui.buttonAt(0));
        try verify(19, "z");
        click(ui.buttonAt(19));
        try verify(19, "");

        var elapsed: [100]u64 = undefined;
        var updates: [100]u64 = undefined;
        var total: usize = 0;
        var checks: usize = 0;
        for (0..20) |r| {
            click(ui.inputAt(r));
            if (ui.editor() != ui.inputAt(r)) return error.Focus;
            const text = "hello";
            for (text, 0..) |ch, j| {
                ui.visits = 0;
                ui.writes = 0;
                var timer = try std.time.Timer.start();
                insert(ch);
                ui.commit();
                updates[r * text.len + j] = timer.read();
                refresh();
                elapsed[r * text.len + j] = timer.read();
                checks += ui.visits;
                total += uploaded;
                if (ui.visits != @as(usize, if (m == .subscribed) 10 else 200) or ui.writes != 9) return error.Fanout;
                if (uploaded == 0 or (m == .full) != (uploaded == width * height)) return error.Redraw;
                try verify(r, text[0 .. j + 1]);
            }
            click(ui.buttonAt(r));
            try verify(r, "");
        }
        std.mem.sort(u64, &updates, {}, std.sort.asc(u64));
        std.mem.sort(u64, &elapsed, {}, std.sort.asc(u64));
        std.debug.print("{s}: visits={d} writes=9 pixels={d} update_ns={d} median_us={d} p95_us={d}\n", .{ @tagName(m), checks / elapsed.len, total / elapsed.len, updates[49], elapsed[49] / 1000, elapsed[94] / 1000 });
    }
}

export fn main(argc: c_int, argv: [*][*:0]u8) c_int {
    run(argc > 1 and std.mem.eql(u8, std.mem.span(argv[1]), "--bench")) catch |err| {
        std.debug.print("Grid: {s}\n", .{@errorName(err)});
        return 1;
    };
    return 0;
}
fn run(testing: bool) !void {
    c.SDL_SetMainReady();
    _ = c.SDL_SetHint("SDL_NO_SIGNAL_HANDLERS", "1");
    if (c.SDL_Init(c.SDL_INIT_VIDEO) != 0) return error.SDLInit;
    defer c.SDL_Quit();
    const window = c.SDL_CreateWindow("VID • Signal grid", c.SDL_WINDOWPOS_CENTERED, c.SDL_WINDOWPOS_CENTERED, width, height, if (testing) c.SDL_WINDOW_HIDDEN else c.SDL_WINDOW_SHOWN) orelse return error.Window;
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
    mount();
    defer ui.unmount();
    if (testing) return bench();
    var event: c.SDL_Event = undefined;
    var last = c.SDL_GetTicks();
    while (true) {
        refresh();
        if (c.SDL_RenderCopy(renderer, texture, null, null) != 0) return error.Copy;
        c.SDL_RenderPresent(renderer);
        if (c.SDL_WaitEvent(&event) == 0) return error.Wait;
        const now = c.SDL_GetTicks();
        c.lv_tick_inc(now -% last);
        last = now;
        if (!handle(event)) break;
    }
}
