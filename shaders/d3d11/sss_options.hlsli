#ifndef SSS_CS_OPTIONS
#define SSS_CS_OPTIONS
#define SSS_SSR_STEPS 32
#if SSS_SSR_STEPS < 1 || SSS_SSR_STEPS > 64
#error SSS_SSR_STEPS must be in 1..64
#endif
#define SSS_AO_SAMPLES 6
#define SSS_IL_SAMPLES 8
#define SSS_HEIGHT_FOG 1
#define SSS_GRASS 1
#define SSS_TREE_WIND 1
#define SSS_FLORA 1
#define SSS_SUN_STEPS 12
#define SSS_POINT_STEPS 4
#define SSS_LUT 1
#define SSS_DEBAND 1
#define SSS_LENS 1
#define SSS_LENS_STRENGTH 1.5f
#define SSS_DIRT_STRENGTH 1.0f
#define SSS_WET_GLOSS 1
#define SSS_GLASS_REFRACTION 0.003f
#define SSS_GLASS_FRESNEL 0.1f
#define SSS_HUD_DROPS 1
#define SSS_DROP_STRENGTH 1.0f
#define SSS_GROUND_PUDDLES 1
#define SSS_PUDDLE_LEVEL 0.56f
#define SSS_CONTACT_SHADOWS 1
#define SSS_LUT_GROUP 1
#define SSS_LUT_BLEND 0.5f

#if SSS_AO_SAMPLES < 1 || SSS_AO_SAMPLES > 8
#error SSS_AO_SAMPLES must be in 1..8
#endif
#if SSS_IL_SAMPLES < 0 || SSS_IL_SAMPLES > 16
#error SSS_IL_SAMPLES must be in 0..16
#endif
#if SSS_LUT_GROUP < 0 || SSS_LUT_GROUP > 3
#error SSS_LUT_GROUP must be in 0..3
#endif
static const float AO_Radius = 2.5f;
static const float AO_Range = 150.0f;
static const float AO_Gain = 1.0f;
static const float AO_Hud = 1.0f;
static const float AO_Grass = 1.0f;
static const float IL_Range = 150.0f;
static const float IL_Gain = 1.0f;
static const float IL_Grass = 0.5f;
static const float Fog_Height = 8.0f;
static const float Fog_Density = 1.3f;
static const float Fog_Sun = 0.1f;
static const float SSR_History = 0.60f;
static const float TAA_History = 0.90f;
static const float TAA_HudHistory = 0.76f;
static const float Grass_Push = 1.5f;
static const float Grass_Wave = 0.4f;
static const float Grass_Turbulence = 1.4f;
static const float Tree_Bend = 0.5f;
static const float Tree_Trunk = 0.15f;
static const float Flora_Transmission = 2.0f;
static const float Fog_Scatter = 0.7f;
#endif
