#ifndef LV_CONF_H
#define LV_CONF_H
#define LV_COLOR_DEPTH 32
#define LV_FONT_MONTSERRAT_16 1
#define LV_FONT_MONTSERRAT_24 1
#define LV_FONT_MONTSERRAT_28 1 // The same three sizes for Retina screens.
#define LV_FONT_MONTSERRAT_32 1
#define LV_FONT_MONTSERRAT_48 1
#define LV_USE_THEME_DEFAULT 0
#define LV_USE_THEME_SIMPLE 0
#define LV_USE_THEME_MONO 0
#define LV_USE_TINY_TTF 1
// LVGL 9.4 orders this cache with an 8-bit result, which corrupts it for glyphs
// more than 127 apart once it is full. Zero looks kerning up each time.
#define LV_TINY_TTF_CACHE_KERNING_CNT 0
#define LV_USE_STDLIB_MALLOC LV_STDLIB_CLIB
#endif
