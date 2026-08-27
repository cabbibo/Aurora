# 06 — Tools & Engines: a practical per-tool guide

The build-it guide. For each environment a graphics practitioner might pick — GLSL, Unity, Unreal, Blender, Houdini, the web stack — this lists what the community actually does, the best tutorial or repo to start from, and a concrete "what you do / what you get." Back to [the index](README.md).

## How to read this doc

Every approach below is tagged by lineage, using the taxonomy set out in [01-rendering-techniques.md](01-rendering-techniques.md):

- **Lineage A — raymarched volumetric emission.** March a ray through a sky volume, sample a noise-driven density/flux field, accumulate emissive colour that shifts with altitude. The "physically-honest" family. Canonical shader: nimitz (annotated in [02-nimitz-deep-dive.md](02-nimitz-deep-dive.md)).
- **Lineage B — curtain-mesh + panning noise.** A plane or ribbon whose vertices are displaced and whose material scrolls layered noise, coloured by a vertical gradient, glowing via emissive + bloom. The "VFX-artist" family that most game-engine tutorials teach.
- **PBS — physically-based simulation.** The rigorous subspecies of A: factor emission into a 2D electron-flux map × a 1D height-deposition function (Lawlor–Genetti). The physics and its ports get the full treatment in [03-physically-based-rendering.md](03-physically-based-rendering.md).

Rule of thumb from the corpus: **screen-space dome raymarch** for a fixed-viewpoint beauty sky; **world-space box raymarch** when the camera walks under it and terrain must occlude; **ribbon/curtain mesh** when you need cheap, art-directed control and correct depth on weak hardware; **Lawlor factored volume** when physical accuracy matters. The full six-way tradeoff table lives in [01-rendering-techniques.md](01-rendering-techniques.md).

---

## 1. Foundations to learn first (tool-agnostic)

No aurora tutorial makes sense until you own two skill clusters: **FBM + domain warping** (the pattern) and **volumetric raymarching / density fields** (the container). Learn these once and every entry below becomes legible.

### FBM + domain warping — the curtain pattern

