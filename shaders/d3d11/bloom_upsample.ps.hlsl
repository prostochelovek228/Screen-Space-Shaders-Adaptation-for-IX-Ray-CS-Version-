#include "common.hlsli"

Texture2D t_image;
float4 upsample_params;

void main(in PSInputFullscreen I, out float3 upsample : SV_Target)
{
    float2 center = I.texcoord.xy;

    float x = 2.f * upsample_params.z;
    float y = 2.f * upsample_params.w;

    float3 a = s_image.Sample (smp_rtlinear, float2 (center.x - x, center.y + y)).rgb;
    float3 b = s_image.Sample (smp_rtlinear, float2 (center.x,     center.y + y)).rgb;
    float3 c = s_image.Sample (smp_rtlinear, float2 (center.x + x, center.y + y)).rgb;

    float3 d = s_image.Sample (smp_rtlinear, float2 (center.x - x, center.y)).rgb;
    float3 e = s_image.Sample (smp_rtlinear, float2 (center.x,     center.y)).rgb;
    float3 f = s_image.Sample (smp_rtlinear, float2 (center.x + x, center.y)).rgb;

    float3 g = s_image.Sample (smp_rtlinear, float2 (center.x - x, center.y - y)).rgb;
    float3 h = s_image.Sample (smp_rtlinear, float2 (center.x,     center.y - y)).rgb;
    float3 i = s_image.Sample (smp_rtlinear, float2 (center.x + x, center.y - y)).rgb;

    float3 crossSum = t_image.Sample(smp_rtlinear, center + float2(x, 0)).rgb
                    + t_image.Sample(smp_rtlinear, center - float2(x, 0)).rgb
                    + t_image.Sample(smp_rtlinear, center + float2(0, y)).rgb
                    + t_image.Sample(smp_rtlinear, center - float2(0, y)).rgb;
    upsample = (a+b+c+d+e+f+g+h+i+crossSum) * (2.0f / 13.0f);
}
