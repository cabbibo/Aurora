# Source — YouTube tutorials & DCC tools (Blender/Houdini/Unity/Unreal) (raw research report)

> Primary-source research report from the YouTube / DCC-tools research agent.
> Preserved verbatim as a citeable source for the synthesis docs.

---

The field splits cleanly into two lineages, and almost every tutorial is a variation on one of them:

- **A. Raymarched volumetric emission** — the "physically-honest" lineage. March a ray through a sky volume, sample a noise-driven density/flux field, accumulate emissive color that changes with altitude. Canonical reference: nimitz's Shadertoy and the Lawlor–Genetti paper.
- **B. Flat/curtain mesh + panning-noise shader** — the "VFX-artist" lineage. A plane or ribbon whose vertices are displaced and whose material scrolls layered noise, colored by a vertical gradient and made to glow with emissive + bloom. This is what almost all Unity/Unreal/Blender game tutorials actually teach.

## 1. The core technique anatomy (what nearly every tutorial reuses)

**1. Noise as the base pattern.** Aurora "streaks" come from layered 2D noise. Two dominant recipes:
- **FBM (fractal Brownian motion)** — sum octaves of Perlin/Simplex/value noise at increasing frequency, decreasing amplitude. This is the raymarched-lineage default (nimitz, IQ, SimonDev). Best foundational explainers: SimonDev and Inigo Quilez (see §2).
- **"Difference of two Perlin layers"** — sample the same noise twice at different scales scrolling in *opposite* directions, then `abs(a − b)`. This produces the thin veiny "marble" filaments that read as aurora curtains cheaply. This is the trick Roy Theunissen's Unity breakdown centers on ([blog.roytheunissen.com](https://blog.roytheunissen.com/2022/09/17/aurora-borealis-a-breakdown/)).

