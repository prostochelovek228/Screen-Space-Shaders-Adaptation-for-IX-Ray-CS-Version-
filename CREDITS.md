# Screen Space Shaders · Clear Sky



## Русский

Это адаптация Screen Space Shaders (SSS) для IX-Ray 1.4 (ОБТ, «Чистое небо»).



### Оригинальный SSS

[Ascii1457](https://www.moddb.com/members/ascii1457) — [Screen Space Shaders, Update 24 Hotfix 1](https://www.moddb.com/mods/stalker-anomaly/addons/screen-space-shaders). Автор оригинального SSS для Anomaly: алгоритмы, скрипты и ресурсы эффектов.



### Другие авторы

* GSC Game World — S.T.A.L.K.E.R. Clear Sky, X-Ray и исходные шейдеры игры.
* [IX-Ray Team](https://github.com/ixray-team/ixray-1.6-stcop/tree/28307cd6ed2e26fa3eca2cfae31de77c541f2e3e/gamedata_cs/shaders/d3d11) — рендер DX11, форматы буферов, материалы и загрузчик аддонов
* LVutner — реализация TAA в IX-Ray, выборки глубины и цвета, работа с HDR.  [Исходник](https://github.com/ixray-team/ixray-1.6-stcop/blob/28307cd6ed2e26fa3eca2cfae31de77c541f2e3e/gamedata_cs/shaders/d3d11/taa_render.ps.hlsl)
* Sir Lancevrot, Hozar\_2002 — исходный проход SSAO в IX-Ray.
* Papa Doenitz — [солнечные лучи / sun shafts](https://github.com/ixray-team/ixray-1.6-stcop/blob/28307cd6ed2e26fa3eca2cfae31de77c541f2e3e/gamedata_cs/shaders/d3d11/accum_volumetric_sun.ps.hlsl), [Bloom downsample](https://github.com/ixray-team/ixray-1.6-stcop/blob/28307cd6ed2e26fa3eca2cfae31de77c541f2e3e/gamedata_cs/shaders/d3d11/bloom_downsample.ps.hlsl), [Bloom upsample](https://github.com/ixray-team/ixray-1.6-stcop/blob/28307cd6ed2e26fa3eca2cfae31de77c541f2e3e/gamedata_cs/shaders/d3d11/bloom_upsample.ps.hlsl).



В этих трёх файлах изменены расчёт высотного тумана и фильтры Bloom. Производные версии этих файлов сохраняют [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/). Необходимо указать автора, использовать материалы только в некоммерческих целях и распространять изменения на тех же условиях.

\---



## English

This mod adapts Screen Space Shaders (SSS) to IX-Ray 1.4 open beta for Clear Sky.



### Original SSS

[Ascii1457](https://www.moddb.com/members/ascii1457) is the author of [Screen Space Shaders](https://www.moddb.com/mods/stalker-anomaly/addons/screen-space-shaders) for Anomaly (Update 24 Hotfix 1), including its algorithms, scripts and effect assets.



### Other credits

* GSC Game World — Clear Sky, X-Ray and the original game shaders.
* IX-Ray Team — DX11 renderer, buffer formats, materials and add-on loader.
* LVutner — TAA for IX-Ray, including depth and color sampling and HDR handling.
* Sir Lancevrot, Hozar\_2002 — the original SSAO pass in IX-Ray.
* Papa Doenitz — sun shafts and bloom filters. The source links are in the Russian credits above.



The three files above contain modified height-fog calculations and bloom filters. These adaptations retain [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/). Credit the author, use them noncommercially and share derivatives under the same license.



## Материалы / References

* Inigo Quilez — [Fog](https://iquilezles.org/articles/fog/), [Biplanar Mapping](https://iquilezles.org/articles/biplanar/).
* Alexander Christensen — [Physically Based Bloom](https://learnopengl.com/Guest-Articles/2022/Phys.-Based-Bloom), по материалам / based on work by [Jorge Jimenez](https://www.iryoku.com/publications).
* [SMAA](https://github.com/iryoku/smaa), [Temporal Antialiasing Survey](https://research.nvidia.com/labs/rtr/publication/yang2020survey/), [Optimized Reversible Tonemapper](https://gpuopen.com/learn/optimized-reversible-tonemapper-for-resolve/).

