#version 150 compatibility
// ============================================================
// MixShaders - Composite Fragment Shader (composite.fsh)
//
// Bu shader aşağıdaki efektleri tek geçişte uygular:
//   1. PCF yumuşatılmış gölge haritalama (Shadow Mapping)
//   2. Hafif ekran-alanı ortam kapanması (SSAO)
//   3. Canlı renk iyileştirmesi (doygunluk + gama)
//   4. Gece/gündüz geçişine duyarlı gölge yoğunluğu
// ============================================================

// --- Sahne Tamponları ---
uniform sampler2D colortex0;     // Sahne rengi (gbuffers çıkışı)
uniform sampler2D colortex1;     // Normal (RG) + Lightmap (BA)
uniform sampler2D depthtex0;     // Sahne derinlik tamponu

// --- Gölge Tamponları ---
uniform sampler2D shadowtex0;    // Gölge derinlik haritası (tüm geometri)
uniform sampler2D shadowtex1;    // Gölge derinlik haritası (sadece opak)
uniform sampler2D shadowcolor0;  // Gölge renk tamponu

// --- Matrisler ---
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferModelViewInverse;
uniform mat4 shadowModelView;
uniform mat4 shadowProjection;

// --- Zaman ve Çevre ---
uniform float sunAngle;          // Güneş açısı (0-1, 0.25=öğle, 0.75=gece yarısı)
uniform float rainStrength;      // Yağmur yoğunluğu (0-1)
uniform int   worldTime;         // Oyun zamanı (0-24000)
uniform float viewWidth;         // Ekran genişliği (piksel)
uniform float viewHeight;        // Ekran yüksekliği (piksel)
uniform float near;              // Yakın kırpma düzlemi
uniform float far;               // Uzak kırpma düzlemi

// --- Vertex Shader Verileri ---
in vec2 texCoord;

// ============================================================
// SABITLER VE YAPILANDIRMA
// ============================================================

// Gölge haritası çözünürlüğü (shaders.properties ile eşleşmeli)
const int   shadowMapResolution = 2048;
const float shadowTexelSize     = 1.0 / float(shadowMapResolution);

// Shadow distortion (shadow.vsh ile aynı değer!)
#define SHADOW_DISTORTION 0.85

// Gölge yanlılığı (shadow acne önleme)
#define SHADOW_BIAS       0.0006
#define SHADOW_SLOPE_BIAS 0.004

// Poisson Disk örnekleme sayısı
#define SHADOW_SAMPLES 12

// SSAO parametreleri
#define AO_RADIUS   0.0015   // Ekran-alanı arama yarıçapı
#define AO_STRENGTH 0.45     // AO yoğunluğu (0=yok, 1=çok güçlü)
#define AO_SAMPLES  8        // Örnek sayısı (performans için düşük)

// Renk iyileştirme
#define SATURATION_BOOST 1.2  // Doygunluk çarpanı (1.0=değişiklik yok)
#define GAMMA_CORRECTION 0.97 // Gama değeri (<1 = aydınlık, >1 = karanlık)

/* DRAWBUFFERS:0 */

// ============================================================
// YARDIMCİ FONKSİYONLAR
// ============================================================

// Doğrusal derinlik hesaplama
float linearizeDepth(float depth) {
    return (2.0 * near) / (far + near - depth * (far - near));
}

// ============================================================
// Shadow Distortion (shadow.vsh ile eşleşmeli)
// ============================================================
vec2 distortShadowCoord(vec2 coord) {
    float dist = length(coord);
    float distortion = mix(1.0, dist, SHADOW_DISTORTION);
    return coord / distortion;
}

// ============================================================
// DÜNYA POZİSYONU YENİDEN OLUŞTURMA
// Derinlik tamponundan 3B dünya pozisyonunu hesaplar
// ============================================================
vec3 getWorldPosition(vec2 coord, float depth) {
    // Ekran koordinatlarını klip uzayına dönüştür [-1, 1]
    vec4 clipPos = vec4(coord * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);

    // Klip → Görüş uzayı
    vec4 viewPos = gbufferProjectionInverse * clipPos;
    viewPos /= viewPos.w;

    // Görüş → Dünya uzayı (kameraya göre)
    vec4 worldPos = gbufferModelViewInverse * viewPos;
    return worldPos.xyz;
}

