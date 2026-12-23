#include "common.hlsli"
#include "sss_options.hlsli"

Texture2D<uint> t_gtao_packed;

float2 ReadOcclusion(int2 pixel)
{
    uint data = t_gtao_packed.Load(int3(pixel, 0));
    return float2(f16tof32(data & 65535u), f16tof32(data >> 16));
}

float main(PSInputFullscreen I) : SV_Target
{
    int2 pixel = int2(I.hpos.xy);
    float2 center = ReadOcclusion(pixel);
    if (center.x >= AO_Range) return center.y;
    float threshold = clamp(center.x * 0.012f, 0.006f, 0.22f);
    float sum = center.y * 4.0f;
    float weights = 4.0f;
    [unroll]
    for (int y = -1; y <= 1; ++y)
    {
        [unroll]
        for (int x = -1; x <= 1; ++x)
        {
            if (x == 0 && y == 0) continue;
            int2 q = clamp(pixel + int2(x,y), int2(0,0), int2(pos_decompression_params2.xy) - 1);
            float2 tap = ReadOcclusion(q);
            float diff = (tap.x - center.x) / threshold;
            float weight = (x == 0 || y == 0 ? 2.0f : 1.0f) / (1.0f + diff * diff);
            sum += tap.y * weight;
            weights += weight;
        }
    }
    return sum / weights;
}
