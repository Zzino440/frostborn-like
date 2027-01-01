shader_type spatial;
// Il pavimento dei tumuli: terra e lastre. È la cosa che riempie lo schermo, quindi è la più leggera (barrow_lit): opaca, sempre da sopra,
// niente dissolvenza. È anche la sola con la foschia, che sta sotto il ginocchio.
render_mode unshaded, shadows_disabled, fog_disabled;

#define GROUND
#include "barrow_lit.gdshaderinc"
