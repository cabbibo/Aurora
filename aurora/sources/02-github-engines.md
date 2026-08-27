# Source — GitHub, game engines & physically-based aurora (raw research report)

> Primary-source research report from the GitHub / game-engine research agent.
> Preserved verbatim as a citeable source for the synthesis docs.

---

The field splits cleanly into two lineages: **noise-extrusion raymarching** (nearly all hobbyist, engine, and demo work — cheap, art-directed, physically fake) and **physically-motivated GPU volume rendering** (essentially one research group — Lawlor & Genetti — plus adjacent space-physics simulation). Almost nobody ships a true charged-particle-along-field-lines GPU sim; the "particle" approaches are mostly aesthetic.

## 1. The dominant technique: 2D noise "extruded" volumetrically by raymarching

This is what >90% of the open-source aurora code does. The mental model everyone repeats: **the aurora is a 2D noise map extruded downward into a volume, sampled by marching a ray**. You place a bounding volume (a box, or a flipped sphere shell around the horizon), march the camera ray through it, and at each step sample a 2D noise field using the horizontal (XZ) coordinates while a vertical falloff/color gradient shapes it along Y. Accumulate emission with front-to-back alpha compositing.

Two design choices distinguish implementations: **how the curtain wispiness is generated** (noise design) and **what the bounding volume is** (skybox-dome vs world-space box).

### nimitz "Auroras" (Shadertoy XtGGRt, 2017) — the archetype
- URL: https://www.shadertoy.com/view/XtGGRt (author nimitz / @stormoid; Shadertoy "shader of the week")
- **Pure screen-space, no scene geometry.** Maps each screen pixel to a ray direction on a sky dome, then runs a fixed **~50-step march** accumulating color, with exponential depth falloff `exp2(-i*0.065 - 2.5)` weighting nearer samples.
- The curtain shape comes from **`triNoise2d`**: an fBm built not from smooth value/Perlin noise but from **triangle-wave functions** (`tri()`), layered over ~5 octaves with a **rotation matrix between octaves** and per-octave scaling (~1.3×) plus time animation. Triangle waves give the sharp, non-smooth "folded curtain" creases that smooth noise can't. This one function is the single most-copied piece of aurora code on the internet.
- This shader is the direct ancestor of most Godot/three.js/engine ports below.

### Godot ports (MIT / CC0, directly usable)
- **"Volumetric Aurora Borealis with Polar Reflection"** — https://godotshaders.com/shader/volumetric-aurora-borealis-with-polar-reflection/ . A near-direct nimitz port: 360° sky projection (spherical mapping of screen coords), the same `triNoise2d`, a **50-step volumetric loop with a "polynomial sample stride"** (variable step size that grows with distance so trails extend deep into the sky cheaply), plus a **polar/water reflection** below the horizon (`rd.y < 0` → mirror the direction, dim to ~60%, distort with more `triNoise2d`). MIT.
- **"Aurora Borealis"** — https://godotshaders.com/shader/aurora-borealis/ — the Miskatonic Studios raymarch+NoiseTexture version that seeded the Unity port below.

### Roy Theunissen (Unity, world-space box) — the best-documented breakdown
- Blog: https://blog.roytheunissen.com/2022/09/17/aurora-borealis-a-breakdown/ · Code: https://github.com/RoyTheunissen/Aurora-Borealis-Unity
- Ported from Miskatonic Studios' Godot shader into Unity's Built-in RP. Key differences from nimitz:
  - **World-space axis-aligned bounding box**, not a skybox dome. A C# script feeds matrices so the fragment shader can reconstruct world-space rays; it marches from the box's front face to its back. This means the aurora has **real 3D position and parallax** and can be occluded by terrain — unlike a pure skybox shader.
  - **Curtain shape via "difference of two Perlin maps"** (the Photoshop "Difference Clouds" trick): two animated Perlin noises scrolling in opposite directions at different UV scales/speeds; **subtract them and take `abs()`**. The absolute value creates a bright crease at the zero-crossing — the veiny vertical streaks. Simpler than triangle-wave fBm, very effective.
  - **Vertical shaping:** a gradient-baked-to-texture opacity falloff ("sharp start, long tail"), Y-position drives the green→red/purple color gradient, and noise modulates streak length and vertical offset.

