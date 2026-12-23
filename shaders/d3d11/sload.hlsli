#ifndef SLOAD_H
#define SLOAD_H
#include "common.hlsli"

#ifdef USE_IOR_TEXTURE
Texture2D s_specular;
#endif

#ifdef USE_SNOW_TEXTURE
Texture2D s_snow;
#endif

#ifndef PARALLAX_HEIGHT
#define PARALLAX_HEIGHT 0.035f
#endif

#ifndef DYNAMIC_SNOW_COLOR
#define DYNAMIC_SNOW_COLOR float3(0.75f, 0.75f, 0.75f)
#endif

#ifndef F0_BASE
#ifdef USE_PBR
#define F0_BASE 0.5f
#else
#define F0_BASE 0.0f
#endif
#endif

static const float SSSParallaxRange = 12.0f;
static const float SSSParallaxAO = 0.4f;

float SSSParallaxFade(float depth)
{
    return 1.0f - smoothstep(SSSParallaxRange * 0.8f, SSSParallaxRange, depth);
}

float3 SSSTangentEye(p_bumped_new I)
{
    float3 eye = mul(transpose(float3x3(I.M1, I.M2, I.M3)), -I.position.xyz);
    return eye * rsqrt(max(dot(eye, eye), 1e-12f));
}

float3 SSSNormalBlend(float3 a, float3 b)
{
    float3 n = float3(a.xy + b.xy, a.z * b.z);
    float lenSq = dot(n, n);
    return lenSq > 1e-10f ? n * rsqrt(max(lenSq, 1e-10f)) : float3(0, 0, 1);
}

inline float2 UpdateTC(inout p_bumped_new I, in float2 texCoord, Texture2D heightMap, uint idx)
{
#ifdef ALLOW_STEEPPARALLAX
    float2 dx = ddx(texCoord);
    float2 dy = ddy(texCoord);
    float fade = SSSParallaxFade(I.position.z);
    if (fade <= 0.0f) return texCoord;

    float3 eye = SSSTangentEye(I);
    float angle = saturate(abs(eye.z));
    float2 ray = eye.xy * (PARALLAX_HEIGHT * fade / (angle + 0.41f));
#ifdef USE_PBR
    const float plane = 1.0f;
#else
    const float plane = 0.5f;
#endif
#ifdef DISABLE_STEEPPARALLAX
    float height = heightMap.SampleGrad(smp_base, texCoord, dx, dy)[idx];
    return texCoord + ray * (height - plane);
#else
    float layer = plane / lerp(16.0f, 3.0f, angle);
    float2 offset = layer * ray;
    float2 tc = texCoord;
    float depth = 0.0f;
    float prevHeight = plane;
    float currHeight = plane;
    [loop]
    for (int i = 0; i < 16; ++i)
    {
        prevHeight = currHeight;
        tc -= offset;
        depth += layer;
        currHeight = plane - heightMap.SampleGrad(smp_base, tc, dx, dy)[idx];
        if (currHeight < depth) break;
    }
#if defined(ENABLE_RELIEF_STEPS) || defined(SSFX_POM_REFINE)
    tc += offset;
    depth -= layer;
    currHeight = prevHeight;
    layer /= 3.0f;
    offset /= 3.0f;
    [unroll]
    for (int j = 0; j < 3; ++j)
    {
        prevHeight = currHeight;
        tc -= offset;
        depth += layer;
        currHeight = plane - heightMap.SampleGrad(smp_base, tc, dx, dy)[idx];
        if (currHeight < depth) break;
    }
#endif
    float after = currHeight - depth;
    float before = saturate(prevHeight - depth + layer);
    float ratio = saturate(-after / max(before - after, 1e-6f));
    return lerp(tc, tc + offset, ratio);
#endif
#else
    return texCoord;
#endif
}

#if !defined(USE_PBR) && !defined(USE_LEGACY_LIGHT)
void SSSMaterialGloss(float gloss, float material, inout IXRayMaterial M)
{
    gloss = saturate(gloss);
    float metalLerp = max(0.0f, material - 0.125f);
    float threshold = pow(0.125f, exp2(metalLerp));
    float softness = threshold * 0.9f;
    float metal = material > 0.751f ? saturate((gloss - threshold + softness) / (2.0f * softness)) : 0.0f;
    float boost = (saturate(material * 1.425f) + sqrt(gloss) - 1.0f) * 2.0f;
    float f0 = 0.01f * exp2(boost);
    float roughGloss = pow(gloss, 1.0f - 0.25f * metal);
    M.Metalness = metal;
    M.Specular = sqrt(saturate(f0 / 0.16f));
    M.Roughness = pow(lerp(1.0f, 0.5f, roughGloss), 2.5f);
}
#endif

