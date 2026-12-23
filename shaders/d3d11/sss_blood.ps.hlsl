#include "common.hlsli"
float4 main(p_TL I) : SV_Target
{
    float4 color = s_base.Sample(smp_rtlinear, I.Tex0);
    color.a = saturate(color.a * 1.7f - 0.7f) * (1.0f - I.Color.a);
    color.a *= GetBorderAtten(I.Tex0);
    return color;
}
