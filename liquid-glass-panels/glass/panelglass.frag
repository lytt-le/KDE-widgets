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
    vec4 bgColor;
    float gapShade;
};

layout(binding = 1) uniform sampler2D maskSharp;
layout(binding = 2) uniform sampler2D maskBlur;
layout(binding = 3) uniform sampler2D bgTex;
layout(binding = 4) uniform sampler2D maskTheme;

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

// Slope of the blurred height field, averaged over two rings of samples (as
// in the clock). A one-texel difference picks up the 8-bit steps in the blur
// and turns them into blocky shading along the edges.
vec2 smoothGradient(vec2 uv, vec2 texel)
{
    const int N = 12;
    vec2 sum = vec2(0.0);
    for (int ring = 0; ring < 2; ++ring) {
        float r = ring == 0 ? 1.5 : 3.0;
        vec2 ringSum = vec2(0.0);
        for (int i = 0; i < N; ++i) {
            float a = 6.2831853 * (float(i) + 0.5 * float(ring)) / float(N);
            vec2 d = vec2(cos(a), sin(a));
            ringSum += texture(maskBlur, uv + d * r * texel).a * d;
        }
        // sum(b(p + r*d) * d) ~= r*N/2 * grad(b); scale to 2 * grad(b).
        sum += ringSum * (4.0 / (r * float(N)));
    }
    return sum * 0.5;
}

// How far inside the sharp outline this pixel is, as 0 (on it) .. 1 (more
// than ~2px in). Taken from the sharp shape rather than the blur, so the rim
// is the same width along the straight edges and round the corners; the
// blur sits lower at corners and made the rim swell into white blobs there.
float insideness(vec2 uv, vec2 texel, float bodyA)
{
    const int N = 12;
    float m = 1.0;
    for (int i = 0; i < N; ++i) {
        float a = 6.2831853 * float(i) / float(N);
        vec2 d = vec2(cos(a), sin(a)) * 2.0 * texel;
        m = min(m, texture(maskSharp, uv + d).a / bodyA);
    }
    return clamp(m, 0.0, 1.0);
}

void main()
{
    vec2 uv = qt_TexCoord0;

    // Themes draw panels semi-transparent, so rescale by the body's own alpha
    // to get a 0..1 shape whatever the theme's opacity is.
    float bodyA = max(0.05, texture(maskSharp, vec2(0.5)).a);
    float cov = clamp(texture(maskSharp, uv).a / bodyA, 0.0, 1.0);

    // Where the theme's frame reaches past the glass (the corners outside a
    // pill), KWin's shadow, cut to the theme's shape, doesn't reach. Shade
    // it so the shadow carries on up to the glass.
    float themeA = max(0.05, texture(maskTheme, vec2(0.5)).a);
    float themeCov = clamp(texture(maskTheme, uv).a / themeA, 0.0, 1.0);
    float gap = gapShade * themeCov * (1.0 - cov);

    if (cov <= 0.002) {
        fragColor = vec4(0.0, 0.0, 0.0, gap) * qt_Opacity;
        return;
    }

    vec2 texel = 1.0 / itemSize;

    // The blurred shape is a height field: flat through the middle, falling
    // away at the rounded edges. Its gradient is the slope of the glass.
    float b = clamp(texture(maskBlur, uv).a / bodyA, 0.0, 1.0);
    vec2 grad = smoothGradient(uv, texel) / bodyA;
    // At a corner two edges' slopes add up, so the glass would tilt further
    // there than anywhere along an edge and flare white. Cap the tilt.
    float gLen = length(grad);
    const float maxSlope = 0.045;
    if (gLen > maxSlope)
        grad *= maxSlope / gLen;

    float depth = smoothstep(0.5, 0.95, b);
    vec3 n = normalize(vec3(-grad * bevel, 1.0));

    vec2 dispPx = -grad * refraction;
    vec2 sp = itemOrigin + uv * itemSize;

    vec3 col;
    if (hasBg > 0.5) {
        // One sample for all channels: splitting R/G/B (dispersion) left
        // colour fringes along the edges.
        col = bg(sp + dispPx);
    } else if (bgColor.a > 0.5) {
        // Plain colour wallpaper: nothing to refract, the glass takes its tint.
        col = bgColor.rgb;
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
    // Highlights fade over the antialiased outline so single edge pixels
    // can't flare up, and are capped so they tint the glass, never blow out.
    float edgeFade = smoothstep(0.15, 0.85, cov);
    vec3 spec = vec3(min(s1 + s2, 0.6)) * specStrength + vec3(sheen) * (1.0 - depth);
    col += spec * edgeFade;

    // Fresnel hairline just inside the outline, an even width all round.
    float rimBand = 1.0 - smoothstep(0.2, 0.9, insideness(uv, texel, bodyA));
    float facing = gLen > 1e-3 ? abs(dot(grad / gLen, normalize(L1.xy))) : 0.5;
    col += vec3(rimBand * mix(0.25, 0.7, facing) * rimStrength * 0.6 * edgeFade);

    // Same faint white lift as the clock.
    col = mix(col, vec3(1.0), tintAmount * 0.06);
    col = clamp(col, 0.0, 1.0);

    fragColor = vec4(col * cov, cov + gap) * qt_Opacity;
}
