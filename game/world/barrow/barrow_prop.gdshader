shader_type spatial;
// Arredi e porte dei tumuli, dall'atlante (barrow_lit): legno, osso, stoffa, cuoio.
render_mode unshaded, shadows_disabled, fog_disabled;

#define ATLAS
#define HANGS
#include "barrow_lit.gdshaderinc"
