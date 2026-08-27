# Source — Shadertoy & demoscene aurora shaders (raw research report)

> Primary-source research report from the Shadertoy/demoscene research agent.
> Preserved verbatim as a citeable source for the synthesis docs. Every link is
> from the agent's own web research.

---

The aurora shader world splits cleanly into two families:

- **The "nimitz school"** — a cheap, fully-procedural, additive layered-height-plane march using *triangle noise* + domain warping. This is what almost every real-time aurora on Shadertoy, Godot, Unity, and the web is descended from. It is a *2.5D* technique, not a true volume.
- **The "physically-motivated volume school"** — a genuine volumetric raymarch between two atmosphere shells (Kelvin van Hoorn, Roy Theunissen, Toni Sagristà) or with a real electron-deposition model (Lawlor & Genetti, the academic reference). More expensive, more physically grounded color.

## 1. The canonical shaders (names, authors, URLs, approach)

| Shader | Author | URL | Approach in one line |
|---|---|---|---|
| **Auroras** | nimitz (Mercury demogroup) | `https://www.shadertoy.com/view/XtGGRt` | The reference implementation. 50 stacked height-planes, triangle-noise + domain warp, per-step sine color, additive exp falloff. Everything else copies this. |
| **Aurora Sky** | (Shadertoy) | `https://www.shadertoy.com/view/wfKyzt` | nimitz-derived, adds a horizon/ground and IQ-style layered background. |
| **The Purple Aurora** | (Shadertoy) | `https://www.shadertoy.com/view/3XsfRr` | Recolor/variant of the nimitz core. |
| **Protean clouds** | nimitz | `https://www.shadertoy.com/view/3l23Rh` | Not an aurora, but the *domain-warping* volumetric template nimitz reuses; useful to understand the warp idea. |
| **Aurora polaris (Unity URP)** | Kelvin van Hoorn | `https://kelvinvanhoorn.com/2022/02/28/aurora-polaris/` | True raymarch between two spheres, gradient-texture color, Mixture noise. |
| **Aurora Borealis: A Breakdown (Unity)** | Roy Theunissen | `https://blog.roytheunissen.com/2022/09/17/aurora-borealis-a-breakdown/` | Volumetric march through an AABB box, `abs(noiseA − noiseB)` for the "veiny" folds. |
| **Rendering volume aurorae and nebulae (Gaia Sky)** | Toni Sagristà | `https://tonisagrista.com/blog/2024/rendering-aurorae-nebulae/` | Volume march inside a flipped sphere, SDF footprint cubemaps. |
| **Interactive Volume Rendering Aurora on the GPU** | Lawlor & Genetti (UAF, WSCG 2011) | `https://www.cs.uaf.edu/~olawlor/papers/2010/aurora/lawlor_aurora_2010.pdf` | The physically-based academic reference: real electron deposition + real emission colors + distance-field acceleration. |

Godot ports that reproduce the nimitz source almost verbatim (good for reading the code as plain text, since Shadertoy blocks scraping): `godotshaders.com/shader/volumetric-aurora-borealis-with-polar-reflection/` and `godotshaders.com/shader/aurora-sky-shader/`.

## 2. Core rendering technique — layered height-planes vs. true volume

This is the single most important distinction, and it's widely misdescribed as "raymarching a volume."

### 2a. nimitz "Auroras" — a stack of ~50 height-planes (2.5D), NOT a volume march

The `aurora()` loop does **not** step a fixed distance along the ray. Each of the 50 iterations analytically intersects the ray with a **horizontal plane at a progressively higher altitude**, then samples 2D noise on that plane:

```glsl
vec4 aurora(vec3 ro, vec3 rd){
    vec4 col = vec4(0);
    vec4 avgCol = vec4(0);
    for(float i=0.; i<50.; i++){
        float of  = 0.006*hash21(fragCoord)*smoothstep(0.,15.,i);   // per-pixel dither
        float pt  = ((.8 + pow(i,1.4)*.002) - ro.y) / (rd.y*2. + 0.4); // ray∩plane at height ~0.8+..
        pt -= of;
        vec3 bpos = ro + pt*rd;          // world point on that plane
        vec2 p    = bpos.zx;             // sample noise in the horizontal (z,x) plane
        float rzt = triNoise2d(p, 0.06); // curtain intensity here
        vec4 col2 = vec4(0,0,0, rzt);
        col2.rgb  = (sin(1.-vec3(2.15,-.5,1.2)+i*0.043)*0.5+0.5)*rzt; // height→color
        avgCol = mix(avgCol, col2, .5);  // smooth vertically between planes
        col   += avgCol*exp2(-i*0.065 - 2.5)*smoothstep(0.,5.,i);    // additive, exp falloff
    }
    col *= clamp(rd.y*15.+.4,0.,1.);     // fade near horizon
    return col*1.8;
}
```

