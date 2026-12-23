static const float3 kdop_axes[16] = {
    float3(1, 0, 0),
    float3(0, 1, 0),
    float3(0, 0, 1),
    float3(0.820081, 0.456727, -0.344773),
    float3(0.540295, 0.829202, 0.143195),
    float3(0.255800, 0.841084, -0.476597),
    float3(-0.406935, -0.389062, 0.826459),
    float3(-0.826708, -0.382923, -0.412219),
    float3(0.260942, -0.577482, 0.773578),
    float3(0.254398, 0.637821, 0.726957),
    float3(0.310900, -0.728083, -0.610930),
    float3(0.798513, -0.556827, -0.228738),
    float3(0.673383, -0.163602, -0.720964),
    float3(-0.813922, 0.369658, -0.448201),
    float3(0.477650, -0.853722, 0.207384),
    float3(-0.554854, -0.041550, -0.830910)
};

float3 SSSHistoryClip(float3 center, float3 history, float3 colors[9])
{
    float3 dir = history - center;
    float limit = 1.0f;
    [unroll]
    for (int a = 0; a < 16; ++a)
    {
        float3 axis = kdop_axes[a];
        float distanceOnAxis = dot(dir, axis);
        axis = distanceOnAxis < 0.0f ? -axis : axis;
        float extent = dot(center, axis);
        [unroll]
        for (int n = 0; n < 9; ++n)
            extent = max(extent, dot(colors[n], axis));
        float margin = extent - dot(center, axis) + 1e-5f;
        limit = min(limit, margin / max(abs(distanceOnAxis), 1e-5f));
    }
    return center + saturate(limit) * dir;
}
