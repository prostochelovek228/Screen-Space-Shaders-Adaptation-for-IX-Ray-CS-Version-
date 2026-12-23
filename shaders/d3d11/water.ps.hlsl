#include "common.hlsli"
#include "sss_refract.hlsli"
#include "shadow.hlsli"
#include "reflections.hlsli"
#include "metalic_roughness_ambient.hlsli"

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
#ifdef SSS_PUDDLE_SURFACE
    float2 localXZ : TEXCOORD9;
#endif
    float4 c0 : COLOR0;
    float4 hpos : SV_POSITION;
};

uniform float3 water_intensity;

Texture2D s_nmap;
TextureCube s_env0;
TextureCube s_env1;

Texture2D s_leaves;
Texture2D s_caustic;

#include "sss_water.hlsli"
#ifdef SSS_PUDDLE_SURFACE
#include "sss_puddle.hlsli"
#endif

float3 SpecularPhong(float3 Point, float3 Normal, float3 Light)
{
    return L_sun_color.xyz * pow(abs(dot(normalize(Point + Light), -Normal)), 256.0);
}

void main(vf I, out IXRayForward O)
{
    O = (IXRayForward)0;
    float4 pos2d = I.hpos;
#ifndef SSS_PUDDLE_SURFACE
    float4 base = s_base.Sample(smp_base, I.tbase);
#endif

#ifdef SSS_PUDDLE_SURFACE
    float rain = saturate(rain_params.x);
    float retained = max(saturate(rain_params.y), saturate(I.tnorm1.x * 32.0f));
    float film = lerp(retained, 1.0f, rain * 0.42f);
    float3 bottomVS = GbufferGetPoint(pos2d.xy).xyz;
    float3 toBottom = mul((float3x3)m_invV, bottomVS - I.tctexgen);
    float gap = max(0.0f, -toBottom.y);
    float coverage = PuddleCoverage(I.localXZ, I.pos.xz, gap, film);
    float2 slope = PuddleSlope(I.tnorm0, length(I.v2point), rain);
    clip(coverage - 0.003f);
#else
    float3 cycle = WaterCycle();
    float variation;
    float2 slope = SurfaceSlope(I.pos.xz, I.tnorm0, I.tnorm1, cycle,
                                length(I.v2point), I.c0.w, variation);
#endif
    float3 Nw = normalize(mul(float3x3(I.M1, I.M2, I.M3), float3(slope, 1.0f)));

    float Shadow = 1.0f;

#ifndef USE_R2_STATIC_SUN
    int cascade_index;
    float3 smap_texcoord;

    bool is_in_bounds = calc_cascades(mul(m_invV, float4(I.tctexgen.xyz, 1.0f)).xyz, m_shadow_sun, cascade_index, smap_texcoord);

    if(is_in_bounds)
    {
        Shadow = pcf_3x3(s_smap_sun, smp_smap, smap_texcoord, float2(SMAP_size, 1.0 / SMAP_size), 0.0, cascade_index);
    }

    if (cascade_index >= 2)
    {
        float Fade = GetFarSunShadowFade(smap_texcoord, is_in_bounds, 0.499f, 0.498f);

        Shadow = lerp(min(1.0f, I.c0.w * 4.0f), Shadow, Fade);
    }
#else
    Shadow = min(1.0f, I.c0.w * 4.0f);
#endif

    float3 color = CompureDiffuseIrradance(mul((float3x3)m_V, Nw), I.c0.w) + L_ambient.xyz;
    color += I.c0.xyz + Shadow * L_sun_color.xyz * abs(dot(L_sun_dir_w.xyz, Nw));
#ifndef SSS_PUDDLE_SURFACE
    base.xyz *= color;
#endif

    float3 v2point = normalize(I.v2point);
    float3 vreflect = reflect(v2point, Nw);

    float fresnel = SSFX_calc_fresnel(v2point, faceforward(Nw, v2point, Nw), 2.0f);

#ifdef USE_SSLR_ON_WATER
    float3 Reflect = mul((float3x3)m_V, vreflect);

    float3 ReflectPoint = I.tctexgen.xyz;

#ifdef USE_OFFSCREEN_REFLECTIONS
    float ReflectDist = s_env_dist.SampleLevel(smp_linear, ReflectPoint.xyz, 0.0f).x;
    ReflectDist = min(ReflectDist, s_env_dist.SampleLevel(smp_nofilter, ReflectPoint.xyz, 0.0f).x);

    ReflectDist /= max(EPS, length(ReflectPoint));

    ReflectPoint *= min(1.0f, ReflectDist);
#endif

    ReflectPoint = ReflectPoint * 0.99f + mul((float3x3)m_V, Nw) * 0.07f;

    float4 sslr = ScreenSpaceLocalReflections(ReflectPoint, Reflect);

#ifdef USE_OFFSCREEN_REFLECTIONS
        float4 vslr = FastViewReflections(ReflectPoint, Reflect);

        float Fog = saturate(length(vslr.xyz) * fog_params.w + fog_params.x);
        vslr.w *= 1.f - Fog * Fog;

        vslr.xyz = s_env.SampleLevel(smp_linear, vslr.xyz, 0.0f);
#endif
#endif

    float2 rotation = 0.0f;
    sincos(L_sky_color.w, rotation.x, rotation.y);
    vreflect.xz = float2(vreflect.x * rotation.y - vreflect.z * rotation.x, vreflect.x * rotation.x + vreflect.z * rotation.y);

#ifndef USE_FULL_SKY_SPHERE
    RemapVector(vreflect);
#endif

    float3 env0 = s_env0.SampleLevel(smp_rtlinear, vreflect, 0).xyz;
    float3 env1 = s_env1.SampleLevel(smp_rtlinear, vreflect, 0).xyz;

    float3 env = lerp(env0, env1, L_ambient.w);

#ifdef USE_BGRA_SKYCOLOR
    env *= L_sky_color.zyx;
#else
    env *= L_sky_color.xyz;
#endif

#ifdef USE_SSLR_ON_WATER
#ifdef USE_OFFSCREEN_REFLECTIONS
        env.xyz = lerp(env, LinearToGamma(vslr.xyz), vslr.w);
#endif

    env = lerp(env, LinearToGamma(sslr.xyz), sslr.w);
#endif

#ifdef SSS_PUDDLE_SURFACE
    float thickness = smoothstep(0.0f, 0.045f, gap);
    float reflection = lerp(PuddleReflectivity, 0.96f, fresnel);
    float3 undercoat = PuddleTint * color * (0.21f + 0.12f * thickness);
#ifdef USE_SSLR_ON_WATER
    float2 pixel = pos2d.xy;
    float2 offset = clamp(slope * (6.0f * thickness), -2.5f, 2.5f);
    float2 target = clamp(pixel + offset, 0.5f, pos_decompression_params2.xy - 0.5f);
    float targetZ = GbufferGetPoint(target).z;
    float limit = min(0.18f, max(0.015f, bottomVS.z * 0.003f));
    float valid = 1.0f - smoothstep(limit, 2.0f * limit, abs(targetZ - bottomVS.z));
    float2 uv = lerp(pixel, target, valid) * pos_decompression_params2.zw;
    float visible = SSSTransmittedUV(uv);
    float3 floorColor = s_image.SampleLevel(smp_rtlinear, uv, 0).rgb;
    undercoat = lerp(undercoat, PuddleTint * LinearToGamma(max(floorColor, 0.0f)), 0.62f * visible);
#endif
    float3 final = lerp(undercoat, env, reflection);
    final += SpecularPhong(v2point, Nw, L_sun_dir_w.xyz) * (Shadow * 0.55f);
    float alpha = coverage * lerp(0.36f + 0.20f * thickness, 0.87f, fresnel);
#else
    float reflectivity = saturate(fresnel * WaterReflection) * (1.0f - base.w);
    float3 final = lerp(base.xyz, env, reflectivity);
    float alpha = 0.45f + 0.45f * fresnel;

    alpha = lerp(alpha, 1.0f, base.w);

#ifdef USE_SOFT_WATER
    float4 Point = GbufferGetPoint(pos2d.xy);
    float waterDepth = length(I.tctexgen.xyz - Point.xyz) * 0.75f;

    float3 Fc = 0.1f * water_intensity.xxx * color;
    final = lerp(Fc, final, alpha);

    alpha = min(alpha, saturate(waterDepth));
    alpha = max(1.0f - exp(-4.0f * waterDepth), alpha);

    final += SpecularPhong(v2point, Nw, L_sun_dir_w.xyz) * Shadow;
    float3 surfaceUp = float3(I.M1.z, I.M2.z, I.M3.z);
    float perpendicular = waterDepth * saturate(abs(dot(surfaceUp, v2point)));
    float shore = smoothstep(0.008f, 0.045f, perpendicular)
                * (1.0f - smoothstep(0.06f, 0.19f, perpendicular));
    float2 foamUV = I.tbase + slope * 0.045f;
    float2 foamDx = ddx(foamUV);
    float2 foamDy = ddy(foamUV);
    [branch]
    if (shore > 0.0f)
    {
        float4 foam = s_leaves.SampleGrad(smp_base, foamUV, foamDx, foamDy);
        float breakup = smoothstep(0.16f, 0.72f, variation + slope.x * 0.2f);
        float opacity = saturate(foam.w * shore * (1.0f - base.w) * ShoreFoam * (0.5f + breakup));
        final = lerp(final, foam.rgb * water_intensity.xxx * color, opacity);
        alpha = max(alpha, opacity);
    }

    float visibility = (1.0f - smoothstep(0.0f, 2.5f, waterDepth)) * saturate(waterDepth * 3.0f);
    float2 bottomUV = mul(m_invV, float4(Point.xyz, 1.0f)).xz * 0.4f;
    float2 dx = ddx(bottomUV);
    float2 dy = ddy(bottomUV);
    [branch]
    if (visibility * Shadow > 0.001f)
    {
        float3 Light = s_accumulator.Load(int3(pos2d.xy, 0)).xyz;
        Light = LinearToGamma(Light) * (1.0f - base.w);
        float2 drift = float2(0.07f, -0.04f);
        float c1 = s_caustic.SampleGrad(smp_base, bottomUV + drift * cycle.x, dx, dy).g;
        float c2 = s_caustic.SampleGrad(smp_base, bottomUV + drift * cycle.y, dx, dy).g;
        float caustic = lerp(c1, c2, cycle.z) * 1.55f * saturate(0.3f + variation);
        final += Light * (WaterCaustics * caustic * visibility * Shadow);
    }
#endif
#endif

    float fog_fade = GammaToLinear(calc_fogging(I.pos.xyz));

    O.Color.xyz = lerp(GammaToLinear(final), GammaToLinear(fog_color.xyz), fog_fade);

    O.Color.w = saturate(alpha * (1.0f - fog_fade));
    O.Reactive = 1.0f - O.Color.w;

#ifndef DISABLE_MOTION_VECTORS
    O.Velocity = 0.0f;
#endif

#ifdef ALLOW_WBOIT_TRANSPARENCY
    WboitBufferPack(O, I.tctexgen);
#endif
}
