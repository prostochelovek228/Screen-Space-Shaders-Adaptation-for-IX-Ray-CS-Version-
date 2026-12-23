#include "common.hlsli"
#include "sss_refract.hlsli"

struct v2p
{
    float2 Tex0 : TEXCOORD0;
    float3 Point : TEXCOORD1;

    float4 Color : COLOR;
    float4 HPos : SV_POSITION;
};

void main(in v2p I, out IXRayForward O)
{
    O = (IXRayForward)0;
    float4 drop = s_base.Sample(smp_base, I.Tex0);
    float2 normal = drop.xy * 2.0f - 1.0f;
    float hemi = saturate(dot(L_hemi_color.rgb, float3(1.0f, 1.0f, 1.0f)));
    float2 offset = normalize(float3(normal * (0.2f + hemi * 0.5f), 1.0f)).xy;
    uint width, height;
    s_accumulator.GetDimensions(width, height);
    float2 size = max(float2(width, height), 1.0f);
    float2 uv = saturate(I.HPos.xy / size + offset);
    int2 pixel = int2(min(uv * size, size - 1.0f));
    float3 light = saturate(LinearToGamma(max(0.0f, s_accumulator.Load(int3(pixel, 0)).rgb)));
    float3 base = saturate(I.Color.rgb);
#ifdef USE_SSLR_ON_WATER
    float2 tc = I.HPos.xy * pos_decompression_params2.zw + normal * 0.0125f;
    float2 probe = clamp(tc * pos_decompression_params2.xy, 0.5f, pos_decompression_params2.xy - 0.5f);
    float sceneZ = GbufferGetPoint(probe).z;
    float valid = SSSTransmittedUV(tc) * step(I.Point.z, sceneZ);
    float3 screen = LinearToGamma(s_image.SampleLevel(smp_rtlinear, tc, 0).rgb);
    base = lerp(base, saturate(screen + base * 0.3f), 0.58f * valid);
#endif
    float3 soft = (1.0f - 2.0f * light) * base * base + 2.0f * light * base;
    float3 color = lerp(base, soft, 0.55f);
    float distanceVS = abs(I.Point.z);
    float fade = smoothstep(0.08f, 0.48f, distanceVS);
    float opacity = saturate(drop.a * I.Color.a * 0.8f * fade);
    O.Color = float4(GammaToLinear(color), opacity);
    O.Reactive = 1.0f - opacity;

#ifndef DISABLE_MOTION_VECTORS
    O.Velocity = 0.0f;
#endif
}
