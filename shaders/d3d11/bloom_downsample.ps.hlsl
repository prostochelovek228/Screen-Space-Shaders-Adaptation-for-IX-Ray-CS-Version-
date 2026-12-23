#include "common.hlsli"
float4 downsample_params;

void main(in PSInputFullscreen I, out float3 downsample : SV_Target)
{
    float2 center = I.texcoord.xy;

    float x = 0.5f * downsample_params.z;
    float y = 0.5f * downsample_params.w;

    float2 halfPixel = float2(x, y);
    float3 color = s_image.Sample(smp_rtlinear, center).rgb * 4.0f;
    color += s_image.Sample(smp_rtlinear, center + halfPixel).rgb;
    color += s_image.Sample(smp_rtlinear, center - halfPixel).rgb;
    color += s_image.Sample(smp_rtlinear, center + float2(x, -y)).rgb;
    color += s_image.Sample(smp_rtlinear, center + float2(-x, y)).rgb;
    downsample = clamp(color * 0.125f, 0.0f, 64.0f);
}
