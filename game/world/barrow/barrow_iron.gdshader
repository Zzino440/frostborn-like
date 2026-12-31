shader_type spatial;
// Il ferro dei tumuli (barrow_lit): grate, catene, lame. Prende il riflesso del fuoco anche asciutto.
render_mode unshaded, shadows_disabled, fog_disabled;

#define GLOSSY
#define HANGS
#include "barrow_lit.gdshaderinc"
