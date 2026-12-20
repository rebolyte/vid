// System windows, input and drawing. One LVGL display per window.
const std = @import("std");
const layout = @import("layout.zig");
const ui = @import("forms.zig");
const menus = @import("menu.zig");
const rx = @import("signals.zig");
const themes = @import("theme.zig");
const motion = @import("motion.zig");
const c = layout.c;
const vid = @import("vid.zig");
const px = vid.px;

extern fn vid_screen_scale() c_int;

pub var testing = false;
pub var newest: ?*View = null;
var main: *View = undefined;
var menu_event: u32 = 0;
var wake_event: u32 = 0;
// Drawing is synchronous, so windows share a buffer. Large ones draw in strips.
var pixels: [1280 * 1140 * 4]u8 align(64) = undefined;

pub const Options = struct {
    title: [:0]const u8,
    width: i32 = 640,
    height: ?i32 = null, // Otherwise fits the content. Taller forms scroll.
    minimum: i32 = 460, // Narrowest width.
    bare: bool = false, // No heading, padding or status line.
};

pub const View = struct {
    ui: layout.Window = .{},
    kind: [:0]const u8,
    older: ?*View = null,
    window: *c.SDL_Window,
    renderer: *c.SDL_Renderer,
    texture: ?*c.SDL_Texture = null,
    display: *c.lv_display_t,
    device: *c.lv_indev_t,
    width: i32,
    height: i32,
    mouse: c.lv_point_t = .{},
    down: bool = false,
    dirty: bool = true,

    fn flush(display: ?*c.lv_display_t, area: [*c]const c.lv_area_t, data: [*c]u8) callconv(.c) void {
        defer c.lv_display_flush_ready(display);
        const self: *View = @ptrCast(@alignCast(c.lv_display_get_user_data(display).?));
        const w = area.*.x2 - area.*.x1 + 1;
        const rect = c.SDL_Rect{ .x = area.*.x1, .y = area.*.y1, .w = w, .h = area.*.y2 - area.*.y1 + 1 };
        if (c.SDL_UpdateTexture(self.texture, &rect, data, w * 4) != 0) @panic("Texture upload");
        self.dirty = true;
    }
    fn point(device: ?*c.lv_indev_t, data: [*c]c.lv_indev_data_t) callconv(.c) void {
        const self: *View = @ptrCast(@alignCast(c.lv_indev_get_user_data(device).?));
        data.*.point = self.mouse;
        data.*.state = if (self.down) c.LV_INDEV_STATE_PRESSED else c.LV_INDEV_STATE_RELEASED;
    }
    fn resize(self: *View, w: i32, h: i32) void {
        self.width = w;
        self.height = h;
        if (self.texture) |old| c.SDL_DestroyTexture(old);
        self.texture = c.SDL_CreateTexture(self.renderer, c.SDL_PIXELFORMAT_RGB888, c.SDL_TEXTUREACCESS_STREAMING, px(w), px(h)) orelse @panic("Texture");
        c.lv_display_set_resolution(self.display, px(w), px(h));
        c.lv_obj_invalidate(self.ui.screen);
        self.dirty = true;
    }
    // Put the pointer somewhere, in points, as moving the mouse would.
    pub fn point_at(self: *View, at: c.lv_point_t, down: bool) void {
        self.mouse = .{ .x = px(at.x), .y = px(at.y) };
        self.down = down;
        c.lv_indev_read(self.device);
        ui.pointerMoved(self.ui.screen, &self.mouse);
    }
    fn present(self: *View) void {
        self.ui.settle();
        c.lv_refr_now(self.display);
        if (!self.dirty) return;
        self.dirty = false;
        if (c.SDL_RenderCopy(self.renderer, self.texture, null, null) != 0) @panic("Copy");
        c.SDL_RenderPresent(self.renderer);
    }
    fn destroy(self: *View) void {
        var link = &newest;
        while (link.*) |node| : (link = &node.older) if (node == self) {
            link.* = self.older;
            break;
        };
        if (layout.active == &self.ui and self != main) layout.active = &main.ui;
        self.ui.dispose();
        c.lv_indev_delete(self.device);
        c.lv_display_delete(self.display);
        if (self.texture) |texture| c.SDL_DestroyTexture(texture);
        c.SDL_DestroyRenderer(self.renderer);
        c.SDL_DestroyWindow(self.window);
        std.heap.c_allocator.destroy(self);
    }
};