### three.js / WebGL demos
- **NeverSeenTheSky** — Steven Wittens (acko.net), https://github.com/unconed/NeverSeenTheSky (**~53 stars**). The most sophisticated web aurora. It's a **two-stage fluid + volume** approach:
  1. A **2D MacCormack-advection fluid solver on a 256² grid** (GPU Gems method) evolves velocity, aurora density, and a "charm" scalar; it warm-starts each frame from the previous solution.
  2. The 2D field is upscaled to 512², shimmering noise added, then turned "2.5D" by **raytracing through a box volume**. The key optimization: **radially blur the field relative to the camera first** — this pre-smears layers exactly along the perspective-stretch direction, so only **6 raymarch steps** are needed instead of ~32. Charm value interpolates/extrapolates between two colors; from space the sheet is warped onto a paraboloid shell around the planet.
- Most other three.js "aurora" results are generic raymarcher scaffolds (nicoptere/raymarching-for-THREE, danielesteban/three-raymarcher, erichlof/THREE.js-RayMarching-Renderer) rather than dedicated aurora — you'd drop a `triNoise2d`-style SDF/volume into them.

### Unreal / Blender variants of the same idea
- **markjarzynski/ue4-aurora** — https://github.com/markjarzynski/ue4-aurora (**~2 stars**, MIT) — UE4 material implementation.
- CGHOW/Ashif Ali and Tyler Smith (EXP Points) tutorials build it in **Niagara + panning-noise materials** rather than raymarch.
- **Blender**: procedural **volume shaders inside a cube** (Grimmotron's "Aurora Borealis Volume" on BlenderKit; wintermutedigital.com/post/aurora-shader) — Cycles/EEVEE volumetric emission driven by layered noise textures, no geometry; plus Geometry-Nodes curtain-mesh variants.

## 2. Physically-based / scientific GPU simulation — Lawlor & Genetti

This is the one genuinely physics-grounded real-time GPU aurora, and it's the reference everything "scientific" cites.

- **Orion Sky Lawlor & Jon Genetti, "Interactive Volume Rendering of the Aurora on the GPU"** (WSCG 2011 / 2010). Paper: https://www.cs.uaf.edu/~olawlor/2011/aurora_WSCG_2011.pdf · slides summary: https://slidetodoc.com/interactive-volume-rendering-aurora-on-the-gpu-orion/
- Modern open port: **olawlor/AuroraRendererUnity** — https://github.com/olawlor/AuroraRendererUnity (**~12 stars**, Unlicense/public domain). Datasets + volume renderer by Genetti; 2013 GLSL → 2019 HLSL/Unity port by Lawlor; runs on desktop, WebGL, and HTC Vive VR. Earlier CPU fluid-dynamics version (2005): https://www.cs.uaf.edu/~olawlor/projects/2005/aurora/

**Physical model.** The aurora is treated as **sheets of electrons (1–20 keV, millions of amps) streaming down Earth's inclined magnetic dipole field lines** into the thermosphere. The clever move is **factoring the 3D emission into (2D horizontal flux) × (1D vertical deposition)** rather than storing a full 3D voxel volume — a 2× win plus it makes the data tractable:
- **2D electron-flux "footprint" map** — where and how intensely electrons rain down, stored as a huge **16384² polar-coordinate texture**. Footprints start as **splines**, fed through a **fluid/"stem" simulator** to grow the realistic folded-curtain shapes (phenomenological, with HPC precipitation simulation as the intended upgrade path).
- **Height-dependent electron-deposition function** — a **1024² texture** giving emission vs altitude, **computed from particle-scattering physics against the MSIS upper-atmosphere density model**. This encodes the real physics: **higher-energy electrons penetrate deeper (lower altitude)**. Sampling the footprint and stretching it vertically through this function reproduces the altitude banding.
- **Altitude/emission bands** map to real spectroscopy: atomic-oxygen **green 557.7 nm ~100–150 km** (O(¹S), lifetime ~0.7 s), atomic-oxygen **red 630 nm ~200 km+** (O(¹D), lifetime ~110 s — the long lifetime is why red needs thin high-altitude air to radiate before collisional quenching), **N₂⁺ blue/purple 427.8 nm** low down. (The Wiley/Copernicus/AGU papers below are the emission-physics sources: e.g. Copernicus ANGEO 2023 on 557.7 nm vs 427.8 nm altitude; VER peaks ~668 R green / 2630 R red.)

**GPU rendering.**
- A **GPU-friendly atmosphere model with an analytic, integrable approximation of air density along the ray** — so the atmospheric extinction/scattering integral is closed-form per sample instead of numerically integrated.
- **Empty-space skipping via distance fields**: a distance field to the curtains is built with the **Jump Flooding Algorithm** and marched using the **Proximity Clouds** method, so the ray leaps through empty sky.
- A **non-recursive raytracer** with explicit compositing order.
- **Performance**: compounded speedups (2× factorization, ~100× GPU-vs-CPU, 3× non-recursive, 3.5× distance-field) took it from ~**10 min/frame** to **20–60 fps at 1080p on one GPU**, and 30 fps at 8400×4200 across ten GPUs on a powerwall.

**Adjacent "scientific" open-source:**
- **Toni Sagristà (Gaia Sky), "Rendering volume aurorae and nebulae"** — https://tonisagrista.com/blog/2024/rendering-aurorae-nebulae/ — explicitly re-implements Lawlor in a live astronomy visualizer: **flipped sphere shell** geometry, hand-painted 2D footprint stored as a **cubemap** (avoids polar seams), a **2D SDF from the footprint** for acceleration, ray-sphere entry/exit, a `uv(p)` function projecting 3D march positions to the 2D footprint, and physically-motivated **vertical electron-deposition stretch**. Colors driven from a JSON descriptor; per-altitude oxygen/nitrogen coloring flagged as future work.

## 3. Particle / magnetic-field-line approaches (compute shaders)

**Honest finding: there is essentially no well-known open-source project that simulates auroral electron precipitation as GPU particles traveling down field lines and emitting light.** The visually convincing aurora work all fakes the curtain with noise or precomputed flux textures (Lawlor's is the closest to physical, and even it uses a fluid *hack* for the horizontal footprint and only the *vertical* profile is real physics). Where GPU particles + magnetic fields meet, it's either physics research (not aurora-rendered) or generic particle demos:

- **Charged-particle-in-magnetosphere physics sims** (Lorentz-force integration, not rendered as aurora): "Simulation of charged particles in Earth's magnetosphere / Van Allen belts" (arXiv 2403.00778), and detector-field work like the ALICE magnetic-field GPU propagation/visualization (arXiv 2212.03627). These integrate `dv/dt = q(v×B)` for trapped particles — the physics an aurora particle sim *would* use — but stop at trajectories.
- **GPU particle infrastructure** you'd build on: Marcel-G/webgl-particle-simulation (Biot-Savart magnetic force per particle, all on GPU), MauriceGit/Partikel_accelleration_on_GPU (OpenGL 4.3 compute), piellardj/particles-webgpu and psincf/WebGPU-particles (WebGPU storage-buffer particle compute with ping-pong buffers), mavity/mavity (browser astrophysical particle GPU).
- **ShaderVine** (WebGPU shader editor) ships built-in compute sims including "magnetic field visualization" and "particle swarms with trails" using ping-pong storage-texture architecture — closest to a field-line-particle aesthetic, but not a physical aurora.

So: **a compute-shader aurora that traces electrons down dipole field lines and deposits green/red emission by altitude is an open niche.** The building blocks (GPU Lorentz integration, dipole `B` field, altitude-emission LUT from Lawlor) all exist separately; nobody visible has assembled them into a real-time renderer.

## 4. Emission physics for a PBS model (the numbers you'd hardcode)

If you build a physically-based emissive volume, the altitude→color mapping and the reason for it:
- **557.7 nm green** — O(¹S) atomic oxygen, peak **~100–150 km**, radiative lifetime **~0.7 s**. Brightest, most common.
- **630.0 nm red** — O(¹D) atomic oxygen, **~200 km and above**, lifetime **~110 s**. Only visible high up because at lower altitude collisions quench the metastable state before it radiates (long lifetime → needs thin air). This is why intense aurora is green with red tops.
- **427.8 nm blue / purple** — N₂⁺ (ionized molecular nitrogen), low altitude, prompt emission at the bottom fringe of active curtains.
- Key emission-model literature: AGU/Wiley Liang 2016 (time-dependent 630 nm pulsating-aurora model), Copernicus ANGEO 2023 (altitude of 557.7 vs 427.8 nm), Copernicus ANGEO 2020 (precipitation energies vs aurora type), and volume-emission-rate work (green/red VER peaks ~668 R / ~2630 R). These are the oracles for tuning altitude bands and the energy→penetration-depth relation Lawlor's deposition texture encodes. NOAA's OVATION aurora-forecast model provides the **electron flux input** you'd feed a footprint, but it's a forecast product, not a renderer.

## 5. Mesh / procedural geometry vs screen-space shader — tradeoffs

| Approach | How it works | Pros | Cons |
|---|---|---|---|
| **Screen-space dome raymarch** (nimitz, Godot ports) | Per-pixel ray on a sky sphere, march `triNoise2d` volume | Cheap, gorgeous volumetric depth, easy to drop into any skybox | It *is* the sky — no parallax with foreground, can't be occluded by terrain, no real position; breaks if camera moves through it |
| **World-space volume-box raymarch** (Theunissen, UE material) | March a world-space bounding box, sample noise in XZ, gradient in Y | Real 3D placement + parallax, terrain can occlude via depth buffer, art-placeable | More expensive, needs bounding geometry and ray reconstruction, fill-rate heavy up close |
| **Lawlor factored volume + SDF skip** | Precomputed 2D flux × 1D deposition, distance-field empty-space skipping | Physically grounded, huge resolution, real-time even at powerwall scale | Heavy precompute pipeline (fluid sim + MSIS deposition), complex |
| **Ribbon / spline mesh** (UE Marketplace "Aurora Borealis" pack; Niagara ribbons; vertex-anim) | Extrude a curtain mesh along an art-authored spline; scroll/pan an emissive noise texture along UVs; vertex-animate the wave | Very cheap, fully art-directed, correct depth/occlusion for free, scales to weak hardware, controllable per-instance color/opacity | Looks flat/sheet-like, no true internal volume, banding, falls apart at close range or oblique angles |
| **Froxel / volumetric-fog injection** | Inject aurora as emissive participating media into the engine's 3D volumetric-fog froxel grid (Frostbite/UE4 style) | Integrates with scene lighting/fog/scattering natively, correct occlusion and light interaction | Low froxel resolution → soft/blurry, limited altitude range, needs engine support |

Rule of thumb from the corpus: **screen-space dome** for a fixed-viewpoint beauty sky, **world-space box raymarch** when the player walks under it and terrain must occlude, **ribbon/spline mesh** when you need cheap art-directed control and correct depth on weak hardware, **Lawlor factored volume** when physical accuracy matters.

## 6. Shipped games & talks

**Blunt finding: there is no famous standalone GDC/SIGGRAPH "how we did the aurora" talk.** Aurora is almost always a minor mode of a larger sky/volumetrics system, so it rides along in cloud/fog/atmosphere talks:

- **Horizon Zero Dawn: The Frozen Wilds (Guerrilla, Decima engine).** The expansion's aurora is driven by Decima's **"Ambience Manager,"** which owns sky rendering, atmospherics, fog, and "exotic" effects like aurora — i.e. it's part of the layered sky/lighting system (six blended time-of-day lighting setups, sky-glow passes, and the new 3D volumetric cloud system), not a separately-documented technique. Guerrilla's published talks cover the neighbouring tech, not the aurora specifically: "Decima Engine: Advances in Lighting and AA" and the Nubis volumetric-cloud work (https://www.guerrilla-games.com/read/).
- **Guerrilla Nubis / "Real-Time Volumetric Superstorms of Horizon Forbidden West"** (Andrew Schneider, GDC/SIGGRAPH — https://gdcvault.com/play/1027688/, https://www.schneidervfx.com/). Not aurora, but *the* reference for the raymarched participating-media sky pipeline (froxels, temporal upscaling, sub-2ms volumetric skyboxes on PS4) that an in-engine aurora would slot into.
- **Volumetric fog foundations** an aurora rides on: Bart Wronski's Frostbite "Volumetric Fog: Unified compute-shader-based solution" (SIGGRAPH 2014, the froxel grid) and Epic's "Volumetric Fog and Lighting in UE4" (GDC 2018) — the froxel-injection path in the table above.
- **Marketplace/asset reality**: most shipped indie/mid auroras use the Unreal Marketplace **"Aurora Borealis"** spline pack (spline-following twistable curtain lines, per-instance color/opacity Blueprints) or a panning-noise material — i.e. the ribbon-mesh row, not raymarching.

## Quick repo index (with what could be verified)

| Repo / source | Engine | Technique | Stars | License |
|---|---|---|---|---|
| [nimitz "Auroras" XtGGRt](https://www.shadertoy.com/view/XtGGRt) | GLSL/Shadertoy | Screen-space dome raymarch, `triNoise2d` triangle-wave fBm | — | (Shadertoy) |
| [unconed/NeverSeenTheSky](https://github.com/unconed/NeverSeenTheSky) | WebGL/three-ish | 2D MacCormack fluid → radial-blur → 6-step box raytrace | ~53 | MIT |
| [RoyTheunissen/Aurora-Borealis-Unity](https://github.com/RoyTheunissen/Aurora-Borealis-Unity) | Unity BiRP | World-space box raymarch, difference-of-Perlin `abs` curtains | small | — |
| [olawlor/AuroraRendererUnity](https://github.com/olawlor/AuroraRendererUnity) | Unity | Lawlor factored 2D flux × 1D deposition, SDF skip, VR/WebGL | ~12 | Unlicense |
| [Lawlor & Genetti paper (PDF)](https://www.cs.uaf.edu/~olawlor/2011/aurora_WSCG_2011.pdf) | GPU research | Physical: dipole electron sheets, MSIS deposition, JFA distance field | — | — |
| [markjarzynski/ue4-aurora](https://github.com/markjarzynski/ue4-aurora) | UE4 | Material-based noise aurora | ~2 | MIT |
| [Godot: Volumetric Aurora + Polar Reflection](https://godotshaders.com/shader/volumetric-aurora-borealis-with-polar-reflection/) | Godot | nimitz port, 50-step march, polynomial stride, water reflection | — | MIT |
| [Godot: Aurora Borealis (Miskatonic)](https://godotshaders.com/shader/aurora-borealis/) | Godot | Raymarch + NoiseTexture extrusion | — | CC0/MIT |
| [tonisagrista Gaia Sky writeup](https://tonisagrista.com/blog/2024/rendering-aurorae-nebulae/) | OpenGL | Lawlor-based: flipped sphere, footprint cubemap, SDF, deposition stretch | — | — |

**The gap worth flagging:** a GPU **compute-shader aurora that actually integrates electron trajectories down a dipole field and deposits altitude-banded oxygen/nitrogen emission** does not appear to exist in open source. The physics pieces (Lorentz integration, MSIS deposition LUT, 557.7/630 nm banding) and the GPU-particle scaffolding both exist separately — Lawlor is the closest and is public-domain to build on.
