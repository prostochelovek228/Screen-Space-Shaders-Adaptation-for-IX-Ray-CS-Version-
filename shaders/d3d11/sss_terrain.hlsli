#ifndef SSS_TERRAIN_H
#define SSS_TERRAIN_H

static const float TerrainRange = 20.0f;
static const float TerrainPlane = 0.5f;
static const float TerrainHeight = 0.03f;
static const float TerrainAO = 0.125f;

float4 SSSTerrainMask(float2 uv, float4 grad)
{
    float4 m = s_mask.SampleGrad(smp_base, uv, grad.xy, grad.zw);
    float sum = dot(m, float4(1, 1, 1, 1));
    return sum > 1e-5f ? m / max(sum, 1e-5f) : float4(1, 0, 0, 0);
}

float4 SSSTerrainHeights(float2 tc, float4 grad, float4 weights)
{
#ifdef USE_PBR
    #define SSS_TERRAIN_R s_dn_r
    #define SSS_TERRAIN_G s_dn_g
    #define SSS_TERRAIN_B s_dn_b
    #define SSS_TERRAIN_A s_dn_a
    #define SSS_HEIGHT_CHANNEL r
#elif defined(USE_TERRAIN_PARALLAX) && defined(ALLOW_STEEPPARALLAX)
    #define SSS_TERRAIN_R s_dn_rX
    #define SSS_TERRAIN_G s_dn_gX
    #define SSS_TERRAIN_B s_dn_bX
    #define SSS_TERRAIN_A s_dn_aX
    #define SSS_HEIGHT_CHANNEL a
#else
    #define SSS_TERRAIN_R s_dt_r
    #define SSS_TERRAIN_G s_dt_g
    #define SSS_TERRAIN_B s_dt_b
    #define SSS_TERRAIN_A s_dt_a
    #define SSS_HEIGHT_CHANNEL a
#endif
    float4 h = TerrainPlane;
    [branch] if (weights.x > 0.0001f) h.x = SSS_TERRAIN_R.SampleGrad(smp_base, tc, grad.xy, grad.zw).SSS_HEIGHT_CHANNEL;
    [branch] if (weights.y > 0.0001f) h.y = SSS_TERRAIN_G.SampleGrad(smp_base, tc, grad.xy, grad.zw).SSS_HEIGHT_CHANNEL;
    [branch] if (weights.z > 0.0001f) h.z = SSS_TERRAIN_B.SampleGrad(smp_base, tc, grad.xy, grad.zw).SSS_HEIGHT_CHANNEL;
    [branch] if (weights.w > 0.0001f) h.w = SSS_TERRAIN_A.SampleGrad(smp_base, tc, grad.xy, grad.zw).SSS_HEIGHT_CHANNEL;
    #undef SSS_TERRAIN_R
    #undef SSS_TERRAIN_G
    #undef SSS_TERRAIN_B
    #undef SSS_TERRAIN_A
    #undef SSS_HEIGHT_CHANNEL
    return saturate(h);
}

float4 SSSHeightBlending(float4 heights, float4 weights)
{
    float4 valid = step(0.05f, weights);
    float4 h = lerp(-2.0f, heights + weights, valid);
    float top = max(max(h.x, h.y), max(h.z, h.w));
    float4 w = max(h - (top - 0.2f), 0.0f) * weights * valid;
    w /= max(dot(w, float4(1,1,1,1)), 1e-5f);
    return lerp(weights, w, 0.5f);
}

void SSSTerrainParallax(p_bumped_new I, inout float2 tc, out float4 mask, out float4 diffuseWeights)
{
    float4 grad = float4(ddx(tc), ddy(tc));
    float4 gradMask = float4(ddx(I.tcdh.xy), ddy(I.tcdh.xy));
    mask = SSSTerrainMask(I.tcdh.xy, gradMask);
    diffuseWeights = mask;
    if (I.position.z >= TerrainRange || any(abs(dt_params.xy) < 1e-5f)) return;

    float fade = 1.0f - smoothstep(TerrainRange * 0.8f, TerrainRange, I.position.z);
    float4 heights = SSSTerrainHeights(tc, grad, mask);
    float startHeight = dot(heights, mask);
#if !defined(USE_PBR) && (!defined(USE_TERRAIN_PARALLAX) || !defined(ALLOW_STEEPPARALLAX))
    if (startHeight <= 0.0001f || startHeight >= 0.9999f) return;
#endif
    float4 cavity = TerrainAO * (1.0f - heights * heights) * fade;
    float3 eye = SSSTangentEye(I);
    float angle = saturate(abs(eye.z));
    float layer = TerrainPlane / lerp(12.0f, 3.0f, angle);
    float2 ray = eye.xy * (TerrainHeight * fade / (angle + 0.1f));
    float2 uvStep = layer * ray;
    float2 maskStep = uvStep / dt_params.xy;
    float delta = TerrainPlane - startHeight;
    [branch]
    if (delta > 0.0f)
    {
        float2 maskTC = I.tcdh.xy;
        float depth = 0.0f;
        [loop]
        for (int i = 0; i < 12; ++i)
        {
            float prevDelta = delta;
            float4 prevMask = mask;
            float4 prevHeights = heights;
            tc -= uvStep;
            maskTC -= maskStep;
            depth += layer;
            mask = SSSTerrainMask(maskTC, gradMask);
            heights = SSSTerrainHeights(tc, grad, mask);
            delta = TerrainPlane - dot(heights, mask) - depth;
            if (delta <= 0.0f)
            {
                float ratio = saturate(-delta / max(prevDelta - delta, 1e-6f));
                tc += uvStep * ratio;
                mask = lerp(mask, prevMask, ratio);
                heights = lerp(heights, prevHeights, ratio);
                break;
            }
        }
    }
    mask = lerp(mask, SSSHeightBlending(heights, mask), fade);
    diffuseWeights = mask * (1.0f - cavity);
}
#endif
