#include "common.hlsli"
#include "sss_spiral.hlsli"

RWTexture2D<float4> u_sslr_temp : register(u0);

[numthreads(8, 8, 1)]
void main(uint2 pixel : SV_DispatchThreadID)
{
    if (any(pixel >= uint2(pos_decompression_params2.xy))) return;
    IXRayGbuffer O = (IXRayGbuffer)NULL;
    GbufferUnpack(pixel, O);
    float2 uv = (float2(pixel) + 0.5f) * pos_decompression_params2.zw;
    float4 center = s_image.SampleLevel(smp_nofilter, uv, 0);
    float3 color = center.rgb;
    float3 reflected = s_refl.SampleLevel(smp_nofilter, uv, 0).xyz;
    float travel = length(O.PointReal - reflected);
    if (O.Depth < 0.99999f)
    {
#ifdef USE_LEGACY_LIGHT
        float gloss = saturate(O.Gloss);
#else
        float gloss = saturate(1.0f - O.Roughness);
#endif
        float blur = smoothstep(0.6f, 0.98f, 1.0f - gloss);
        if (blur > 0.0f)
        {
            float2 axis = float2(1.0f, 1.0f);
            float radius = 0.9f;
            float3 sum = center.rgb * 2.0f;
            float weights = 2.0f;
            float span = lerp(0.4f, 1.0f, blur);
            [unroll]
            for (int i = 0; i < 12; ++i)
            {
                float2 tc = saturate(uv + SpiralOffset(axis, radius) * span * pos_decompression_params2.zw);
                float4 tap = s_image.SampleLevel(smp_nofilter, tc, 0);
                float z = s_position.SampleLevel(smp_nofilter, tc, 0).x;
                float mismatch = abs(z - O.Depth);
                float weight = 1.0f - smoothstep(0.00015f, 0.002f, mismatch);
                weight *= 1.0f - saturate(abs(tap.w - center.w));
                weight *= rcp(1.0f + 0.09f * float(i));
                if (z >= 0.99999f || (z < 0.02f) != (O.Depth < 0.02f)) weight = 0.0f;
                sum += tap.rgb * weight;
                weights += weight;
            }
            color = lerp(center.rgb, sum / weights, blur);
        }
    }
    u_sslr_temp[pixel] = float4(saturate(color), O.ViewDist + travel);
}
