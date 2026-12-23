#include "common.hlsli"
#include "metalic_roughness_light.hlsli"
#include "screenspacecontactshadows.hlsl"
#include "shadow.hlsli"

struct PSInput
{
    float4 hpos : SV_POSITION;
    float2 texcoord : TEXCOORD0;
};

float4 main(PSInput I) : SV_Target
{
    IXRayGbuffer O = (IXRayGbuffer)NULL;
    GbufferUnpack((uint2)I.hpos.xy, O);
#if SSS_CONTACT_SHADOWS
    float depthSlope = SSSDepthSlope(O.PointReal.z);
#endif

    float3 Shift = O.Normal;

    if (O.SSS > 0.0f)
    {
        Shift *= dot(Ldynamic_dir.xyz, Shift) >= 0.0 ? -1.0f : 1.0f;
    }

    float4 Point = float4(O.Point.xyz, 1.f);
    Point.xyz = Shift * 0.025f + Point.xyz * 0.999f;

    int cascade_index;
    float3 smap_texcoord;
    bool is_in_bounds = calc_cascades(mul(m_invV, Point).xyz, m_shadow_sun, cascade_index, smap_texcoord);

    float Shadow = 1.0f;

    if(is_in_bounds)
    {
        Shadow *= shadow_sun(smap_texcoord, cascade_index);
    }

    if (cascade_index >= 2)
    {
        float Fade = GetFarSunShadowFade(smap_texcoord, is_in_bounds, 0.5f, 0.49f);

        O.SSS *= 0.5f + 0.5f * Fade;
        float FarShadow = dot(Ldynamic_dir.xyz, O.Normal.xyz);
        FarShadow = smoothstep(0.75f, 0.6f, FarShadow) * saturate(O.Hemi * 8.0f - 2.0f);
        Shadow = lerp(FarShadow, Shadow, Fade);
    }

#ifdef USE_SUNMASK
    Shadow *= sunmask(Point);
#endif

#ifdef USE_LEGACY_LIGHT
    float3 Light = DirectLightLegacy(Ldynamic_color, Ldynamic_dir.xyz, O.Normal, O.View.xyz, O.Color, O.Material, O.Gloss);
#else
    float3 Light = DirectLight(Ldynamic_color, Ldynamic_dir.xyz, O.Normal, O.View.xyz, O.Color, O.Specular, O.Roughness);
#endif

    Light += SimpleTranslucency(Ldynamic_color.xyz, Ldynamic_dir.xyz, O.Normal) * O.SSS * O.Color;

#if SSS_CONTACT_SHADOWS
    [branch]
    if (O.Depth > 0.0f && O.Depth < 0.99999f && Shadow > 0.01f && any(Light > 0.001f))
        Shadow *= RayTraceContactShadow(I.hpos.xy * pos_decompression_params2.zw, O,
                                        Ldynamic_dir.xyz, false, 20.0f, depthSlope);
#endif
#if SSS_FLORA
    if (O.MaterialID == FOLIAGE_ID)
    {
        float backlight = saturate(dot(O.Normal, Ldynamic_dir.xyz));
        Light.xyz += O.Color.xyz * L_sun_color.xyz * (backlight * O.Hemi * Flora_Transmission * 0.08f);
    }
#endif
    Light *= GammaToLinear(Shadow);
    return float4(Light, 0);
}
