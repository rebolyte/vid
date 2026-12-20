const std = @import("std");
const c = @cImport({
    @cInclude("raylib.h");
    @cInclude("clay.h");
});
extern fn installTextMeasure(font: *c.Font) void;
extern fn Clay_Raylib_Render(commands: c.Clay_RenderCommandArray, font: *c.Font) void;

const ink = 0x182943;
const blue = 0x215dce;
const muted = 0x586d86;
const paper = 0xf5f7fc;
const white = 0xffffff;
var font: c.Font = undefined;
var frame = std.heap.ArenaAllocator.init(std.heap.c_allocator);
var refresh: *const fn () void = undefined;
var field: *Field = undefined;
var rowId: u64 = 0;
var rowCount: usize = 0;
var pressed: ?u32 = null;
var held = false;
var starting = false;
var activated = false;
var submit = false;
pub var present_ns: i128 = 0;
pub var uploaded: usize = 0;

fn color(hex: u32) c.Clay_Color {
    return .{ .r = @floatFromInt(hex >> 16), .g = @floatFromInt((hex >> 8) & 255), .b = @floatFromInt(hex & 255), .a = 255 };
}
fn str(s: []const u8) c.Clay_String {
    return .{ .chars = s.ptr, .length = @intCast(s.len) };
}
fn format(comptime fmt: []const u8, args: anytype) []const u8 {
    return std.fmt.allocPrint(frame.allocator(), fmt, args) catch @panic("frame memory");
}
fn id(key: u64, name: []const u8) c.Clay_ElementId {
    return c.Clay_GetElementId(str(format("{d}/{s}", .{ key, name })));
}
fn fixed(size: f32) c.Clay_SizingAxis {
    return .{ .type = c.CLAY__SIZING_TYPE_FIXED, .size = .{ .minMax = .{ .min = size, .max = size } } };
}
const grow = c.Clay_SizingAxis{ .type = c.CLAY__SIZING_TYPE_GROW };
const center = c.Clay_ChildAlignment{ .x = c.CLAY_ALIGN_X_CENTER, .y = c.CLAY_ALIGN_Y_CENTER };
const radius = c.Clay_CornerRadius{ .topLeft = 9, .topRight = 9, .bottomLeft = 9, .bottomRight = 9 };
fn band(name: []const u8, y: f32, h: f32, gap: u16) void {
    c.Clay__OpenElementWithId(id(rowId, name));
    c.Clay__ConfigureOpenElement(.{
        .floating = .{ .attachTo = c.CLAY_ATTACH_TO_ROOT, .offset = .{ .x = 28, .y = y } },
        .layout = .{ .sizing = .{ .width = fixed(584), .height = fixed(h) }, .childAlignment = center, .childGap = gap, .padding = .{ .left = if (rowId != 0) 14 else 0, .right = if (rowId != 0) 12 else 0 } },
        .backgroundColor = color(if (rowId == 0) paper else white),
        .cornerRadius = radius,
    });
}
const close = c.Clay__CloseElement;
fn spacer() void {
    c.Clay__OpenElement();
    c.Clay__ConfigureOpenElement(.{ .layout = .{ .sizing = .{ .width = grow } } });
    close();
}

