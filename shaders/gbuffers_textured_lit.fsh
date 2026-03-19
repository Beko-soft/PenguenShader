#version 150 compatibility
// ============================================================
// MixShaders - Textured Lit Fragment Shader
// Terrain dışı aydınlatılmış objeler için
// Normal + lightmap verisini colortex1'e yazar
// ============================================================

uniform sampler2D gtexture;
uniform sampler2D lightmap;

in vec2 texCoord;
in vec2 lmCoord;
in vec4 vertexColor;
in vec3 viewPos;
in vec3 worldNormal;

/* DRAWBUFFERS:01 */

void main() {
    vec4 albedo = texture(gtexture, texCoord);
    if (albedo.a < 0.1) discard;

    vec3 lightColor = texture(lightmap, lmCoord).rgb;
    vec4 finalColor = vec4(albedo.rgb * vertexColor.rgb * lightColor, albedo.a);

    // colortex0: renk
    gl_FragData[0] = finalColor;

    // colortex1: normal + lightmap
    gl_FragData[1] = vec4(
        worldNormal.xy * 0.5 + 0.5,
        lmCoord.x,
        lmCoord.y
    );
}
