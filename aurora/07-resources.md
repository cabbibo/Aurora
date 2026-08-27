# 07 — Resources: annotated link index

The master "where do I click" companion to the rest of this knowledge base: every
shader, repo, blog post, video, paper, model, and asset harvested from the source
research, deduplicated and grouped.

**How to use this.** Skim the category you need, click through, and read the one-line
annotation to know what you're getting before you open it. Each entry is tagged with
its lineage so you can tell technique families apart at a glance. This is a flat index,
not a tutorial — for the synthesised story of each technique start from
[the index](README.md) and the topic docs it links. Every link that appears anywhere
in the source reports is collected here at least once.

**Lineage tags** (the two-family split the sources keep returning to):

- **A** — noise-extrusion raymarch ("nimitz school"): cheap, procedural, physically fake, altitude-driven emissive accumulation.
- **B** — curtain/ribbon mesh + panning-noise shader ("VFX-artist school"): displaced plane, scrolling noise, vertical gradient, emissive + bloom.
- **PBS** — physically-based (Lawlor–Genetti factored 2D flux × 1D deposition), real spectral/altitude color.
- **phys** — space-weather / MHD / emission-physics: models, codes, datasets, missions.
- **found** — foundational technique (noise, FBM, domain warp, volumetric raymarch), not aurora-specific.

---

## 1. Shadertoy shaders

