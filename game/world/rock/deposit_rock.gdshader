// Pietra dei giacimenti (rock.tscn e varianti): le texture del modello come il suo materiale standard, più per roccia
// la tinta e il minerale: dentro le cavità dei punti `Ore` occupati e nel solco tra due punti vicini la superficie diventa
// minerale a faccette (metallo con riflessi diversi per faccetta), attorno un bordo ossidato e più in là un alone con puntini.
// Così la vena fa parte della roccia; i cristalli (deposit.gd, ore_crystal.gdshader) spuntano da lì.
// Un ShaderMaterial per minerale (assets/environment/rocks/…_rock_material.tres), condiviso da tutte le rocce di quel tipo:
// quello che cambia da roccia a roccia sono gli instance uniform, impostati da deposit.gd.
shader_type spatial;
#include "res://game/world/ambience/snow.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable; // R occlusione, G ruvidità, B metallo
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec3 ore_points[8];                              // posizioni dei punti Ore_01…08 nello spazio della mesh (le scrive deposit.gd)
uniform vec3 ore_color : source_color = vec3(0.4);       // minerale nella vena
uniform float ore_metallic = 0.9;
uniform float ore_roughness = 0.3;
uniform vec3 patina_color : source_color = vec3(0.5);    // bordo ossidato tra minerale e pietra (ruggine, malachite)
uniform vec3 halo_color : source_color = vec3(1.0);      // moltiplica la pietra vicino alla vena (1 = niente alone)
uniform vec3 fleck_color : source_color = vec3(0.5);
uniform float socket_radius = 0.12;                      // minerale fin qui attorno a un punto (metri del modello, cavità 0,16)
uniform float groove_radius = 0.032;                     // e fin qui dalla linea tra due punti (solco)
uniform float halo_radius = 0.30;
uniform float fleck_density : hint_range(0.0, 0.5) = 0.12;

instance uniform int ore_mask = 0;                       // bit i = punto i ancora pieno di minerale
instance uniform int halo_mask = 0;                      // bit i = punto i occupato all'inizio (la pietra resta macchiata)
instance uniform vec3 tint = vec3(1.0);

varying vec3 local_pos;
varying float snow_up;

vec3 hash3(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453);
}

float vnoise(vec3 p) {  // rumore liscio 0–1
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i).x, hash3(i + vec3(1, 0, 0)).x, f.x), mix(hash3(i + vec3(0, 1, 0)).x, hash3(i + vec3(1, 1, 0)).x, f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)).x, hash3(i + vec3(1, 0, 1)).x, f.x), mix(hash3(i + vec3(0, 1, 1)).x, hash3(i + vec3(1, 1, 1)).x, f.x), f.y), f.z);
}

// Celle di Voronoi: numeri a caso della cella più vicina (faccette irregolari del minerale).
vec3 voronoi(vec3 x) {
	vec3 p = floor(x);
	vec3 f = fract(x);
	float md = 8.0;
	vec3 mc = p;
	for (int k = -1; k <= 1; k++) {
		for (int j = -1; j <= 1; j++) {
			for (int i = -1; i <= 1; i++) {
				vec3 g = vec3(float(i), float(j), float(k));
				vec3 r = g + hash3(p + g) - f;
				float d = dot(r, r);
				if (d < md) {
					md = d;
					mc = p + g;
				}
			}
		}
	}
	return hash3(mc + 17.0);
}

float seg_dist(vec3 p, vec3 a, vec3 b) {
	vec3 ab = b - a;
	float t = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
	return distance(p, a + ab * t);
}

// Distanza dalla vena (punti con il bit acceso e segmenti tra due punti vicini accesi).
float vein_dist(vec3 p, int mask, float r_point, float r_groove) {
	float d = 1e3;
	for (int i = 0; i < 8; i++) {
		if (((mask >> i) & 1) == 1) {
			d = min(d, distance(p, ore_points[i]) / r_point);
			if (i < 7 && ((mask >> (i + 1)) & 1) == 1) {
				d = min(d, seg_dist(p, ore_points[i], ore_points[i + 1]) / r_groove);
			}
		}
	}
	return d;  // 1 = sul bordo del minerale
}

void vertex() {
	local_pos = VERTEX;
	snow_up = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
}

void fragment() {
	vec3 albedo = texture(albedo_tex, UV).rgb * tint;
	vec3 orm = texture(orm_tex, UV).rgb;
	vec3 nmap = texture(normal_tex, UV).rgb;
	float metal = orm.b;
	float rough = orm.g;
	if (halo_mask != 0) {
		// alone e colature: la macchia scende più che salire (l'acqua porta l'ossido in giù), a chiazze
		vec3 q = local_pos;
		float mott = vnoise(q * 18.0);
		float dh = 1e3;
		for (int i = 0; i < 8; i++) {
			if (((halo_mask >> i) & 1) == 1) {
				vec3 r = q - ore_points[i];
				r.y *= r.y < 0.0 ? 0.45 : 1.3;
				r.xz *= 0.8 + 0.5 * vnoise(vec3(q.xz * 25.0, 0.0));  // colature a strisce
				dh = min(dh, length(r) / halo_radius);
			}
		}
		float w = clamp(1.0 - dh, 0.0, 1.0);
		w = w * w * (0.55 + 0.45 * mott);
		albedo = mix(albedo, albedo * halo_color, w);
		if (w > 0.25 && hash3(floor(q * 70.0)).x < fleck_density * w) {
			albedo = fleck_color;
			metal = ore_metallic;
			rough = ore_roughness;
		}
		if (ore_mask != 0) {
			float d = vein_dist(q, ore_mask, socket_radius, groove_radius);
			float edge = (vnoise(q * 40.0) - 0.5) * 0.35;
			// bordo ossidato appena fuori dal minerale: stretto, a chiazze, scuro
			float patina = smoothstep(1.55 + edge, 1.0, d) * (0.45 + 0.55 * mott);
			albedo = mix(albedo, patina_color * (0.75 + 0.5 * vnoise(q * 60.0)), patina * 0.8);
			rough = mix(rough, 0.85, patina);
			// minerale a faccette irregolari: ogni faccetta ha luminosità, ruvidità e inclinazione sue (riflessi diversi)
			float ore = smoothstep(1.05 + edge, 0.9 + edge, d);
			if (ore > 0.0) {
				vec3 facet = voronoi(q * 38.0);
				albedo = mix(albedo, ore_color * (0.55 + 0.8 * facet.x), ore);
				metal = mix(metal, ore_metallic, ore);
				rough = mix(rough, ore_roughness * (0.5 + facet.y), ore);
				nmap = mix(nmap, vec3(facet.yz * 0.8 + 0.1, 1.0), ore * 0.85);
			}
		}
	}
	ALBEDO = snow_on(albedo, snow_up, albedo.g);
	AO = orm.r;
	ROUGHNESS = slick(rough);
	METALLIC = metal;
	NORMAL_MAP = nmap;
}
