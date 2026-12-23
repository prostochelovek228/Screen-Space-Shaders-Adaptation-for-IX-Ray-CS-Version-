#include "common.hlsli"
Texture2D<float> t_focus_prev;

float FocusDepth(float2 uv)
{
    float raw = s_position.SampleLevel(smp_nofilter, uv, 0).x;
    if (raw < 0.02f || raw >= 0.99999f) return 0.0f;
    return clamp(GbufferGetPointRealUnjitter(uv, raw).z, 0.05f, 300.0f);
}

float4 main(PSInputFullscreen I) : SV_Target
{
    float prior = t_focus_prev.SampleLevel(smp_nofilter, 0.5f, 0).x;
    float middle = FocusDepth(0.5f);
    float2 stepUV = 3.0f * pos_decompression_params2.zw;
    float4 neighbors = float4(FocusDepth(0.5f + float2(stepUV.x, 0.0f)),
                              FocusDepth(0.5f - float2(stepUV.x, 0.0f)),
                              FocusDepth(0.5f + float2(0.0f, stepUV.y)),
                              FocusDepth(0.5f - float2(0.0f, stepUV.y)));
    float4 weights = step(0.05f, neighbors);
    if (middle > 0.0f)
        weights *= 1.0f - smoothstep(0.05f, 0.25f, abs(neighbors - middle) / middle);
    float centerWeight = middle > 0.0f ? 4.0f : 0.0f;
    float count = centerWeight + dot(weights, float4(1,1,1,1));
    bool history = prior >= 0.05f && prior <= 300.0f;
    float target = count > 0.0f ? (middle * centerWeight + dot(neighbors, weights)) / max(count, 1e-5f) : 30.0f;
    if (!history) return target;
    float delta = clamp(timers.x - timers.y, 0.0f, 0.2f);
    float rate = count > 0.0f ? 11.2f : 3.4f;
    return lerp(prior, target, 1.0f - exp(-delta * rate));
}
