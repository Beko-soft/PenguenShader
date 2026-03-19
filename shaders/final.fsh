#version 150 compatibility
// ============================================================
// MixShaders - Final Fragment Shader (final.fsh)
// Son geçiş: composite çıktısını ekrana yazar
// Ek olarak hafif vignette efekti uygular
// ============================================================

uniform sampler2D colortex0;  // Composite çıktısı (işlenmiş sahne)
uniform float viewWidth;
uniform float viewHeight;

in vec2 texCoord;

// Vignette kuvveti (0 = yok, 1 = çok güçlü)
#define VIGNETTE_STRENGTH 0.15
#define VIGNETTE_RADIUS   0.85

/* DRAWBUFFERS:0 */

void main() {
    vec3 color = texture(colortex0, texCoord).rgb;

    // === Hafif Vignette ===
    // Ekranın köşelerini hafifçe karartarak
    // doğal bir kamera hissi verir
    vec2 centerDist = texCoord - 0.5;
    float dist = length(centerDist);
    float vignette = smoothstep(VIGNETTE_RADIUS, VIGNETTE_RADIUS - 0.3, dist);
    color *= mix(1.0 - VIGNETTE_STRENGTH, 1.0, vignette);

    // === Çıkış ===
    gl_FragData[0] = vec4(color, 1.0);
}