inline void SloadNew(inout p_bumped_new I, inout IXRayMaterial M)
{
#if defined(USE_STEEPPARALLAX) && defined(USE_HIGH_QUALITY)
#ifdef USE_PBR
        I.tcdh.xy = UpdateTC(I, I.tcdh.xy, s_bump, 0);
#else
        I.tcdh.xy = UpdateTC(I, I.tcdh.xy, s_bumpX, 3);
#endif
#endif

    M.Color = s_base.Sample(smp_base, I.tcdh.xy);

#ifdef USE_BUMP
    float4 Bump = s_bump.Sample(smp_base, I.tcdh.xy);
    float4 BumpX = s_bumpX.Sample(smp_base, I.tcdh.xy);

#ifdef USE_PBR
        M.Normal.xy = Bump.wy * 2.0 - 1.0;
        M.Normal.z = sqrt(1.0f - saturate(dot(M.Normal.xy, M.Normal.xy)));

#ifdef USE_LEGACY_LIGHT
            M.Gloss = 1.0f - BumpX.y;
            M.Color.xyz *= BumpX.w;
#else
            M.Metalness = BumpX.x;
            M.Roughness = BumpX.y;
            M.Specular = F0_BASE;
            M.AO = BumpX.w;

#ifdef USE_IOR_TEXTURE
                M.Specular = s_specular.Sample(smp_base, I.tcdh.xy).x;
#endif
#endif

        M.SSS = BumpX.z;
#else
        M.Normal = Bump.wzy + BumpX.xyz - 1.0f;
#if defined(ALLOW_STEEPPARALLAX) && defined(USE_STEEPPARALLAX) && defined(USE_HIGH_QUALITY)
        float cavity = saturate((BumpX.w + 0.15f) * 2.0f);
        M.Color.xyz *= lerp(1.0f, cavity, SSSParallaxAO * SSSParallaxFade(I.position.z));
#endif

#ifdef USE_LEGACY_LIGHT
            M.Gloss = Bump.x * Bump.x;
#else
            M.Specular = Bump.x;
            M.Metalness = 0.0f;

            M.SSS = 0.0;
            M.AO = 1.0;
#endif
#endif
#else
    M.Normal = float3(0.0f, 0.0f, 1.0f);

#ifdef USE_LEGACY_LIGHT
        M.Gloss = def_gloss;
#else
        M.SSS = 0.0f;
        M.AO = 1.0f;

        M.Specular = def_gloss;
        M.Metalness = 0.0f;
#endif
#endif

#ifdef USE_TDETAIL
    float2 tcdbump = I.tcdh.xy * dt_params.xy;
    float4 Detail = s_detail.Sample(smp_base, tcdbump);

    M.Color.xyz *= Detail.xyz * 2.0f;

#ifndef USE_PBR
#ifdef USE_TDETAIL_BUMP
            float4 DetailBump = s_detailBump.Sample(smp_base, tcdbump);
            float4 DetailBumpX = s_detailBumpX.Sample(smp_base, tcdbump);
            M.Normal = SSSNormalBlend(M.Normal, DetailBump.wzy + DetailBumpX.xyz - 1.0f);
            float glossScale = DetailBump.x * 2.0f;
#else
            float glossScale = Detail.w * 2.0f;
#endif
#ifdef USE_LEGACY_LIGHT
            M.Gloss *= glossScale;
#else
            M.Specular *= glossScale;
#endif
#else
#ifdef USE_TDETAIL_BUMP
            float4 DetailBump = s_detailBump.Sample(smp_base, tcdbump);
            float4 DetailBumpX = s_detailBumpX.Sample(smp_base, tcdbump);

            float3 DetailNormal = DetailBump.wyy * 2.0 - 1.0;
            DetailNormal.z = sqrt(1.0f - saturate(dot(DetailNormal.xy, DetailNormal.xy)));

            M.Normal = SSSNormalBlend(M.Normal, DetailNormal);

#ifndef USE_LEGACY_LIGHT
                M.Metalness *= DetailBumpX.x * 2.0f;
                M.Roughness *= DetailBumpX.y * 2.0f;

                M.SSS *= DetailBumpX.z;
                M.AO *= DetailBumpX.w;
#else
                M.Gloss *= DetailBumpX.x * 2.0f;
#endif
#else
#ifdef USE_LEGACY_LIGHT
                M.Gloss *= Detail.w * 2.0f;
#else
                M.Specular *= Detail.w * 2.0f;
#endif
#endif
#endif
#endif

#ifdef USE_SNOW_TEXTURE
    float4 Snow = s_snow.Sample(smp_base, I.tcdh.xy);
    Snow.y *= smoothstep(0.2f, 0.3f, hemi_cube_pos_faces.y);

#ifndef USE_LEGACY_LIGHT
        M.Roughness = lerp(M.Roughness, Snow.x, Snow.y);
        M.Metalness = lerp(M.Metalness, Snow.z, Snow.y);
#else
        M.Gloss = lerp(M.Gloss, Snow.x * Snow.x, Snow.y);
#endif

    M.Color.xyz = lerp(M.Color.xyz, DYNAMIC_SNOW_COLOR, Snow.y);
#endif

#ifndef USE_PBR
#ifndef USE_LEGACY_LIGHT
#if defined(USE_BUMP) && !defined(USE_AREF) && !defined(USE_TREEWAVE) && !defined(USE_SNOW_TEXTURE)
        SSSMaterialGloss(M.Specular, L_material.w, M);
#else
        M.Roughness = L_material.w * 0.25f + 0.15f;
        M.Specular = M.Specular * M.Specular;
#endif
#endif

#ifndef USE_TRUE_NORMAL_MAP
        M.Normal.z *= 0.5f;
#endif

    M.Normal.z = abs(M.Normal.z);
#else
#ifndef USE_DX_NORMAL_MAP
        M.Normal.y *= -1.0f;
#endif
#ifndef USE_LEGACY_LIGHT
        M.Roughness = max(0.02f, M.Roughness);
#else
        M.Gloss = 1.0f - M.Gloss;
#endif
#endif
}
#endif
