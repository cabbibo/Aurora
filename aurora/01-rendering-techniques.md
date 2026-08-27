# Rendering Aurora on the GPU — The Technique Map

The definitive map of how people actually render the northern lights in real time: the four technique families, the shared six-step anatomy every one of them reuses, the three noise recipes at their core, and a decision guide for picking one. The single most important thing to get right is that the most-copied aurora shader on the internet is **not** the volume march everyone thinks it is.

[Back to the index](README.md).

---

## The two lineages, resolved into four families

Across every source — Shadertoy/demoscene, GitHub/engines, and YouTube/DCC tutorials — the field splits into the same **two lineages**:

- **Noise-extrusion** (physically fake, art-directed, cheap): a 2D noise field is "extruded" vertically and either raymarched or painted onto geometry. This is >90% of all aurora code.
- **Physically-motivated volume** (physically grounded, one research group): a real electron-deposition model with spectral emission color. Essentially just Lawlor & Genetti, plus re-implementations.

That split refines into **four families** that this map uses throughout. The first three are all noise-extrusion; only the fourth is physical.

| Family | Core idea | Bounding / delivery | Runtime cost | Physical fidelity | Canonical exemplars |
|---|---|---|---|---|---|
| **A — Height-plane stack / screen-space dome** | Per-pixel, intersect the ray with a *stack of horizontal planes* at rising altitudes; sample 2D noise on each. **Not a true volume march** (see below). | Full-screen pass on a sky dome; no scene geometry. | Very cheap (~50 analytic hits, pure-ALU noise, zero textures). | Fake; green→magenta by eye, ordering right by intent. | nimitz "Auroras"; Godot ports |
| **B — Volume-bounded raymarch** | Genuine fixed-step march through a bounded region; sample noise by world XZ, shape by Y. | World-space **box** or **sphere-shell**; real 3D position + parallax + occlusion. | Moderate–high (many samples; usually a reduced-res buffer for glow). | Fake density, but color can track real altitude bands via a gradient ramp. | Kelvin van Hoorn (spheres); Theunissen (box); Sagristà (sphere) |
| **C — Curtain-mesh / ribbon + panning noise** | A plane or ribbon whose vertices wave and whose material scrolls layered noise, colored by a vertical gradient, made to glow. | Actual mesh geometry in the scene. | Cheapest; correct depth/occlusion for free. | Fake; fully art-directed. | Gabriel Aguiar (Unity); CGHOW (UE Niagara); Tyler Smith (UE) |
| **D — Physically-based factored volume** | Factor the 3D emission into **(2D electron-flux map) × (1D height-deposition function)**; raymarch with distance-field empty-space skipping. | World/planet-scale volume; SDF-accelerated. | Heavy precompute, real-time at runtime (20–80 fps). | Grounded: electron deposition + spectral color. | Lawlor & Genetti; olawlor/AuroraRendererUnity; Sagristà |

The rest of this doc unpacks each, then gives a decision guide that expands these four into the five practical delivery options you actually choose between.

### Family A — Procedural height-plane stack / screen-space dome (nimitz school)

The reference implementation and the direct ancestor of most real-time aurora on Shadertoy, Godot, three.js, Unity, and the web is **nimitz's "Auroras"** ([Shadertoy XtGGRt](https://www.shadertoy.com/view/XtGGRt), a Shadertoy "shader of the week" by nimitz / Mercury demogroup / @stormoid). It is **pure screen-space**: each screen pixel maps to a ray direction on a sky dome, and a fixed loop accumulates additive HDR color. There is no scene geometry and no 3D density field. Its cost is dominated by ALU, not memory, because its noise is texture-free (§ noise recipe 1).