Key mechanics:
- `pt = (targetHeight − ro.y)/(rd.y*2+0.4)` is the ray/plane intersection distance. `targetHeight = 0.8 + pow(i,1.4)*0.002` rises with `i`, so higher iterations = higher planes → **the vertical extent of the curtain is built by stacking planes, not by marching a volume**. The `rd.y*2+0.4` denominator (rather than plain `rd.y`) deliberately "bends" the planes so the curtains lean toward the viewer like a dome.
- The **curtain shape** is entirely `triNoise2d(bpos.zx)` — a 2D scalar field of "where is there aurora on this horizontal slice." There is no 3D density field; the vertical structure comes purely from the color/opacity ramp across iterations. This is why it's cheap.
- `avgCol = mix(avgCol, col2, .5)` low-pass filters between adjacent planes so the stack reads as a continuous veil rather than 50 discrete sheets.
- `exp2(-i*0.065 - 2.5)` makes the bottom of the curtain (low `i`) brightest and fades the top — mimicking that aurora is brightest at its lower edge.

So: **screen-space full-screen pass → for each pixel, 50 analytic ray-plane hits → 2D noise per hit → additive HDR accumulation.** No volume, no SDF.

### 2b. Kelvin van Hoorn / Roy Theunissen / Sagristà — genuine volume march

These do what people *think* nimitz does. The ray is bounded by geometry and stepped at real intervals:

- **Kelvin van Hoorn** intersects the camera ray with **two concentric spheres** representing the top and bottom of the auroral layer; those two hits become the raymarch `start` and `end`. It then takes fixed steps between them, sampling noise, and **adds** each step's contribution (additive blend with background). Spherical UVs are derived so the noise wraps the planet without pole artifacts.
- **Roy Theunissen** places a **big axis-aligned box in the sky**, marches from the front-face world position to the back-face world position, and samples Perlin noise using world-space XZ as UVs.
- **Sagristà (Gaia Sky)** uses a **flipped/inward sphere mesh** as the bound, ray-sphere intersects for entry/exit, and accumulates density over a capped iteration count. He explicitly guards against mirror-ghosting when the camera is inside the volume with `if (dot(rayDir, p) > 0.0)` so only samples ahead of the ray contribute.

The tradeoff: true volume marching gives correct parallax/occlusion and lets the camera fly *through* the aurora, at the cost of many more samples than nimitz's 50 planes.

## 3. Noise — triangle noise + domain warping is the heart of it

### 3a. Triangle noise (nimitz's signature trick)

Instead of texture-based value/gradient noise, nimitz builds noise from cheap `abs(fract())` triangle waves — no texture fetch, all ALU, which is a big reason the shader is fast:

```glsl
float tri(float x){ return clamp(abs(fract(x)-0.5), 0.01, 0.49); }         // triangle wave
vec2  tri2(vec2 p){ return vec2(tri(p.x)+tri(p.y), tri(p.y+tri(p.x))); }   // 2D, self-warped
```

`tri()` is a periodic tent function; `tri2()` already folds the two axes into each other (`tri(p.y + tri(p.x))`) which is a first cheap domain warp.

### 3b. The fBm + domain-warp loop (5 octaves)

`triNoise2d` is a 5-octave fractal sum where **each octave warps the coordinates of the next** using the gradient of the previous octave, rotated by a matrix — classic IQ-style domain warping, but with triangle noise:

