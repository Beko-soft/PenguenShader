#version 150 compatibility
// ============================================================
// MixShaders - Terrain Vertex Shader (gbuffers_terrain.vsh)
// Dinamik yaprak/bitki sallanması + veri aktarımı
// v2.0 - Düzeltilmiş sallanma fiziği
// ============================================================

// --- Iris/OptiFine Uniform'ları ---
uniform float frameTimeCounter;  // Animasyon zamanı (saniye)
uniform vec3  cameraPosition;    // Kamera dünya konumu
uniform mat4  gbufferModelView;
uniform mat4  gbufferModelViewInverse;

// --- Blok Bilgisi Attribute'ları ---
attribute vec4 mc_Entity;       // x = block.properties'ten gelen blok ID'si
attribute vec4 mc_midTexCoord;  // Blok yüzeyi tekstür merkezi (UV)

// --- Fragment Shader'a Aktarılan Veriler ---
out vec2 texCoord;      // Tekstür koordinatları
out vec2 lmCoord;       // Lightmap koordinatları (x=blok ışığı, y=gökyüzü ışığı)
out vec4 vertexColor;   // Vertex rengi (biome tinting vb.)
out float blockId;      // Blok tipi ID'si
out vec3 viewPos;       // Görüş uzayı pozisyonu
out vec3 worldNormal;   // Dünya uzayı normali

// ============================================================
// Sallanma Parametreleri
// ============================================================
#define WAVE_SPEED      1.5    // Rüzgar hızı çarpanı
#define LEAF_AMPLITUDE  0.035  // Yaprak genliği (düşük = doğal)
#define PLANT_AMPLITUDE 0.065  // Ot/çiçek genliği

// ============================================================
// Blok ID Sabitleri (block.properties ile eşleşir)
// ============================================================
#define ID_LEAVES  18.0
#define ID_GRASS   31.0
#define ID_FLOWER   6.0
#define ID_CROP    59.0

// ============================================================
// Daha kararlı hash fonksiyonu
// sin() tabanlı hash'ler büyük koordinatlarda hassasiyet kaybeder
// Bu versiyon fract() tabanlı, daha stabil
// ============================================================
float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

// ============================================================
// Ana Vertex İşleme
// ============================================================
void main() {
    // --- Temel veri aktarımı ---
    texCoord    = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmCoord     = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    vertexColor = gl_Color;
    blockId     = mc_Entity.x;

    // --- Dünya uzayı pozisyonu hesapla ---
    vec4 viewPosition = gl_ModelViewMatrix * gl_Vertex;
    vec4 worldPosition = gbufferModelViewInverse * viewPosition;
    vec3 worldPos = worldPosition.xyz + cameraPosition;

    // --- Normal vektörü dünya uzayına dönüştür ---
    worldNormal = normalize(mat3(gbufferModelViewInverse) * (gl_NormalMatrix * gl_Normal));

    // =========================================================
    // DİNAMİK SALLANMA EFEKTİ
    // =========================================================
    bool isLeaves = (mc_Entity.x == ID_LEAVES);
    bool isGrass  = (mc_Entity.x == ID_GRASS);
    bool isFlower = (mc_Entity.x == ID_FLOWER);
    bool isCrop   = (mc_Entity.x == ID_CROP);

    if (isLeaves) {
        // === YAPRAK SALLANMASI ===
        // FİX: Blok merkezi kullanarak tüm vertekslerin BİRLİKTE
        // hareket etmesini sağla. Eski kodda her vertex farklı dalga
        // alıyordu → yaprak bloğu deforme oluyordu.
        vec3 blockCenter = floor(worldPos) + 0.5;
        float phase = hash21(blockCenter.xz) * 6.2831;
        float time = frameTimeCounter * WAVE_SPEED;

        // Ana dalga: tüm blok bir bütün olarak sallanır
        float waveX = sin(time + phase + blockCenter.x * 0.5 + blockCenter.z * 0.3)
                    * LEAF_AMPLITUDE;
        float waveZ = cos(time * 0.75 + phase + blockCenter.z * 0.4)
                    * LEAF_AMPLITUDE * 0.7;
        float waveY = sin(time * 0.4 + phase)
                    * LEAF_AMPLITUDE * 0.15;

        worldPosition.x += waveX;
        worldPosition.z += waveZ;
        worldPosition.y += waveY;

    } else if (isGrass || isFlower || isCrop) {
        // === OT / ÇİÇEK / EKİN SALLANMASI ===
        // FİX: Binary üst-vertex tespiti — daha güvenilir
        // Minecraft UV düzeninde üst vertekslerin t < midTexCoord.t
        float isTop = float(gl_MultiTexCoord0.t < mc_midTexCoord.t);

        // Blok merkezi bazlı faz (tutarlı rüzgar)
        vec2  blockXZ = floor(worldPos.xz);
        float phase   = hash21(blockXZ) * 6.2831;
        float time    = frameTimeCounter * WAVE_SPEED;

        // Bitki tipine göre yoğunluk ayarı
        float intensity = PLANT_AMPLITUDE;
        if (isCrop)   intensity *= 0.45;  // Ekinler en az
        if (isFlower) intensity *= 0.75;  // Çiçekler orta

        // İki eksenli sallanma: X ana rüzgar yönü, Z çapraz esinti
        float waveX = sin(time + phase + worldPos.x * 1.8)
                    * intensity * isTop;
        float waveZ = cos(time * 0.9 + phase + worldPos.z * 1.5)
                    * intensity * 0.55 * isTop;

        worldPosition.x += waveX;
        worldPosition.z += waveZ;
    }

    // --- Pozisyonu görüş uzayına geri dönüştür ---
    viewPosition = gbufferModelView * worldPosition;
    viewPos = viewPosition.xyz;

    // --- Son projeksiyon ---
    gl_Position = gl_ProjectionMatrix * viewPosition;
}