pub fn start(theme: *const themes.Theme) !void {
    c.SDL_SetMainReady();
    _ = c.SDL_SetHint("SDL_NO_SIGNAL_HANDLERS", "1");
    _ = c.SDL_SetHint("SDL_QUIT_ON_LAST_WINDOW_CLOSE", "0");
    if (c.SDL_Init(c.SDL_INIT_VIDEO) != 0) return error.SDLInit;
    menu_event = c.SDL_RegisterEvents(2);
    wake_event = menu_event + 1;
    _ = c.SDL_SetHint("SDL_RENDER_SCALE_QUALITY", "linear"); // For ordinary screens beside a Retina one.
    vid.scale = if (std.posix.getenv("VID_SCALE")) |s| try std.fmt.parseInt(i32, s, 10) else if (testing) 1 else vid_screen_scale();
    if (vid.scale != 1 and vid.scale != 2) return error.ScaleMustBe1Or2;
    c.SDL_StartTextInput();
    c.lv_init();
    motion.start(testing);
    themes.start(theme);
    c.SDL_AddEventWatch(watch, null);
}
pub fn stop() void {
    while (newest) |view| view.destroy();
    c.SDL_DelEventWatch(watch, null);
    c.lv_deinit();
    c.SDL_Quit();
}

// `build` declares the content. The first window opened is the main one.
pub fn create(opts: Options, kind: [:0]const u8, build: anytype) !*View {
    const initial = opts.height orelse 570;
    const window = c.SDL_CreateWindow(opts.title, c.SDL_WINDOWPOS_CENTERED, c.SDL_WINDOWPOS_CENTERED, opts.width, initial, c.SDL_WINDOW_HIDDEN | c.SDL_WINDOW_RESIZABLE | c.SDL_WINDOW_ALLOW_HIGHDPI) orelse return error.Window;
    errdefer c.SDL_DestroyWindow(window);
    const renderer = c.SDL_CreateRenderer(window, -1, 0) orelse return error.Renderer;
    errdefer c.SDL_DestroyRenderer(renderer);
    _ = c.SDL_RenderSetVSync(renderer, 0);
    const self = try std.heap.c_allocator.create(View);
    const display = c.lv_display_create(px(opts.width), px(initial)).?;
    const device = c.lv_indev_create().?;
    self.* = .{ .kind = kind, .older = newest, .window = window, .renderer = renderer, .display = display, .device = device, .width = opts.width, .height = initial };
    if (newest == null) main = self;
    newest = self;
    c.lv_display_set_user_data(display, self);
    c.lv_display_set_buffers(display, &pixels, null, pixels.len, c.LV_DISPLAY_RENDER_MODE_PARTIAL);
    c.lv_display_set_flush_cb(display, View.flush);
    c.lv_indev_set_display(device, display);
    c.lv_indev_set_user_data(device, self);
    c.lv_indev_set_type(device, c.LV_INDEV_TYPE_POINTER);
    c.lv_indev_set_read_cb(device, View.point);
    c.lv_indev_set_scroll_limit(device, 255); // Scroll with the wheel, not by dragging.

    const screen = c.lv_display_get_screen_active(display).?;
    const before = layout.active;
    layout.active = &self.ui;
    const observer = rx.untrack();
    const saved = self.ui.begin(screen, if (opts.bare) .{ .style = .window, .gap = 0, .pad = 0, .scroll = true } else .{ .style = .window, .scroll = true });
    if (!opts.bare) ui.heading(opts.title);
    layout.attempt(layout.hold(build));
    if (!opts.bare) ui.hint(&self.ui.notice);
    const fitted = self.ui.finish(saved);
    rx.retrack(observer);
    if (self != main and testing == false) layout.active = before;
    self.resize(opts.width, opts.height orelse @min(800, fitted));
    c.SDL_SetWindowSize(window, self.width, self.height);
    c.SDL_SetWindowMinimumSize(window, @min(opts.minimum, opts.width), @min(160, self.height));
    c.SDL_SetWindowPosition(window, c.SDL_WINDOWPOS_CENTERED, c.SDL_WINDOWPOS_CENTERED);
    if (!testing) c.SDL_ShowWindow(window);
    return self;
}
// Open a component in its own window, or bring it forward if it is open.
pub fn open(opts: Options, component: anytype) !void {
    const kind = @typeName(@TypeOf(component));
    var cursor = newest;
    while (cursor) |v| : (cursor = v.older) if (std.mem.eql(u8, v.kind, kind) and !v.ui.closing) return c.SDL_RaiseWindow(v.window);
    const Content = struct {
        component: @TypeOf(component),
        fn view(self: *const @This()) void {
            layout.add(self.component);
        }
    };
    const content = Content{ .component = component };
    _ = try create(opts, kind, layout.bind(&content, Content.view));
}
// Close the window whose action is running, once the action has finished.
pub fn close() void {
    layout.active.closing = true;
}
// Remove closed windows. Returns false when the main window has closed.
pub fn sweep() bool {
    var view = newest;
    while (view) |v| {
        view = v.older;
        if (!v.ui.closing) continue;
        if (v == main) return false;
        v.destroy();
    }
    return true;
}
// Make the app run `tick` soon. Safe to call from any thread.
pub fn wake() void {
    var event = std.mem.zeroes(c.SDL_Event);
    event.type = wake_event;
    _ = c.SDL_PushEvent(&event);
}
export fn vid_menu_chosen(tag: c_int) void {
    var event = std.mem.zeroes(c.SDL_Event);
    event.type = menu_event;
    event.user.code = tag;
    _ = c.SDL_PushEvent(&event);
}

