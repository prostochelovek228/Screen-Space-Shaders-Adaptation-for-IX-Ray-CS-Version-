#ifndef screenspacecontactshadows_hlsl_included
#define screenspacecontactshadows_hlsl_included
#include "sss_contact.hlsli"

float SSSDepthSlope(float z)
{
    return min(length(float2(ddx_fine(z), ddy_fine(z))), max(0.0f, z * 0.02f));
}

float RayTraceContactShadow(float2 uv, IXRayGbuffer surface, float3 lightDir, bool omni, float limit, float dz)
{
    bool hud = surface.Depth < 0.02f;
#ifndef USE_HUD_SHADOWS
    if (hud) return 1.0f;
#endif
    int material = surface.MaterialID == FOLIAGE_ID ? 1 : (surface.MaterialID == TERRAIN_ID ? 2 : 0);
    int setup = (omni ? SSFX_OMNI_MODE : SSFX_DIRECT_MODE) + (hud ? 3 : material);
    int steps = omni ? SSS_POINT_STEPS : SSS_SUN_STEPS;
    return SSSContact(surface.PointReal, uv, -lightDir, limit, setup, steps, dz);
}
#endif