- [Auroras — nimitz (XtGGRt)](https://www.shadertoy.com/view/XtGGRt) — **A**, the reference implementation and single most-copied aurora on the internet: ~50 stacked height-planes, triangle-noise + domain warp, per-step sine color, additive exp falloff. Shadertoy "shader of the week."
- [Aurora Sky (wfKyzt)](https://www.shadertoy.com/view/wfKyzt) — **A**, nimitz-derived; adds a horizon/ground and IQ-style layered background ("inspired by nimitz's atmospherics and IQ's noise layering").
- [The Purple Aurora (3XsfRr)](https://www.shadertoy.com/view/3XsfRr) — **A**, recolor/variant of the nimitz core.
- [Protean clouds — nimitz (3l23Rh)](https://www.shadertoy.com/view/3l23Rh) — **found**, not an aurora but the domain-warping volumetric template nimitz reuses; read it to understand the warp idea.

## 2. Open-source repositories (GitHub)

### Aurora renderers & engine ports

- [RoyTheunissen/Aurora-Borealis-Unity](https://github.com/RoyTheunissen/Aurora-Borealis-Unity) — **A**, Unity built-in RP; world-space bounding-box raymarch, difference-of-two-Perlin `abs()` curtains. The best-documented breakdown's source (ported from Miskatonic Studios' Godot shader). Stars: small; license unstated.
- [unconed/NeverSeenTheSky](https://github.com/unconed/NeverSeenTheSky) — **A**, Steven Wittens (acko.net); the most sophisticated web aurora — 2D MacCormack-advection fluid on a 256² grid → radial-blur → 6-step box raytrace. ~53 stars, MIT.
- [olawlor/AuroraRendererUnity](https://github.com/olawlor/AuroraRendererUnity) — **PBS**, the modern open port of Lawlor & Genetti: 2D flux × 1D deposition, SDF empty-space skip; runs desktop, WebGL, HTC Vive. ~12 stars, Unlicense (public domain).
- [markjarzynski/ue4-aurora](https://github.com/markjarzynski/ue4-aurora) — **A**, UE4 material-based noise aurora. ~2 stars, MIT.
- [Kvaleya/AuroraRenderer](https://gitlab.com/Kvaleya/aurorarenderer) — **A**, real-time aurora with the whole pipeline in OpenGL 4.5 compute shaders (GPU-Gems fluid sims as 2-D array textures → spline curtains → quarter-res raymarch, HDR + scattering LUTs); Lawlor-inspired fluid-hack footprint, artist bottom/top color ramp. C#, no license — the strongest all-GPU-compute near-miss to the open niche.
- [lun0522/AuroraSketcher](https://github.com/lun0522/AuroraSketcher) — **PBS**-derivative, sketch aurora paths and render them through Lawlor's deposition shader verbatim (~20 fps, static curtains). Apache-2.0, ~1 star.

### three.js / WebGL raymarch scaffolds (not aurora-specific — drop a `triNoise2d` volume in)

- [nicoptere/raymarching-for-THREE](https://github.com/nicoptere/raymarching-for-THREE) — **found**, generic three.js raymarcher scaffold.
- [danielesteban/three-raymarcher](https://github.com/danielesteban/three-raymarcher) — **found**, generic three.js raymarcher scaffold.
- [erichlof/THREE.js-RayMarching-Renderer](https://github.com/erichlof/THREE.js-RayMarching-Renderer) — **found**, generic three.js raymarching renderer.

### GPU particle / WebGPU scaffolds (the "compute-shader aurora" building blocks — nobody has assembled them into a real aurora yet)

- [Marcel-G/webgl-particle-simulation](https://github.com/Marcel-G/webgl-particle-simulation) — **found**, Biot-Savart magnetic force per particle, all on GPU.
- [MauriceGit/Partikel_accelleration_on_GPU](https://github.com/MauriceGit/Partikel_accelleration_on_GPU) — **found**, OpenGL 4.3 compute-shader particle acceleration.
- [piellardj/particles-webgpu](https://github.com/piellardj/particles-webgpu) — **found**, WebGPU storage-buffer particle compute with ping-pong buffers.
- [psincf/WebGPU-particles](https://github.com/psincf/WebGPU-particles) — **found**, WebGPU particle compute.
- [mavity/mavity](https://github.com/mavity/mavity) — **found**, browser astrophysical particle GPU sim.

### Shader-learning code

- [nucleartide/Shaders-for-Game-Devs-Workbook](https://github.com/nucleartide/Shaders-for-Game-Devs-Workbook) — **found**, community workbook for Freya Holmér's "Shaders for Game Devs" (noise, SDFs, blending).

## 3. Godot shaders

- [Volumetric Aurora Borealis with Polar Reflection](https://godotshaders.com/shader/volumetric-aurora-borealis-with-polar-reflection/) — **A**, near-direct nimitz port: 360° sky projection, same `triNoise2d`, 50-step march with a "polynomial sample stride," plus a below-horizon water/polar reflection. MIT. Good for reading the nimitz code as plain text (Shadertoy blocks scraping).
- [Aurora Sky Shader](https://godotshaders.com/shader/aurora-sky-shader/) — **A**, the "Aurora Sky" nimitz-derived port; gradient-texture color by normalized height.
- [Aurora Borealis (Miskatonic Studios)](https://godotshaders.com/shader/aurora-borealis/) — **A**, raymarch + NoiseTexture extrusion; the version that seeded Roy Theunissen's Unity port. CC0/MIT.

## 4. Blog posts & written breakdowns

- [Kelvin van Hoorn — Aurora polaris](https://kelvinvanhoorn.com/2022/02/28/aurora-polaris/) — **A→PBS-ish**, Unity URP; true raymarch between two concentric spheres, Mixture-authored noise, gradient-texture color (purple-blue → green → turquoise → pink up the curtain).
- [Roy Theunissen — Aurora Borealis: A Breakdown](https://blog.roytheunissen.com/2022/09/17/aurora-borealis-a-breakdown/) — **A**, the best written end-to-end recipe: 4 Perlin layers packed in one RGBA texture, `abs(layerA − layerB)` filaments, world-space box march, "sharp start / long tail" opacity gradient.
- [Toni Sagristà — Rendering volume aurorae and nebulae (Gaia Sky)](https://tonisagrista.com/blog/2024/rendering-aurorae-nebulae/) — **PBS**, re-implements Lawlor in a live astronomy visualizer: flipped sphere shell, footprint cubemap (no polar seams), 2D SDF acceleration, physically-motivated vertical deposition stretch.
- [Inigo Quilez — iquilezles.org](https://iquilezles.org/) — **found**, the source-of-truth for FBM, value/gradient noise, and domain warping that every aurora shader cites.
- [SimonDev shader course — community notes](https://blog.coolhead.in/notes-on-simon-devs-shader-course/) — **found**, the clearest modern walk from value → gradient → Perlin → Simplex noise → FBM → domain warping (the aurora noise stack).
- [Xor / GM Shaders — Volumetric Raymarching](https://mini.gmshaders.com/p/volumetric) — **found**, the density-field (vs SDF) accumulation pattern a volumetric aurora needs.
- [Maxime Heckel — Real-time cloudscapes with volumetric raymarching](https://blog.maximeheckel.com/posts/real-time-cloudscapes-with-volumetric-raymarching/) — **found**, WebGL/react-three-fiber; the same FBM-density raymarch an aurora reuses (also has "Painting with Math: A Gentle Study of Raymarching").
- [Kevin Leroy — Aurora Borealis in Unity (80.lv guide)](https://80.lv/articles/vfx-guide-aurora-borealis-effect-in-unity) — **B**, structured as Texture Packing → Vertex Offset → Texture Panning & Tiling → Post-Process Basics.
- [CGHOW — Northern Lights Aurora in UE5.1 Niagara (writeup)](https://cghow.com/northern-lights-aurora-in-unreal-engine-5-1-niagara-tutorial/) — **B**, text companion to the most-referenced current UE aurora video (GPU ribbons + curl noise).
- [BlenderNation — Create the Aurora Borealis over Mountains](https://www.blendernation.com/2016/03/01/create-the-aurora-borealis-over-mountains/) — **B**, plane with animated Blend/Wave/Noise textures into Emission, curtain from vertical gradient masking.
- [Wintermute Digital — Aurora shader (Blender)](https://wintermutedigital.com/post/aurora-shader) — **A/B**, Cycles/EEVEE volumetric emission driven by layered noise textures inside a cube.

## 5. YouTube videos & channels

### Shader & raymarching foundations (learn these first)

- [The Art of Code / Martijn Steinrucken "BigWings" — channel](https://www.youtube.com/@TheArtofCodeIsCool/videos) — **found**, no aurora-titled video, but the raymarching foundation. He commented on nimitz's shader; his value is the two building blocks below.
- [An Introduction to Shader Art Coding](https://www.youtube.com/watch?v=f4s1h2YETNY) — **found**, The Art of Code.
- [Shader Coding: Ray Marching Tips & Tricks](https://www.youtube.com/watch?v=Vmb7VGBVZJA) — **found**, The Art of Code.
- [Inigo Quilez — YouTube channel](https://www.youtube.com/channel/UCdmAhiG8HQDlz8uyekw4ENw) — **found**, FBM / noise / domain-warp author (companion to iquilezles.org above).
- [SimonDev — YouTube channel (@SimonDev)](https://www.youtube.com/@SimonDev) — **found**, the noise-stack and FBM explainers; channel handle resolved from the source's "@SimonDev".
- [VanTa — GLSL 102 Raymarching: Beyond Copy and Paste Shadertoy](https://www.youtube.com/watch?v=h-xIuHyhQGE) — **found**, teaches reading/adapting Shadertoy raymarchers (directly applicable to porting nimitz).
- [Freya Holmér — Developing Shader Expertise (Vimeo talk)](https://vimeo.com/482361448) — **found**, "Shaders for Game Devs" talk; noise, SDFs, blending (workbook repo under §2).

### Unity (mostly lineage B curtain-mesh)

- [Gabriel Aguiar Prod. — Unity VFX: Aurora Borealis Effect (Shader Graph)](https://www.youtube.com/watch?v=SNP5QqAQqn4) — **B**, recreated with only Shader Graph, no extra textures: scrolled Gradient Noise, vertex offset for the wave, vertical color gradient, emissive + Bloom.
- [Creating The Northern Lights with Unity's Shader Graph](https://www.youtube.com/watch?v=iPonFrWziak) — **B**, Unity Shader Graph aurora.
- [Aurora lights in Unity (short)](https://www.youtube.com/watch?v=hmoWQBaGOPQ) — **B**, short Unity Shader Graph aurora.
- [Gabriel Aguiar — Patreon post](https://www.patreon.com/posts/unity-shader-46738487) — companion files for the Unity VFX aurora above.
- [Gabriel Aguiar — ArtStation](https://www.artstation.com/artwork/ELXx64) — showcase for the Unity VFX aurora above.

### Unreal Engine (Niagara + materials)

- [CGHOW / Ashif Ali — Northern Lights Aurora in UE5.1 Niagara](https://www.youtube.com/watch?v=p6wIgzoEKsU) — **B**, the most-referenced current UE aurora: GPU Ribbon particles, curl noise + spring forces, multi-noise panning material.
- [Tyler Smith (Experience Points) — Northern Sky Aurora VFX in UE4](https://www.youtube.com/watch?v=icyVBDnTJzc) — **B**, two-material system: twinkling starfield + aurora on a planar mesh with World Position Offset displacement and panned noise.
- [Tyler Smith — project files (exp-points.com)](https://www.exp-points.com/norhtern-sky-aurora-vfx-ue4-tutorial-tyler-smith) — companion files for the UE4 aurora above.
- [Tyler Smith — ArtStation](https://www.artstation.com/artwork/GadPzW) — showcase for the UE4 aurora above.
- [UE5 Aurora / Northern Lights series — Part 3 (Niagara System)](https://www.youtube.com/watch?v=PnLc1t8hyfs) — **B**, building the Niagara system.
- [UE5 Aurora / Northern Lights series — Part 5 (Aurora & Clouds render order)](https://www.youtube.com/watch?v=LNR43rfZFvw) — **B**, tackles the transparency/volumetric-cloud sort-order problem specific to skies.
- [Making a volumetric ray marching shader from scratch (UE5.3) — Part 1](https://www.youtube.com/watch?v=eDYyBc3cRmw) — **found**, density-field raymarch material people repurpose for aurora.
- [Volumetric ray marching from scratch — Part 2](https://www.youtube.com/watch?v=SIlKTPnV4R8) — **found**.
- [Volumetric ray marching from scratch — Part 3](https://www.youtube.com/watch?v=bYwz-A4J2TY) — **found**.
- [Volumetric Raymarching + Niagara Dynamic Shadow Maps](https://www.youtube.com/watch?v=NO1ZGbdE9ao) — **found**, volumetric raymarch material with Niagara.

### Blender (Eevee/Cycles volumes, Geometry Nodes, planes)

- [How To Make Epic Auroras in Blender Eevee](https://www.youtube.com/watch?v=uvsSuZ7I0BY) — **A**, Noise/Wave textures → ColorRamp height bands → Emission in a Principled Volume → sharp-bottom / long-tail opacity.
- [Create Northern Lights in Blender (free project file)](https://www.youtube.com/watch?v=iwYfrEP4JvE) — **A**, volume-cube approach with project file.
- [Northern Lights / Aurora Blender Tutorial (from real reference)](https://www.youtube.com/watch?v=h8sATuqChsU) — **A**, reference-driven volume aurora.
- [Aurora Generator using Geometry Nodes](https://www.youtube.com/watch?v=VWytQJwBSkM) — **B**, procedurally builds/animates curtain geometry with noise, then emission.
- [How I create the Aurora Borealis in Blender | Polar Light Tutorial](https://www.youtube.com/watch?v=l_lEsw4kqn8) — **B**, Geometry-Nodes curtain approach.
- [Animate Aurora borealis in Blender](https://www.youtube.com/watch?v=jIhp8ShRYVM) — **B**, plane + animated shader.
- [Create the Aurora Borealis over Mountains](https://www.youtube.com/watch?v=1kKkRtVlwrM) — **B**, plane with animated Blend/Wave/Noise into Emission (BlenderNation writeup under §4).

### Houdini (art-directable curves vs volume, Karma Pyro)

- [Art-directable Aurora Borealis (Northern Light) effect in Houdini](https://www.youtube.com/watch?v=93W-GxZ_1Os) — **B**, curves → sweep/extrude → noise displacement → volumetric emission, packaged as a reusable HDA.
- [Houdini Quick Setup To Create Aurora Northern Light](https://www.youtube.com/watch?v=TlqGZdtDngU) — **B**, quick curve/volume setup.
- [Aurora Borealis Asset in Houdini — Walkthrough](https://www.youtube.com/watch?v=y4U-LJ6MeZw) — **B**, asset walkthrough.
- [Houdini | Aurora (free HDA)](https://www.youtube.com/watch?v=55OqPfeFuVA) — **B**, free HDA.

### Physically-based, running in a browser

- [AuroraRendererWebGL (Lawlor, 2019)](http://lawlor.cs.uaf.edu/~olawlor/2019/AuroraRendererWebGL/) — **PBS**, the 2011 paper's flux-map × deposition-function model running live in WebGL (source repo under §2).

## 6. Papers & academic references

- [Lawlor & Genetti — Interactive Volume Rendering of the Aurora on the GPU (2010 PDF)](https://www.cs.uaf.edu/~olawlor/papers/2010/aurora/lawlor_aurora_2010.pdf) — **PBS**, the physically-based academic reference: real electron deposition, real emission colors (spectral → CIE XYZ → linear sRGB), distance-field acceleration.
- [Lawlor & Genetti — WSCG 2011 PDF (mirror)](https://www.cs.uaf.edu/~olawlor/2011/aurora_WSCG_2011.pdf) — **PBS**, the WSCG 2011 version of the same paper (dipole electron sheets, MSIS deposition texture, Jump-Flooding distance field, 20–80 fps).
- [Lawlor & Genetti — slides summary (slidetodoc)](https://slidetodoc.com/interactive-volume-rendering-aurora-on-the-gpu-orion/) — **PBS**, slide walkthrough of the method.
- [Lawlor — earlier CPU fluid-dynamics aurora (2005)](https://www.cs.uaf.edu/~olawlor/projects/2005/aurora/) — **PBS**, the pre-GPU CPU version the 2011 renderer descends from.
- [Rosofsky & Huerta 2023 — Magnetohydrodynamics with physics-informed neural operators](https://iopscience.iop.org/article/10.1088/2632-2153/ace30a) — **phys**, the PINO-for-MHD paper the NVIDIA PhysicsNeMo-MHD Space reproduces (2D incompressible MHD surrogate, ~246× faster than the solver).
- [Cinematic Visualization of Real-Time Aurora Forecasts Using Houdini (ResearchGate)](https://www.researchgate.net/publication/395102174_Cinematic_Visualization_of_Real-Time_Aurora_Forecasts_Using_Houdini) — **phys**, pulls NOAA OVATION, rasterizes density + color into volumetric fields, renders with Karma Pyro.
- [Simulation of charged particles in Earth's magnetosphere / Van Allen belts (arXiv 2403.00778)](https://arxiv.org/abs/2403.00778) — **phys**, Lorentz-force integration `dv/dt = q(v×B)` for trapped particles — the physics an aurora particle sim would use, but stops at trajectories.
- [ALICE magnetic-field GPU propagation / visualization (arXiv 2212.03627)](https://arxiv.org/abs/2212.03627) — **phys**, GPU field propagation/visualization, adjacent particle-in-field work.
- Baranoski, Rokne, Shirley, Trondsen & Bastos — "Simulating the Aurora", *J. Vis. Comput. Animat.* 14(1):43–59 (2003) — **PBS**, the original physically-based aurora simulation: CPU Monte-Carlo electron-beam deposition with spectral emission; the academic root Lawlor descends from. Closed-source, offline; no stable open link.
- [Sekiguchi, Fujisawa & Mikawa — Artist Control for Simulation of Aurora (VC Workshop 2017, PDF)](https://pbcglab.jp/files/pdf/vcws2017_sekiguchi.pdf) — **phys**/**PBS**, CUDA: ~100k Lorentz-force charged particles with stochastic collision emission by atmospheric species (Yoneyama & Kondo 2005 emission model); seconds per frame, no code released — the closest conceptual match to the open niche.

## 7. Physics, space-weather models, codes, datasets & missions

- [SWMF / BATS-R-US via CCMC (NASA GSFC)](https://ccmc.gsfc.nasa.gov) — **phys**, the Space Weather Modeling Framework linking solar corona to upper atmosphere; the coupled global MHD model of the physics chain.
- [GLOW — NCAR/GLOW (Stan Solomon)](https://github.com/NCAR/GLOW) — **phys**, turns a precipitating-electron spectrum into altitude-resolved 557.7 / 630 nm volume emission rates — the 1D "altitude → emission/color" LUT of the Lawlor factorization.
- [AURORA.jl (egavazzi)](https://github.com/egavazzi/AURORA.jl) — **phys**, open-source Julia time-dependent electron-transport model of auroral precipitation; CPU, unrendered — an alternative generator for the deposition LUT alongside GLOW.
- [OVATION Prime — NOAA SWPC 30-minute aurora forecast](https://www.swpc.noaa.gov/products/aurora-30-minute-forecast) — **phys**, operational empirical auroral-precipitation nowcast; yields the 2D electron-flux footprint directly (a forecast product, not a renderer).
- [NVIDIA PhysicsNeMo-MHD (Hugging Face Space)](https://huggingface.co/spaces/nvidia/PhysicsNeMo-MHD) — **phys**, teaching demo of a Tensor-Factorized FNO surrogate for 2D incompressible MHD (not aurora — at most an upstream driver-field layer).
- [Dedalus — spectral PDE solver](https://dedalus-project.org) — **phys**, the spectral solver that generated PhysicsNeMo-MHD's ground-truth MHD data.
- [MMS — Magnetospheric Multiscale (NASA)](https://mms.gsfc.nasa.gov) — **phys**, mission resolving reconnection micro-physics.
- [THEMIS (UC Berkeley SSL)](https://themis.ssl.berkeley.edu) — **phys**, mission built specifically to time substorm onset (the driver of bright discrete aurora).
- [Swarm — ESA constellation](https://earth.esa.int/eogateway/missions/swarm) — **phys**, three-satellite geomagnetic-field constellation.

## 8. Talks, shipped games & production sky tech

- [Guerrilla Games — publications ("read")](https://www.guerrilla-games.com/read/) — Decima engine talks (Advances in Lighting and AA; Nubis volumetric clouds). Horizon Zero Dawn: The Frozen Wilds ships aurora via Decima's "Ambience Manager" — part of the sky/lighting system, never documented as a standalone technique.
- [Guerrilla Nubis / Real-Time Volumetric Superstorms of Horizon Forbidden West (GDC Vault)](https://gdcvault.com/play/1027688/) — **found**, Andrew Schneider's raymarched participating-media sky pipeline (froxels, temporal upscaling, sub-2ms volumetric skyboxes) an in-engine aurora would slot into. Not aurora, but the reference.
- [Andrew Schneider — schneidervfx.com](https://www.schneidervfx.com/) — **found**, Schneider's Nubis volumetric-cloud work and talks.

## 9. Marketplace & asset packs

- [Superhive / Blender Market — "Aurora: A Northern Light Generator" (docs)](https://superhivemarket.com/products/aurora/docs) — **A**, procedural volumetric shader; recommends a ~5 km × 5 km × 2 km cube, volume dicing 0.1–0.2.
- [Orbolt — "aurora_borealis" by CGriese (Houdini asset)](https://www.orbolt.com/asset/CGriese::aurora_borealis::4.0) — **B**, deliberately volume-based (not extruded-curve) so auroras spread over large areas and split into parallel bands.
- Unreal Engine Marketplace — "Aurora Borealis" spline pack — **B**, spline-following twistable curtain lines with per-instance color/opacity Blueprints; what most shipped indie/mid auroras actually use. (No stable URL given in the sources; search the Fab/Unreal Marketplace by name.)

Also named in the sources without a linkable URL: Grimmotron's "Aurora Borealis Volume" on BlenderKit (**A**, Blender volume shader); ShaderVine (WebGPU shader editor with built-in "magnetic field visualization" and "particle swarms with trails" compute sims, **found**); and the Frostbite (Bart Wronski, SIGGRAPH 2014) and Epic UE4 (GDC 2018) "Volumetric Fog" talks (**found**, the froxel-injection foundation an in-engine aurora rides on).

---

## Related docs

- [README — the index](README.md) — start here; ties all docs together.
- [01 — Rendering techniques](01-rendering-techniques.md) — the technique families these links implement.
- [02 — nimitz deep dive](02-nimitz-deep-dive.md) — the §1 Shadertoy / §3 Godot lineage A shaders, dissected.
- [03 — Physically-based rendering](03-physically-based-rendering.md) — the Lawlor–Genetti (PBS) papers and ports in §2, §5, §6.
- [04 — Aurora physics](04-aurora-physics.md) — the emission bands, substorm chain, and §7 space-weather models.
- [05 — Simulation & ML](05-simulation-and-ml.md) — the MHD / PINN / PhysicsNeMo material in §6–§7.
- [06 — Tools & engines](06-tools-and-engines.md) — the Unity / Unreal / Blender / Houdini videos and assets in §5, §9.