```glsl
float triNoise2d(vec2 p, float spd){
    float z=1.8, z2=2.5, rz=0.;
    p *= mm2(p.x*0.06);          // initial shear so curtains aren't axis-aligned
    vec2 bp = p;
    for (float i=0.; i<5.; i++){                 // 5 octaves
        vec2 dg = tri2(bp*1.85)*0.75;            // gradient/warp vector from this octave
        dg *= mm2(time*spd);                     // ROTATE the warp by time → animation (see §5)
        p  -= dg/z2;                             // warp the domain of the next octave
        bp *= 1.3;                               // octave frequency for warp field
        z2 *= .45;  z *= .42;                    // amplitude decay
        p  *= 1.21 + (rz-1.0)*.02;               // feedback: current value scales next freq
        rz += tri(p.x + tri(p.y))*z;             // accumulate this octave's contribution
        p  *= -m2;                               // rotate domain each octave (m2 ≈ 17.2°/0.3rad rot)
    }
    return clamp(1./pow(rz*29., 1.3), 0., .55);  // sharpen into thin filaments
}
```

The three things that make it look like aurora and not generic clouds:
1. **`p -= dg/z2`** — the domain-warp step. The gradient of one octave displaces the sampling position of the next, which is what turns round noise blobs into long, folded, sheet-like filaments (the "curtains").
2. **`p *= -m2`** each octave (a ~17.2° / 0.3 rad rotation matrix `mat2(0.955,0.295,-0.295,0.955)`) decorrelates octaves so the folds don't align into a grid.
3. **`1./pow(rz*29., 1.3)`** — an inverse power curve that turns the smooth fBm into thin, high-contrast bright streaks with dark gaps, exactly the ribbon look. The `rz-1.0` feedback term (`p *= 1.21 + (rz-1.0)*.02`) makes frequency depend on local intensity, adding the irregular, non-uniform fold spacing real curtains have.

### 3c. The volume-school noise choices

- **Roy Theunissen** gets the "veiny, marbly" folds from **two Perlin layers subtracted**: `abs(noiseA − noiseB)`. The absolute-value of a difference creates sharp zero-crossing ridges — a cheap ridge/curtain generator, analogous in spirit to nimitz's `pow(1/rz)` sharpening. He stores 4 independent Perlin octaves in the RGBA channels of one texture (Photoshop Clouds) and composites two of them at different scales/scroll directions.
- **Kelvin van Hoorn** authors his noise offline in **Mixture** (a node-based texture tool), typically gradient/Worley noise with **curl-noise-style flow** baked in, then does the domain warp by scrolling/distorting the UVs at sample time rather than in ALU.

## 4. Color — height→gradient, and how much it tracks real physics

### 4a. The procedural per-step gradient (nimitz)

nimitz does **not** use a texture. Color is a function of iteration index `i` (i.e. height):

```glsl
col2.rgb = (sin(1. - vec3(2.15,-.5,1.2) + i*0.043)*0.5 + 0.5) * rzt;
```

Three phase-shifted sines (one per RGB channel), swept by `i*0.043`, produce a gradient that runs green→cyan→magenta up the curtain. It's tuned by eye, not physics, but the *ordering* (green low, pink/violet high) matches reality by intent.

### 4b. The gradient-texture approach (ports & Kelvin)

The Godot "Aurora Sky" port and Kelvin both replace the sines with a 1D **gradient texture sampled by normalized height**:

```glsl
col.rgb = texture(color_gradient, vec2(depth_step/height, 0.0)).rgb * noise;
```

Kelvin's ramp: **purplish-blue at the bottom → bright green → turquoise → pinkish-red at the top**, added additively across steps.

### 4c. How this maps to real atmospheric emission

Real aurora color is altitude-banded because different species/transitions dominate at different densities:

| Emission | Wavelength | Species / transition | Altitude | Where it appears |
|---|---|---|---|---|
| Green | **557.7 nm** | atomic oxygen (O ¹S→¹D) | ~100–150 km | the dominant mid-curtain green |
| Red | **630.0 / 636.4 nm** | atomic oxygen (O ¹D→³P), long-lived metastable, only survives where collisions are rare | ~200–400 km | the high, diffuse red tops |
| Blue/violet | **427.8 nm** | ionized molecular nitrogen (N₂⁺) | < ~100 km | sunlit/high-energy curtains |
| Red/pink lower border | ~650–680 nm | molecular nitrogen (N₂) | < ~100 km | the magenta fringe at the bottom edge of active curtains |

So the physically-correct vertical order is **violet/blue (bottom) → green (middle) → red (top)**, which is exactly what Kelvin's gradient encodes. The nimitz sine gradient captures the green-to-magenta feel but not the specific bands.