Because Shadertoy blocks scraping, the easiest way to read the source as plain text is via near-verbatim Godot ports: [Volumetric Aurora Borealis with Polar Reflection](https://godotshaders.com/shader/volumetric-aurora-borealis-with-polar-reflection/) (MIT — adds a 360° spherical projection, a "polynomial sample-stride" that grows the step with distance, and a below-horizon water reflection) and [Aurora Sky](https://godotshaders.com/shader/aurora-sky-shader/). Derivatives on Shadertoy include [Aurora Sky (wfKyzt)](https://www.shadertoy.com/view/wfKyzt) (adds a horizon/ground and IQ-style layered background) and [The Purple Aurora (3XsfRr)](https://www.shadertoy.com/view/3XsfRr) (a recolor). nimitz's own [Protean clouds (3l23Rh)](https://www.shadertoy.com/view/3l23Rh) is not an aurora but is the domain-warp volumetric template he reuses.

Full annotation of this shader is [02-nimitz-deep-dive.md](02-nimitz-deep-dive.md).

### Family B — Volume-bounded raymarch (world-box or sphere-shell)

This is what people *think* nimitz does: a real ray, bounded by geometry, stepped at real intervals, accumulating emission front-to-back. It buys correct parallax and occlusion (terrain can hide it via the depth buffer) and lets the camera fly *through* the aurora — at the cost of many more samples than family A's 50 planes.

- **[Kelvin van Hoorn — Aurora polaris](https://kelvinvanhoorn.com/2022/02/28/aurora-polaris/)** (Unity URP). Intersects the ray with **two concentric spheres** (top and bottom of the auroral layer); those two hits become the march `start`/`end`. Noise is authored offline in Mixture (node-based) with curl-style flow baked in; domain warp is done by scrolling UVs at sample time. Color is a 1D gradient texture sampled by normalized height (purplish-blue bottom → green → turquoise → pink-red top).
- **[Roy Theunissen — Aurora Borealis: A Breakdown](https://blog.roytheunissen.com/2022/09/17/aurora-borealis-a-breakdown/)** (Unity Built-in RP; [code](https://github.com/RoyTheunissen/Aurora-Borealis-Unity)). Places a **world-space axis-aligned box** in the sky and marches front-face to back-face; a C# script feeds matrices so the fragment shader can reconstruct world-space rays. Ported from Miskatonic Studios' Godot shader ([Aurora Borealis](https://godotshaders.com/shader/aurora-borealis/)). Its curtain trick is noise recipe 2. The best-documented end-to-end recipe in the corpus.
- **[Toni Sagristà — Rendering volume aurorae and nebulae](https://tonisagrista.com/blog/2024/rendering-aurorae-nebulae/)** (Gaia Sky, OpenGL). Uses a **flipped/inward sphere mesh** as the bound, ray-sphere for entry/exit, and caps the iteration count. Guards against mirror-ghosting when the camera is inside the volume with `if (dot(rayDir, p) > 0.0)` so only samples ahead of the ray contribute. (Sagristà is Lawlor-based — he also appears under family D.)
- **[unconed/NeverSeenTheSky](https://github.com/unconed/NeverSeenTheSky)** (Steven Wittens / acko.net, WebGL, ~53★, MIT) — the most sophisticated web aurora and a family-B hybrid. A **2D MacCormack-advection fluid solver on a 256² grid** (GPU Gems method) evolves velocity + density + a "charm" scalar, warm-starting from the previous frame; the field is upscaled to 512², shimmer added, then **raytraced through a box volume**. Its key optimization: **radially blur the field relative to the camera first**, pre-smearing layers along the perspective-stretch direction, so only **6 raymarch steps** are needed instead of ~32.
- **[markjarzynski/ue4-aurora](https://github.com/markjarzynski/ue4-aurora)** (UE4, ~2★, MIT) — the same world-space noise raymarch as a UE4 material.
- **Blender** does this as a volume shader inside a cube (Cycles/EEVEE volumetric emission driven by layered noise textures) — see the volume-cube tutorials in [06-tools-and-engines.md](06-tools-and-engines.md).

### Family C — Curtain-mesh / ribbon + panning-noise (the VFX-artist lineage)

This is what almost every Unity/Unreal/Blender *game* tutorial actually teaches, and what most shipped indie/mid auroras use. A plane or ribbon is displaced (vertex offset / World Position Offset), its material scrolls layered noise, a vertical gradient colors it green→magenta, and emissive + bloom sells the glow. It looks flat and sheet-like and falls apart at close range or oblique angles, but it is dirt-cheap, fully art-directable, and gets correct depth/occlusion for free.

Canonical exemplars (full per-tool walkthroughs are in [06-tools-and-engines.md](06-tools-and-engines.md)):

- **Unity Shader Graph** — [Gabriel Aguiar — Unity VFX: Aurora Borealis Effect](https://www.youtube.com/watch?v=SNP5QqAQqn4) ([Patreon](https://www.patreon.com/posts/unity-shader-46738487) / [ArtStation](https://www.artstation.com/artwork/ELXx64)): procedural Gradient Noise scrolled by Time, vertex-position offset for the wave, vertical Sample-Gradient color, emissive + Bloom, **no extra textures**. Also [Kevin Leroy via 80.lv](https://80.lv/articles/vfx-guide-aurora-borealis-effect-in-unity) (Texture Packing → Vertex Offset → Panning/Tiling → Post-Process).
- **Unreal Niagara** — [CGHOW / Ashif Ali — Northern Lights in UE5.1 Niagara](https://www.youtube.com/watch?v=p6wIgzoEKsU) ([writeup](https://cghow.com/northern-lights-aurora-in-unreal-engine-5-1-niagara-tutorial/)): **GPU Ribbon** particles (chosen over meshes for perf), **curl noise + spring forces** for the wave, a material blending multiple noise textures panned in different directions. The most-referenced current UE aurora.
- **Unreal mesh** — [Tyler Smith / Experience Points — Northern Sky Aurora VFX in UE4](https://www.youtube.com/watch?v=icyVBDnTJzc) ([files](https://www.exp-points.com/norhtern-sky-aurora-vfx-ue4-tutorial-tyler-smith) / [ArtStation](https://www.artstation.com/artwork/GadPzW)): a planar mesh driven by World Position Offset + panned layered noise + gradient + emissive. The [multi-part UE5 series](https://www.youtube.com/watch?v=PnLc1t8hyfs) is notable for tackling the [aurora-vs-volumetric-cloud sort-order problem](https://www.youtube.com/watch?v=LNR43rfZFvw).
- **Marketplace reality** — most shipped auroras just use the Unreal Marketplace **"Aurora Borealis"** spline pack (spline-following twistable curtain lines, per-instance color/opacity Blueprints).

### Family D — Physically-based factored volume (Lawlor–Genetti)

The one genuinely physics-grounded real-time GPU aurora, and the reference everything "scientific" cites: **Orion Sky Lawlor & Jon Genetti, "Interactive Volume Rendering of the Aurora on the GPU"** (WSCG 2011). Papers: [lawlor_aurora_2010.pdf](https://www.cs.uaf.edu/~olawlor/papers/2010/aurora/lawlor_aurora_2010.pdf), [WSCG 2011 PDF](https://www.cs.uaf.edu/~olawlor/2011/aurora_WSCG_2011.pdf), [slides summary](https://slidetodoc.com/interactive-volume-rendering-aurora-on-the-gpu-orion/). Modern port: **[olawlor/AuroraRendererUnity](https://github.com/olawlor/AuroraRendererUnity)** (~12★, public domain; desktop/[WebGL](http://lawlor.cs.uaf.edu/~olawlor/2019/AuroraRendererWebGL/)/Vive). Earlier [2005 CPU fluid-dynamics version](https://www.cs.uaf.edu/~olawlor/projects/2005/aurora/).

The physical and rendering machinery — electron sheets down the dipole field, the MSIS-derived deposition function, distance-field skipping, and spectral (CIE→sRGB) color — is the subject of [03-physically-based-rendering.md](03-physically-based-rendering.md) and [04-aurora-physics.md](04-aurora-physics.md). The one insight that matters for *this* map is the **factorization**: instead of storing a full 3D voxel volume, the emission is split into a **2D horizontal flux footprint** (where electrons rain down) × a **1D vertical deposition function** (emission vs altitude). That factorization is a 2× memory win and it makes the data tractable — and it is the conceptual bridge from the fake families to real physics. [Sagristà](https://tonisagrista.com/blog/2024/rendering-aurorae-nebulae/) is the most accessible re-implementation (flipped sphere shell, footprint as a cubemap to kill polar seams, a 2D SDF for acceleration, physically-motivated vertical stretch).

---

## The most important correction: nimitz is 2.5D, not a volume march

This is the single most widely repeated error about aurora rendering, including in source write-ups that call nimitz's shader "raymarching a volume." **It is not.** The `aurora()` loop does not step a fixed distance along the ray. Each of its ~50 iterations **analytically intersects the ray with a horizontal plane at a progressively higher altitude**, then samples 2D noise on that plane:

```glsl
vec4 aurora(vec3 ro, vec3 rd){
    vec4 col = vec4(0);
    vec4 avgCol = vec4(0);
    for(float i=0.; i<50.; i++){
        float of  = 0.006*hash21(fragCoord)*smoothstep(0.,15.,i);      // per-pixel dither
        float pt  = ((.8 + pow(i,1.4)*.002) - ro.y) / (rd.y*2. + 0.4); // ray ∩ plane at rising height
        pt -= of;
        vec3 bpos = ro + pt*rd;          // world point on that plane
        vec2 p    = bpos.zx;             // sample noise in the horizontal (z,x) plane
        float rzt = triNoise2d(p, 0.06); // curtain intensity here
        vec4 col2 = vec4(0,0,0, rzt);
        col2.rgb  = (sin(1.-vec3(2.15,-.5,1.2)+i*0.043)*0.5+0.5)*rzt;  // height → color
        avgCol = mix(avgCol, col2, .5);  // smooth vertically between planes
        col   += avgCol*exp2(-i*0.065 - 2.5)*smoothstep(0.,5.,i);      // additive, exp falloff
    }
    col *= clamp(rd.y*15.+.4,0.,1.);     // fade near horizon
    return col*1.8;
}
```

Why this is not a volume march, in one line each:

- **`pt = (targetHeight − ro.y)/(rd.y*2 + 0.4)`** is a ray/plane intersection, not a march step. `targetHeight = 0.8 + pow(i,1.4)*0.002` rises with `i`, so higher iterations = higher planes. **The curtain's vertical extent is built by stacking planes, not by traversing a 3D density field.** (The `rd.y*2+0.4` denominator, instead of plain `rd.y`, deliberately bends the planes so curtains lean toward the viewer like a dome.)
- **There is no 3D density.** The shape is entirely `triNoise2d(bpos.zx)` — a 2D scalar field of "where is there aurora on this horizontal slice." Vertical structure comes purely from the color/opacity ramp across iterations. That is the whole reason it is cheap: **one `triNoise2d` call per plane, versus dozens of density samples per step in a real march.**
- **`avgCol = mix(avgCol, col2, .5)`** low-pass filters between adjacent planes so 50 discrete sheets read as one continuous veil.
- **`exp2(-i*0.065 - 2.5)`** makes the bottom of the curtain (low `i`) brightest and fades the top — mimicking that real aurora is brightest at its lower edge.

**Why it matters:** if you are choosing a technique, family A's "screen-space dome" is not a cheaper volume renderer — it is a fundamentally different, 2.5D construction that trades away parallax, occlusion, and fly-through in exchange for ~50 analytic hits and no textures. If you need the camera to move relative to the aurora, you must graduate to family B or D; you cannot get there by tuning nimitz's step count.

---

## The shared six-step anatomy

Every family — even the physical one — is a variation on the same six-step pipeline. Learn it once and every implementation becomes legible.

1. **Noise base pattern.** Aurora streaks are layered 2D noise. Three dominant recipes (next section): triangle-wave fBm (nimitz), difference-of-Perlin ridges (Theunissen), and FBM + domain warping (IQ/SimonDev lineage).
2. **Domain warping / curl.** To turn stiff noise into flowing fabric, the noise UVs are themselves offset by another noise sample (**domain warping**, IQ's signature) or particles are advected by **curl noise** (Niagara lineage). This is what produces the wavy, folded "drapery."
3. **Vertical extrusion.** The 2D flux pattern is extended along Y. Family A stacks height-planes; family B marches a box/sphere sampling noise by world XZ; family C paints it on mesh; family D stretches the footprint through a physical deposition function. All share the mental model: *2D map extruded downward into a volume.*
4. **Height → color ramp.** The sample's Y/altitude drives a gradient (green low → red/magenta high, plus blue/violet fringes) — a `Sample Gradient`/`ColorRamp` in node tools, three phase-shifted sines in nimitz, a 1D gradient texture in Kelvin/ports, or a spectral LUT in Lawlor. Physically this mirrors the real emission bands (green ~100–150 km, red 200 km+, blue/violet nitrogen low down — full treatment in [03-physically-based-rendering.md](03-physically-based-rendering.md) and [04-aurora-physics.md](04-aurora-physics.md)).
5. **Opacity falloff.** A vertical opacity curve with a **sharp bottom edge and a long fading tail upward** is near-universal (Theunissen states it explicitly; every Blender volume tutorial reproduces it with a ColorRamp; nimitz's `exp2(-i*...)` is the same shape).
6. **Additive / emissive + bloom.** The aurora is *purely emissive* — there is no absorption or scattering, so compositing is strictly additive (`col += sample`) and it never receives shadow. Lawlor makes this explicit: the lack of absorption simplifies Kajiya's rendering equation into a single integral along the ray. A separate **bloom / glow** post-pass sells it, usually rendered to a reduced-resolution off-screen buffer first because the aurora is low-frequency (Kelvin, Sagristà).

---

## The three noise recipes

The families differ mostly in *how they generate the curtain wispiness*. Three recipes dominate.

### 1. Triangle-wave fBm — nimitz's signature

Instead of texture-based value/gradient noise, nimitz builds noise from cheap `abs(fract())` triangle waves — no texture fetch, all ALU, which is the main reason the shader is fast:

```glsl
float tri(float x){ return clamp(abs(fract(x)-0.5), 0.01, 0.49); }        // triangle wave
vec2  tri2(vec2 p){ return vec2(tri(p.x)+tri(p.y), tri(p.y+tri(p.x))); }  // 2D, already self-warped
```

`triNoise2d` sums 5 octaves where **each octave warps the coordinates of the next** using the gradient of the previous octave, rotated by a matrix — classic IQ-style domain warping, but with triangle noise. Three details make it read as aurora and not generic clouds:

- **`p -= dg/z2`** — the domain-warp step; one octave's gradient displaces the next octave's sampling position, turning round blobs into long folded sheets.
- **`p *= -m2`** each octave (a ~17.2° / 0.3 rad rotation) decorrelates octaves so folds don't align into a grid.
- **`clamp(1./pow(rz*29., 1.3), …)`** — an inverse power curve that sharpens smooth fBm into thin, high-contrast bright filaments with dark gaps (the ribbon look). Triangle waves give the sharp, non-smooth creases smooth noise can't. Full line-by-line: [02-nimitz-deep-dive.md](02-nimitz-deep-dive.md).

**Used by:** family A and its ports. Best for a cheap, texture-free, screen-space dome.

### 2. `abs(noiseA − noiseB)` difference-of-Perlin ridges — Theunissen

The "Photoshop Difference Clouds" trick: sample two animated Perlin layers scrolling in **opposite directions** at different UV scales, then **subtract and take the absolute value**. The `abs()` of the difference creates a bright crease at the zero-crossing — the veiny vertical streaks — cheaply and effectively.

```glsl
// two counter-scrolling Perlin samples → sharp ridge at the zero crossing
float curtain = abs(noiseA - noiseB);
```

[Theunissen](https://blog.roytheunissen.com/2022/09/17/aurora-borealis-a-breakdown/) packs 4 independent Perlin octaves into the RGBA channels of one texture and composites two at different scales/scroll directions. It is simpler than triangle-wave fBm and is the standard for family-B/C engine shaders.

**Used by:** Theunissen (Unity box march), the Miskatonic/Godot lineage, most game-engine curtains.

### 3. FBM + domain warping — the IQ / SimonDev lineage

The foundational recipe both other recipes specialize. **FBM** = sum octaves of Perlin/Simplex/value noise at increasing frequency, decreasing amplitude. **Domain warping** = offset the sampling coordinates by another noise sample to fold the field. No aurora tutorial makes sense without these two primitives, so learn them first:

- **[Inigo Quilez](https://iquilezles.org/)** ([YouTube](https://www.youtube.com/channel/UCdmAhiG8HQDlz8uyekw4ENw)) — the source of truth for FBM, value/gradient noise, and domain warping; his warp/fbm articles are what "Aurora Sky" and countless others cite.
- **SimonDev** ([course notes](https://blog.coolhead.in/notes-on-simon-devs-shader-course/)) — the clearest modern walk from value → gradient → Perlin → Simplex noise, then FBM ("layering noise at increasing frequency, decreasing amplitude"), then domain warping.
- **The Art of Code (Martijn Steinrucken / BigWings)** — [channel](https://www.youtube.com/@TheArtofCodeIsCool/videos); no aurora video, but the two building blocks: [Intro to Shader Art Coding](https://www.youtube.com/watch?v=f4s1h2YETNY) and [Ray Marching Tips & Tricks](https://www.youtube.com/watch?v=Vmb7VGBVZJA). (He commented on nimitz's shader; his value here is the raymarching foundation.)
- **[VanTa — GLSL 102 Raymarching: Beyond Copy and Paste Shadertoy](https://www.youtube.com/watch?v=h-xIuHyhQGE)** — reading/adapting Shadertoy raymarchers, directly applicable to porting nimitz.
- **[Xor / GM Shaders — Volumetric Raymarching](https://mini.gmshaders.com/p/volumetric)** — the density-field (vs SDF) accumulation pattern a real volume aurora needs.
- **[Maxime Heckel — Real-time cloudscapes with volumetric raymarching](https://blog.maximeheckel.com/posts/real-time-cloudscapes-with-volumetric-raymarching/)** — WebGL/react-three-fiber; the same FBM-density march.
- **Freya Holmér — Shaders for Game Devs** ([Vimeo talk](https://vimeo.com/482361448), [community workbook](https://github.com/nucleartide/Shaders-for-Game-Devs-Workbook)) — foundational noise/SDF/blending, not aurora-specific.

**Used by:** the whole raymarched lineage (families A, B, D) at the primitive level.

---

## Decision guide

The four families expand into **five practical delivery options** you actually choose between. This table reproduces and extends the corpus tradeoff table; the family letter in brackets ties each row back to the taxonomy above.

| Approach | How it works | Pros | Cons |
|---|---|---|---|
| **Screen-space dome** [A] | Per-pixel ray on a sky sphere; **stack of ~50 analytic height-planes** sampling `triNoise2d` (loosely called a "volume march," but it is 2.5D — see the correction). | Cheap; gorgeous volumetric depth; drops into any skybox; zero textures. | It *is* the sky — no parallax with foreground, cannot be occluded by terrain, no real position; breaks if the camera moves through it. |
| **World-space volume-box raymarch** [B] | March a world-space bounding box (or sphere shell); sample noise by XZ, gradient in Y; front-to-back additive. | Real 3D placement + parallax; terrain occludes via depth buffer; art-placeable. | More expensive; needs bounding geometry + ray reconstruction; fill-rate heavy up close. |
| **Lawlor factored volume + SDF skip** [D] | Precomputed 2D flux × 1D deposition; distance-field empty-space skipping (JFA + Proximity Clouds). | Physically grounded; huge resolution; real-time even at powerwall scale. | Heavy precompute pipeline (fluid sim + MSIS deposition); complex. |
| **Ribbon / spline mesh** [C] | Extrude a curtain mesh along an art-authored spline; scroll/pan an emissive noise texture along UVs; vertex-animate the wave. | Very cheap; fully art-directed; correct depth/occlusion for free; scales to weak hardware; per-instance color/opacity. | Looks flat/sheet-like; no true internal volume; banding; falls apart at close range or oblique angles. |
| **Froxel / volumetric-fog injection** | Inject aurora as emissive participating media into the engine's 3D volumetric-fog froxel grid (Frostbite/UE4-style). | Integrates with scene lighting/fog/scattering natively; correct occlusion and light interaction. | Low froxel resolution → soft/blurry; limited altitude range; needs engine support. |

**Pick this when…**

- **Fixed-viewpoint beauty sky, cheapest path, no textures** → screen-space dome [A] (port nimitz).
- **Player walks under it and terrain must occlude / you need parallax** → world-space box raymarch [B].
- **Cheap, art-directed control on weak hardware, correct depth for free** → ribbon/spline mesh [C].
- **Physical accuracy matters** (correct altitude banding, real spectral color, science visualization) → Lawlor factored volume [D].
- **You already run an engine volumetric-fog system and want native scene-light interaction** → froxel injection.

Rule of thumb from the whole corpus for a builder: **the most convincing real-time results come from family A (nimitz) or family D (Lawlor); the fastest good-looking game asset comes from family C** (a displaced ribbon, two counter-scrolling noise layers combined by `abs(a−b)`, a green→magenta gradient, emissive + bloom). Color accuracy is nearly free in any of them — drive the ramp by altitude (green ≤150 km / red 200 km+ / blue-violet nitrogen fringes) and you get physically-plausible color without a simulation.

---

## Shipped games & talks: the reality

**There is no famous standalone "how we did the aurora" GDC/SIGGRAPH talk.** Aurora is almost always a minor mode of a larger sky/volumetrics system, so it rides along in cloud/fog/atmosphere tech rather than being documented on its own:

- **Horizon Zero Dawn: The Frozen Wilds** (Guerrilla, Decima engine). The expansion's aurora is driven by Decima's **"Ambience Manager,"** which owns sky rendering, atmospherics, fog, and "exotic" effects like aurora — part of the layered sky/lighting system, not a separately-documented technique. Guerrilla's published talks cover the neighbouring tech ("Decima Engine: Advances in Lighting and AA," the Nubis volumetric-cloud work): [guerrilla-games.com/read](https://www.guerrilla-games.com/read/).
- **Guerrilla Nubis / "Real-Time Volumetric Superstorms of Horizon Forbidden West"** (Andrew Schneider — [GDC Vault](https://gdcvault.com/play/1027688/), [schneidervfx.com](https://www.schneidervfx.com/)). Not aurora, but *the* reference for the raymarched participating-media sky pipeline (froxels, temporal upscaling, sub-2ms volumetric skyboxes) that an in-engine aurora would slot into.
- **Froxel foundations** the froxel-injection path rides on: Bart Wronski's Frostbite "Volumetric Fog: Unified compute-shader-based solution" (SIGGRAPH 2014 — the froxel grid) and Epic's "Volumetric Fog and Lighting in UE4" (GDC 2018). (Named in the corpus without direct URLs.)

Net: nobody ships a bespoke aurora renderer; they either reuse their volumetric-fog/cloud system (froxel injection) or drop in a marketplace spline/ribbon asset (family C).

---

## The open niche: particle / field-line compute

Worth flagging on any map of the space: **a GPU compute-shader aurora that actually integrates electron trajectories down the dipole field and deposits altitude-banded oxygen/nitrogen emission does not appear to exist in open source.** The visually convincing work all fakes the curtain with noise or a precomputed flux texture; even Lawlor uses a fluid *hack* for the horizontal footprint and only the *vertical* profile is real physics. The building blocks exist separately — GPU Lorentz integration, a dipole `B` field, and Lawlor's altitude-emission LUT — but nobody visible has assembled them into a real-time renderer. (Re-verified July 2026: the nearest misses are [Kvaleya's AuroraRenderer](https://gitlab.com/Kvaleya/aurorarenderer) — all-compute-shader and real-time, but fluid-hack footprint and an artist color ramp — and Sekiguchi et al. 2017's CUDA Lorentz-particle prototype with species-dependent collision emission, at seconds per frame and unreleased; see [05-simulation-and-ml.md](05-simulation-and-ml.md).) NOAA's **OVATION** model provides the electron-flux input you would feed a footprint (it is a forecast product, not a renderer). This niche, the charged-particle physics sims it would build on, and the ML/simulation angle are covered in [05-simulation-and-ml.md](05-simulation-and-ml.md).

---

## Related docs

- [02-nimitz-deep-dive.md](02-nimitz-deep-dive.md) — the canonical family-A implementation, annotated line by line (`aurora()`, `tri`/`tri2`/`triNoise2d`, the time-rotated warp).
- [03-physically-based-rendering.md](03-physically-based-rendering.md) — the Lawlor–Genetti factored volume, the emission physics, and correct spectral (CIE→sRGB) color for family D.
- [04-aurora-physics.md](04-aurora-physics.md) — the physics chain behind the altitude→color ramp (why green is low, red is high, violet is the lower fringe).
- [06-tools-and-engines.md](06-tools-and-engines.md) — per-tool how-to for family C and the volume-cube tutorials (Unity, Unreal, Blender, Houdini).
- [05-simulation-and-ml.md](05-simulation-and-ml.md) — the particle/field-line open niche, MHD/PINN surrogates, and OVATION-driven data.
- [07-resources.md](07-resources.md) — the full link index.
- [README.md](README.md) — index & landscape.
