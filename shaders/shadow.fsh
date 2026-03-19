#version 150 compatibility
// ============================================================
// MixShaders - Shadow Map Fragment Shader (shadow.fsh)
// Gölge haritasına derinlik yazımı
// Yarı saydam bloklar (yaprak vb.) için alfa testi
// ============================================================

uniform sampler2D gtexture;

in vec2 texCoord;
in vec4 vertexColor;

/* DRAWBUFFERS:0 */

void main() {
    vec4 albedo = texture(gtexture, texCoord);

    // Saydam pikselleri gölge haritasına yazma
    // (yaprak delikleri, cam vb. gölge düşürmemeli)
    if (albedo.a < 0.1) discard;

    gl_FragData[0] = vec4(1.0);
}
