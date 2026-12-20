#define CLAY_IMPLEMENTATION
#include "clay.h"
#include "renderers/raylib/clay_renderer_raylib.c"

static Font font;
static void *arena;
static int pressed;
static bool testing;

static void button(Clay_ElementId id, Clay_String label, int action) {
    bool hover = Clay_PointerOver(id);
    Clay_Color fill = !hover ? (Clay_Color){40, 88, 190, 255}
        : pressed == action ? (Clay_Color){21, 57, 135, 255}
                            : (Clay_Color){58, 112, 221, 255};
    CLAY(id, {
        .layout = {.padding = {16, 16, 9, 9}},
        .backgroundColor = fill, .cornerRadius = CLAY_CORNER_RADIUS(8)
    }) {
        CLAY_TEXT(label, {.fontSize = 16, .textColor = {255,255,255,255}});
    }
}

static void draw(double count) {
    char buffer[48];
    int length = snprintf(buffer, sizeof buffer, "Count: %.0f", count);
    Clay_String label = {.chars = buffer, .length = length};
    Clay_BeginLayout();
    CLAY_AUTO_ID({.layout = {
        .sizing = {CLAY_SIZING_GROW(), CLAY_SIZING_GROW()},
        .layoutDirection = CLAY_TOP_TO_BOTTOM, .childGap = 16,
        .childAlignment = {CLAY_ALIGN_X_CENTER, CLAY_ALIGN_Y_CENTER}
    }}) {
        CLAY_TEXT(label, {.fontSize = 24, .textColor = {23,34,61,255}});
        CLAY_AUTO_ID({.layout = {.childGap = 8}}) {
            button(CLAY_ID("increment"), CLAY_STRING("Increment"), 1);
            button(CLAY_ID("reset"), CLAY_STRING("Reset"), 2);
        }
    }
    Clay_RenderCommandArray commands = Clay_EndLayout(GetFrameTime());
    BeginDrawing();
    ClearBackground((Color){245,247,252,255});
    Clay_Raylib_Render(commands, &font);
    EndDrawing();
}

static int pointer(Clay_Vector2 pos, bool down) {
    Clay_SetPointerState(pos, down);
    int over = Clay_PointerOver(CLAY_ID("increment")) ? 1 :
               Clay_PointerOver(CLAY_ID("reset")) ? 2 : 0;
    int clicked = !down && pressed == over ? over : 0;
    static bool wasDown;
    if (down && !wasDown) pressed = over;
    if (!down) pressed = 0;
    wasDown = down;
    return clicked;
}

double js_vid_frame(double count) {
    if (!arena) {
        testing = getenv("VID_COUNTER_TEST") != NULL;
        SetTraceLogLevel(LOG_ERROR);
        SetConfigFlags(testing ? FLAG_WINDOW_HIDDEN : FLAG_WINDOW_HIGHDPI);
        InitWindow(360, 200, "VID • Raylib + Clay");
        if (!IsWindowReady()) exit(1);
        font = LoadFontEx("/System/Library/Fonts/Supplemental/Arial.ttf", 48, NULL, 0);
        SetTextureFilter(font.texture, TEXTURE_FILTER_BILINEAR);
        uint32_t size = Clay_MinMemorySize();
        arena = malloc(size);
        if (!arena) exit(1);
        Clay_Initialize(Clay_CreateArenaWithCapacityAndMemory(size, arena),
                        (Clay_Dimensions){360,200}, (Clay_ErrorHandler){0});
        Clay_SetMeasureTextFunction(Raylib_MeasureText, &font);
        if (!testing) EnableEventWaiting();
    }

    draw(count);
    if (testing) {
        static int step;
        printf("%.0f\n", count);
        if (step < 3) {
            Clay_ElementId id = step++ < 2 ? CLAY_ID("increment") : CLAY_ID("reset");
            Clay_BoundingBox box = Clay_GetElementData(id).boundingBox;
            Clay_Vector2 center = {box.x + box.width/2, box.y + box.height/2};
            pointer(center, true);
            return pointer(center, false);
        }
    } else if (!WindowShouldClose()) {
        Vector2 mouse = GetMousePosition();
        return pointer((Clay_Vector2){mouse.x,mouse.y}, IsMouseButtonDown(MOUSE_BUTTON_LEFT));
    }
    UnloadFont(font);
    CloseWindow();
    free(arena);
    arena = NULL;
    return -1;
}
