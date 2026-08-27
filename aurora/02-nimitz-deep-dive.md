# 02 — nimitz's "Auroras": an annotated deep-dive

The line-by-line reading of nimitz's [Auroras (Shadertoy `XtGGRt`)](https://www.shadertoy.com/view/XtGGRt) — the single most-copied real-time aurora, and the one to reimplement first. This is the "copy this" reference: every line of the `aurora()` loop, the `triNoise2d` engine, the animation trick, and the color ramp, annotated, plus where to read the source as plain text.

Back to [the index](README.md). For where this technique sits among the alternatives, see [01 — rendering techniques](01-rendering-techniques.md).

---

## 1. Why this is the one to copy first

nimitz's "Auroras" (author nimitz / @stormoid of the Mercury demogroup, a Shadertoy "shader of the week") is the archetype the whole real-time aurora ecosystem descends from. Almost every Godot, three.js, Unity, and web aurora is a port or recolor of it. Two reasons it earned that status:

- **Zero textures, pure ALU.** The curtain shape comes from triangle-wave noise built out of `abs(fract())`, not texture fetches. It compiles and runs anywhere a fragment shader runs, with no asset pipeline.
- **It is not a volume march, and that is the point.** It is a *2.5D height-plane stack*: 50 analytic ray-plane intersections at rising altitudes, one 2D noise sample per plane, additively accumulated. That is dramatically cheaper than stepping a real 3D density field, yet reads as a volumetric curtain with correct-feeling depth.

If you want camera fly-through or physically-graded color, you graduate to a true volume march or a deposition model — see [03 — physically-based rendering](03-physically-based-rendering.md). But you start here.

---

## 2. Big picture — a stack of ~50 height-planes, not a volume

This shader is *widely misdescribed as "raymarching a volume."* It is not. There is no 3D density field and no fixed-distance stepping.

The pass is full-screen: each screen pixel maps to a camera ray `(ro, rd)` on a sky dome. Then, per pixel, the `aurora()` loop runs 50 iterations, and **each iteration analytically intersects the ray with a single horizontal plane at a progressively higher altitude** and samples a 2D noise field on that plane. The vertical structure of the curtain — its bottom-bright, fading-to-the-top look, its green-to-magenta gradient — is built *entirely* by how the 50 planes are colored and weighted across the loop, not by any 3D field.

The mental model:

> **screen-space full-screen pass → for each pixel, 50 analytic ray∩plane hits at rising heights → one `triNoise2d` sample per hit → additive HDR accumulation.** No volume, no SDF, no texture.

Why it is cheap: each plane is exactly one `triNoise2d` call, not the dozens of density samples a genuine march would take between two shells. Why it is convincing: the noise field supplies the horizontal "where is there a curtain here" structure, and the per-plane color/opacity ramp supplies believable vertical banding and falloff — so the eye reads a continuous glowing veil even though the geometry is a fan of flat sheets. Aurora is a **purely emissive** medium (no absorption), so compositing is strictly additive, which is exactly what a stack of independently-sampled planes can do without any ordering machinery.

The tradeoff, made explicit for later docs: because it *is* the sky, there is no parallax with foreground geometry, it cannot be occluded by terrain, and it breaks if the camera flies through it. Those are the reasons the volume-school shaders exist ([01](01-rendering-techniques.md), [03](03-physically-based-rendering.md)).

---

## 3. The `aurora()` loop, line by line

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

Annotating every meaningful line:

- **`vec4 col = vec4(0);`** — the HDR accumulator. It is never clamped inside the loop; additive contributions sum in linear float, which is what keeps thin overlapping samples from banding.
- **`vec4 avgCol = vec4(0);`** — a running low-pass of the per-plane color, carried *across* iterations (see the `mix` below). This is the state that makes the 50 discrete sheets read as one continuous veil.
- **`for(float i=0.; i<50.; i++)`** — 50 planes. `i` triple-duties as loop counter, **height index**, and **color index**; nearly every constant below is tuned against it.
- **`float of = 0.006*hash21(fragCoord)*smoothstep(0.,15.,i);`** — the **per-pixel hash dither**. `hash21(fragCoord)` maps the pixel coordinate to a pseudo-random value in `[0,1)`; `smoothstep(0.,15.,i)` ramps the jitter in over the first 15 planes so the bright, near-camera bottom of the curtain is barely dithered while the higher planes are jittered harder. This trades banding across the plane stack for cheap per-pixel noise instead of spending more samples.
- **`float pt = ((.8 + pow(i,1.4)*.002) - ro.y) / (rd.y*2. + 0.4);`** — the **ray∩plane intersection distance**, the heart of the technique. Read it as `pt = (targetHeight − ro.y) / denom`:
  - **Numerator — the rising target height.** `0.8 + pow(i,1.4)*0.002`: base altitude `0.8`, climbing **super-linearly** in `i` (`pow(i,1.4)`). Higher iterations sit on higher planes, and the `1.4` exponent spreads the planes further apart as they rise, so the top of the curtain is built from sparser sheets than the dense base.
  - **Denominator — the "bend toward viewer."** A textbook plane intersection would divide by plain `rd.y`. nimitz divides by `rd.y*2. + 0.4` instead. The `+0.4` floor prevents the division blowing up as `rd.y → 0` at the horizon (no singularity), and the whole rescaling compresses the height→distance mapping so the planes appear to *lean over toward the camera like the inside of a dome*, rather than receding flatly to infinity. This single denominator is what gives the curtains their draped, overhead-arching feel.
- **`pt -= of;`** — apply the dither to the hit distance, jittering each pixel's plane heights.
- **`vec3 bpos = ro + pt*rd;`** — the actual 3D point where the ray meets that plane.
- **`vec2 p = bpos.zx;`** — take the **horizontal** coordinates (`z` and `x`, swapped) as the 2D noise input. **Height (`y`) is deliberately never fed to the noise.** This is the 2.5D crux: the field is purely horizontal; vertical structure lives only in the color ramp and the falloff weight.
- **`float rzt = triNoise2d(p, 0.06);`** — sample the curtain intensity at this horizontal position. `0.06` is the animation speed, threaded straight through to the warp (§5).
- **`vec4 col2 = vec4(0,0,0, rzt);`** — this plane's contribution; alpha holds the intensity.
- **`col2.rgb = (sin(1.-vec3(2.15,-.5,1.2)+i*0.043)*0.5+0.5)*rzt;`** — the **height→color** gradient (dissected in §6), scaled by local intensity.
- **`avgCol = mix(avgCol, col2, .5);`** — blend the accumulator halfway toward this plane: `avgCol = 0.5*avgCol + 0.5*col2`, an exponential moving average (IIR low-pass) *up the stack*. This is the **vertical low-pass** that smooths color and intensity between adjacent planes so you see a veil, not 50 stacked decals.
- **`col += avgCol*exp2(-i*0.065 - 2.5)*smoothstep(0.,5.,i);`** — the **additive accumulation** with its falloff:
  - `exp2(-i*0.065 - 2.5)` weights **low `i` (the bottom of the curtain) brightest** and decays exponentially with height — mimicking real aurora, which is brightest at its lower edge and fades upward.
  - `smoothstep(0.,5.,i)` fades in the first 5 planes so the very base ramps up smoothly instead of starting at full intensity, avoiding a hard bright seam at the bottom.
- **`col *= clamp(rd.y*15.+.4,0.,1.);`** — the **horizon fade**. Rays pointing near or below horizontal (small `rd.y`) get scaled toward zero; overhead rays pass at full strength. This both kills the aurora below the horizon and, as a bonus, skips accumulating brightness where it should not be visible.
- **`return col*1.8;`** — a final exposure/brightness scale.

`hash21`, `fragCoord`, and `time` are Shadertoy-style globals: a pixel hash, the pixel coordinate, and the animation clock.

---

## 4. The noise engine — triangle waves and `triNoise2d`

### 4a. Triangle noise — nimitz's signature trick

Instead of texture-based value/gradient noise, the field is built from cheap `abs(fract())` triangle waves. No texture fetch, all ALU — a big reason the shader is fast.