### 4d. Lawlor & Genetti — actual spectral color

The academic renderer is the one that does it properly: it takes the **isolated spectral peaks of the auroral emissions, converts them to CIE XYZ, then to linear sRGB** (Baranoski et al. method), and sums samples in **high-precision linear HDR** before a final sRGB gamma conversion:

```glsl
float brightness = length(color);
return color * pow(brightness, 1.0/2.2 - 1.0);   // linear-HDR → sRGB
```

Their note on physics: "on short timescales, the upper layers of the aurora are green, while the lower layers have a purple tinge" — the green being 557.7 nm O, the purple being the N₂/N₂⁺ lower-border emission.

### 4e. Additive blending & glow

Every aurora renderer treats the aurora as a **purely emissive** medium — there is no absorption, so compositing is strictly **additive** (`col += sample`). Lawlor makes this explicit: "an auroral display is emissive… the isotropic emissions, and lack of absorption and scattering, simplifies Kajiya's rendering equation into a single integral along the path of the ray." Glow/bloom is added as a **separate post pass**: render aurora to an off-screen buffer (often at reduced resolution), blur it, add back. Kelvin and Sagristà both mention the reduced-res offscreen buffer specifically to make the blur/glow cheap.

## 5. Animation — how the curtains dance

### 5a. Time-rotated warp gradient (nimitz) — the elegant trick

nimitz does **not** simply scroll noise. Inside the octave loop, the warp vector is **rotated by time** before it displaces the domain:

```glsl
dg *= mm2(time*spd);   // spd = 0.06; mm2 builds a rotation matrix
p  -= dg/z2;
```

Because the *direction* of the domain-warp offset rotates over time (and each octave rotates at a different effective rate due to the `z2` scaling), the folds **swirl and reshape** rather than rigidly translate. This is what gives the slow, non-repeating, "breathing" motion that commenters praised as looking un-sped-up. The main `aurora()` call passes `spd=0.06`, i.e. deliberately slow.

### 5b. Scrolling UVs / flow fields (volume school)

- Roy Theunissen scrolls two noise layers in **opposite directions** with `time`-multiplied UV offsets (`uv + offset*time`), and the interference between the two counter-scrolling layers produces the dynamic shimmer.
- Kelvin scrolls the Mixture noise UVs, optionally along a baked curl/flow field so motion follows the curtain folds rather than a straight line.

### 5c. Physically-simulated motion (Lawlor & Genetti)

The most sophisticated: the curtain *footprint* on the ground is a hand-animated 2D spline, and small-scale fold complexity is generated by a **2D Stam-style stable-fluids advection simulation** solving a **Kelvin–Helmholtz shear instability** along the curtain's flux center (multigrid Poisson solver). The fluid turbulence is what produces the characteristic tightly-folded "drapery." This is offline-quality motion; the real-time Shadertoy shaders fake it with the rotating warp of §5a.

## 6. Performance tricks to keep it real-time

**From the nimitz school (make it cheap by construction):**
- **Triangle noise instead of texture noise** — `abs(fract())` is pure ALU, no texture-fetch latency, no cache pressure. 5 octaves of it are cheaper than a few gradient-noise texture taps.
- **50 analytic ray-plane intersections instead of a fine volume march** — the "2.5D height-plane stack" (§2a) is dramatically cheaper than stepping a real 3D density field, because each plane is one `triNoise2d` call, not dozens of density samples.
- **`exp2(-i*0.065-2.5)` weighting** — upper iterations contribute exponentially less, so precision/effort is spent where the curtain is bright.
- **Per-pixel hash dither** — `of = 0.006*hash21(fragCoord)*smoothstep(...)` jitters each pixel's plane heights to trade banding for noise (cheaper than more samples). Godot ports use `fract(sin(dot(dir.xz, vec2(13,78))))` jitter for the same reason.
- **Horizon fade** (`clamp(rd.y*15+.4,0,1)`) skips work where the aurora shouldn't be visible.

**From the volume school:**
- **Bound the march with geometry** — ray/sphere or ray/box intersection gives tight `start`/`end` so you never march empty space above/below the layer.
- **Render aurora + glow to a reduced-resolution off-screen buffer**, then upscale/blur — the aurora is low-frequency, so half-res is nearly free visually (Kelvin, Sagristà).

