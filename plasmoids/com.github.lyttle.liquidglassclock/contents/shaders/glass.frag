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
    vec4 bgColor;
    float glassRim;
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

// Slope of the blurred height field, averaged over two rings of samples.
// A one-texel central difference picks up the 8-bit steps in the blur and
// turns them into banded shading and sparkling highlights; this keeps the
// same scale (difference across two texels) but is far smoother.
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

// How far inside the sharp outline this pixel is, 0 (on it) .. 1 (more than
// ~2px in). Same as the panel shader: taken from the sharp shape so the rim
// is an even hairline all round, including tight curves and corners.
float insideness(vec2 uv, vec2 texel)
{
    const int N = 12;
    float m = 1.0;
    for (int i = 0; i < N; ++i) {
        float a = 6.2831853 * float(i) / float(N);
        vec2 d = vec2(cos(a), sin(a)) * 2.0 * texel;
        m = min(m, texture(maskSharp, uv + d).a);
    }
    return m;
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
    vec2 grad = smoothGradient(uv, texel);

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
        // One sample for all channels: splitting R/G/B by offset (dispersion)
        // left visible colour fringes around the digits.
        col = texture(bgTex, screenToBgUv(sp + dispPx)).rgb;
    } else if (bgColor.a > 0.5) {
        // Plain colour wallpaper: nothing to refract, the glass takes its tint.
        col = bgColor.rgb;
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
    // Highlights fade out over the antialiased outline so single edge pixels
    // can't flare up as stray bright dots.
    float edgeFade = smoothstep(0.15, 0.85, cov);
    col += (vec3(s1 + s2) * specStrength + vec3(sheen)) * edgeFade;

    // Fresnel: a hairline of reflected light right at the outline, strongest
    // on edges facing toward or directly away from the light.
    float rimBand = 1.0 - smoothstep(0.5, 0.60, b);
    // Where the slope is ~flat its direction is noise, so treat it as facing
    // neither way instead of normalising garbage.
    float gLen = length(grad);
    float facing = gLen > 1e-3 ? abs(dot(grad / gLen, normalize(L1.xy))) : 0.5;
    col += vec3(rimBand * mix(0.35, 1.0, facing) * rimStrength * edgeFade);

    // Optional glass rim, as on the liquid glass panels: a bright, even-width
    // line just inside the outline.
    if (glassRim > 0.5) {
        float glassBand = 1.0 - smoothstep(0.2, 0.9, insideness(uv, texel));
        col += vec3(glassBand * mix(0.25, 0.7, facing) * 0.48 * edgeFade);
    }

    col = mix(col, vec3(1.0), tintAmount * 0.06);
    col = clamp(col, 0.0, 1.0);

    fragColor = vec4(col * cov, cov) * qt_Opacity;
}