```glsl
float tri(float x){ return clamp(abs(fract(x)-0.5), 0.01, 0.49); }         // triangle wave
vec2  tri2(vec2 p){ return vec2(tri(p.x)+tri(p.y), tri(p.y+tri(p.x))); }   // 2D, self-warped
```

- **`tri(x)`** is a periodic tent function: `fract` wraps to `[0,1)`, `abs(·−0.5)` folds it into a `\/` triangle, and the `clamp(...,0.01,0.49)` keeps it off the exact peak/trough (avoids the flat spots and a divide-by-zero downstream).
- **`tri2(p)`** is the 2D version, and it already folds the two axes into each other: the second component is `tri(p.y + tri(p.x))` — a **first, cheap domain warp** baked into the primitive. That self-warping is why triangle noise produces sharp folded creases where smooth Perlin/value noise would only give round blobs.

### 4b. The 5-octave `triNoise2d` fBm with per-octave domain warp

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

Line by line:

- **`float z=1.8, z2=2.5, rz=0.;`** — `z` is the amplitude of the accumulation term, `z2` the amplitude of the warp displacement, `rz` the running noise sum (the eventual result). Both amplitudes decay geometrically inside the loop.
- **`p *= mm2(p.x*0.06);`** — a **position-dependent shear**: `mm2` builds a rotation matrix whose angle depends on `p.x`, so the whole field is tilted by a varying amount across space. Curtains stop being axis-aligned and gain a global lean.
- **`vec2 bp = p;`** — a *separate* copy for sampling the warp field. `bp` and `p` diverge inside the loop (`bp` scales by a clean `1.3×`/octave; `p` gets the intensity-feedback scaling), so the field that *drives* the warp is decoupled from the field being *accumulated*.
- **`vec2 dg = tri2(bp*1.85)*0.75;`** — sample 2D triangle noise at the warp frequency to get a 2D displacement vector (the "gradient"). This is the source of the domain warp.
- **`dg *= mm2(time*spd);`** — **rotate that displacement by an angle that grows with time.** This is *the* animation trick; see §5.
- **`p -= dg/z2;`** — **the domain-warp step.** Displace the sampling position of the accumulation field by the (rotated) warp vector, scaled by `1/z2`. This is classic IQ-style domain warping — the previous octave's value bends where the next octave is read.
- **`bp *= 1.3;`** — raise the warp-field frequency for the next octave.
- **`z2 *= .45;  z *= .42;`** — decay both amplitudes (standard fBm gain).
- **`p *= 1.21 + (rz-1.0)*.02;`** — raise the accumulation-field frequency each octave (~`1.21×`), **but modulated by the current accumulated value `rz`**. This is the feedback term: fold spacing depends on local intensity, so the curtains get the irregular, non-uniform fold spacing real aurora has instead of an even fractal cadence.
- **`rz += tri(p.x + tri(p.y))*z;`** — the actual octave contribution: a self-warped triangle sample (`tri` of `x` plus `tri` of `y`), weighted by `z`, summed into `rz`.
- **`p *= -m2;`** — **rotate (and flip) the domain by a fixed matrix each octave** so successive octaves don't align into a grid. `m2` is `mat2(0.955,0.295,-0.295,0.955)` — a **~17.2° (0.3 rad)** rotation (`cos θ = 0.955`, `sin θ = 0.295`); the leading `-` adds a 180° flip.
- **`return clamp(1./pow(rz*29., 1.3), 0., .55);`** — **the sharpening.** Invert a power of `rz` so low sums go bright and high sums go dark, clamped to `[0, 0.55]`. This turns the smooth fBm into thin, high-contrast bright streaks with dark gaps — the ribbon look.

### 4c. The three things that make it read as *aurora*, not clouds