**2. Domain warping / curl.** To get the wavy, folding "curtain drapery," the noise UVs are themselves offset by another noise sample (domain warping, IQ's signature technique) or particles are advected by **curl noise** (Unreal Niagara lineage). Both are how the stiff noise becomes a flowing fabric.

**3. Volumetric extrusion (lineage A).** The 2D flux pattern is "extruded" vertically. Two forms:
- Naive: build an axis-aligned box in world space, raymarch front→back, at each step sample the noise by world **XZ**, creating vertical "pipes/curtains." (Roy Theunissen, Godot volumetric shaders.)
- Physically-based: separate the model into a **2D electron-flux map × a height-dependent energy-deposition function** — the aurora is emissive-only, so you skip absorption/scattering and just *add* emission along the ray. This factorization is the key insight of Lawlor–Genetti (§5).

**4. Height/altitude color ramp.** Color is driven by the sample's **Y/altitude**, mapped through a **gradient ramp** (green low → red/magenta high, plus blue/violet fringes). In shader-graph tools this is a `Sample Gradient`/`ColorRamp` keyed on world height or on march depth. Physically this mirrors real emission bands (§5).

**5. Opacity falloff.** A vertical gradient with a **sharp bottom edge and a long fading tail** upward is the near-universal opacity curve (Theunissen states it explicitly; every Blender volume tutorial reproduces it with a ColorRamp on a gradient texture).

**6. Additive / emissive blending + bloom.** The aurora is light, so it's rendered **unlit + additive (or emissive)** and never receives shadow. A **post-process bloom** pass is what sells the glow. Every VFX tutorial ends here.

## 2. Shader / GLSL / Shadertoy lineage (raymarching, FBM, domain warping)

**nimitz — "Auroras"** — the single most influential real-time aurora. [shadertoy.com/view/XtGGRt](https://www.shadertoy.com/view/XtGGRt). Technique: raymarch a sky dome; density from a **triangular-noise FBM** (`tri`/`triNoise2d` — a cheap non-sinusoidal noise that avoids Perlin's cost); accumulate emission with a color ramp along the ray so the curtain shifts green→magenta with height; praised as the first real-time aurora that didn't need to be sped up. Widely mirrored as GitHub gists and ported to Godot/Unity/Three.js. (Martijn Steinrucken / BigWings commented on it — but note he has **no dedicated aurora tutorial**; his value here is the raymarching foundation below.)
- Follow-on: **"Aurora Sky"** [shadertoy.com/view/wfKyzt](https://www.shadertoy.com/view/wfKyzt), explicitly "inspired by nimitz's atmospherics and IQ's noise layering."

**The Art of Code (Martijn Steinrucken / "BigWings")** — [youtube.com/@TheArtofCodeIsCool](https://www.youtube.com/@TheArtofCodeIsCool/videos). No aurora-titled video, but the two building blocks every aurora shader needs:
- "An introduction to Shader Art Coding" — [youtu.be/f4s1h2YETNY](https://www.youtube.com/watch?v=f4s1h2YETNY)
- "Shader Coding: Ray Marching Tips & Tricks" — [youtu.be/Vmb7VGBVZJA](https://www.youtube.com/watch?v=Vmb7VGBVZJA)

**Inigo Quilez** — [iquilezles.org](https://iquilezles.org/), YouTube [@InigoQuilez](https://www.youtube.com/channel/UCdmAhiG8HQDlz8uyekw4ENw). The source-of-truth for **FBM, value/gradient noise, and domain warping** (his "warp/fbm" articles are what "Aurora Sky" and countless others cite for the folding curtains).

**SimonDev** — YouTube @SimonDev. His shader course/videos are the clearest modern explanation of the aurora's noise stack: **value → gradient → Perlin → Simplex noise, then FBM as "layering noise at increasing frequency, decreasing amplitude," then domain warping.** Course notes: [blog.coolhead.in/notes-on-simon-devs-shader-course](https://blog.coolhead.in/notes-on-simon-devs-shader-course/).

**Freya Holmér** — "Shaders for Game Devs" (noise, SDFs, blending) — foundational, not aurora-specific. Vimeo talk "Developing Shader Expertise" [vimeo.com/482361448](https://vimeo.com/482361448); community workbook [github.com/nucleartide/Shaders-for-Game-Devs-Workbook](https://github.com/nucleartide/Shaders-for-Game-Devs-Workbook).

**VanTa — "GLSL 102 Raymarching: Beyond Copy and Paste Shadertoy"** — [youtu.be/h-xIuHyhQGE](https://www.youtube.com/watch?v=h-xIuHyhQGE). Teaches reading/adapting Shadertoy raymarchers (directly applicable to porting nimitz).

**Xor / GM Shaders — "Volumetric Raymarching"** — [mini.gmshaders.com/p/volumetric](https://mini.gmshaders.com/p/volumetric). The density-field (vs SDF) accumulation pattern the volumetric aurora needs.

**Maxime Heckel** — "Real-time dreamy Cloudscapes with Volumetric Raymarching" and "Painting with Math: A Gentle Study of Raymarching" — [blog.maximeheckel.com](https://blog.maximeheckel.com/posts/real-time-cloudscapes-with-volumetric-raymarching/). WebGL/react-three-fiber; same FBM-density raymarch aurora reuses.

**Roy Theunissen — "Aurora Borealis: A Breakdown"** — [blog.roytheunissen.com/2022/09/17/aurora-borealis-a-breakdown/](https://blog.roytheunissen.com/2022/09/17/aurora-borealis-a-breakdown/). The best written end-to-end recipe (Unity, built-in RP; inspired by Miskatonic Studio's Godot version). Packs 4 Perlin layers into one RGBA texture; samples by world XZ with time offset; **`abs(layerA − layerB)`** for filaments; raymarches a world-space box to extrude; gradient texture for height opacity ("sharp start, long tail"); Perlin modulation of streak length/Y. Source on GitHub.
- Godot ports of the same idea: [godotshaders.com/shader/aurora-borealis](https://godotshaders.com/shader/aurora-borealis/) and the optimized ["Volumetric Aurora Borealis with Polar Reflection"](https://godotshaders.com/shader/volumetric-aurora-borealis-with-polar-reflection/) (adds a "polynomial sample-stride" to march deep sky cheaply).

## 3. Unity (Shader Graph / VFX Graph)

Two well-known approaches, both lineage B (curtain mesh + panning noise), plus Theunissen's raymarched one above.

**Gabriel Aguiar Prod. — "Unity VFX - Aurora Borealis Effect" (Shader Graph)** — [youtu.be/SNP5QqAQqn4](https://www.youtube.com/watch?v=SNP5QqAQqn4) (also on [Patreon](https://www.patreon.com/posts/unity-shader-46738487) / [ArtStation](https://www.artstation.com/artwork/ELXx64)). His stated approach: recreated "using **only Shader Graph, no extra textures**." Technique: procedural Gradient Noise scrolled over time (Tiling/Offset driven by Time), **vertex position offset** for the waving curtain, a **vertical color gradient** (Sample Gradient by Y), emissive output, and Bloom post-process.

**Kevin Leroy — "Aurora Borealis in Unity" (via 80.lv guide)** — [80.lv/articles/vfx-guide-aurora-borealis-effect-in-unity](https://80.lv/articles/vfx-guide-aurora-borealis-effect-in-unity). Explicitly structured as: **Texture Packing → Vertex Offset → Texture Panning & Tiling → Post-Process Basics.** Same curtain-mesh pattern but with packed noise textures rather than pure procedural.

**Other Unity Shader Graph aurora videos:**
- "Creating The Northern Lights with Unity's Shader graph" — [youtu.be/iPonFrWziak](https://www.youtube.com/watch?v=iPonFrWziak)
- "Aurora lights in Unity" (short) — [youtu.be/hmoWQBaGOPQ](https://www.youtube.com/watch?v=hmoWQBaGOPQ)

**Physically-based Unity port:** Orion Lawlor's own **AuroraRendererUnity** ([github.com/olawlor/AuroraRendererUnity](https://github.com/olawlor/AuroraRendererUnity), WebGL demo [lawlor.cs.uaf.edu/~olawlor/2019/AuroraRendererWebGL](http://lawlor.cs.uaf.edu/~olawlor/2019/AuroraRendererWebGL/)) — the 2011 paper's flux-map × deposition-function model running in Unity (see §5).

## 4. Unreal Engine (Niagara + materials)

**CGHOW / Ashif Ali — "Northern Lights – Aurora in UE5.1 Niagara"** — [youtu.be/p6wIgzoEKsU](https://www.youtube.com/watch?v=p6wIgzoEKsU) / [cghow.com writeup](https://cghow.com/northern-lights-aurora-in-unreal-engine-5-1-niagara-tutorial/). Technique: **GPU Ribbon** particle system (chosen over meshes for perf); ribbon width/alpha/facing tuned to curtain shape; **curl noise + spring forces** for the waving motion; material blends **multiple noise textures panned in different directions**; **dynamic material parameters** drive tiling/color/hue; emissive. This is the most-referenced current UE aurora.

**Tyler Smith (Experience Points) — "Northern Sky Aurora VFX in UE4"** — [youtu.be/icyVBDnTJzc](https://www.youtube.com/watch?v=icyVBDnTJzc) (files [exp-points.com](https://www.exp-points.com/norhtern-sky-aurora-vfx-ue4-tutorial-tyler-smith), [ArtStation](https://www.artstation.com/artwork/GadPzW)). Two-material system: a twinkling **starry-night** material plus an aurora material on a **planar mesh** driven by **World Position Offset displacement**, **panned layered noise textures**, gradient coloration, emissive. Lineage B, mesh-based.

**Multi-part "UE5 Aurora / Northern Lights" series** — Part 3 (Niagara System) [youtu.be/PnLc1t8hyfs](https://www.youtube.com/watch?v=PnLc1t8hyfs); Part 5 (Aurora & Clouds render order) [youtu.be/LNR43rfZFvw](https://www.youtube.com/watch?v=LNR43rfZFvw) — notable for tackling the **transparency/volumetric-cloud sort-order** problem specific to skies.

**Repurposing UE volumetrics (lineage A in Unreal):** "Making a volumetric ray marching shader from scratch" UE5.3, parts 1–3 — [eDYyBc3cRmw](https://www.youtube.com/watch?v=eDYyBc3cRmw), [SIlKTPnV4R8](https://www.youtube.com/watch?v=SIlKTPnV4R8), [bYwz-A4J2TY](https://www.youtube.com/watch?v=bYwz-A4J2TY). Not aurora-titled, but the density-field raymarch material people repurpose (and "Volumetric Raymarching + Niagara Dynamic Shadow Maps" [NO1ZGbdE9ao](https://www.youtube.com/watch?v=NO1ZGbdE9ao)). Marketplace "Aurora Borealis" pack uses **spline-following aurora lines** you twist/scale.

## 5. Blender (Eevee/Cycles volumes, Geometry Nodes)

Blender tutorials split into **volumetric (big cube + volume shader)** and **plane + emission shader** camps.

**Volume-cube camp** (closest to lineage A):
- "How To Make Epic Auroras in Blender Eevee" — [youtu.be/uvsSuZ7I0BY](https://www.youtube.com/watch?v=uvsSuZ7I0BY). Uses Noise/Wave textures → **ColorRamp** for the height color bands → **Emission in a Volume/Principled Volume** → sharp-bottom long-tail gradient for opacity.
- "Create Northern Lights in Blender [free project file]" — [youtu.be/iwYfrEP4JvE](https://www.youtube.com/watch?v=iwYfrEP4JvE).
- "Northern Lights/Aurora Blender Tutorial (From Real reference)" — [youtu.be/h8sATuqChsU](https://www.youtube.com/watch?v=h8sATuqChsU).
- Superhive/Blender-Market **"Aurora: A Northern Light Generator"** ([docs](https://superhivemarket.com/products/aurora/docs)) — recommends a ~5 km × 5 km × 2 km cube, volume dicing 0.1–0.2; procedural volumetric shader.

**Geometry Nodes camp:**
- "Aurora Generator using Geometry Nodes" — [youtu.be/VWytQJwBSkM](https://www.youtube.com/watch?v=VWytQJwBSkM). Procedurally builds/animated curtain geometry with noise, then emission.
- "How I create the Aurora Borealis in Blender | Polar Light Tutorial" — [youtu.be/l_lEsw4kqn8](https://www.youtube.com/watch?v=l_lEsw4kqn8).

**Plane + shader camp:**
- "Animate Aurora borealis in Blender" — [youtu.be/jIhp8ShRYVM](https://www.youtube.com/watch?v=jIhp8ShRYVM).
- "Create the Aurora Borealis over Mountains" — [youtu.be/1kKkRtVlwrM](https://www.youtube.com/watch?v=1kKkRtVlwrM) ([BlenderNation writeup](https://www.blendernation.com/2016/03/01/create-the-aurora-borealis-over-mountains/)) — a plane with animated **Blend/Wave/Noise textures** into Emission, curtain from vertical gradient masking.

## 6. Houdini (art-directable curves, VDB/volume, Karma Pyro)

Houdini tutorials debate **"extruded curve" vs "volume"** as the base:
- "Art-directable Aurora Borealis (Northern Light) effect in Houdini" — [youtu.be/93W-GxZ_1Os](https://www.youtube.com/watch?v=93W-GxZ_1Os). Curves → sweep/extrude into curtains → noise displacement → volumetric emission; built as a reusable HDA with exposed art-direction controls.
- "Houdini Quick Setup To Create Aurora Northern Light" — [youtu.be/TlqGZdtDngU](https://www.youtube.com/watch?v=TlqGZdtDngU).
- "Aurora Borealis Asset in Houdini – Walkthrough" — [youtu.be/y4U-LJ6MeZw](https://www.youtube.com/watch?v=y4U-LJ6MeZw).
- "Houdini | Aurora (free HDA)" — [youtu.be/55OqPfeFuVA](https://www.youtube.com/watch?v=55OqPfeFuVA).
- Orbolt asset **"aurora_borealis" by CGriese** ([orbolt.com](https://www.orbolt.com/asset/CGriese::aurora_borealis::4.0)) — deliberately **volume-based rather than extruded-curve**, so auroras can spread over large areas and split into parallel bands.

**Data-driven / physically-informed Houdini:** "Cinematic Visualization of Real-Time Aurora Forecasts Using Houdini" ([ResearchGate](https://www.researchgate.net/publication/395102174_Cinematic_Visualization_of_Real-Time_Aurora_Forecasts_Using_Houdini)) — pulls **NOAA's OVATION** aurora model, rasterizes density + color into **volumetric fields**, renders with **Karma Pyro**.

## 7. Physically-informed / atmospheric-accuracy sources

**Lawlor & Genetti — "Interactive Volume Rendering Aurora on the GPU" (2011)** — the foundational physically-based real-time method. PDF: [cs.uaf.edu/~olawlor/papers/2010/aurora/lawlor_aurora_2010.pdf](https://www.cs.uaf.edu/~olawlor/papers/2010/aurora/lawlor_aurora_2010.pdf) (also [WSCG 2011 PDF](https://www.cs.uaf.edu/~olawlor/2011/aurora_WSCG_2011.pdf)). Key ideas everyone downstream reuses:
- Aurora is **purely emissive** → skip the general scattering integral; factor it into a **2D electron-flux map × a height-dependent energy-deposition function**.
- Rays sampled and footprints **stretched vertically by a physically-based electron-deposition function**; aurora spans **~50–500 km** altitude.
- GPU acceleration via **signed-distance-field textures** around the flux footprints; **cubemaps** for footprint + SDF to kill polar artifacts; **20–80 FPS**. Live ports: WebGL and Unity (§3).

**Toni Sagristà / "Langur Monkey" — "Rendering volume aurorae and nebulae" (Gaia Sky)** — [tonisagrista.com/blog/2024/rendering-aurorae-nebulae](https://tonisagrista.com/blog/2024/rendering-aurorae-nebulae/). Implements Lawlor–Genetti in the Gaia Sky (OpenGL/GLSL) astronomy engine. Explicit real-emission model everyone should copy for color:
- **Green oxygen ~100–150 km** (the dominant band), **red oxygen 200+ km** (thin, high), **blue/purple nitrogen** (lower/fringes). Collisions excite molecules; electrons drop energy states → those specific emission lines.
- Practical GPU notes: SDF footprint acceleration, cubemaps to avoid pole seams, plans for low-res off-screen buffer + blur/glow.

**Emission-color/altitude cheat-sheet** (as taught across the physically-informed sources, for a height→color ramp): green (557.7 nm, atomic oxygen, ~100–150 km) → red (630 nm, oxygen, 200–400 km) → blue/violet (nitrogen ions, lower edge and rapid post-sunset). Map altitude to this ramp and you get physically-plausible color without a real simulation.

## Bottom line for a builder

- **Real-time, most convincing, physically grounded:** port **nimitz's "Auroras"** (triangular-noise FBM raymarch) or implement **Lawlor–Genetti** (flux-map × deposition-function) — both are lineage A with altitude-driven emission.
- **Fastest to a good-looking game asset:** lineage B — a displaced plane/ribbon, two counter-scrolling noise layers combined by `abs(a−b)`, a vertical color gradient (green→magenta), emissive + bloom. That's Gabriel Aguiar (Unity), CGHOW (Unreal Niagara ribbons), and the Blender Eevee volume tutorials.
- **Color accuracy is free:** drive the ramp by altitude using green ≤150 km / red 200+ km / blue-violet nitrogen fringes, per the Gaia Sky and Lawlor sources.
- The universal foundations to learn first are **FBM + domain warping (Inigo Quilez, SimonDev)** and **volumetric raymarching / density fields (The Art of Code, Xor/GM Shaders, Maxime Heckel)** — no aurora tutorial makes sense without them.
