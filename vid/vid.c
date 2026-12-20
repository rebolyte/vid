#define CLAY_IMPLEMENTATION
#include "clay.h"
#include "renderers/raylib/clay_renderer_raylib.c"
#include <sqlite3.h>

// Single-frame probe. Negative results identify the failed check.
double js_vid_layout(double width) {
    if (sqlite3_libversion_number() <= 0) return -2;
    if (width < 12 || width > 4096) return -3;

    uint32_t size = Clay_MinMemorySize();
    void *memory = malloc(size);
    if (!memory) return -4;
    Clay_Initialize(Clay_CreateArenaWithCapacityAndMemory(size, memory),
                    (Clay_Dimensions){width, 320}, (Clay_ErrorHandler){0});
    Clay_BeginLayout();
    CLAY_AUTO_ID({
        .layout = {.sizing = {CLAY_SIZING_PERCENT(0.5f), CLAY_SIZING_FIXED(20)}},
        .backgroundColor = {255, 0, 0, 255}
    }) {}
    Clay_RenderCommandArray commands = Clay_EndLayout(0);
    double result = -1;

    SetTraceLogLevel(LOG_ERROR);
    SetConfigFlags(FLAG_WINDOW_HIDDEN);
    InitWindow((int)width, 320, "VID test");
    if (!IsWindowReady()) {
        free(memory);
        return -5;
    }
    RenderTexture2D target = LoadRenderTexture((int)width, 320);
    if (IsRenderTextureValid(target)) {
        BeginTextureMode(target);
        ClearBackground(BLACK);
        Clay_Raylib_Render(commands, NULL);
        EndTextureMode();

        Image image = LoadImageFromTexture(target.texture);
        if (IsImageValid(image)) {
            ImageFlipVertical(&image);
            Color left = GetImageColor(image, image.width / 2 - 1, 5);
            Color right = GetImageColor(image, image.width / 2, 5);
            if (commands.length && left.r == 255 && !left.g && !left.b &&
                !right.r && !right.g && !right.b) {
                result = commands.internalArray[0].boundingBox.width;
            }
            UnloadImage(image);
        }
        UnloadRenderTexture(target);
    }
    CloseWindow();
    free(memory);
    return result;
}