// Keep text alive until the renderer consumes the Clay command array.
const Label = struct { key: u64, name: []const u8, value: []const u8 };
var labels: [16]Label = undefined;
var labelCount: usize = 0;
fn label(name: []const u8, s: []const u8, size: u16, fg: u32) void {
    if (s.len == 0) return;
    const copy = frame.allocator().dupe(u8, s) catch @panic("frame memory");
    for (copy) |*ch| if (ch.* < 32 or ch.* > 126) {
        ch.* = '?';
    };
    if (name.len != 0) {
        labels[labelCount] = .{ .key = rowId, .name = name, .value = copy };
        labelCount += 1;
    }
    c.Clay__OpenTextElement(str(copy), .{ .fontSize = size, .textColor = color(fg) });
}
pub fn heading(title: []const u8, comptime fmt: []const u8, args: anytype) void {
    band("heading", 20, 36, 0);
    defer close();
    label("", title, 24, ink);
    spacer();
    label("count", format(fmt, args), 16, muted);
}
pub const Field = struct {
    buf: [64]u8 = undefined,
    len: usize = 0,
    cursor: usize = 0,
    pub fn value(self: *const Field) []const u8 {
        return self.buf[0..self.len];
    }
    pub fn clear(self: *Field) void {
        self.len = 0;
        self.cursor = 0;
    }
    fn insert(self: *Field, ch: u32) void {
        if (ch < 32 or ch > 126 or self.len == self.buf.len) return;
        std.mem.copyBackwards(u8, self.buf[self.cursor + 1 .. self.len + 1], self.buf[self.cursor..self.len]);
        self.buf[self.cursor] = @intCast(ch);
        self.cursor += 1;
        self.len += 1;
    }
    fn delete(self: *Field) void {
        if (self.cursor == self.len) return;
        std.mem.copyForwards(u8, self.buf[self.cursor .. self.len - 1], self.buf[self.cursor + 1 .. self.len]);
        self.len -= 1;
    }
};
fn measure(s: []const u8) f32 {
    var buf: [70]u8 = undefined;
    const z = std.fmt.bufPrintZ(&buf, "{s}", .{s}) catch unreachable;
    return c.MeasureTextEx(font, z.ptr, 16, 0).x;
}
var first: usize = 0;
pub fn input(f: *Field, placeholder: [:0]const u8) bool {
    field = f;
    band("entry", 72, 46, 12);
    c.Clay__OpenElementWithId(id(0, "input"));
    defer close();
    c.Clay__ConfigureOpenElement(.{ .layout = .{ .sizing = .{ .width = grow, .height = fixed(46) }, .padding = .{ .left = 12 }, .childAlignment = .{ .y = c.CLAY_ALIGN_Y_CENTER } }, .backgroundColor = color(white), .cornerRadius = radius });
    const s = f.value();
    first = 0;
    while (measure(s[first..f.cursor]) > 444) first += 1;
    var last = s.len;
    while (last > f.cursor and measure(s[first..last]) > 444) last -= 1;
    label("", s[first..f.cursor], 16, ink);
    c.Clay__OpenElement();
    c.Clay__ConfigureOpenElement(.{ .layout = .{ .sizing = .{ .width = fixed(2), .height = fixed(20) } }, .backgroundColor = color(blue) });
    close();
    if (s.len == 0) label("", placeholder, 16, muted) else label("", s[f.cursor..last], 16, ink);
    return submit;
}
fn control(name: []const u8, title: []const u8, w: f32, h: f32, bg: u32, fg: u32) bool {
    const target = id(rowId, name);
    const over = c.Clay_PointerOver(target);
    if (starting and over) pressed = target.id;
    const active = pressed == target.id and over;
    c.Clay__OpenElementWithId(target);
    defer close();
    c.Clay__ConfigureOpenElement(.{ .layout = .{ .sizing = .{ .width = fixed(w), .height = fixed(h) }, .childAlignment = center }, .backgroundColor = color(if (active and held) 0xadc6ee else bg), .cornerRadius = radius });
    if (title.len != 0) label("", title, 16, fg);
    if (active and !held) {
        activated = true;
        pressed = null;
        return true;
    }
    return false;
}
pub fn tabs(selection: anytype, comptime titles: []const []const u8) bool {
    band("filters", 134, 34, 8);
    var clicked = false;
    inline for (std.meta.tags(@TypeOf(selection.*)), titles) |tag, title| {
        const active = selection.* == tag;
        if (control(title, title, 86, 34, if (active) 0xdbe8ff else paper, if (active) blue else muted)) {
            selection.* = tag;
            clicked = true;
        }
    }
    spacer();
    return clicked;
}
pub fn row(key: u64) void {
    rowId = key;
    band("panel", @floatFromInt(184 + rowCount * 62), 56, 16);
    rowCount += 1;
}
pub fn end() void {
    close();
    rowId = 0;
}
pub fn check(value: *bool) bool {
    if (control("check", if (value.*) "x" else "", 26, 26, if (value.*) blue else 0xdce5f3, white)) {
        value.* = !value.*;
        return true;
    }
    return false;
}
pub fn text(s: []const u8, done: bool) void {
    c.Clay__OpenElement();
    defer close();
    c.Clay__ConfigureOpenElement(.{ .layout = .{ .sizing = .{ .width = grow }, .layoutDirection = c.CLAY_TOP_TO_BOTTOM } });
    // Break even a single unspaced title to fit the text column.
    var rest = s;
    while (rest.len > 0) {
        var n = rest.len;
        while (n > 1 and measure(rest[0..n]) > 418) n -= 1;
        label("", rest[0..n], 16, if (done) muted else ink);
        rest = rest[n..];
    }
    labels[labelCount] = .{ .key = rowId, .name = "task", .value = format("{s}", .{s}) };
    labelCount += 1;
}
pub fn empty(s: []const u8) void {
    band("empty-panel", 306, 40, 0);
    defer close();
    label("empty", s, 16, muted);
}
pub fn status(comptime fmt: []const u8, args: anytype) void {
    spacer();
    label("page", format(fmt, args), 16, muted);
    spacer();
}
pub fn button(title: []const u8, role: enum { primary, toolbar, danger, back, forward, warning }) bool {
    switch (role) {
        .primary => {
            defer close();
            return control(title, title, 94, 46, blue, white);
        },
        .toolbar => {
            defer close();
            return control(title, title, 136, 34, paper, muted);
        },
        .danger => return control(title, title, 82, 36, white, 0xb33743),
        .back => {
            band("footer", 566, 34, 0);
            return control(title, title, 110, 34, white, blue);
        },
        .forward => {
            defer close();
            return control(title, title, 110, 34, white, blue);
        },
        .warning => {
            band("message", 605, 30, 0);
            defer close();
            return control("retry", title, 190, 30, 0xffe4e5, 0xb33743);
        },
    }
}
fn layout(app: type) c.Clay_RenderCommandArray {
    _ = frame.reset(.retain_capacity);
    labelCount = 0;
    rowCount = 0;
    c.Clay_BeginLayout();
    app.view();
    return c.Clay_EndLayout(0);
}
fn draw(app: type) void {
    var commands = layout(app);
    starting = false;
    if (activated or submit) {
        activated = false;
        submit = false;
        if (@hasDecl(app, "effect")) app.effect();
        commands = layout(app);
    }
    if (!held) pressed = null;
    c.BeginDrawing();
    c.ClearBackground(.{ .r = 245, .g = 247, .b = 252, .a = 255 });
    Clay_Raylib_Render(commands, &font);
    const before = std.time.nanoTimestamp();
    c.EndDrawing();
    present_ns += std.time.nanoTimestamp() - before;
    uploaded = 640 * 640;
}
fn pointer(pos: c.Clay_Vector2, down: bool) void {
    starting = down and !held;
    held = down;
    c.Clay_SetPointerState(pos, down);
    if (starting and c.Clay_PointerOver(id(0, "input"))) {
        const x = pos.x - 40;
        field.cursor = first;
        while (field.cursor < field.len and measure(field.value()[first .. field.cursor + 1]) <= x) field.cursor += 1;
    }
}
fn keyDown(code: c_int) bool {
    return c.IsKeyPressed(code) or c.IsKeyPressedRepeat(code);
}
fn keyboard() void {
    const command = c.IsKeyDown(c.KEY_LEFT_SUPER) or c.IsKeyDown(c.KEY_RIGHT_SUPER) or c.IsKeyDown(c.KEY_LEFT_CONTROL);
    if (command and c.IsKeyPressed(c.KEY_V)) {
        if (c.GetClipboardText()) |p| for (std.mem.span(p)) |ch| field.insert(ch);
    }
    while (true) {
        const ch = c.GetCharPressed();
        if (ch == 0) break;
        if (!command) field.insert(@intCast(ch));
    }
    if (keyDown(c.KEY_BACKSPACE) and field.cursor > 0) {
        field.cursor -= 1;
        field.delete();
    }
    if (keyDown(c.KEY_DELETE)) field.delete();
    if (keyDown(c.KEY_LEFT) and field.cursor > 0) field.cursor -= 1;
    if (keyDown(c.KEY_RIGHT) and field.cursor < field.len) field.cursor += 1;
    submit = c.IsKeyPressed(c.KEY_ENTER) or c.IsKeyPressed(c.KEY_KP_ENTER);
}
pub fn run(app: type, testFn: fn ([]const u8) anyerror!void) !void {
    const scenario = std.posix.getenv("VID_TODO_TEST");
    c.SetTraceLogLevel(c.LOG_ERROR);
    c.SetConfigFlags(if (scenario != null) c.FLAG_WINDOW_HIDDEN else 0);
    c.InitWindow(640, 640, "VID • Clay + Raylib");
    if (!c.IsWindowReady()) return error.Window;
    defer c.CloseWindow();
    font = c.LoadFontEx("/System/Library/Fonts/Supplemental/Arial.ttf", 48, null, 0);
    defer c.UnloadFont(font);
    c.SetTextureFilter(font.texture, c.TEXTURE_FILTER_BILINEAR);
    const mem = try std.heap.c_allocator.alloc(u8, c.Clay_MinMemorySize());
    defer std.heap.c_allocator.free(mem);
    defer frame.deinit();
    _ = c.Clay_Initialize(c.Clay_CreateArenaWithCapacityAndMemory(mem.len, mem.ptr), .{ .width = 640, .height = 640 }, .{});
    installTextMeasure(&font);
    refresh = &struct {
        fn redraw() void {
            draw(app);
        }
    }.redraw;
    if (scenario) |s| {
        refresh();
        try testFn(s);
        return;
    }
    c.EnableEventWaiting();
    while (!c.WindowShouldClose()) {
        refresh();
        const mouse = c.GetMousePosition();
        pointer(.{ .x = mouse.x, .y = mouse.y }, c.IsMouseButtonDown(c.MOUSE_BUTTON_LEFT));
        keyboard();
    }
}
pub fn typeText(s: []const u8, enter: bool) void {
    for (s) |ch| field.insert(ch);
    submit = enter;
    refresh();
}
pub fn widget(key: u64, name: []const u8) !u32 {
    for (labels[0..labelCount]) |l| if (l.key == key and std.mem.eql(u8, l.name, name)) return id(key, name).id;
    return error.MissingLabel;
}
pub fn expect(key: u64, name: []const u8, want: []const u8) !void {
    for (labels[0..labelCount]) |l| if (l.key == key and std.mem.eql(u8, l.name, name) and std.mem.eql(u8, l.value, want)) return;
    std.debug.print("Expected {s}\n", .{want});
    return error.WrongLabel;
}
pub fn click(key: u64, name: []const u8) !void {
    const target = id(key, name);
    const box = c.Clay_GetElementData(target).boundingBox;
    const pt = c.Clay_Vector2{ .x = box.x + box.width / 2, .y = box.y + box.height / 2 };
    pointer(pt, true);
    refresh();
    if (pressed != target.id) {
        std.debug.print("Missed {s} at {any}\n", .{ name, pt });
        return error.ClickFailed;
    }
    pointer(pt, false);
    refresh();
}
