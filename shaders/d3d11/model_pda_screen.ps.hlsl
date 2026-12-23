#include "common.hlsli"
#include "sss_droplets.hlsli"
uniform	float4 		m_affects;
Texture2D 	s_vp2;
Texture2D 	s_load;
float4 problems_main(p_bumped_new I)
{
    float2 base_uv = I.tcdh.xy;
    float problems = frac(timers.z * 5 * (1 + 2 * m_affects.x));
    base_uv.x += (m_affects.x > 0.09 && base_uv.y > problems - 0.01 && base_uv.y < problems) ?
                 sin((base_uv.y - problems) * 5 * m_affects.y) : 0;
    problems = cos((frac(timers.z * 2) - 0.5) * 3.1416) * 2 - 0.8;
    float AMPL = 0.13;
    base_uv.x -= (m_affects.x > 0.15 && base_uv.y > problems - AMPL && base_uv.y < problems + AMPL) ?
                 cos(4.71 * (base_uv.y - problems) / AMPL) * sin(frac(timers.z) * 6.2831 * 90) * 0.02 *
                 (AMPL - abs(base_uv.y - problems)) / AMPL : 0;
    base_uv.x += (m_affects.x > 0.38) ? (m_affects.y - 0.5) * 0.04 : 0;
    float4 t_vp2 = (m_affects.x < 0.27) ?
                   s_vp2.Sample(smp_rtlinear, base_uv) :
                   s_base.Sample(smp_base, base_uv);
    float noise = get_noise(base_uv * timers.z) * m_affects.x * m_affects.x * 20;
    t_vp2.r += noise;
    t_vp2.g += noise;
    t_vp2.b += noise;
    t_vp2.rgb = (m_affects.x > 0.41) ? 0 : t_vp2.rgb;
    return t_vp2;
}
float4 loading_main( p_bumped_new I )
{
    float4 t_load = s_load.Sample ( smp_base, I.tcdh.xy);
	return t_load;
}
float4 main( p_bumped_new I ) : SV_Target
{
    float4 final = 1.0f;
    float extra = 0.0f;
#if SSS_HUD_DROPS
    float rain = saturate(rain_params.x * 2.2f) * SSS_DROP_STRENGTH;
    [branch]
    if (rain > 0.001f)
    {
        float2 uv = I.tcdh.xy;
        float4 a = s_hud_rain.SampleLevel(smp_base, (uv - float2(0, timers.x * 0.02f)) * float2(1.5f, 0.75f), 0);
        float4 b = s_hud_rain.SampleLevel(smp_base, uv * float2(5.0f, 3.0f), 0);
        float3 result = ssfx_process_drops(a, 0.1f, 0.2f) + ssfx_process_drops(b, 0.2f, 1.0f);
        result *= rain;
        I.tcdh.xy = saturate(uv - clamp(result.xy * 0.4f, -0.018f, 0.018f));
        extra = saturate(a.x + b.x) * result.z * 0.25f;
    }
#endif
    [branch]
    if (m_affects.a > 0 && m_affects.x >= 0.08)
    {
        final.xyz = loading_main(I).xyz;
    }
    else
    {
        final.xyz = problems_main(I).xyz;
    }
    final.xyz = detonemap(min((final.xyz + extra) * 0.8f, 0.999f));
    return final;
}