- **Inigo Quilez** — [iquilezles.org](https://iquilezles.org/) · YouTube [@InigoQuilez](https://www.youtube.com/channel/UCdmAhiG8HQDlz8uyekw4ENw). The source-of-truth for **FBM, value/gradient noise, and domain warping**. *What you do:* read his "fbm" and "warp" articles. *What you get:* the folding-curtain drapery — offsetting a noise's UVs by another noise sample. "Aurora Sky" and countless derivatives cite these directly.
- **SimonDev** — YouTube [@SimonDev](https://www.youtube.com/@SimonDev) · course notes: [blog.coolhead.in/notes-on-simon-devs-shader-course](https://blog.coolhead.in/notes-on-simon-devs-shader-course/). The clearest modern walk through the aurora's exact noise stack. *What you do:* follow the progression **value → gradient → Perlin → Simplex noise, then FBM ("layering noise at increasing frequency, decreasing amplitude"), then domain warping**. *What you get:* intuition for why the raymarched lineage looks the way it does.

### Volumetric raymarching / density fields — the container

- **The Art of Code (Martijn Steinrucken / "BigWings")** — channel [@TheArtofCodeIsCool](https://www.youtube.com/@TheArtofCodeIsCool/videos). No aurora-titled video (he commented on nimitz's but never made his own), but the two building blocks every aurora shader reuses:
  - "An introduction to Shader Art Coding" — [youtu.be/f4s1h2YETNY](https://www.youtube.com/watch?v=f4s1h2YETNY). *What you get:* the fragment-shader mindset and UV/pixel setup.
  - "Shader Coding: Ray Marching Tips & Tricks" — [youtu.be/Vmb7VGBVZJA](https://www.youtube.com/watch?v=Vmb7VGBVZJA). *What you get:* the ray-setup and march-loop mechanics the volumetric aurora is built on.
- **Xor / GM Shaders — "Volumetric Raymarching"** — [mini.gmshaders.com/p/volumetric](https://mini.gmshaders.com/p/volumetric). *What you get:* the **density-field** accumulation pattern (accumulate emission along the ray) as opposed to the SDF surface-finding pattern — exactly what an aurora needs.
- **Maxime Heckel** — "Real-time dreamy Cloudscapes with Volumetric Raymarching" (and "Painting with Math: A Gentle Study of Raymarching") — [blog.maximeheckel.com](https://blog.maximeheckel.com/posts/real-time-cloudscapes-with-volumetric-raymarching/). WebGL / react-three-fiber. *What you get:* a working FBM-density raymarch in a web context you can retarget to aurora almost line-for-line.
- **VanTa — "GLSL 102 Raymarching: Beyond Copy and Paste Shadertoy"** — [youtu.be/h-xIuHyhQGE](https://www.youtube.com/watch?v=h-xIuHyhQGE). *What you get:* how to *read and adapt* a Shadertoy raymarcher rather than paste it — the skill you need to port nimitz into your own engine.
- **Freya Holmér — "Shaders for Game Devs"** — Vimeo talk "Developing Shader Expertise" [vimeo.com/482361448](https://vimeo.com/482361448) · community workbook [github.com/nucleartide/Shaders-for-Game-Devs-Workbook](https://github.com/nucleartide/Shaders-for-Game-Devs-Workbook). Foundational noise/SDF/blending, not aurora-specific. *What you get:* the vocabulary (noise, SDFs, blend modes) that the engine-specific tutorials assume you already have.

---

## 2. Shadertoy / GLSL

The purest expression of lineage A, and the ancestor of most engine ports. For the line-by-line annotation of the canonical shader, see **[02-nimitz-deep-dive.md](02-nimitz-deep-dive.md)**.

- **nimitz — "Auroras" (Shadertoy `XtGGRt`, 2017)** — [shadertoy.com/view/XtGGRt](https://www.shadertoy.com/view/XtGGRt). **Lineage A archetype**, Shadertoy "shader of the week," the single most-copied piece of aurora code on the internet. *What you do:* map each screen pixel to a ray on a sky dome and run a fixed **~50-step march** with exponential depth falloff (`exp2(-i*0.065 - 2.5)`). *What you get:* a gorgeous volumetric sky whose curtain shape comes from **`triNoise2d`** — an fBm built from **triangle waves** (`tri()`) over ~5 octaves with a rotation matrix between octaves; the triangle waves give sharp folded creases smooth Perlin can't. Colour ramps green→magenta with height. *Gotcha:* it *is* the sky — no parallax with the foreground, no terrain occlusion, breaks if the camera moves through it.
- **"Aurora Sky" (`wfKyzt`)** — [shadertoy.com/view/wfKyzt](https://www.shadertoy.com/view/wfKyzt). Explicitly "inspired by nimitz's atmospherics and IQ's noise layering." *What you get:* a worked example of layering IQ-style domain warping on top of the nimitz march.
- **Other named derivatives** (e.g. "Purple Aurora") — nimitz's shader has spawned a large family of Shadertoy re-colours and re-mixes; treat them as palette/parameter variations on the same `triNoise2d` march rather than new techniques.

### Readable Godot ports (MIT / CC0 — directly usable)

- **"Volumetric Aurora Borealis with Polar Reflection"** — [godotshaders.com/shader/volumetric-aurora-borealis-with-polar-reflection](https://godotshaders.com/shader/volumetric-aurora-borealis-with-polar-reflection/). A near-direct nimitz port. *What you get:* the same `triNoise2d`, a 360° spherical sky projection, the 50-step loop with a **"polynomial sample stride"** (step size grows with distance so trails extend deep into the sky cheaply), plus a **polar water reflection** below the horizon (`rd.y < 0` → mirror the ray, dim to ~60%, re-distort with more `triNoise2d`). MIT.
- **"Aurora Borealis" (Miskatonic Studios)** — [godotshaders.com/shader/aurora-borealis](https://godotshaders.com/shader/aurora-borealis/). The raymarch + `NoiseTexture` version that seeded Roy Theunissen's Unity port below. CC0/MIT.

---

## 3. Unity

Two lineage-B Shader Graph recipes, one lineage-A world-space raymarch, and one PBS port.

### Lineage B — Shader Graph curtain

- **Gabriel Aguiar — "Unity VFX: Aurora Borealis Effect"** — [youtu.be/SNP5QqAQqn4](https://www.youtube.com/watch?v=SNP5QqAQqn4) · [Patreon](https://www.patreon.com/posts/unity-shader-46738487) · [ArtStation](https://www.artstation.com/artwork/ELXx64). Recreated "using **only Shader Graph, no extra textures**." *What you do:* procedural Gradient Noise scrolled over time (Tiling/Offset driven by Time), **vertex-position offset** for the waving curtain, a **vertical colour gradient** (Sample Gradient by Y), emissive output, and a Bloom post-process. *What you get:* the fastest route to a good-looking game-ready curtain with zero texture assets. *Gotcha:* flat sheet, no true internal volume.
- **Kevin Leroy — "Aurora Borealis in Unity" (80.lv guide)** — [80.lv/articles/vfx-guide-aurora-borealis-effect-in-unity](https://80.lv/articles/vfx-guide-aurora-borealis-effect-in-unity). Structured exactly as **Texture Packing → Vertex Offset → Texture Panning & Tiling → Post-Process Basics**. *What you get:* the same curtain-mesh pattern but with packed noise textures rather than pure procedural — cheaper per-pixel, more authored control.
- **Other Shader Graph videos:** "Creating The Northern Lights with Unity's Shader graph" — [youtu.be/iPonFrWziak](https://www.youtube.com/watch?v=iPonFrWziak); "Aurora lights in Unity" (short) — [youtu.be/hmoWQBaGOPQ](https://www.youtube.com/watch?v=hmoWQBaGOPQ).

### Lineage A — world-space box raymarch

- **Roy Theunissen — "Aurora Borealis: A Breakdown"** — blog [blog.roytheunissen.com/2022/09/17/aurora-borealis-a-breakdown](https://blog.roytheunissen.com/2022/09/17/aurora-borealis-a-breakdown/) · code [github.com/RoyTheunissen/Aurora-Borealis-Unity](https://github.com/RoyTheunissen/Aurora-Borealis-Unity). The best-documented end-to-end recipe anywhere (Unity built-in RP, ported from Miskatonic's Godot shader). *What you do:* march a **world-space axis-aligned bounding box** — a C# script feeds matrices so the fragment shader reconstructs world rays and marches front→back; build curtains from the **"difference of two Perlin maps"** (two noises scrolling in opposite directions, `abs(layerA − layerB)` → a bright crease at the zero-crossing = veiny vertical streaks); shape vertically with a gradient-baked-to-texture opacity ("sharp start, long tail") and drive green→red/purple by Y. *What you get:* a real 3D position with **parallax and terrain occlusion** (via the depth buffer) — unlike any skybox shader. *Gotcha:* fill-rate heavy up close; needs the bounding geometry and ray reconstruction.

### PBS — physically-based port

- **olawlor/AuroraRendererUnity** — [github.com/olawlor/AuroraRendererUnity](https://github.com/olawlor/AuroraRendererUnity) · WebGL demo [lawlor.cs.uaf.edu/~olawlor/2019/AuroraRendererWebGL](http://lawlor.cs.uaf.edu/~olawlor/2019/AuroraRendererWebGL/). Orion Lawlor's own 2011-paper model (2D electron-flux map × 1D height-deposition function) running in Unity; desktop, WebGL, and HTC Vive. Public domain (Unlicense). *What you get:* the only genuinely physics-grounded real-time aurora you can clone and run today. *Gotcha:* heavy precompute pipeline. Full physics and the source papers are in **[03-physically-based-rendering.md](03-physically-based-rendering.md)**.

---

## 4. Unreal Engine

Niagara ribbons and WPO meshes dominate (lineage B); the volumetric material path (lineage A) is repurposed from cloud/fog tutorials.

### Lineage B — Niagara GPU ribbon

- **CGHOW / Ashif Ali — "Northern Lights – Aurora in UE5.1 Niagara"** — [youtu.be/p6wIgzoEKsU](https://www.youtube.com/watch?v=p6wIgzoEKsU) · [cghow.com writeup](https://cghow.com/northern-lights-aurora-in-unreal-engine-5-1-niagara-tutorial/). The most-referenced current UE aurora. *What you do:* build a **GPU Ribbon** particle system (chosen over meshes for perf), tune ribbon width/alpha/facing to the curtain shape, drive the waving motion with **curl noise + spring forces**, and blend **multiple noise textures panned in different directions** in the material, with **dynamic material parameters** driving tiling/colour/hue; emissive. *What you get:* an art-directed, animated curtain with per-instance control. *Gotcha:* transparency sort-order against volumetric clouds (see the multi-part series below).

### Lineage B — mesh / World Position Offset

- **Tyler Smith (Experience Points) — "Northern Sky Aurora VFX in UE4"** — [youtu.be/icyVBDnTJzc](https://www.youtube.com/watch?v=icyVBDnTJzc) · files [exp-points.com](https://www.exp-points.com/norhtern-sky-aurora-vfx-ue4-tutorial-tyler-smith) · [ArtStation](https://www.artstation.com/artwork/GadPzW). *What you do:* a two-material system — a twinkling **starry-night** material plus an aurora material on a **planar mesh** driven by **World Position Offset displacement**, panned layered noise textures, gradient coloration, emissive. *What you get:* a cheap, complete night-sky-plus-aurora setup. *Gotcha:* flat/sheet-like, no internal volume.

### Multi-part UE5 series (and the sort-order problem)

- **"UE5 Aurora / Northern Lights" series** — Part 3 (Niagara System) [youtu.be/PnLc1t8hyfs](https://www.youtube.com/watch?v=PnLc1t8hyfs); Part 5 (Aurora & Clouds render order) [youtu.be/LNR43rfZFvw](https://www.youtube.com/watch?v=LNR43rfZFvw). *What you get:* Part 5 is notable for tackling the **transparency / volumetric-cloud sort-order** problem specific to skies — the pain point the ribbon approach otherwise hides.

### Lineage A — repurpose UE volumetric raymarch materials

- **"Making a volumetric ray marching shader from scratch" (UE5.3, parts 1–3)** — [eDYyBc3cRmw](https://www.youtube.com/watch?v=eDYyBc3cRmw) · [SIlKTPnV4R8](https://www.youtube.com/watch?v=SIlKTPnV4R8) · [bYwz-A4J2TY](https://www.youtube.com/watch?v=bYwz-A4J2TY); plus "Volumetric Raymarching + Niagara Dynamic Shadow Maps" — [NO1ZGbdE9ao](https://www.youtube.com/watch?v=NO1ZGbdE9ao). Not aurora-titled, but the density-field raymarch material people repurpose. *What you do:* swap the cloud density function for a `triNoise2d`-style aurora flux field. *What you get:* real in-engine volume; *gotcha:* expensive and DIY.
- **markjarzynski/ue4-aurora** — [github.com/markjarzynski/ue4-aurora](https://github.com/markjarzynski/ue4-aurora). A material-based noise aurora (~2 stars, MIT) — a minimal reference implementation.
- **Marketplace "Aurora Borealis" pack** — a **spline-following** aurora (twistable/scalable lines, per-instance colour/opacity Blueprints). Lineage B ribbon-mesh; the reality behind most shipped indie auroras. Cheap, correct depth for free, but flat.

---

## 5. Blender

Three distinct camps. Pick by whether you want physical volume, procedural geometry, or the cheapest possible flat glow.

### Volume-cube (closest to lineage A)

Drive a big cube's **Principled Volume** with layered Noise/Wave textures, a **ColorRamp** for height colour bands, and a sharp-bottom/long-tail gradient for opacity.

- **"How To Make Epic Auroras in Blender Eevee"** — [youtu.be/uvsSuZ7I0BY](https://www.youtube.com/watch?v=uvsSuZ7I0BY). *What you do:* Noise/Wave textures → **ColorRamp** height bands → **Emission in a Volume/Principled Volume** → sharp-bottom long-tail opacity gradient. *What you get:* true internal volume and physically-plausible colour banding.
- **"Create Northern Lights in Blender [free project file]"** — [youtu.be/iwYfrEP4JvE](https://www.youtube.com/watch?v=iwYfrEP4JvE).
- **"Northern Lights/Aurora Blender Tutorial (From Real reference)"** — [youtu.be/h8sATuqChsU](https://www.youtube.com/watch?v=h8sATuqChsU).
- **Grimmotron "Aurora Borealis Volume"** (BlenderKit) and the **wintermutedigital aurora shader** — [wintermutedigital.com/post/aurora-shader](https://wintermutedigital.com/post/aurora-shader). Cycles/EEVEE volumetric emission from layered noise, no geometry.
- **Superhive / Blender-Market "Aurora: A Northern Light Generator"** — [superhivemarket.com/products/aurora/docs](https://superhivemarket.com/products/aurora/docs). *What you get:* a turnkey generator; docs recommend a **~5 km × 5 km × 2 km cube**, volume dicing **0.1–0.2**, procedural volumetric shader. *Gotcha:* volume render cost scales with dicing rate.

### Geometry Nodes curtain generators (lineage B)

- **"Aurora Generator using Geometry Nodes"** — [youtu.be/VWytQJwBSkM](https://www.youtube.com/watch?v=VWytQJwBSkM). *What you do:* procedurally build and animate curtain geometry with noise, then emission. *What you get:* art-directable curtain geo you can reshape per-instance.
- **"How I create the Aurora Borealis in Blender | Polar Light Tutorial"** — [youtu.be/l_lEsw4kqn8](https://www.youtube.com/watch?v=l_lEsw4kqn8).

### Plane + emission (cheapest, lineage B)

- **"Animate Aurora borealis in Blender"** — [youtu.be/jIhp8ShRYVM](https://www.youtube.com/watch?v=jIhp8ShRYVM).
- **"Create the Aurora Borealis over Mountains"** — [youtu.be/1kKkRtVlwrM](https://www.youtube.com/watch?v=1kKkRtVlwrM) · [BlenderNation writeup](https://www.blendernation.com/2016/03/01/create-the-aurora-borealis-over-mountains/). *What you do:* a plane with animated Blend/Wave/Noise textures into Emission, curtain shaped by a vertical gradient mask. *What you get:* a fast beauty shot; *gotcha:* no volume, falls apart at oblique angles.

---

## 6. Houdini

The Houdini community debates **"extruded curve" vs "volume"** as the base primitive, then wraps the result in an art-directable HDA. A separate, data-driven track pulls real forecasts.

### Art-directable HDAs (curve vs volume)

- **"Art-directable Aurora Borealis (Northern Light) effect in Houdini"** — [youtu.be/93W-GxZ_1Os](https://www.youtube.com/watch?v=93W-GxZ_1Os). *What you do:* curves → sweep/extrude into curtains → noise displacement → volumetric emission, packaged as a reusable **HDA with exposed art-direction controls**. *What you get:* the extruded-curve camp — maximal shape control.
- **"Houdini Quick Setup To Create Aurora Northern Light"** — [youtu.be/TlqGZdtDngU](https://www.youtube.com/watch?v=TlqGZdtDngU).
- **"Aurora Borealis Asset in Houdini – Walkthrough"** — [youtu.be/y4U-LJ6MeZw](https://www.youtube.com/watch?v=y4U-LJ6MeZw).
- **"Houdini | Aurora (free HDA)"** — [youtu.be/55OqPfeFuVA](https://www.youtube.com/watch?v=55OqPfeFuVA).
- **Orbolt "aurora_borealis" by CGriese** — [orbolt.com/asset/CGriese::aurora_borealis::4.0](https://www.orbolt.com/asset/CGriese::aurora_borealis::4.0). Deliberately **volume-based rather than extruded-curve**, so auroras can spread over large areas and split into parallel bands. *What you get:* the volume camp — physical spread over authored control.

### Data-driven / physically-informed (PBS-adjacent)

- **"Cinematic Visualization of Real-Time Aurora Forecasts Using Houdini"** — [ResearchGate](https://www.researchgate.net/publication/395102174_Cinematic_Visualization_of_Real-Time_Aurora_Forecasts_Using_Houdini). *What you do:* pull **NOAA's OVATION** aurora model, rasterize density + colour into **volumetric fields**, render with **Karma Pyro**. *What you get:* a forecast-accurate aurora driven by live space-weather data — the bridge from renderer to simulation. See **[05-simulation-and-ml.md](05-simulation-and-ml.md)** for the OVATION/forecast data path.

---

## 7. Web (three.js / WebGL / WebGPU)

The web has one standout sophisticated aurora, a stock of generic raymarch scaffolds to drop a `triNoise2d` into, and the compute-shader infrastructure for the one approach nobody has shipped.

- **NeverSeenTheSky — Steven Wittens (acko.net)** — [github.com/unconed/NeverSeenTheSky](https://github.com/unconed/NeverSeenTheSky) (~53 stars, MIT). **The most sophisticated web aurora**, a two-stage **fluid + volume** approach (lineage A with a real solver). *What you do:* (1) run a **2D MacCormack-advection fluid solver on a 256² grid** (GPU Gems method) evolving velocity, aurora density, and a "charm" scalar, warm-started each frame; (2) upscale to 512², add shimmer noise, then **radially blur the field relative to the camera first** so only **6 raymarch steps** are needed instead of ~32, and raytrace through a box volume. *What you get:* the highest-fidelity browser aurora in the corpus, with the single best perf trick (radial pre-smear along the perspective-stretch direction). *Gotcha:* research-grade code, not a drop-in component.
- **Generic three.js raymarch scaffolds** — [nicoptere/raymarching-for-THREE](https://github.com/nicoptere/raymarching-for-THREE), [danielesteban/three-raymarcher](https://github.com/danielesteban/three-raymarcher), [erichlof/THREE.js-RayMarching-Renderer](https://github.com/erichlof/THREE.js-RayMarching-Renderer). Not aurora-specific. *What you do:* drop a `triNoise2d`-style density/SDF volume into an existing march loop. *What you get:* the fastest path to a nimitz-style aurora inside a three.js scene. (Maxime Heckel's react-three-fiber cloudscape in §1 is the most directly retargetable.)
- **WebGPU particle-compute infrastructure** — [piellardj/particles-webgpu](https://github.com/piellardj/particles-webgpu) and [psincf/WebGPU-particles](https://github.com/psincf/WebGPU-particles) (storage-buffer particle compute with ping-pong buffers), [Marcel-G/webgl-particle-simulation](https://github.com/Marcel-G/webgl-particle-simulation) (Biot–Savart magnetic force per particle, all on GPU), [MauriceGit/Partikel_accelleration_on_GPU](https://github.com/MauriceGit/Partikel_accelleration_on_GPU) (OpenGL 4.3 compute), [mavity/mavity](https://github.com/mavity/mavity) (browser astrophysical particle GPU), and **ShaderVine** (WebGPU shader editor with built-in "magnetic field visualization" and "particle swarms with trails"). *What you get:* the scaffolding for the **open niche** — a compute-shader aurora that integrates electrons down a dipole field and deposits altitude-banded emission. The physics pieces (Lorentz integration; the trajectory sims [arXiv 2403.00778](https://arxiv.org/abs/2403.00778) and [arXiv 2212.03627](https://arxiv.org/abs/2212.03627); the MSIS deposition LUT; 557.7/630 nm banding) exist separately; nobody has assembled them. See **[05-simulation-and-ml.md](05-simulation-and-ml.md)** for that gap.

---

## 8. Summary table

| Tool / context | Recommended approach | Lineage | Key starting link | What you get / gotcha |
|---|---|---|---|---|
| **Shadertoy / GLSL** | nimitz screen-space dome march | A | [Auroras `XtGGRt`](https://www.shadertoy.com/view/XtGGRt) | Gorgeous volumetric sky, cheapest fidelity / it *is* the sky — no parallax or occlusion |
| **Godot** | nimitz port + polar reflection | A | [Volumetric Aurora + Polar Reflection](https://godotshaders.com/shader/volumetric-aurora-borealis-with-polar-reflection/) | Readable MIT port with water reflection / screen-space only |
| **Unity (fast asset)** | Shader Graph curtain, no textures | B | [Gabriel Aguiar](https://www.youtube.com/watch?v=SNP5QqAQqn4) | Good game asset fast, zero textures / flat sheet, no volume |
| **Unity (placed in world)** | World-space box raymarch | A | [Roy Theunissen breakdown](https://blog.roytheunissen.com/2022/09/17/aurora-borealis-a-breakdown/) | Real 3D position, parallax, terrain occlusion / fill-rate heavy up close |
| **Unity (physical)** | Lawlor flux × deposition port | PBS | [olawlor/AuroraRendererUnity](https://github.com/olawlor/AuroraRendererUnity) | Real deposition physics, runnable today / heavy precompute (see [03](03-physically-based-rendering.md)) |
| **Unreal (VFX)** | Niagara GPU ribbon + panned noise | B | [CGHOW UE5.1](https://www.youtube.com/watch?v=p6wIgzoEKsU) | Most-referenced UE aurora, art-directed / transparency sort-order vs clouds |
| **Unreal (mesh)** | Plane + WPO + starfield | B | [Tyler Smith UE4](https://www.youtube.com/watch?v=icyVBDnTJzc) | Cheap full night-sky setup / flat, no volume |
| **Unreal (volume)** | Repurpose raymarch material | A | [UE5.3 volumetric raymarch pt.1](https://www.youtube.com/watch?v=eDYyBc3cRmw) | Real in-engine volume / expensive, DIY conversion |
| **Blender (volume)** | Principled Volume cube + ColorRamp | A | [Epic Auroras Eevee](https://www.youtube.com/watch?v=uvsSuZ7I0BY) / [Superhive generator](https://superhivemarket.com/products/aurora/docs) | True volume + physical colour bands / dicing/render cost |
| **Blender (geo nodes)** | Geometry Nodes curtain generator | B | [Aurora Generator (GN)](https://www.youtube.com/watch?v=VWytQJwBSkM) | Art-directable curtain geometry / sheet-like |
| **Houdini (art-directed)** | HDA, curve or volume base | A/B | [Art-directable HDA](https://www.youtube.com/watch?v=93W-GxZ_1Os) / [Orbolt asset](https://www.orbolt.com/asset/CGriese::aurora_borealis::4.0) | Full shape control, reusable asset / render cost |
| **Houdini (data-driven)** | OVATION → volumetric fields → Karma Pyro | PBS | [Cinematic Forecasts paper](https://www.researchgate.net/publication/395102174_Cinematic_Visualization_of_Real-Time_Aurora_Forecasts_Using_Houdini) | Forecast-accurate, real space weather / offline (see [05](05-simulation-and-ml.md)) |
| **Web (three.js)** | Fluid + radial-blur box raytrace | A | [unconed/NeverSeenTheSky](https://github.com/unconed/NeverSeenTheSky) | Most sophisticated web aurora / research-grade code, ~53★ |
| **Web (WebGPU compute)** | Field-line particle sim (open niche) | — | [piellardj/particles-webgpu](https://github.com/piellardj/particles-webgpu) | Build the missing physical sim / nothing turnkey exists yet |

**Bottom line for a builder.** For the most convincing, physically-grounded real-time result, port **nimitz's "Auroras"** ([02-nimitz-deep-dive.md](02-nimitz-deep-dive.md)) or implement **Lawlor–Genetti** ([03-physically-based-rendering.md](03-physically-based-rendering.md)) — both lineage A/PBS with altitude-driven emission. For the fastest good-looking game asset, take lineage B: a displaced plane/ribbon, two counter-scrolling noise layers combined by `abs(a−b)`, a green→magenta vertical gradient, emissive + bloom. Colour accuracy is free either way — drive the ramp by altitude (green ≤150 km, red 200 km+, blue-violet nitrogen fringes).

## Related docs

- [README.md](README.md) — the index.
- [01-rendering-techniques.md](01-rendering-techniques.md) — the lineage-A/B taxonomy and the full six-way approach tradeoff table.
- [02-nimitz-deep-dive.md](02-nimitz-deep-dive.md) — the canonical shader (`triNoise2d`, the march loop) annotated line-by-line.
- [03-physically-based-rendering.md](03-physically-based-rendering.md) — the PBS path: Lawlor–Genetti, emission physics, the flux × deposition factorization.
- [05-simulation-and-ml.md](05-simulation-and-ml.md) — OVATION forecasts, the data-driven Houdini pipeline, and the compute-shader field-line-particle gap.
- [07-resources.md](07-resources.md) — the consolidated link index.
