shader_type spatial;
// Il baule del gioco dentro un tumulo (barrow_lit): ha le sue UV e nessun colore nei vertici.
render_mode unshaded, shadows_disabled, fog_disabled;

#define ATLAS
#define BARE
#include "barrow_lit.gdshaderinc"
