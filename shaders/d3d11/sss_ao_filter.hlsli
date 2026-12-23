#include "sss_spiral.hlsli"
Texture2D s_occ;

float SSSFilterAO(int2 pixel, float rawDepth, float depth)
{
    float center = s_occ.Load(int3(pixel, 0)).x;
    if (rawDepth <= 0.0f || rawDepth >= 0.99999f || depth >= AO_Range)
        return center;
    bool hud = rawDepth < 0.02f;
    float2 axis = float2(0.50f, 0.50f);
    float radius = 2.0f;
    float sum = center;
    int2 edge = int2(pos_decompression_params2.xy) - 1;
    [unroll]
    for (int i = 0; i < 4; ++i)
    {
        float2 delta = SpiralOffset(axis, radius);
        int2 q = clamp(pixel + int2(round(delta)), int2(0, 0), edge);
        float z = s_position.Load(int3(q, 0)).x;
        float value = center;
        if (z > 0.0f && z < 0.99999f && (z < 0.02f) == hud)
        {
            float2 uv = (float2(q) + 0.5f) * pos_decompression_params2.zw;
            float sampleZ = GbufferGetPointRealUnjitter(uv, z).z;
            float reject = saturate(abs(depth - sampleZ) * (hud ? 65.0f : 10.0f));
            value = lerp(s_occ.Load(int3(q, 0)).x, center, reject);
        }
        sum += value;
    }
    return sum * 0.2f;
}
