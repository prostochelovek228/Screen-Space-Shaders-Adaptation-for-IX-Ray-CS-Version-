#include "common.hlsli"

Texture2D<float> t_coc;
Texture2D<float4> t_image;
Texture2D<float4> t_bimage;

float4 main(PSInputFullscreen I) : SV_Target
{
    float2 uv = I.texcoord.xy;
    float amount = saturate(t_coc.SampleLevel(smp_nofilter, uv, 0));
    float3 center = t_image.SampleLevel(smp_rtlinear, uv, 0).rgb;
    if (amount < 0.001f) return float4(center, 1.0f);
    uint w, h;
    t_image.GetDimensions(w, h);
    float2 radius = float2(float(h) / max(float(w), 1.0f), 1.0f) * (0.001f * amount);
    static const float2 offsets[8] = {
        float2(-1,-1), float2(0,-1), float2(1,-1), float2(-1,0),
        float2(1,0), float2(-1,1), float2(0,1), float2(1,1)
    };
    float3 sum = center;
    float total = 1.0f;
    [unroll]
    for (int i = 0; i < 8; ++i)
    {
        float2 delta = radius * offsets[i];
        float2 outer = saturate(uv + delta * 2.0f);
        float neighbor = saturate(t_coc.SampleLevel(smp_nofilter, outer, 0));
        float weight = 1.0f - smoothstep(0.08f, 0.42f, abs(neighbor - amount));
        sum += t_image.SampleLevel(smp_rtlinear, saturate(uv + delta), 0).rgb;
        sum += t_image.SampleLevel(smp_rtlinear, outer, 0).rgb * weight;
        total += 1.0f + weight;
    }
    float edge = pow(smoothstep(0.0f, 0.85f, length(uv - 0.5f)), 1.5f) * 1.33f;
    float3 blur = sum / total;
    [branch]
    if (edge > 0.6f)
    {
        float2 ca = 4.0f / max(float2(w, h), 1.0f);
        float3 farColor;
        farColor.r = t_bimage.SampleLevel(smp_rtlinear, saturate(uv + ca), 0).r;
        farColor.g = t_bimage.SampleLevel(smp_rtlinear, uv, 0).g;
        farColor.b = t_bimage.SampleLevel(smp_rtlinear, saturate(uv - ca), 0).b;
        blur = lerp(blur, farColor, saturate(edge - 0.6f));
    }
    return float4(lerp(center, blur, saturate(amount * 10.0f)), 1.0f);
}