// ============================================================
// GÖLGE HARİTASI KONUMU HESAPLAMA
// Dünya pozisyonunu gölge haritası UV'sine dönüştürür
// ============================================================
vec3 getShadowScreenPos(vec3 worldPos) {
    // Dünya → Gölge görüş uzayı
    vec4 shadowViewPos = shadowModelView * vec4(worldPos, 1.0);

    // Gölge görüş → Gölge klip uzayı
    vec4 shadowClipPos = shadowProjection * shadowViewPos;

    // Shadow distortion uygula
    shadowClipPos.xy = distortShadowCoord(shadowClipPos.xy);

    // NDC → UV [0, 1]
    return shadowClipPos.xyz * 0.5 + 0.5;
}

// ============================================================
// POİSSON DİSK GÖLGE ÖRNEKLEME
// Grid yerine dağıtılmış örnekler → çok daha yumuşak kenarlar
// 12 örnek: performans/kalite dengesi optimal
// ============================================================

// Önceden hesaplanmış Poisson Disk koordinatları
// Uniform dağılımlı, düzenli grid artefaktlarından kaçınır
const vec2 poissonDisk[12] = vec2[12](
    vec2(-0.94201624, -0.39906216),
    vec2( 0.94558609, -0.76890725),
    vec2(-0.09418410, -0.92938870),
    vec2( 0.34495938,  0.29387760),
    vec2(-0.91588581,  0.45771432),
    vec2(-0.81544232, -0.87912464),
    vec2(-0.38277543,  0.27676845),
    vec2( 0.97484398,  0.75648379),
    vec2( 0.44323325, -0.97511554),
    vec2( 0.53742981, -0.47373420),
    vec2(-0.26496911, -0.41893023),
    vec2( 0.79197514,  0.19090188)
);

float calculateShadow(vec3 shadowScreenPos, vec3 normal) {
    // Gölge haritası dışındaysa → gölge yok
    if (shadowScreenPos.x < 0.0 || shadowScreenPos.x > 1.0 ||
        shadowScreenPos.y < 0.0 || shadowScreenPos.y > 1.0 ||
        shadowScreenPos.z < 0.0 || shadowScreenPos.z > 1.0) {
        return 1.0;
    }

    // Normal tabanlı eğim bias'ı: dik açılı yüzeylerde daha fazla bias
    // Bu sayede eğimli yüzeylerde shadow acne önlenir
    float cosTheta = abs(normal.y);
    float bias = SHADOW_BIAS + SHADOW_SLOPE_BIAS * (1.0 - cosTheta);
    float currentDepth = shadowScreenPos.z - bias;

    // Poisson Disk örnekleme: dağıtılmış noktalar, yumuşak kenarlar
    float shadow = 0.0;
    float spreadSize = shadowTexelSize * 1.5; // Yumuşatma yarıçapı

    for (int i = 0; i < SHADOW_SAMPLES; i++) {
        vec2 offset = poissonDisk[i] * spreadSize;
        float sampleDepth = texture(shadowtex0, shadowScreenPos.xy + offset).r;
        shadow += step(currentDepth, sampleDepth);
    }

    return shadow / float(SHADOW_SAMPLES);
}

// ============================================================
// GÜNDÜZ FAKTÖRÜ
// Güneş açısına göre gölge yoğunluğu ve renk ayarı
// ============================================================
float getDayFactor() {
    // sunAngle: 0.0=gündoğumu, 0.25=öğle, 0.5=günbatımı, 0.75=geceyarısı
    // Gündüz: sunAngle [0, 0.5], Gece: sunAngle [0.5, 1.0]

    // Sinüs eğrisi ile yumuşak geçiş
    float day = clamp(sin(sunAngle * 3.14159) * 3.0, 0.0, 1.0);
    return day;
}

// ============================================================
// BASİT EKRAN-ALANI ORTAM KAPANMASI (SSAO)
// Düşük örneklemeli, performans dostu
// Derinlik farklarına göre köşelere/oyuklara gölge katar
// ============================================================
float calculateAO(vec2 coord, float centerDepth) {
    // Gökyüzü için AO uygulama
    if (centerDepth >= 0.999) return 1.0;

    float ao = 0.0;
    float linearCenter = linearizeDepth(centerDepth);

    // 8 yönde örnekleme (performans için sabit yönler)
    const vec2 offsets[8] = vec2[8](
        vec2( 1.0,  0.0),
        vec2(-1.0,  0.0),
        vec2( 0.0,  1.0),
        vec2( 0.0, -1.0),
        vec2( 0.707,  0.707),
        vec2(-0.707,  0.707),
        vec2( 0.707, -0.707),
        vec2(-0.707, -0.707)
    );

    for (int i = 0; i < AO_SAMPLES; i++) {
        vec2 sampleCoord = coord + offsets[i] * AO_RADIUS;
        float sampleDepth = texture(depthtex0, sampleCoord).r;
        float linearSample = linearizeDepth(sampleDepth);

        // Derinlik farkı: komşu piksel daha yakınsa → kapanma var
        float depthDiff = linearCenter - linearSample;

        // Sadece küçük pozitif farkları say (büyük farklar=farklı yüzeyler)
        ao += smoothstep(0.0, 0.002, depthDiff)
            * (1.0 - smoothstep(0.002, 0.015, depthDiff));
    }

    // AO değerini normalize et ve kuvveti uygula
    ao = ao / float(AO_SAMPLES);
    return 1.0 - ao * AO_STRENGTH;
}

