t_rt    = "$user$albedo"
t_noise = "fx\\fx_noise2"

function normal(shader, t_base, t_second, t_detail)
    shader:begin("stub_notransform_postpr", "postprocess")
        :fog(false)
        :zb(false, false)

    shader:dx10texture("s_base0", "$user$backbuffer")
    shader:dx10texture("s_base1", "$user$backbuffer")
    shader:dx10texture("s_noise", "fx\\fx_noise2")
    shader:dx10texture("s_lut_atlas", "shaders\\lut_atlas")
    shader:dx10texture("s_hud_rain", "fx\\hud_rain")
    shader:dx10texture("s_lensbloom", "$user$bloomD2")
    shader:dx10texture("s_lenscolors", "fx\\lens_colors")
    shader:dx10texture("s_lensdirt", "fx\\lens_dirt")
    shader:dx10texture("s_starburst", "fx\\starburst")
    shader:dx10texture("s_position", "$user$position")

    shader:dx10sampler("smp_rtlinear")
    shader:dx10sampler("smp_linear")
    shader:dx10sampler("smp_base")
end

function l_special(shader, t_base, t_second, t_detail)
    shader:begin("stub_notransform_postpr", "postprocess_CM")
        :fog(false)
        :zb(false, false)

    shader:dx10texture("s_base0", "$user$backbuffer")
    shader:dx10texture("s_base1", "$user$backbuffer")
    shader:dx10texture("s_noise", "fx\\fx_noise2")
    shader:dx10texture("s_lut_atlas", "shaders\\lut_atlas")
    shader:dx10texture("s_hud_rain", "fx\\hud_rain")
    shader:dx10texture("s_lensbloom", "$user$bloomD2")
    shader:dx10texture("s_lenscolors", "fx\\lens_colors")
    shader:dx10texture("s_lensdirt", "fx\\lens_dirt")
    shader:dx10texture("s_starburst", "fx\\starburst")
    shader:dx10texture("s_position", "$user$position")

    shader:dx10texture("s_grad0", "$user$cmap0")
    shader:dx10texture("s_grad1", "$user$cmap1")

    shader:dx10sampler("smp_rtlinear")
    shader:dx10sampler("smp_linear")
    shader:dx10sampler("smp_base")
end
