shader_type spatial;
// La torcia al muro (barrow_lit): ferro e legna dall'atlante suo, e la testa che arde sotto la fiamma.
render_mode unshaded, shadows_disabled, fog_disabled;

#define ATLAS
#define CHARRED
#define GLOSSY
#define HANGS
#include "barrow_lit.gdshaderinc"
