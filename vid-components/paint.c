// Drawing for theme.zig and animations for motion.zig. LVGL's structs for these
// use bit fields, which Zig can't read, so they are filled in here.
#include "lvgl.h"
#include <stdlib.h>

typedef struct {
    int32_t radius, opacity;
    lv_color_t color, gradient;
    int32_t alpha;
    int32_t gradient_dir;
    const void *image;
    int32_t tile;
    int32_t border, border_sides;
    lv_color_t border_color;
    int32_t blur, spread, shadow_x, shadow_y, shadow_opacity;
    lv_color_t shadow_color;
} vid_box;

void vid_draw_box(lv_layer_t *layer, const lv_area_t *area, const vid_box *box) {
    lv_draw_rect_dsc_t dsc;
    lv_draw_rect_dsc_init(&dsc);
    dsc.radius = box->radius;
    dsc.bg_opa = box->opacity * box->alpha / 255;
    dsc.border_opa = dsc.bg_image_opa = box->alpha;
    dsc.bg_color = box->color;
    dsc.bg_grad.dir = box->gradient_dir;
    dsc.bg_grad.stops_count = 2;
    dsc.bg_grad.stops[0] = (lv_grad_stop_t){ .color = box->color, .opa = 255, .frac = 0 };
    dsc.bg_grad.stops[1] = (lv_grad_stop_t){ .color = box->gradient, .opa = 255, .frac = 255 };
    dsc.bg_image_src = box->image;
    dsc.bg_image_tiled = box->tile;
    dsc.border_width = box->border;
    dsc.border_side = box->border_sides;
    dsc.border_color = box->border_color;
    dsc.shadow_width = box->blur;
    dsc.shadow_spread = box->spread;
    dsc.shadow_offset_x = box->shadow_x;
    dsc.shadow_offset_y = box->shadow_y;
    dsc.shadow_opa = box->shadow_opacity * box->alpha / 255;
    dsc.shadow_color = box->shadow_color;
    lv_draw_rect(layer, &dsc, area);
}
void vid_draw_line(lv_layer_t *layer, int x1, int y1, int x2, int y2, lv_color_t color, int width, int opacity) {
    lv_draw_line_dsc_t dsc;
    lv_draw_line_dsc_init(&dsc);
    dsc.p1.x = x1; dsc.p1.y = y1;
    dsc.p2.x = x2; dsc.p2.y = y2;
    dsc.color = color;
    dsc.width = width;
    dsc.opa = opacity;
    dsc.round_start = dsc.round_end = 1;
    lv_draw_line(layer, &dsc);
}
void vid_draw_triangle(lv_layer_t *layer, const int points[6], lv_color_t color, int opacity) {
    lv_draw_triangle_dsc_t dsc;
    lv_draw_triangle_dsc_init(&dsc);
    for (int i = 0; i < 3; i++) {
        dsc.p[i].x = points[2 * i];
        dsc.p[i].y = points[2 * i + 1];
    }
    dsc.color = color;
    dsc.opa = opacity;
    lv_draw_triangle(layer, &dsc);
}
// Text in an object's own style, at another place and color.
void vid_draw_text(lv_layer_t *layer, lv_obj_t *obj, const char *text, const lv_font_t *font,
                   const lv_area_t *area, lv_color_t color, int opacity, bool one_line, bool left) {
    lv_draw_label_dsc_t dsc;
    lv_draw_label_dsc_init(&dsc);
    lv_obj_init_draw_label_dsc(obj, LV_PART_MAIN, &dsc);
    dsc.text = text;
    dsc.text_local = 1; // Drawing happens after this returns.
    dsc.color = color;
    if (opacity >= 0) dsc.opa = opacity;
    if (font) dsc.font = font;
    if (one_line) dsc.flag |= LV_TEXT_FLAG_EXPAND;
    if (left) dsc.align = LV_TEXT_ALIGN_LEFT;
    lv_draw_label(layer, &dsc, area);
}
// An image LVGL can draw, from BGRA pixels it may keep.
const void *vid_image(uint8_t *pixels, int width, int height, int scale) {
    if (scale > 1) { // LVGL draws one image pixel per screen pixel.
        uint32_t *from = (uint32_t *)pixels, *to = malloc((size_t)width * height * scale * scale * 4);
        for (int y = 0; y < height * scale; y++)
            for (int x = 0; x < width * scale; x++) to[y * width * scale + x] = from[y / scale * width + x / scale];
        free(pixels);
        pixels = (uint8_t *)to;
        width *= scale;
        height *= scale;
    }
    lv_image_dsc_t *image = calloc(1, sizeof *image);
    image->header.magic = LV_IMAGE_HEADER_MAGIC;
    image->header.cf = LV_COLOR_FORMAT_ARGB8888;
    image->header.w = width;
    image->header.h = height;
    image->header.stride = width * 4;
    image->data_size = width * height * 4;
    image->data = pixels;
    return image;
}
static bool (*find_glyph)(const lv_font_t *, lv_font_glyph_dsc_t *, uint32_t, uint32_t);
static bool glyph_of(const lv_font_t *font, lv_font_glyph_dsc_t *glyph, uint32_t letter, uint32_t next) {
    // Text fonts may have private characters of their own. A chosen icon font's win.
    bool icon = letter >= 0xe000 && letter <= 0xf8ff;
    if (icon && font->fallback->get_glyph_dsc == glyph_of) return false;
    if (!find_glyph(font, glyph, letter, next)) return false;
    glyph->ofs_y -= (int)(intptr_t)font->user_data;
    return true;
}
// `fallback` supplies characters the font doesn't have. `lower` is in pixels.
lv_font_t *vid_font(const void *data, size_t size, int pixels, int lower, const lv_font_t *fallback) {
    lv_font_t *font = lv_tiny_ttf_create_data(data, size, pixels);
    if (!font) return NULL;
    font->fallback = fallback;
    font->user_data = (void *)(intptr_t)lower;
    find_glyph = font->get_glyph_dsc; // The same for every TrueType font.
    font->get_glyph_dsc = glyph_of;
    return font;
}
// Call step with 0 to `steps`, fast at first and then slowing down.
void vid_animate(void *target, lv_anim_exec_xcb_t step, int32_t steps, uint32_t ms) {
    lv_anim_t anim;
    lv_anim_init(&anim);
    lv_anim_set_var(&anim, target);
    lv_anim_set_exec_cb(&anim, step);
    lv_anim_set_values(&anim, 0, steps);
    lv_anim_set_duration(&anim, ms);
    lv_anim_set_path_cb(&anim, lv_anim_path_ease_out);
    lv_anim_start(&anim);
}
