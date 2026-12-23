#include "common.hlsli"
#include "sss_options.hlsli"

RWTexture2D<float4> u_sslr : register(u0);

float3 ClipReflection(float3 prior, float3 lo, float3 hi)
{
    float3 midpoint = (hi + lo) * 0.5f;
    float3 extent = (hi - lo) * 0.5f + 0.001f;
    float3 delta = prior - midpoint;
    float3 ratio = abs(delta) / extent;
    float scale = max(1.0f, max(ratio.r, max(ratio.g, ratio.b)));
    return midpoint + delta / scale;
}

[numthreads(8, 8, 1)]
void main(uint2 pixel : SV_DispatchThreadID)
{
    uint2 size = uint2(pos_decompression_params2.xy);
    if (any(pixel >= size)) return;
    float2 uv = (float2(pixel) + 0.5f) * pos_decompression_params2.zw;
    float depth = s_position.Load(int3(pixel, 0)).x;
    float4 current = s_image.Load(int3(pixel, 0));
    float4 result = float4(current.rgb, depth);
    float2 velocity = s_velocity.SampleLevel(smp_nofilter, uv, 0).xy * float2(0.5f, -0.5f);
    float2 prev = uv - velocity;
    float2 edge = 0.5f * pos_decompression_params2.zw;
    if (depth >= 0.99999f || any(prev < edge) || any(prev > 1.0f - edge))
    {
        u_sslr[pixel] = result;
        return;
    }

    float4 prior = s_refl.SampleLevel(smp_rtlinear, prev, 0);
    bool hud = depth < 0.02f;
    float error = abs(prior.w - depth);
    float valid = 1.0f - smoothstep(0.00025f, hud ? 0.002f : 0.012f, error);
    if ((prior.w < 0.02f) != hud || prior.w >= 0.99999f || valid <= 0.0f)
    {
        u_sslr[pixel] = result;
        return;
    }

#ifndef USE_LEGACY_LIGHT
    float roughness = s_surface.Load(int3(pixel, 0)).y;
    [branch]
    if (!hud && roughness < 0.16f && current.w > 0.0f)
    {
        float3 pointVS = GbufferGetPointRealUnjitter(uv, depth);
        float3 virtualPoint = normalize(pointVS) * current.w;
        float4 projected = mul(m_VP_old, mul(m_invV, float4(virtualPoint, 1.0f)));
        float2 specUV = projected.xy / max(projected.w, 1e-5f) * float2(0.5f, -0.5f) + 0.5f;
        if (projected.w > 1e-5f && all(specUV >= edge) && all(specUV <= 1.0f - edge))
        {
            float4 spec = s_refl.SampleLevel(smp_rtlinear, specUV, 0);
            float confidence = 1.0f - smoothstep(0.001f, 0.012f, abs(spec.w - depth));
            prior.rgb = lerp(prior.rgb, spec.rgb, confidence * (1.0f - smoothstep(0.05f, 0.16f, roughness)));
        }
    }
#endif
    float3 lo = current.rgb, hi = current.rgb;
    [unroll]
    for (int y = -1; y <= 1; ++y)
    {
        [unroll]
        for (int x = -1; x <= 1; ++x)
        {
            if (x == 0 && y == 0) continue;
            int2 q = clamp(int2(pixel) + int2(x,y), int2(0,0), int2(size) - 1);
            float3 sampleColor = s_image.Load(int3(q, 0)).rgb;
            lo = min(lo, sampleColor);
            hi = max(hi, sampleColor);
        }
    }
    float3 clipped = ClipReflection(prior.rgb, lo, hi);
    float rejection = saturate(length(prior.rgb - clipped) * 4.0f);
    float speed = length(velocity * pos_decompression_params2.xy);
    float trust = saturate(SSR_History) * valid * (1.0f - rejection);
    trust *= lerp(1.0f, hud ? 0.18f : 0.42f, smoothstep(0.5f, 20.0f, speed));
    result.rgb = lerp(current.rgb, clipped, trust);
    u_sslr[pixel] = result;
}
