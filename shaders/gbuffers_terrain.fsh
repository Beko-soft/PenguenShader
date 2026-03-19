#version 150 compatibility
// ============================================================
// MixShaders - Terrain Fragment Shader (gbuffers_terrain.fsh)
// Renk çıkışı + normal/lightmap verisini colortex1'e yazar
// ============================================================

// --- Tekstür Sampler'ları ---
uniform sampler2D gtexture;  // Ana blok tekstürü (Iris: gtexture)
uniform sampler2D lightmap;  // Vanilla lightmap

// --- Vertex Shader'dan Gelen Veriler ---
in vec2 texCoord;
in vec2 lmCoord;
in vec4 vertexColor;
in float blockId;
in vec3 viewPos;
in vec3 worldNormal;

// ============================================================
// DRAWBUFFERS Direktifi
// 0 = colortex0 (renk)
// 1 = colortex1 (normal + lightmap)
// ============================================================
/* DRAWBUFFERS:01 */

void main() {
    // --- Tekstür rengi oku ---
    vec4 albedo = texture(gtexture, texCoord);

    // Alfa testi: saydam pikselleri at (yaprak, ot delikleri vb.)
    if (albedo.a < 0.1) discard;

    // --- Lightmap uygula ---
    vec3 lightColor = texture(lightmap, lmCoord).rgb;

    // --- Son renk: tekstür × vertex rengi × lightmap ---
    vec4 finalColor = vec4(albedo.rgb * vertexColor.rgb * lightColor, albedo.a);

    // === colortex0: Sahne rengi ===
    gl_FragData[0] = finalColor;

    // === colortex1: Normal (RG) + Lightmap (BA) ===
    // Normal vektörünü [0,1] aralığına kodla
    vec2 encodedNormal = worldNormal.xy * 0.5 + 0.5;

    gl_FragData[1] = vec4(
        encodedNormal.x,   // Normal X
        encodedNormal.y,   // Normal Y
        lmCoord.x,         // Blok ışığı
        lmCoord.y          // Gökyüzü ışığı
    );
}
