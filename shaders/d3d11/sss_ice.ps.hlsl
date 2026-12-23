#include "common.hlsli"
#include "sss_refract.hlsli"
#include "reflections.hlsli"

Texture2D s_ice_layers;
Texture2D s_ice_perlin;
Texture2D s_ice_nmap;
Texture2D s_ice_details;
Texture2D s_snow_color;
Texture2D s_snow_nmap;
Texture2D s_snow_cover;
TextureCube s_env0;
TextureCube s_env1;

static const float IceScale = 2.5f;
static const float IceTransparency = 0.2f;
static const float IceReflection = 0.8f;
static const float IceRefraction = 0.4f;
static const float SnowCoverage = 0.6f;
static const float3 IceNear = float3(41,53,57) / 255.0f;
static const float3 IceFar = float3(116,123,145) / 255.0f;

struct vf
{
    float2 tbase : TEXCOORD0; 
    float2 tnorm0 : TEXCOORD1; 
    float2 tnorm1 : TEXCOORD2; 
    float3 M1 : TEXCOORD3;
    float3 M2 : TEXCOORD4;
    float3 M3 : TEXCOORD5;
    float3 v2point : TEXCOORD6;
    float3 tctexgen : TEXCOORD7;
    float3 pos : TEXCOORD8;
    float4 c0 : COLOR0;
    float4 hpos : SV_POSITION;
};

void main(vf I, out IXRayForward O)
{
    O = (IXRayForward)0;
    float3 bottom = GbufferGetPoint(I.hpos.xy).xyz;
    float3 worldBottom = mul(m_invV, float4(bottom, 1.0f));
    float tilt = saturate(max(abs(I.M1.z), abs(I.M3.z)));
    float depth = lerp(I.pos.y - worldBottom.y, bottom.z - I.tctexgen.z, tilt);
    float3 view = normalize(I.v2point);
    float2 stride = -0.015f * view.xz / max(abs(view.y), 0.12f);
    float2 pos = I.pos.xz * (IceScale * 0.06f);
    float2 uv = pos + stride;
    float2 iceN = s_ice_nmap.Sample(smp_base, uv).xy * 2.0f - 1.0f;
    float cracks = s_ice_details.Sample(smp_base, uv).r * 0.5f;
    float3 snow = s_snow_color.Sample(smp_base, uv).rgb;
    float3 snowN = s_snow_nmap.Sample(smp_base, uv).xyz * 2.0f - 1.0f;
    float snowMask = s_snow_cover.Sample(smp_base, (I.pos.xz + iceN * 10.0f) * 0.02f).r;
    float frost = s_ice_perlin.Sample(smp_base, I.pos.xz * 0.03f).r;
    float clearIce = smoothstep(SnowCoverage, SnowCoverage + 0.2f, snowMask + (frost - 0.5f) * 0.06f);
    float layers = 0.0f;
    [unroll]
    for (int i = 0; i < 4; ++i)
    {
        pos += stride;
        layers += s_ice_layers.Sample(smp_base, pos)[i] * (1.0f - i / 6.0f);
    }
    clip(depth - 0.001f);
    layers = saturate(layers) * saturate(depth * 2.0f);
    float3 n = lerp(snowN, float3(iceN * 2.0f, 1.0f), clearIce);
    float3 normal = normalize(mul(float3x3(I.M1, I.M2, I.M3), n));
    float3 refl = reflect(view, normal);
    float fresnel = pow(saturate(dot(refl, view)), 16.0f);
    float3 ice = lerp(IceNear, IceFar, fresnel) + max(layers, cracks) * 0.5f;
    float3 env = lerp(s_env0.SampleLevel(smp_rtlinear, refl, 0).rgb,
                      s_env1.SampleLevel(smp_rtlinear, refl, 0).rgb, L_ambient.w) * L_sky_color.rgb;
    float3 lighting = L_ambient.rgb + L_hemi_color.rgb * I.c0.w + L_sun_color.rgb * saturate(-dot(normal, L_sun_dir_w.xyz));
    float3 color = lerp(snow, ice, clearIce) * lighting;
#ifdef USE_SSLR_ON_WATER
    float3 offset = mul((float3x3)m_V, normal) * 0.07f;
    float4 reflected = ScreenSpaceLocalReflections(I.tctexgen * 0.99f + offset, mul((float3x3)m_V, refl));
    env = lerp(env, LinearToGamma(reflected.rgb), reflected.w);
    float2 screenUV = I.hpos.xy * pos_decompression_params2.zw;
    screenUV += iceN * (IceRefraction * 0.5f / max(I.tctexgen.z, 1.0f));
    float valid = SSSTransmittedUV(screenUV);
    float3 ground = s_image.SampleLevel(smp_rtlinear, saturate(screenUV), 0).rgb;
    color = lerp(color, LinearToGamma(ground), IceTransparency * clearIce * valid);
#endif
    float fog = saturate(calc_fogging(I.pos));
    color = lerp(color, env, clearIce * IceReflection * (0.06f + 0.94f * fresnel));
    O.Color.rgb = GammaToLinear(lerp(color, fog_color.rgb, fog));
    O.Color.a = saturate(depth * 10.0f) * (1.0f - fog);
    O.Reactive = 1.0f - O.Color.a;
#ifndef DISABLE_MOTION_VECTORS
    O.Velocity = 0.0f;
#endif
#ifdef ALLOW_WBOIT_TRANSPARENCY
    WboitBufferPack(O, I.tctexgen);
#endif
}
