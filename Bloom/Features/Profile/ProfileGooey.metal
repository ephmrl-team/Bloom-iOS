#include <metal_stdlib>
using namespace metal;

static float profileSmoothMin(float a, float b, float k) {
    if (k <= 0.0f) {
        return min(a, b);
    }
    float h = clamp(0.5f + 0.5f * (b - a) / k, 0.0f, 1.0f);
    return mix(b, a, h) - k * h * (1.0f - h);
}

static float profileRoundedBox(float2 p, float2 halfSize, float radius) {
    float2 d = abs(p) - halfSize + float2(radius);
    return min(max(d.x, d.y), 0.0f) + length(max(d, 0.0f)) - radius;
}

/// The black drop: the ball and the cutout merged into one silhouette, with the cutout removed.
/// Only the liquid neck below the cutout is painted, so no black shelf shows above the avatar.
[[ stitchable ]] half4 profileGooey(
    float2 position,
    half4 color,
    float2 avatarCenter,
    float avatarRadius,
    float2 islandCenter,
    float2 islandHalfSize,
    float2 badgeCenter,
    float badgeRadius,
    float gooeyness,
    float edgeSoftness
) {
    float dAvatar = length(position - avatarCenter) - avatarRadius;
    float dIsland = profileRoundedBox(position - islandCenter, islandHalfSize, 0.0f);

    /// Keep the ball from covering the cutout while it flies in.
    float clipPlane = islandCenter.y + 6.0f - position.y;
    float dAvatarClipped = max(dAvatar, clipPlane);
    float merged = profileSmoothMin(dAvatarClipped, dIsland, gooeyness);
    if (badgeRadius > 0.0f) {
        float dBadge = length(position - badgeCenter) - badgeRadius;
        merged = profileSmoothMin(merged, dBadge, gooeyness);
    }
    float alphaMerged = 1.0f - smoothstep(-edgeSoftness, edgeSoftness, merged);

    /// Subtract the cutout itself so the drop is only the bridge below it.
    float2 cutoutHalfSize = islandHalfSize + float2(6.0f, 0.0f);
    float dIslandCutout = profileRoundedBox(position - islandCenter, cutoutHalfSize, 0.0f);
    float alphaIslandCutout = 1.0f - smoothstep(-edgeSoftness, edgeSoftness, dIslandCutout);

    float alpha = clamp(alphaMerged - alphaIslandCutout, 0.0f, 1.0f);
    return half4(0.0h, 0.0h, 0.0h, half(alpha));
}
