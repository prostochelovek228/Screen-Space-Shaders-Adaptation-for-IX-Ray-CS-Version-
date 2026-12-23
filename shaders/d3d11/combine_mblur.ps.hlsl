#include "common.hlsli"

uniform float4 mblur_params;

void main(PSInputFullscreen I, out float3 Color : SV_Target)
{
    float2 uv = I.texcoord.xy;
    float2 texel = max(mblur_params.zw, 1e-7f);
    float2 motion = s_velocity.SampleLevel(smp_rtlinear, uv, 0).xy * float2(-0.5f, 0.5f);
    float delta = clamp(timers.x - timers.y, 1.0f / 240.0f, 1.0f / 15.0f);
    motion *= mblur_params.x / (60.0f * delta);
    int count = clamp(int(length(motion / texel)), 1, 6);
    float3 center = s_image.SampleLevel(smp_rtlinear, uv, 0).rgb;
    Color = center;
    if (count == 1) return;
    float z = s_position.SampleLevel(smp_rtlinear, uv, 0).x;
    float depth = GbufferGetPointRealUnjitter(uv, z).z;
    [loop]
    for (int i = 1; i <= count; ++i)
    {
        float2 offset = motion * (float(i) / float(count) - 0.5f);
        float2 noise = frac(sin(dot(uv * 100.0f + timers.xx + i, float2(12.9898f,78.233f))) * float2(43758.54f,37139.71f)) * 2.0f - 1.0f;
        float2 tc = saturate(uv + offset + noise * texel * motion * 100.0f);
        float sampleZ = s_position.SampleLevel(smp_rtlinear, tc, 0).x;
        float sampleDepth = GbufferGetPointRealUnjitter(tc, sampleZ).z;
        float reject = (sampleZ < 0.02f) != (z < 0.02f) ? 1.0f : saturate(abs(depth - sampleDepth));
        Color += lerp(s_image.SampleLevel(smp_rtlinear, tc, 0).rgb, center, reject);
    }
    Color /= float(count + 1);
}