fn find(id: u32) ?*View {
    var view = newest;
    while (view) |v| : (view = v.older) if (c.SDL_GetWindowID(v.window) == id) return v;
    return null;
}
// macOS blocks the event loop while a window is dragged larger, but still calls watchers.
fn watch(_: ?*anyopaque, event: [*c]c.SDL_Event) callconv(.c) c_int {
    if (event.*.type != c.SDL_WINDOWEVENT or event.*.window.event != c.SDL_WINDOWEVENT_SIZE_CHANGED) return 1;
    const view = find(event.*.window.windowID) orelse return 1;
    if (view.width == event.*.window.data1 and view.height == event.*.window.data2) return 1;
    view.resize(event.*.window.data1, event.*.window.data2);
    view.present();
    return 1;
}
pub fn presentAll() void {
    // In tests time stands still, so let anything that is moving finish.
    if (testing) motion.finish() else if (motion.moving()) motion.skip(0);
    var view = newest;
    while (view) |v| : (view = v.older) v.present();
}
// Wait up to `timeout` milliseconds, or forever if null, then handle every
// waiting event. Returns false to quit.
pub fn run(timeout: ?c_int) bool {
    var event: c.SDL_Event = undefined;
    const received = if (timeout) |ms| c.SDL_WaitEventTimeout(&event, ms) else c.SDL_WaitEvent(&event);
    if (received != 0 and !handle(event)) return false;
    return pump();
}
pub fn pump() bool {
    var event: c.SDL_Event = undefined;
    while (c.SDL_PollEvent(&event) != 0) if (!handle(event)) return false;
    return true;
}
fn handle(event: c.SDL_Event) bool {
    {
        // A paste or multi-character SDL event should publish just the final value.
        rx.beginBatch();
        defer rx.endBatch();
        if (!dispatch(event)) return false;
    }
    return sweep();
}
fn dispatch(event: c.SDL_Event) bool {
    if (event.type == c.SDL_QUIT) return false;
    if (event.type == menu_event) {
        menus.run(event.user.code);
        return true;
    }
    const id = switch (event.type) {
        c.SDL_WINDOWEVENT => event.window.windowID,
        c.SDL_MOUSEBUTTONDOWN, c.SDL_MOUSEBUTTONUP => event.button.windowID,
        c.SDL_MOUSEMOTION => event.motion.windowID,
        c.SDL_MOUSEWHEEL => event.wheel.windowID,
        c.SDL_TEXTINPUT => event.text.windowID,
        c.SDL_KEYDOWN => event.key.windowID,
        else => return true,
    };
    const view = find(id) orelse return true;
    switch (event.type) {
        c.SDL_WINDOWEVENT => switch (event.window.event) {
            c.SDL_WINDOWEVENT_CLOSE => view.ui.closing = true,
            c.SDL_WINDOWEVENT_FOCUS_GAINED => layout.active = &view.ui,
            c.SDL_WINDOWEVENT_EXPOSED, c.SDL_WINDOWEVENT_DISPLAY_CHANGED => view.dirty = true,
            c.SDL_WINDOWEVENT_LEAVE => if (!view.down) {
                view.mouse = .{ .x = -1, .y = -1 };
                c.lv_indev_read(view.device);
            },
            else => {},
        },
        c.SDL_MOUSEBUTTONDOWN, c.SDL_MOUSEBUTTONUP => if (event.button.button == c.SDL_BUTTON_LEFT) {
            layout.active = &view.ui;
            view.mouse = .{ .x = px(event.button.x), .y = px(event.button.y) };
            view.down = event.type == c.SDL_MOUSEBUTTONDOWN;
            c.lv_indev_read(view.device);
        },
        c.SDL_MOUSEMOTION => {
            view.mouse = .{ .x = px(event.motion.x), .y = px(event.motion.y) };
            c.lv_indev_read(view.device); // Also finds what is under the pointer.
            ui.pointerMoved(view.ui.screen, &view.mouse);
        },
        c.SDL_MOUSEWHEEL => scroll(view, px(event.wheel.y * 40)),
        c.SDL_TEXTINPUT => {
            layout.active = &view.ui;
            for (event.text.text) |ch| {
                if (ch == 0) break;
                insert(@bitCast(ch));
            }
        },
        c.SDL_KEYDOWN => {
            layout.active = &view.ui;
            key(event.key.keysym);
        },
        else => {},
    }
    return true;
}
fn key(pressed: c.SDL_Keysym) void {
    // Escape dismisses extra windows. Command-Q quits.
    if (pressed.sym == c.SDLK_ESCAPE and layout.active != &main.ui) return close();
    if (pressed.sym == c.SDLK_TAB) return ui.nextInput(pressed.mod & c.KMOD_SHIFT != 0);
    const editor = ui.editor() orelse return;
    switch (pressed.sym) {
        c.SDLK_RETURN, c.SDLK_KP_ENTER => ui.enter(),
        c.SDLK_BACKSPACE => c.lv_textarea_delete_char(editor),
        c.SDLK_DELETE => c.lv_textarea_delete_char_forward(editor),
        c.SDLK_LEFT => c.lv_textarea_cursor_left(editor),
        c.SDLK_RIGHT => c.lv_textarea_cursor_right(editor),
        c.SDLK_v => if (pressed.mod & (c.KMOD_GUI | c.KMOD_CTRL) != 0) {
            if (c.SDL_GetClipboardText()) |p| {
                defer c.SDL_free(p);
                for (std.mem.span(p)) |ch| insert(ch);
            }
        },
        else => {},
    }
}
fn insert(ch: u8) void {
    if (ch >= 32 and ch < 127) c.lv_textarea_add_char(ui.editor() orelse return, ch);
}
// Scroll the innermost area under the pointer that can still move that way.
fn scroll(view: *View, amount: i32) void {
    var target = c.lv_indev_search_obj(view.ui.screen, &view.mouse);
    while (target) |obj| : (target = c.lv_obj_get_parent(obj)) {
        if (!c.lv_obj_has_flag(obj, c.LV_OBJ_FLAG_SCROLLABLE)) continue;
        const room = if (amount > 0) c.lv_obj_get_scroll_top(obj) else c.lv_obj_get_scroll_bottom(obj);
        if (room <= 0) continue;
        return c.lv_obj_scroll_by_bounded(obj, 0, amount, false);
    }
}