// ============================================================
// RENK İYİLEŞTİRME
// Doğal ve canlı görünüm için doygunluk + gama ayarı
// ============================================================
vec3 enhanceColors(vec3 color, float dayFactor) {
    // === Doygunluk Artışı ===
    // ITU-R BT.709 luminans ağırlıkları
    float luminance = dot(color, vec3(0.2126, 0.7152, 0.0722));
    color = mix(vec3(luminance), color, SATURATION_BOOST);

    // === Gama Düzeltmesi ===
    color = pow(color, vec3(GAMMA_CORRECTION));

    // === Gündüz/Gece Renk Tonu ===
    // Gündüz: hafif sıcak ton (altın saat hissi)
    vec3 dayTint   = vec3(1.02, 1.00, 0.96);
    // Gece: hafif soğuk mavi ton
    vec3 nightTint = vec3(0.85, 0.90, 1.10);

    vec3 tint = mix(nightTint, dayTint, dayFactor);
    color *= tint;

    return clamp(color, 0.0, 1.0);
}

// ============================================================
// ANA FONKSİYON
// ============================================================
void main() {
    // --- Sahne verisini oku ---
    vec4 sceneColor = texture(colortex0, texCoord);
    float depth     = texture(depthtex0, texCoord).r;
    vec4 normalData = texture(colortex1, texCoord);

    // --- Lightmap verisini çöz ---
    float blockLight = normalData.z;  // Blok ışık kaynakları (meşale vb.)
    float skyLight   = normalData.w;  // Gökyüzü ışığı

    // --- Gündüz faktörü ---
    float dayFactor = getDayFactor();

    // =============================================
    // 1. GÖLGE HARİTALAMA (Shadow Mapping)
    // =============================================
    float shadowValue = 1.0; // Varsayılan: gölgesiz

    // Normal vektörünü çöz (colortex1'den)
    vec3 surfaceNormal = vec3(
        normalData.x * 2.0 - 1.0,
        normalData.y * 2.0 - 1.0,
        0.0
    );
    // Z bileşenini yeniden oluştur
    surfaceNormal.z = sqrt(max(1.0 - dot(surfaceNormal.xy, surfaceNormal.xy), 0.0));

    // Sadece gökyüzü ışığı alan piksellere gölge uygula
    // (yeraltı veya kapalı alanlarda gölge aramaya gerek yok)
    if (depth < 0.999 && skyLight > 0.1) {
        vec3 worldPos = getWorldPosition(texCoord, depth);
        vec3 shadowScreenPos = getShadowScreenPos(worldPos);
        shadowValue = calculateShadow(shadowScreenPos, surfaceNormal);
    }

    // Gölge yoğunluğunu gündüz/gece'ye göre ayarla
    // Gece: gölgeler daha zayıf (ay ışığı)
    float shadowStrength = mix(0.35, 0.75, dayFactor);

    // Yağmurda gölgeler zayıflar (bulutlu hava)
    shadowStrength *= (1.0 - rainStrength * 0.7);

    // Son gölge değeri: 1 = tam aydınlık, 0 = tam gölge
    float finalShadow = mix(1.0 - shadowStrength, 1.0, shadowValue);

    // =============================================
    // 2. ORTAM KAPANMASI (Ambient Occlusion)
    // =============================================
    float ao = calculateAO(texCoord, depth);

    // =============================================
    // 3. RENK İYİLEŞTİRME
    // =============================================
    vec3 color = sceneColor.rgb;

    // Gölge uygula
    color *= finalShadow;

    // AO uygula
    color *= ao;

    // Renk iyileştirmesi (doygunluk, gama, renk tonu)
    color = enhanceColors(color, dayFactor);

    // === Çıkış ===
    gl_FragData[0] = vec4(color, sceneColor.a);
}
