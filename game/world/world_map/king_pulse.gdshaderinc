// Il battito di chi sta sotto un tumulo: lo stesso per la pietra (king_mound) e per quello che le si muove attorno (king_sparks, king_lights).
const float BEAT = 4.2;                  // secondi fra una coppia di martellate e l'altra
const float SECOND = 0.75;               // il secondo colpo viene dopo tanto
const float TRIP = 28.0;                 // quanto ci mette una luce ad arrivare alla porta del Senza Nome
const float LIGHTS = 7.0;

// Ketill lavora ancora: due colpi e una pausa. 1 sul colpo, poi si spegne piano.
float hammer(float t) {
	t = mod(t, BEAT);
	return max(exp(-t * 1.9), 0.8 * exp(-max(t - SECOND, 0.0) * 1.5) * step(SECOND, t));
}

// Skarde è fermo, il ghiaccio no: un respiro lento, mai proprio uguale.
float breath(float t) {
	return 0.5 + 0.5 * sin(t * 0.85) * (0.75 + 0.25 * sin(t * 0.31));
}

// La porta del Senza Nome si ravviva ogni volta che una luce entra.
float arrival(float t) {
	t = mod(t, TRIP / LIGHTS);
	return smoothstep(0.0, 0.25, t) * exp(-t * 0.9);
}
