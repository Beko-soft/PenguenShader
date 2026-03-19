#version 150 compatibility
// ============================================================
// MixShaders - Composite Vertex Shader (composite.vsh)
// Tam ekran dörtgen (fullscreen quad) için basit vertex shader
// ============================================================

out vec2 texCoord;

void main() {
    // gl_Vertex zaten [-1,1] aralığında tam ekran dörtgen koordinatları
    texCoord    = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    gl_Position = ftransform();
}
