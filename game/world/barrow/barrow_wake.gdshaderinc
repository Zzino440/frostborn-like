// La stanza che si sta accendendo dietro una porta appena aperta (BarrowLight._show_wake), uguale per tutto quello che aspetta la luce.
uniform vec4 wake = vec4(0.0, 0.0, 100.0, -100000.0);                  // da dove si accende (XZ), fin dove è arrivata, il suo lato sud
uniform vec3 wake_box = vec3(-100000.0, 100000.0, -100000.0);          // e gli altri tre: ovest, est, nord

// Il punto sta in un'altra stanza: lì c'è già tutta la luce che c'è.
bool elsewhere(vec2 at) {
	return at.y > wake.w || at.x < wake_box.x || at.x > wake_box.y || at.y < wake_box.z;
}
