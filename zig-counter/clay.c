// Compile upstream Clay and its Raylib renderer once. Expose the static text hook.
#define CLAY_IMPLEMENTATION
#include "clay.h"
#include "renderers/raylib/clay_renderer_raylib.c"

void installTextMeasure(Font *font) {
    Clay_SetMeasureTextFunction(Raylib_MeasureText, font);
}