1. **`p -= dg/z2` — the domain-warp step.** One octave's gradient displaces where the next is sampled. This is what turns round noise blobs into long, folded, sheet-like filaments — the curtains.
2. **`p *= -m2` — the per-octave rotation.** Rotating (and mirroring) the domain each octave **decorrelates** the octaves so the folds don't stack into a visible grid.
3. **`1./pow(rz*29., 1.3)` — filament sharpening.** An inverse power curve collapses the smooth fBm into thin, bright, high-contrast ribbons with dark gaps — exactly the drapery look. Paired with the **`rz` feedback** in `p *= 1.21 + (rz-1.0)*.02`, which makes fold *spacing* vary with local intensity, so the ribbons are irregularly spaced the way real curtains are.

---

## 5. Animation — the time-rotated warp gradient

nimitz does **not** scroll the noise. Inside the octave loop the warp vector is *rotated* by time before it displaces the domain:

```glsl
dg *= mm2(time*spd);   // spd = 0.06; mm2 builds a rotation matrix
p  -= dg/z2;
```

The `aurora()` call passes `spd = 0.06` — deliberately slow.

Why rotating the warp *direction* gives swirling "breathing" motion instead of rigid scrolling: if you translated the noise (`p += time*dir`), the whole curtain would slide across the sky like a texture on a conveyor. Here the *displacement offset itself* spins over time, so at each moment the domain is folded in a slightly different direction. The folds **reshape and swirl** in place rather than translate. Because each octave's warp is scaled by a different `z2`, the octaves effectively rotate at different rates, compounding into slow, non-repeating, organic motion — the "breathing" that viewers consistently read as un-sped-up, real aurora. This is the cheap fake for the fluid-simulated fold dynamics the physically-based renderers do offline (see [03](03-physically-based-rendering.md)).

---

## 6. Color — the procedural three-phase-sine gradient

No texture. Color is a pure function of the iteration index `i` (i.e. height):

```glsl
col2.rgb = (sin(1. - vec3(2.15,-.5,1.2) + i*0.043)*0.5 + 0.5) * rzt;
```

Three phase-shifted sines, one per RGB channel, with per-channel phase offsets `(2.15, -0.5, 1.2)`, all swept together by `i*0.043` and remapped from `[-1,1]` to `[0,1]` by `*0.5+0.5`. As `i` climbs, the three channels fall out of phase at different points, sweeping the color **green (low) → cyan → magenta (high)** up the curtain, then modulated by the local intensity `rzt`.

It is tuned by eye, not physics — but the *ordering* (green low, pink/violet high) is chosen to match reality by intent. Real auroral color is altitude-banded because different emissions dominate at different densities (green 557.7 nm atomic oxygen in the mid-curtain; red 630 nm oxygen high up; N₂/N₂⁺ violet at the low fringe). The sine ramp captures the green-to-magenta *feel* without the specific spectral bands; the physical version is in [03 — physically-based rendering](03-physically-based-rendering.md).

**The gradient-texture alternative** used by ports and by the volume school replaces the sines with a 1D gradient texture sampled by normalized height:

```glsl
col.rgb = texture(color_gradient, vec2(depth_step/height, 0.0)).rgb * noise;
```

