#include "common.hlsli"
#include "sss_droplets.hlsli"

uniform float4 ui_emissive_tint;

float4 main(p_bumped_new I) : SV_Target
{
    float2 tc = I.tcdh.xy;
#if SSS_HUD_DROPS
    float3 p = I.position.xyz;
    float3 dx = ddx(p);
    float3 dy = ddy(p);
    float amount = saturate(rain_params.x * 2.2f) * SSS_DROP_STRENGTH;
    [branch]
    if (amount > 0.001f && p.z > 0.0f && p.z < 1.5f)
    {
        float3 n = abs(cross(dx, dy));
        n *= rsqrt(max(dot(n, n), 1e-24f));
        int3 ma = n.x > max(n.y, n.z) ? int3(0,1,2) :
                  (n.y > n.z ? int3(1,2,0) : int3(2,0,1));
        float2 uv = float2(p[ma.y], p[ma.z]) * 1.25f;
        float2 gx = float2(dx[ma.y], dx[ma.z]) * 1.25f;
        float2 gy = float2(dy[ma.y], dy[ma.z]) * 1.25f;
        float4 a = s_hud_rain.SampleGrad(smp_base, uv * 15.0f, gx * 15.0f, gy * 15.0f);
        float4 b = s_hud_rain.SampleGrad(smp_base, (uv + float2(0.23f,0.46f)) * 8.0f, gx * 8.0f, gy * 8.0f);
        float weight = pow(saturate(n[ma.x]), 5.0f) * amount;
        float3 drops = ssfx_process_drops(a, 0.2f, weight) + ssfx_process_drops(b, 0.1f, weight);
        tc -= clamp(drops.xy, -1.0f, 1.0f) * 0.014f;
    }
#endif
    float3 color = s_base.Sample(smp_base, tc).rgb;
    return float4(GammaToLinear(color) * ui_emissive_tint.xyz, 1.0f);
}
