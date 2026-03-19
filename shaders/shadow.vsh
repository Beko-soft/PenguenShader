#version 150 compatibility
// ============================================================
// MixShaders - Shadow Map Vertex Shader (shadow.vsh)
// Gölge haritası + shadow distortion (pseudo-CSM)
// v2.0 - Temizlenmiş, gbuffers_terrain.vsh ile birebir eşleşen sallanma
// ============================================================

// --- Blok bilgisi ---
attribute vec4 mc_Entity;
attribute vec4 mc_midTexCoord;

uniform float frameTimeCounter;
uniform vec3  cameraPosition;

out vec2 texCoord;
out vec4 vertexColor;

// --- Sallanma parametreleri (gbuffers_terrain.vsh ile BİREBİR AYNI!) ---
#define WAVE_SPEED      1.5
#define LEAF_AMPLITUDE  0.035
#define PLANT_AMPLITUDE 0.065

#define ID_LEAVES  18.0
#define ID_GRASS   31.0
#define ID_FLOWER   6.0
#define ID_CROP    59.0

// --- Shadow distortion kuvveti ---
#define SHADOW_DISTORTION 0.85

// --- Hash fonksiyonu (gbuffers_terrain.vsh ile aynı) ---
float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

// ============================================================
// Shadow Distortion: merkezde daha fazla çözünürlük
// ============================================================
vec2 distortShadowCoord(vec2 coord) {
    float dist = length(coord);
    float distortion = mix(1.0, dist, SHADOW_DISTORTION);
    return coord / distortion;
}

void main() {
    texCoord    = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    vertexColor = gl_Color;

    // Shadow pass'te gl_Vertex kamera-bağıl dünya koordinatlarındadır
    // Sallanma ofsetini gl_Vertex üzerinde uygulayıp sonra dönüştürüyoruz
    vec4 position = gl_Vertex;
    vec3 worldPos = position.xyz + cameraPosition;

    bool isLeaves = (mc_Entity.x == ID_LEAVES);
    bool isGrass  = (mc_Entity.x == ID_GRASS);
    bool isFlower = (mc_Entity.x == ID_FLOWER);
    bool isCrop   = (mc_Entity.x == ID_CROP);

    // === SALLANMA (gbuffers_terrain.vsh ile birebir aynı formüller) ===
    if (isLeaves) {
        vec3 blockCenter = floor(worldPos) + 0.5;
        float phase = hash21(blockCenter.xz) * 6.2831;
        float time = frameTimeCounter * WAVE_SPEED;

        float waveX = sin(time + phase + blockCenter.x * 0.5 + blockCenter.z * 0.3)
                    * LEAF_AMPLITUDE;
        float waveZ = cos(time * 0.75 + phase + blockCenter.z * 0.4)
                    * LEAF_AMPLITUDE * 0.7;
        float waveY = sin(time * 0.4 + phase)
                    * LEAF_AMPLITUDE * 0.15;

        position.x += waveX;
        position.z += waveZ;
        position.y += waveY;

    } else if (isGrass || isFlower || isCrop) {
        float isTop = float(gl_MultiTexCoord0.t < mc_midTexCoord.t);
        vec2  blockXZ = floor(worldPos.xz);
        float phase   = hash21(blockXZ) * 6.2831;
        float time    = frameTimeCounter * WAVE_SPEED;

        float intensity = PLANT_AMPLITUDE;
        if (isCrop)   intensity *= 0.45;
        if (isFlower) intensity *= 0.75;

        float waveX = sin(time + phase + worldPos.x * 1.8) * intensity * isTop;
        float waveZ = cos(time * 0.9 + phase + worldPos.z * 1.5) * intensity * 0.55 * isTop;

        position.x += waveX;
        position.z += waveZ;
    }

    // === Gölge projeksiyonu ===
    gl_Position = gl_ProjectionMatrix * gl_ModelViewMatrix * position;

    // === Shadow distortion uygula ===
    gl_Position.xy = distortShadowCoord(gl_Position.xy);
}