[Kelvin van Hoorn](https://kelvinvanhoorn.com/2022/02/28/aurora-polaris/)'s ramp runs purplish-blue at the bottom → bright green → turquoise → pinkish-red at the top, which is the physically-correct vertical order. Swapping the sines for a texture ramp is the single easiest art-direction upgrade to this shader.

---

## 7. Performance — why it stays real-time

Every design choice is a cost-cut by construction:

- **Triangle noise instead of texture noise.** `abs(fract())` is pure ALU — no texture-fetch latency, no cache pressure. Five octaves of it are cheaper than a few gradient-noise texture taps.
- **50 analytic ray∩plane intersections instead of a fine volume march.** The 2.5D height-plane stack (§2) is one `triNoise2d` call per plane, versus dozens of density samples per step in a real 3D field.
- **`exp2(-i*0.065-2.5)` weighting.** Upper iterations contribute exponentially less, so precision and effort concentrate where the curtain is bright.
- **Per-pixel hash dither** (`of`). Jittering plane heights per pixel trades banding for cheap noise rather than paying for more samples. (Godot ports use a `fract(sin(dot(...)))` jitter for the same effect.)
- **Horizon fade** (`clamp(rd.y*15.+.4,0.,1.)`). Attenuates — and effectively skips — work where the aurora shouldn't be visible.

Net: a convincing, animated, textureless aurora that runs in real time in a single fragment pass.

---

## 8. Reproduction cheat-sheet — the recipe to copy first

1. Full-screen fragment pass; build a camera ray `(ro, rd)` on a sky dome.
2. Implement `tri`/`tri2`/`triNoise2d` (§4): a 5-octave triangle-noise fBm with per-octave domain warp (`p -= dg/z2`), per-octave rotation (`p *= -m2`), time-rotated warp (`dg *= mm2(time*spd)`), sharpened by `1./pow(rz*29.,1.3)`.
3. `aurora()`: 50 iterations, each intersecting the ray with a plane at height `0.8 + pow(i,1.4)*0.002` via `pt = (h − ro.y)/(rd.y*2. + 0.4)`, sampling `triNoise2d(bpos.zx)`.
4. Color by height: `sin(1. - vec3(2.15,-.5,1.2) + i*0.043)*0.5 + 0.5` (or a green→cyan→magenta gradient texture, §6).
5. Accumulate additively with `exp2(-i*0.065-2.5)` weight and a `mix(avgCol,col2,.5)` vertical smooth; add per-pixel hash dither.
6. Composite over a starfield additively; optional bloom pass.

That yields a real-time aurora with zero textures. For camera fly-through or physically-graded color, graduate to a sphere-bounded volume march or a deposition-model renderer — [03 — physically-based rendering](03-physically-based-rendering.md).

---

## 9. Reading the source — Godot ports and related shaders

Shadertoy blocks scraping, so the most reliable way to read this code as plain text is through the Godot ports that mirror it almost verbatim:

- **[Volumetric Aurora Borealis with Polar Reflection](https://godotshaders.com/shader/volumetric-aurora-borealis-with-polar-reflection/)** (MIT) — a near-direct nimitz port: 360° spherical sky projection, the same `triNoise2d`, a 50-step loop, plus two additions worth stealing — a **polynomial sample stride** (variable step size that grows with distance so curtains trail deep into the sky cheaply) and a **polar/water reflection** below the horizon (`rd.y < 0` → mirror the ray direction, dim to ~60%, distort with more `triNoise2d`).
- **[Aurora Sky shader (Godot port)](https://godotshaders.com/shader/aurora-sky-shader/)** — the Godot mirror of the "Aurora Sky" variant, which adds a horizon/ground and an IQ-style layered background over the nimitz core.
- **[Aurora Borealis (Miskatonic Studios, Godot)](https://godotshaders.com/shader/aurora-borealis/)** (CC0/MIT) — a raymarch + `NoiseTexture` extrusion cousin; this is the one that seeded the Unity port lineage.

Related Shadertoy shaders in the same family:

- **[Aurora Sky (`wfKyzt`)](https://www.shadertoy.com/view/wfKyzt)** — nimitz-derived; adds a horizon/ground and layered background.
- **[The Purple Aurora (`3XsfRr`)](https://www.shadertoy.com/view/3XsfRr)** — a recolor/variant of the nimitz core.
- **[Protean clouds (`3l23Rh`)](https://www.shadertoy.com/view/3l23Rh)** — not an aurora, but nimitz's *domain-warping volumetric template*, and the clearest place to understand the warp idea in isolation before reading it folded into `triNoise2d`.

For porting any of these into a game engine (Unity/Godot/Unreal, world-space box vs. skybox dome, glow/bloom passes), see [06 — tools and engines](06-tools-and-engines.md).

---

## Related docs

- [README — index](README.md)
- [01 — rendering techniques](01-rendering-techniques.md) — the taxonomy this shader anchors (nimitz school vs. volume school).
- [03 — physically-based rendering](03-physically-based-rendering.md) — the upgrade path: real altitude→emission color and volumetric marching.
- [06 — tools and engines](06-tools-and-engines.md) — porting the nimitz core into Godot, Unity, Unreal, and the web.