**From Lawlor & Genetti (the rigorous ones), with two counter-intuitive findings:**
- **Distance-field ("proximity clouds") acceleration.** The curtain footprint is preprocessed into a 2D distance field (via GPU **jump flooding**) stored as a texture. The march reads the step size from the field: ~2 km steps inside a curtain, up to **1000 km** steps in empty space — without ever stepping over a curtain. This is how they hit 20–80 fps rendering a planet-scale volume.
- **Counter-intuitive GPU finding:** *branching to skip empty space is actually slower.* Because of GPU **branch divergence** across a warp, an `if (d<ε) aurora += sample()` version ran up to **7× slower** than just sampling everywhere and letting the distance field control step length. Lesson for anyone raymarching on the GPU: prefer uniform work + variable step size over data-dependent branches.
- **Analytic atmosphere integral instead of marching the lower air.** The airmass integral `A = ∫ e^(−z(t)/H) dt` (for the night-sky/haze under the aurora) has no closed form, so they approximate the exponent as a quadratic and evaluate it **exactly with `erf`**, using the **Winitzki approximation** since GLSL lacks a built-in `erf`. This replaces a whole second raymarch with one closed-form evaluation.
- **Accumulate in linear HDR, convert to sRGB once at the end** — thousands of dim additive samples need linear-space float accumulation to avoid banding; the `pow(brightness, 1/2.2−1)` step is deferred to the final pixel.
- Reference perf: 720p at **60 fps on a GeForce GTX 280** (2011-era), the distance field being worth ~+350% versus naïve fixed stepping.

## Reproduction cheat-sheet (nimitz recipe — the one to copy first)

1. Full-screen fragment pass; build a camera ray `(ro, rd)`.
2. `tri`/`tri2`/`triNoise2d` as in §3 — 5-octave triangle-noise fBm with per-octave domain warp (`p -= dg/z2`), per-octave rotation (`p *= -m2`), time-rotated warp (`dg *= mm2(time*spd)`), sharpened by `1/pow(rz*29,1.3)`.
3. `aurora()`: 50 iterations, each intersecting the ray with a plane at height `0.8 + pow(i,1.4)*0.002` via `pt=(h−ro.y)/(rd.y*2+0.4)`, sample `triNoise2d(bpos.zx)`.
4. Color by height: `sin(1-vec3(2.15,-.5,1.2)+i*0.043)*.5+.5` (or a green→cyan→magenta gradient texture).
5. Accumulate additively with `exp2(-i*0.065-2.5)` weight and a `mix(avgCol,col2,.5)` vertical smooth; add per-pixel hash dither.
6. Composite over a starfield additively; optional bloom pass.

This gives a convincing, ~real-time aurora with zero textures. For camera-fly-through or physically-graded color, graduate to the sphere-bounded volume march (Kelvin) or the deposition-model renderer (Lawlor & Genetti).

## Sources

- [Auroras – nimitz (Shadertoy XtGGRt)](https://www.shadertoy.com/view/XtGGRt)
- [Aurora Sky (wfKyzt)](https://www.shadertoy.com/view/wfKyzt)
- [The Purple Aurora (3XsfRr)](https://www.shadertoy.com/view/3XsfRr)
- [Protean clouds – nimitz (3l23Rh)](https://www.shadertoy.com/view/3l23Rh)
- [nimitz-derived Godot port (full source)](https://godotshaders.com/shader/volumetric-aurora-borealis-with-polar-reflection/)
- [Aurora Sky Godot port](https://godotshaders.com/shader/aurora-sky-shader/)
- [Kelvin van Hoorn – Aurora polaris](https://kelvinvanhoorn.com/2022/02/28/aurora-polaris/)
- [Roy Theunissen – Aurora Borealis: A Breakdown](https://blog.roytheunissen.com/2022/09/17/aurora-borealis-a-breakdown/)
- [Toni Sagristà – Rendering volume aurorae and nebulae](https://tonisagrista.com/blog/2024/rendering-aurorae-nebulae/)
- [Lawlor & Genetti – Interactive Volume Rendering Aurora on the GPU (WSCG 2011, PDF)](https://www.cs.uaf.edu/~olawlor/papers/2010/aurora/lawlor_aurora_2010.pdf)