// Tests save the newest window as a BMP for visual checks.
pub fn snapshot(variable: [:0]const u8) !void {
    presentAll();
    try freeze(variable);
}
// The same, without waiting for movement to finish.
pub fn freeze(variable: [:0]const u8) !void {
    const path = std.posix.getenv(variable) orelse return;
    if (path.len == 0) return;
    const self = newest.?;
    self.present();
    const surface = c.SDL_CreateRGBSurfaceWithFormat(0, px(self.width), px(self.height), 32, c.SDL_PIXELFORMAT_ARGB8888) orelse return error.Snapshot;
    defer c.SDL_FreeSurface(surface);
    // A texture target holds any size, whatever the hidden window reports.
    const target = c.SDL_CreateTexture(self.renderer, c.SDL_PIXELFORMAT_ARGB8888, c.SDL_TEXTUREACCESS_TARGET, px(self.width), px(self.height)) orelse return error.Snapshot;
    defer c.SDL_DestroyTexture(target);
    _ = c.SDL_SetRenderTarget(self.renderer, target);
    defer _ = c.SDL_SetRenderTarget(self.renderer, null);
    if (c.SDL_RenderCopy(self.renderer, self.texture, null, null) != 0 or
        c.SDL_RenderReadPixels(self.renderer, null, c.SDL_PIXELFORMAT_ARGB8888, surface.*.pixels, surface.*.pitch) != 0 or
        c.SDL_SaveBMP_RW(surface, c.SDL_RWFromFile(path.ptr, "wb"), 1) != 0) return error.Snapshot;
}
