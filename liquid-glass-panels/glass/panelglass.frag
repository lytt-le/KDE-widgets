#version 440

// Panel variant of the liquid glass clock shader: the panel slab is the glass.
// The flat middle shows lightly frosted, darkened wallpaper; the rounded rim
// bends it and catches the light.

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
    float rimStrength;
    float frost;
    float darken;
    float tintAmount;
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

vec3 bg(vec2 sp)
{
    return textureLod(bgTex, screenToBgUv(sp), frost).rgb;
}

void main()
{
    vec2 uv = qt_TexCoord0;

    // Themes draw panels semi-transparent, so rescale by the body's own alpha
    // to get a 0..1 shape whatever the theme's opacity is.
    float bodyA = max(0.05, texture(maskSharp, vec2(0.5)).a);
    float cov = clamp(texture(maskSharp, uv).a / bodyA, 0.0, 1.0);
    if (cov <= 0.002) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 texel = 1.0 / itemSize;

    // The blurred shape is a height field: flat through the middle, falling
    // away at the rounded edges. Its gradient is the slope of the glass.
    float b = clamp(texture(maskBlur, uv).a / bodyA, 0.0, 1.0);
    float dx = (texture(maskBlur, uv + vec2(texel.x, 0.0)).a
              - texture(maskBlur, uv - vec2(texel.x, 0.0)).a) / bodyA;
    float dy = (texture(maskBlur, uv + vec2(0.0, texel.y)).a
              - texture(maskBlur, uv - vec2(0.0, texel.y)).a) / bodyA;
    vec2 grad = vec2(dx, dy);

    float depth = smoothstep(0.5, 0.95, b);
    vec3 n = normalize(vec3(-grad * bevel, 1.0));

    vec2 dispPx = -grad * refraction;
    vec2 sp = itemOrigin + uv * itemSize;

    vec3 col;
    if (hasBg > 0.5) {
        col = vec3(bg(sp + dispPx * 1.10).r, bg(sp + dispPx).g, bg(sp + dispPx * 0.90).b);
    } else {
        col = vec3(0.30, 0.32, 0.36);
    }

    // Keeps the panel's icons and text readable over bright wallpapers.
    col *= 1.0 - darken;
    col *= mix(edgeDarken, 1.02, depth);

    vec3 L1 = normalize(vec3(-0.55, -0.72, 0.42));
    vec3 L2 = normalize(vec3(0.62, 0.66, 0.50));

    // Broader than the clock's highlights: a straight panel edge never lines
    // up exactly with the light the way curved glyph edges do, so a tight
    // lobe would leave the long edges dark.
    float s1 = pow(max(dot(n, L1), 0.0), 9.0);
    float sheen = pow(max(dot(n, L1), 0.0), 4.0) * 0.10;
    float s2 = pow(max(dot(n, L2), 0.0), 12.0) * 0.4;
    col += vec3(s1 + s2) * specStrength + vec3(sheen) * (1.0 - depth);

    // Fresnel hairline right at the outline.
    float rimBand = 1.0 - smoothstep(0.5, 0.66, b);
    vec2 outward = normalize(-grad + vec2(1e-5));
    float facing = abs(dot(outward, normalize(L1.xy)));
    col += vec3(rimBand * mix(0.35, 1.0, facing) * rimStrength);

    // Same faint white lift as the clock.
    col = mix(col, vec3(1.0), tintAmount * 0.06);

    fragColor = vec4(col * cov, cov) * qt_Opacity;
}
