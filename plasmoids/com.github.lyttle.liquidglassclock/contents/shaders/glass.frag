#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    vec2 itemOrigin;
    vec2 screenSize;
    vec2 bgSize;
    float refraction;
    float bevel;
    float edgeDarken;
    float specStrength;
    float tintAmount;
    float rimStrength;
    float hasBg;
};

layout(binding = 1) uniform sampler2D maskSharp;
layout(binding = 2) uniform sampler2D maskBlur;
layout(binding = 3) uniform sampler2D bgTex;

// Screen pixel -> wallpaper uv, matching Plasma's "scaled and cropped" fill.
vec2 screenToBgUv(vec2 sp)
{
    vec2 uv = sp / screenSize;
    float sAspect = screenSize.x / screenSize.y;
    float bAspect = bgSize.x / bgSize.y;
    if (bAspect > sAspect) {
        uv.x = 0.5 + (uv.x - 0.5) * (sAspect / bAspect);
    } else {
        uv.y = 0.5 + (uv.y - 0.5) * (bAspect / sAspect);
    }
    return uv;
}

void main()
{
    vec2 uv = qt_TexCoord0;
    float cov = texture(maskSharp, uv).a;
    if (cov <= 0.002) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 texel = 1.0 / itemSize;

    // The blurred glyph is a height field: flat through the middle of a stroke,
    // falling away at the edges. Its gradient is the slope of the glass.
    float b = texture(maskBlur, uv).a;
    float dx = texture(maskBlur, uv + vec2(texel.x, 0.0)).a
             - texture(maskBlur, uv - vec2(texel.x, 0.0)).a;
    float dy = texture(maskBlur, uv + vec2(0.0, texel.y)).a
             - texture(maskBlur, uv - vec2(0.0, texel.y)).a;
    vec2 grad = vec2(dx, dy);

    // The sharp outline sits where the blurred field crosses ~0.5, so the
    // visible range of b is [0.5, 1].
    float depth = smoothstep(0.5, 0.95, b);
    vec3 n = normalize(vec3(-grad * bevel, 1.0));

    // Light bends where the surface slopes, so the wallpaper sample is pushed
    // outward around the edges and passes straight through the flat middle.
    vec2 dispPx = -grad * refraction;
    vec2 sp = itemOrigin + uv * itemSize;

    vec3 col;
    if (hasBg > 0.5) {
        col = vec3(
            texture(bgTex, screenToBgUv(sp + dispPx * 1.10)).r,
            texture(bgTex, screenToBgUv(sp + dispPx)).g,
            texture(bgTex, screenToBgUv(sp + dispPx * 0.90)).b
        );
    } else {
        col = vec3(0.58, 0.62, 0.70);
    }

    // Thickness: the sloped rim swallows light, the flat middle stays clear.
    col *= mix(edgeDarken, 1.02, depth);

    vec3 L1 = normalize(vec3(-0.55, -0.72, 0.42));
    vec3 L2 = normalize(vec3(0.62, 0.66, 0.50));

    // Tight key highlight from the upper left, a broad soft sheen under it, and
    // a weak fill so the lower-right edge still catches something.
    float s1 = pow(max(dot(n, L1), 0.0), 26.0);
    float sheen = pow(max(dot(n, L1), 0.0), 5.0) * 0.16;
    float s2 = pow(max(dot(n, L2), 0.0), 34.0) * 0.4;
    col += vec3(s1 + s2) * specStrength + vec3(sheen);

    // Fresnel: a hairline of reflected light right at the outline, strongest
    // on edges facing toward or directly away from the light.
    float rimBand = 1.0 - smoothstep(0.5, 0.60, b);
    vec2 outward = normalize(-grad + vec2(1e-5));
    float facing = abs(dot(outward, normalize(L1.xy)));
    col += vec3(rimBand * mix(0.35, 1.0, facing) * rimStrength);

    col = mix(col, vec3(1.0), tintAmount * 0.06);

    fragColor = vec4(col * cov, cov) * qt_Opacity;
}
