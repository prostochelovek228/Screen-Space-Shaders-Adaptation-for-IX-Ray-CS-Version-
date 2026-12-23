local use_ice = false
local tex_base = "water\\water_water"

function normal(shader, t_base, t_second, t_detail)
    effects_water.normal_impl(shader, "water", tex_base)
end

function l_special(shader, t_base, t_second, t_detail)
    effects_water.l_special_impl(shader, "water", tex_base)
end

function normal_impl(shader, vs, t_base)

    local wboit = GetShaderOption("ALLOW_WBOIT_TRANSPARENCY")

    local frozen = use_ice and vs == "water"
    local ps = vs == "water_puddles" and "sss_puddle" or "water"
    shader:begin(frozen and "sss_ice" or vs, frozen and "sss_ice" or ps)

    :sorting(2, false)

    :zb(true, false)
    :distort(true)
    :fog(true)

    if wboit then
        shader:blend(true, blend.one, blend.one)
        : iblend(2, true, blend.destcolor, blend.zero)
        : iblend(1, true, blend.srcalpha, blend.invsrcalpha)
    else
        shader:blend(true, blend.srcalpha, blend.invsrcalpha)
    end

    shader:dx10texture("s_base", t_base)

    if frozen then
        shader:dx10texture("s_ice_perlin", "fx\\ice_perlin")
        shader:dx10texture("s_ice_layers", "fx\\ice_layers")
        shader:dx10texture("s_ice_nmap", "fx\\ice_normal")
        shader:dx10texture("s_ice_details", "fx\\ice_texture")
        shader:dx10texture("s_snow_color", "fx\\snow_color")
        shader:dx10texture("s_snow_nmap", "fx\\snow_normal")
        shader:dx10texture("s_snow_cover", "fx\\snow_cov")
    end
    if vs == "water_puddles" then
        shader:dx10texture("s_puddles_perlin", "fx\\puddles_perlin")
    end
    shader:dx10texture("s_nmap", "fx\\water_normal")
    shader:dx10texture("s_rainsplash", "fx\\water_sbumpvolume")
    shader:dx10texture("s_sss_wind", "fx\\water_wind")
    shader:dx10texture("s_wave_height", "fx\\water_height")
    shader:dx10texture("s_sss_perlin", "water\\water_perlin")

    shader:dx10texture("s_env0", "$user$sky0")
    shader:dx10texture("s_env1", "$user$sky1")

    shader:dx10texture("s_env", "$user$env")
    shader:dx10texture("s_env_dist", "$user$env_temp")

    shader:dx10texture("env_s0", "$user$env_s0")
    shader:dx10texture("env_s1", "$user$env_s1")

    shader:dx10texture("s_accumulator", "$user$accum")
    shader:dx10texture("s_position", "$user$position")
    shader:dx10texture("s_velocity", "$user$velocity")
    shader:dx10texture("s_image", "$user$generic")

    shader:dx10texture("s_material", "$user$material")

    shader:dx10texture("s_leaves", "water\\water_foam")
    shader:dx10texture("s_caustic", "fx\\water_caustics")

    shader:dx10texture("s_smap_sun", "$user$smap_depth_sun")

    shader:dx10sampler("smp_smap")
    shader:dx10sampler("smp_base")

    shader:dx10sampler("smp_rtlinear")
    shader:dx10sampler("smp_nofilter")
    shader:dx10sampler("smp_linear")
end

function l_special_impl(shader, vs, t_base)
    if use_ice and vs == "water" then return end
    shader:begin(vs, "waterd")

    :blend(true, blend.srcalpha, blend.invsrcalpha)
    :zb(true, false)
    :fog(false)
    :distort(true)

    shader:dx10color_write_enable(true, true, true, false)

    shader:dx10texture("s_base", t_base)
    shader:dx10texture("s_nmap", "fx\\water_normal")
    shader:dx10texture("s_rainsplash", "fx\\water_sbumpvolume")
    shader:dx10texture("s_sss_wind", "fx\\water_wind")
    shader:dx10texture("s_wave_height", "fx\\water_height")
    shader:dx10texture("s_sss_perlin", "water\\water_perlin")

    shader:dx10texture("s_position", "$user$position")

    shader:dx10sampler("smp_base")
    shader:dx10sampler("smp_nofilter")
end
