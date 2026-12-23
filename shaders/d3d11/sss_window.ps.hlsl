#ifdef USE_LENGTH_BUFFER
#include "forward_base.ps.hlsl"
#else
#include "common.hlsli"
#include "sss_refract.hlsli"
#include "sss_options.hlsli"
Texture2D s_glass;

void main(p_bumped_new I, out IXRayForward O)
{
    O = (IXRayForward)0;
    float3 p = mul(m_invV, float4(I.position.xyz, 1.0f));
    float3 eyeRay = normalize(p - eye_position);
    float3 n = mul((float3x3)m_invV, float3(I.M1.z, I.M2.z, I.M3.z));
    n *= rsqrt(max(dot(n,n), 1e-8f));
    float3 reflected = reflect(eyeRay, n);
    float fresnel = pow(saturate(dot(reflected, eyeRay)), 5.0f);
    float4 base = s_base.Sample(smp_base, I.tcdh.xy);
    float3 env = lerp(env_s0.SampleLevel(smp_rtlinear, reflected, 0).rgb,
                      env_s1.SampleLevel(smp_rtlinear, reflected, 0).rgb, L_ambient.w);
    float3 tint = lerp(env, base.rgb, base.a);
    float3 axis = abs(cross(ddx(p), ddy(p)));
    float2 plane = axis.x > max(axis.y,axis.z) ? p.yz : (axis.y > axis.z ? p.zx : p.xy);
    float2 bump = s_glass.Sample(smp_base, plane * 0.5f).rg * 2.0f - 1.0f;
    float fog = 1.0f - saturate(calc_fogging(p));
    float acc = saturate(s_accumulator.Load(int3(I.hpos.xy, 0)).r * 2000.0f);
    float3 glass = GammaToLinear(tint);
    float alpha = saturate(base.a + fresnel * 0.35f);
#ifdef USE_SSLR_ON_WATER
    uint w, h;
    s_image.GetDimensions(w,h);
    if (w > 1 && h > 1)
    {
        float2 texel = 1.0f / float2(w,h);
        float2 uv = I.hpos.xy * pos_decompression_params2.zw;
        float2 offset = bump * (SSS_GLASS_REFRACTION + fresnel * 0.05f);
        uv += offset * clamp(I.hpos.w, 1.0f, 2.5f);
        float valid = SSSTransmittedUV(uv);
        float3 scene;
        scene.r = s_image.SampleLevel(smp_rtlinear, saturate(uv + 2.0f * texel), 0).r;
        scene.g = s_image.SampleLevel(smp_rtlinear, saturate(uv), 0).g;
        scene.b = s_image.SampleLevel(smp_rtlinear, saturate(uv - 2.0f * texel), 0).b;
        float3 throughGlass = lerp(scene, scene * saturate(tint * 1.5f), fog);
        glass = lerp(glass, throughGlass, valid);
        alpha = lerp(alpha, fog, valid);
    }
#endif
    glass += fresnel * SSS_GLASS_FRESNEL * float3(0.9f, 1.0f, 0.9f) * acc;
    O.Color = float4(max(0.0f, glass), saturate(alpha * fog));
    O.Reactive = 1.0f - O.Color.w;
#ifndef DISABLE_MOTION_VECTORS
    O.Velocity.xy = I.hpos_curr.xy / max(I.hpos_curr.w, 1e-5f) - I.hpos_old.xy / max(I.hpos_old.w, 1e-5f);
    O.Velocity.zw = saturate(O.Color.w * 2.0f - 1.0f);
#endif
#if defined(ALLOW_WBOIT_TRANSPARENCY) && defined(USE_WBOIT_TRANSPARENCY)
    WboitBufferPack(O, I.position.xyz);
#endif
}
#endif
