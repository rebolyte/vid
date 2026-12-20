const std = @import("std");
const c = @cImport({
    @cInclude("raylib.h");
    @cInclude("clay.h");
});
extern fn installTextMeasure(font: *c.Font) void;
extern fn Clay_Raylib_Render(commands: c.Clay_RenderCommandArray, font: *c.Font) void;

fn string(s: []const u8) c.Clay_String {
    return .{ .chars = s.ptr, .length = @intCast(s.len) };
}

fn rgb(r: f32, g: f32, b: f32) c.Clay_Color {
    return .{ .r = r, .g = g, .b = b, .a = 255 };
}

const Layout = struct { gap: u16 = 0, center: bool = false };
var depth: usize = 0;
var frame_memory = std.heap.ArenaAllocator.init(std.heap.c_allocator);
var pressed: ?u32 = null;
var down = false;
var just_pressed = false;
var activated = false;

pub fn column(options: Layout) void {
    begin(options, c.CLAY_TOP_TO_BOTTOM);
}

pub fn row(options: Layout) void {
    begin(options, c.CLAY_LEFT_TO_RIGHT);
}

fn begin(options: Layout, direction: c.Clay_LayoutDirection) void {
    const grow = c.Clay_SizingAxis{ .type = c.CLAY__SIZING_TYPE_GROW };
    c.Clay__OpenElement();
    c.Clay__ConfigureOpenElement(.{ .layout = .{
        .sizing = if (depth == 0) .{ .width = grow, .height = grow } else .{},
        .layoutDirection = direction,
        .childGap = options.gap,
        .childAlignment = if (options.center) .{ .x = c.CLAY_ALIGN_X_CENTER, .y = c.CLAY_ALIGN_Y_CENTER } else .{},
    } });
    depth += 1;
}

pub fn end() void {
    depth -= 1;
    c.Clay__CloseElement();
}

pub fn text(comptime fmt: []const u8, args: anytype) void {
    const label = std.fmt.allocPrint(frame_memory.allocator(), fmt, args) catch @panic("Frame allocation failed");
    c.Clay__OpenTextElement(string(label), .{ .fontSize = 24, .textColor = rgb(23, 34, 61) });
}

pub fn button(label: []const u8) bool {
    const id = c.Clay_GetElementId(string(label));
    const hover = c.Clay_PointerOver(id);
    if (hover and just_pressed) pressed = id.id;
    const active = pressed == id.id;
    c.Clay__OpenElementWithId(id);
    defer c.Clay__CloseElement();
    c.Clay__ConfigureOpenElement(.{
        .layout = .{ .padding = .{ .left = 16, .right = 16, .top = 9, .bottom = 9 } },
        .backgroundColor = if (!hover) rgb(40, 88, 190) else if (active and down) rgb(21, 57, 135) else rgb(58, 112, 221),
        .cornerRadius = .{ .topLeft = 8, .topRight = 8, .bottomLeft = 8, .bottomRight = 8 },
    });
    c.Clay__OpenTextElement(string(label), .{ .fontSize = 16, .textColor = rgb(255, 255, 255) });
    if (hover and active and !down) {
        activated = true;
        pressed = null;
        return true;
    }
    return false;
}

fn layout(view: fn () void) c.Clay_RenderCommandArray {
    _ = frame_memory.reset(.retain_capacity);
    c.Clay_BeginLayout();
    view();
    return c.Clay_EndLayout(c.GetFrameTime());
}

fn draw(view: fn () void, font: *c.Font, pos: c.Clay_Vector2, held: bool) c.Clay_RenderCommandArray {
    c.Clay_SetPointerState(pos, held);
    just_pressed = held and !down;
    down = held;
    activated = false;
    var commands = layout(view);
    if (!down) pressed = null;
    // Earlier labels may have changed. Refresh before blocking for the next event.
    if (activated) commands = layout(view);
    c.BeginDrawing();
    c.ClearBackground(.{ .r = 245, .g = 247, .b = 252, .a = 255 });
    Clay_Raylib_Render(commands, font);
    c.EndDrawing();
    return commands;
}

pub fn run(view: fn () void, clicks: []const []const u8) !void {
    const testing = std.posix.getenv("VID_COUNTER_TEST") != null;
    defer frame_memory.deinit();
    c.SetTraceLogLevel(c.LOG_ERROR);
    c.SetConfigFlags(if (testing) c.FLAG_WINDOW_HIDDEN else c.FLAG_WINDOW_HIGHDPI);
    c.InitWindow(360, 200, "VID • Zig components");
    if (!c.IsWindowReady()) return error.WindowFailed;
    defer c.CloseWindow();
    var font = c.LoadFontEx("/System/Library/Fonts/Supplemental/Arial.ttf", 48, null, 0);
    defer c.UnloadFont(font);
    c.SetTextureFilter(font.texture, c.TEXTURE_FILTER_BILINEAR);
    const memory = try std.heap.c_allocator.alloc(u8, c.Clay_MinMemorySize());
    defer std.heap.c_allocator.free(memory);
    _ = c.Clay_Initialize(c.Clay_CreateArenaWithCapacityAndMemory(memory.len, memory.ptr), .{ .width = 360, .height = 200 }, .{});
    installTextMeasure(&font);
    if (testing) {
        try report(draw(view, &font, .{}, false));
        for (clicks) |label| {
            const box = c.Clay_GetElementData(c.Clay_GetElementId(string(label))).boundingBox;
            const center = c.Clay_Vector2{ .x = box.x + box.width / 2, .y = box.y + box.height / 2 };
            _ = draw(view, &font, center, true);
            try report(draw(view, &font, center, false));
        }
        return;
    }
    c.EnableEventWaiting();
    while (!c.WindowShouldClose()) {
        const mouse = c.GetMousePosition();
        _ = draw(view, &font, .{ .x = mouse.x, .y = mouse.y }, c.IsMouseButtonDown(c.MOUSE_BUTTON_LEFT));
    }
}

fn report(commands: c.Clay_RenderCommandArray) !void {
    for (commands.internalArray[0..@intCast(commands.length)]) |cmd| {
        if (cmd.commandType == c.CLAY_RENDER_COMMAND_TYPE_TEXT) {
            const label = cmd.renderData.text.stringContents;
            return std.io.getStdOut().writer().print("{s}\n", .{label.chars[0..@intCast(label.length)]});
        }
    }
    return error.MissingLabel;
}
