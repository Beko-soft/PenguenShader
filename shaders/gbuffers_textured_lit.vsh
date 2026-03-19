#version 150 compatibility
// ============================================================
// MixShaders - Textured Lit Vertex Shader
// Entity'ler, parçacıklar ve diğer aydınlatılmış objeler için
// Fallback: gbuffers_terrain haricindeki lit objeler bunu kullanır
// ============================================================

uniform mat4 gbufferModelViewInverse;

out vec2 texCoord;
out vec2 lmCoord;
out vec4 vertexColor;
out vec3 viewPos;
out vec3 worldNormal;

void main() {
    // --- Temel veri aktarımı ---
    texCoord    = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmCoord     = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    vertexColor = gl_Color;

    // --- Pozisyon hesapla ---
    vec4 viewPosition = gl_ModelViewMatrix * gl_Vertex;
    viewPos = viewPosition.xyz;

    // --- Normal ---
    worldNormal = normalize(mat3(gbufferModelViewInverse) * (gl_NormalMatrix * gl_Normal));

    gl_Position = gl_ProjectionMatrix * viewPosition;
}
