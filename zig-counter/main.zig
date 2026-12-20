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

const Action = enum {
    increment,
    reset,

    fn id(self: Action) c.Clay_ElementId {
        return c.Clay_GetElementId(string(@tagName(self)));
    }

    fn button(self: Action, label: []const u8, pressed: ?Action) void {
        const hover = c.Clay_PointerOver(self.id());
        c.Clay__OpenElementWithId(self.id());
        defer c.Clay__CloseElement();
        c.Clay__ConfigureOpenElement(.{
            .layout = .{ .padding = .{ .left = 16, .right = 16, .top = 9, .bottom = 9 } },
            .backgroundColor = if (!hover) rgb(40, 88, 190) else if (pressed == self) rgb(21, 57, 135) else rgb(58, 112, 221),
            .cornerRadius = .{ .topLeft = 8, .topRight = 8, .bottomLeft = 8, .bottomRight = 8 },
        });
        c.Clay__OpenTextElement(string(label), .{ .fontSize = 16, .textColor = rgb(255, 255, 255) });
    }
};

fn rgb(r: f32, g: f32, b: f32) c.Clay_Color {
    return .{ .r = r, .g = g, .b = b, .a = 255 };
}

const Counter = struct {
    count: usize = 0,
    pressed: ?Action = null,
    down: bool = false,

    fn pointer(self: *Counter, pos: c.Clay_Vector2, down: bool) void {
        c.Clay_SetPointerState(pos, down);
        if (self.down == down) return;
        self.down = down;
        var over: ?Action = null;
        for ([_]Action{ .increment, .reset }) |action| {
            if (c.Clay_PointerOver(action.id())) over = action;
        }
        if (down) {
            self.pressed = over;
        } else {
            if (over == self.pressed) {
                if (over) |action| switch (action) {
                    .increment => self.count += 1,
                    .reset => self.count = 0,
                };
            }
            self.pressed = null;
        }
    }

    fn draw(self: Counter, font: *c.Font) void {
        var buf: [48]u8 = undefined;
        const label = std.fmt.bufPrint(&buf, "Count: {d}", .{self.count}) catch unreachable;
        const grow = c.Clay_SizingAxis{ .type = c.CLAY__SIZING_TYPE_GROW };
        c.Clay_BeginLayout();
        c.Clay__OpenElement();
        c.Clay__ConfigureOpenElement(.{ .layout = .{
            .sizing = .{ .width = grow, .height = grow },
            .layoutDirection = c.CLAY_TOP_TO_BOTTOM,
            .childGap = 16,
            .childAlignment = .{ .x = c.CLAY_ALIGN_X_CENTER, .y = c.CLAY_ALIGN_Y_CENTER },
        } });
        c.Clay__OpenTextElement(string(label), .{ .fontSize = 24, .textColor = rgb(23, 34, 61) });
        c.Clay__OpenElement();
        c.Clay__ConfigureOpenElement(.{ .layout = .{ .childGap = 8 } });
        Action.increment.button("Increment", self.pressed);
        Action.reset.button("Reset", self.pressed);
        c.Clay__CloseElement();
        c.Clay__CloseElement();
        const commands = c.Clay_EndLayout(c.GetFrameTime());
        c.BeginDrawing();
        c.ClearBackground(.{ .r = 245, .g = 247, .b = 252, .a = 255 });
        Clay_Raylib_Render(commands, font);
        c.EndDrawing();
    }
};

export fn main() c_int {
    run() catch return 1;
    return 0;
}

fn run() !void {
    const testing = std.posix.getenv("VID_COUNTER_TEST") != null;
    c.SetTraceLogLevel(c.LOG_ERROR);
    c.SetConfigFlags(if (testing) c.FLAG_WINDOW_HIDDEN else c.FLAG_WINDOW_HIGHDPI);
    c.InitWindow(360, 200, "VID • Zig + Raylib + Clay");
    if (!c.IsWindowReady()) return error.WindowFailed;
    defer c.CloseWindow();
    var font = c.LoadFontEx("/System/Library/Fonts/Supplemental/Arial.ttf", 48, null, 0);
    defer c.UnloadFont(font);
    c.SetTextureFilter(font.texture, c.TEXTURE_FILTER_BILINEAR);
    const memory = try std.heap.c_allocator.alloc(u8, c.Clay_MinMemorySize());
    defer std.heap.c_allocator.free(memory);
    _ = c.Clay_Initialize(c.Clay_CreateArenaWithCapacityAndMemory(memory.len, memory.ptr), .{ .width = 360, .height = 200 }, .{});
    installTextMeasure(&font);
    var counter = Counter{};
    if (testing) {
        const out = std.io.getStdOut().writer();
        counter.draw(&font);
        try out.print("{d}\n", .{counter.count});
        for ([_]Action{ .increment, .increment, .reset }) |action| {
            const box = c.Clay_GetElementData(action.id()).boundingBox;
            const center = c.Clay_Vector2{ .x = box.x + box.width / 2, .y = box.y + box.height / 2 };
            counter.pointer(center, true);
            counter.pointer(center, false);
            counter.draw(&font);
            try out.print("{d}\n", .{counter.count});
        }
        return;
    }
    c.EnableEventWaiting();
    while (!c.WindowShouldClose()) {
        counter.draw(&font);
        const mouse = c.GetMousePosition();
        counter.pointer(.{ .x = mouse.x, .y = mouse.y }, c.IsMouseButtonDown(c.MOUSE_BUTTON_LEFT));
    }
}
