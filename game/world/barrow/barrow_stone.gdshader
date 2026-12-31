shader_type spatial;
// Muri, pilastri, massi, gradini e cocci dei tumuli (barrow_lit): la trama si proietta dal mondo, sulla faccia che guarda il pezzo. Quello che
// sta fra la camera e il PG si dissolve e ne resta il piede.
render_mode unshaded, shadows_disabled, fog_disabled;

#include "barrow_lit.gdshaderinc"
