#version 150 compatibility
// ============================================================
// MixShaders - Final Vertex Shader (final.vsh)
// Tam ekran dörtgen - son geçiş
// ============================================================

out vec2 texCoord;

void main() {
    texCoord    = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    gl_Position = ftransform();
}
