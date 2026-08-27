# 03 — Physically-Based Rendering: the Lawlor–Genetti factored aurora

This doc is the deep-dive on the *one* genuinely physics-grounded real-time aurora renderer — Lawlor & Genetti's GPU volume renderer — and its two living descendants (Lawlor's own public-domain Unity/WebGL port and Toni Sagristà's Gaia Sky re-implementation). It is the "do it properly" counterpart to the cheap procedural school covered in [02-nimitz-deep-dive.md](02-nimitz-deep-dive.md). See [the index](README.md) for the whole set.

Everything here descends from one paper. Almost nobody else ships a physically-motivated real-time aurora; the rest of the field fakes the curtain with art-directed noise. This is the exception worth studying, because it is the only lineage where the *color*, the *altitude banding*, and the *shape of the emission along the ray* come from atmospheric physics rather than a tuned gradient.

---

## 1. The paper and its physical model

**Orion Sky Lawlor & Jon Genetti, "Interactive Volume Rendering of the Aurora on the GPU" (WSCG 2011).**

- Paper PDFs: [lawlor_aurora_2010.pdf](https://www.cs.uaf.edu/~olawlor/papers/2010/aurora/lawlor_aurora_2010.pdf) · [aurora_WSCG_2011.pdf](https://www.cs.uaf.edu/~olawlor/2011/aurora_WSCG_2011.pdf)
- Slides summary: [slidetodoc](https://slidetodoc.com/interactive-volume-rendering-aurora-on-the-gpu-orion/)

The physical model they render is the real thing, not a metaphor. The aurora is treated as **sheets of electrons — 1–20 keV, carrying millions of amps — streaming down Earth's inclined magnetic dipole field lines into the thermosphere**, where they collide with neutral oxygen and nitrogen and excite the emissions we see. The luminous volume spans roughly **50–500 km altitude**. Because the electrons follow field lines, the curtains are near-vertical sheets whose *horizontal* placement is set by where precipitation lands and whose *vertical* structure is set by how deep electrons of a given energy penetrate before depositing their energy. That separation — horizontal placement vs. vertical deposition — is the seam the whole method exploits.

For the upstream physics that produces those electron sheets (reconnection, the Dungey cycle, substorm injection, the Knight relation, Alfvénic vs. quasi-static acceleration) see [04-aurora-physics.md](04-aurora-physics.md). This renderer takes the *output* of that chain — a precipitation footprint and an energy spectrum — as its input.

---

## 2. The key idea — factoring 3D emission into 2D × 1D

This is the insight the entire method turns on, and it is the single idea worth taking away even if you build nothing else here.

Instead of storing a 3D voxel volume of emission, Lawlor & Genetti **factor the 3D emission field into a 2D horizontal electron-flux "footprint" multiplied by a 1D height-dependent energy-deposition function**:

```
emission(p)  =  F( uv(p) )  ×  D( E(uv(p)), altitude(p) )
                └─ 2D footprint ─┘   └── 1D vertical deposition ──┘
```

where `uv(p)` projects a 3D march position `p` down onto the horizontal footprint, `F` is the electron flux landing there, `E` is the characteristic electron energy there, and `D` maps (energy, altitude) to emission per unit flux. The two factors are stored as two textures:

**The footprint — a 16384² polar-coordinate texture.** This is *where and how hard* electrons rain down. Footprints begin life as **hand-authored splines** for the large-scale arc shape, then are pushed through a **fluid / "stem" simulator** that grows the realistic tightly-folded curtain filaments (see §8 for the fluid physics). This half is phenomenological — a plausible fake for the precipitation pattern — with a full HPC precipitation simulation flagged as the intended upgrade path. In a production pipeline this texture is exactly what a real flux map (OVATION Prime, SWMF) would replace; see §9 and [05-simulation-and-ml.md](05-simulation-and-ml.md).

**The deposition function — a 1024² texture.** This is *how a given electron energy distributes its emission over altitude*, and it is the genuinely physical half. It is **computed from particle-scattering physics run against the MSIS upper-atmosphere density model** — i.e. how far a keV electron travels through the modeled neutral density before it has deposited its energy. Because one axis is electron energy and the other is altitude, it is a 2D (1024²) LUT rather than a 1D ramp, and it encodes the load-bearing fact that **higher-energy electrons penetrate deeper (to lower altitude)**. At render time you sample the footprint at `uv(p)`, read its flux and characteristic energy, and *stretch that footprint vertically* through `D` to reconstruct the full 3D banded curtain.

**Why factoring beats a 3D voxel volume.** A 3D volume at the horizontal resolution the footprint actually needs is hopeless: 16384² is 2.7×10⁸ texels in 2D; the corresponding 16384³ voxel grid would be ~4.4×10¹² voxels, almost all of it empty sky. Factoring stores the fine horizontal structure *once* at enormous resolution (16384²) and the vertical profile *once* (1024²), then reconstructs the 3D field on the fly per sample. This is tractable in GPU memory, and it matches the physics: the vertical profile really is (to first order) separable from horizontal position, because it is set by deposition physics that depend on energy and altitude, not on *where* the curtain is. Lawlor counts the factorization as a straight **2× speedup** on top of the memory win. It is also why the deposition texture can be shared across the whole sky while the footprint carries all the art.

---

## 3. Purely-emissive: the rendering equation collapses

An aurora emits light; it does not appreciably absorb or scatter its own light. That one physical fact enormously simplifies the math. In Lawlor's words:

> "an auroral display is emissive… the isotropic emissions, and lack of absorption and scattering, simplifies Kajiya's rendering equation into a single integral along the path of the ray."

The general volume-rendering integral carries a transmittance term `T(s) = exp(−∫ σ_t dt)` weighting emission and in-scattering along the ray. With no absorption and no scattering, `σ_t = 0`, so `T ≡ 1`, in-scattering vanishes, and the whole thing collapses to a plain **additive integral of emission along the ray**:

```
L(ray) = ∫ ε(s) ds        // ε(s) = F(uv(p)) · D(E, altitude) · spectralColor
```

No front-to-back ordering, no occlusion between samples, no `α` compositing — every sample simply *adds*. This is why every aurora renderer, from the cheapest nimitz shader up to this one, blends additively. It is also why order-independence holds and the non-recursive raytracer of §5 is legitimate.

**Accumulate in linear HDR, convert to sRGB once at the very end.** Thousands of dim additive samples must be summed in high-precision linear floating point or they band. The gamma conversion is deferred to a single final step per pixel:

```glsl
float brightness = length(color);
return color * pow(brightness, 1.0/2.2 - 1.0);   // linear-HDR → sRGB, applied once
```

---

## 4. Spectral color, done from the physics

The nimitz school picks aurora color from a tuned RGB gradient that *looks* right (green low, magenta high) — see [02-nimitz-deep-dive.md](02-nimitz-deep-dive.md). Lawlor & Genetti instead start from the actual **isolated spectral emission peaks**, convert each **peak → CIE XYZ → linear sRGB** using the **Baranoski et al. method**, and sum the resulting linear colors in HDR (per §3). The color is therefore a consequence of *which transitions radiate at which altitude*, not an artist's ramp.

The emission lines, their carriers, and their altitudes — the numbers you would hard-code, and the reason each sits where it does:

| Emission | Wavelength | Species / transition | Altitude | Radiative lifetime | Why it lives there |
|---|---|---|---|---|---|
| **Green** | **557.7 nm** | atomic oxygen O(¹S → ¹D) | ~100–150 km | **~0.7 s** | Short lifetime → radiates before it is collisionally quenched even in denser air; the dominant, brightest band. |
| **Red** | **630.0 nm** (and 636.4) | atomic oxygen O(¹D → ³P), metastable | ~200–400 km | **~110 s** | Very long lifetime → survives to radiate *only* high up where air is thin enough that collisions don't quench the excited state first. This is why intense aurora is green with red tops. |
| **Blue / violet** | **427.8 nm** | ionized molecular nitrogen N₂⁺ (First Negative) | < ~100 km | prompt | Fast, low-altitude; the high-energy / sunlit-curtain blue. |
| **Red / pink lower border** | ~650–680 nm | **neutral** molecular nitrogen N₂ (First Positive) | < ~100 km | prompt | The magenta fringe hugging the bottom edge of active curtains. Note: neutral N₂, *not* N₂⁺ (a common mislabel). |

The physically-correct vertical order is therefore **violet/blue at the bottom → green in the middle → red on top**, and it falls out of the model for free: the footprint × deposition stretch places emission at the right altitude, and the deposition energy-axis places higher-energy (deeper-penetrating) electrons lower down. Lawlor summarizes the visible result as: *"on short timescales, the upper layers of the aurora are green, while the lower layers have a purple tinge."*

The single load-bearing physical idea behind the whole table is **metastable lifetime vs. collisional quenching**: O(¹D)'s 110 s lifetime cannot compete with collisions below ~200 km, so red is banished to the high, thin air; O(¹S)'s 0.7 s wins down to ~100 km. Combine that with energy-sorted penetration depth and you have derived the aurora's entire color-vs-altitude structure. This quenching/lifetime logic *is* the render color model — for the full derivation and the volume-emission-rate figures (green VER peak ~668 R, red ~2630 R), see [04-aurora-physics.md](04-aurora-physics.md).

---

## 5. GPU acceleration — and two counter-intuitive findings

Rendering a planet-scale, mostly-empty volume in real time needs aggressive empty-space skipping and a couple of tricks that run against GPU intuition.

**Distance-field empty-space skipping (JFA + Proximity Clouds).** The curtain footprint is preprocessed into a 2D distance field using the **Jump Flooding Algorithm (JFA)**, stored as a texture, and marched with the classic **Proximity Clouds** scheme: the step length is read from the distance field, so the ray takes **~2 km steps inside a curtain and leaps up to ~1000 km through empty sky** — never stepping *over* a curtain, because the field guarantees the step never exceeds the distance to the nearest one. This is worth about **+350% (a 3.5× speedup)** over naïve fixed-step marching and is what makes a full-sky volume real-time.

**Counter-intuitive finding #1 — branching to skip empty space is *slower*.** The obvious optimization, `if (d < ε) aurora += sample();`, ran **up to 7× slower** than sampling everywhere and letting the distance field control the step size. The cause is **GPU warp divergence**: when neighboring pixels in a warp take different branches, the hardware serializes both paths, so a data-dependent branch across 32 lanes costs more than just doing the (cheap) uniform work. The general lesson for anyone raymarching on a GPU: **prefer uniform work with a variable step size over data-dependent branches.**

**Counter-intuitive finding #2 — replace a whole raymarch with a closed-form integral.** The night-sky airmass/haze *under* the aurora needs the integral `A = ∫ e^(−z(t)/H) dt` along the ray (z = height, H = scale height), which has no closed form. Rather than a second raymarch, they **approximate the exponent as a quadratic in t**, which turns the integrand into a Gaussian whose integral is the **error function `erf`** — evaluated exactly, using the **Winitzki approximation** of `erf` because GLSL has no built-in one. One closed-form evaluation replaces an entire inner march.

**A non-recursive raytracer** with an explicit, fixed compositing order (legitimate because §3 made the integral order-independent) contributes another ~3×.

**Performance.** The compounded speedups — **2× (factorization) × ~100× (GPU vs. CPU) × 3× (non-recursive raytracer) × 3.5× (distance field)** — took the renderer from **~10 minutes/frame** on CPU to real-time: **20–80 fps at 1080p on a single GPU** (60 fps at 720p on a 2011-era GeForce GTX 280), scaling to **30 fps at 8400×4200 across ten GPUs on a powerwall**.

---

## 6. The public-domain port — olawlor/AuroraRendererUnity

Lawlor open-sourced a running implementation you can build on today, released into the **public domain (Unlicense)**:

- **[olawlor/AuroraRendererUnity](https://github.com/olawlor/AuroraRendererUnity)** — Genetti's datasets plus the volume renderer, with Lawlor's **2013 GLSL → 2019 HLSL/Unity port**. Runs on **desktop, WebGL, and the HTC Vive** (VR). ~12 stars.
- **Live WebGL demo:** [lawlor.cs.uaf.edu/~olawlor/2019/AuroraRendererWebGL](http://lawlor.cs.uaf.edu/~olawlor/2019/AuroraRendererWebGL/) — the fastest way to see the factored model running in a browser.
- **The 2005 CPU fluid-dynamics ancestor:** [cs.uaf.edu/~olawlor/projects/2005/aurora](https://www.cs.uaf.edu/~olawlor/projects/2005/aurora/) — the pre-GPU version, where the fluid-sim footprint idea (§8) originates.

Because it is public domain and already factored the right way, this repo — not any of the noise shaders — is the correct starting point if physical accuracy matters and you intend to feed a real flux map.

---

## 7. The modern re-implementation — Toni Sagristà / Gaia Sky

**[Toni Sagristà, "Rendering volume aurorae and nebulae" (2024)](https://tonisagrista.com/blog/2024/rendering-aurorae-nebulae/)** re-implements the Lawlor–Genetti factorization inside the live **Gaia Sky** astronomy visualizer (OpenGL/GLSL), and its engineering choices are the cleanest modern reference for building this:

- **Flipped / inward-facing sphere shell** as the bounding geometry — you render the *back* faces so the volume surrounds the camera, with **ray–sphere intersection** giving clean entry/exit distances for the march.
- **Footprint stored as a cubemap** rather than a single 16384² polar texture — this **kills the polar seam / singularity** that a lat-long or polar-coordinate footprint suffers at the pole.
- **A 2D SDF derived from the footprint** for the same empty-space skipping as Lawlor's distance field.
- **A `uv(p)` projection** mapping each 3D march position down to the 2D footprint (the `uv(p)` of §2's equation), followed by the **physically-motivated vertical electron-deposition stretch**.
- **A ghost guard:** when the camera sits inside the volume, a naïve march also samples *behind* the ray origin and produces a mirror-image ghost. Sagristà rejects those samples with `if (dot(rayDir, p) > 0.0)` so only geometry ahead of the ray contributes.
- Colors are driven from a **JSON descriptor**; full per-altitude oxygen/nitrogen spectral coloring is flagged as future work (i.e. it has the geometry and factorization right but has not yet pushed the §4 spectral model as far as the original).

If you want to *read* a from-scratch, well-explained factored renderer, Sagristà's write-up is the one; if you want *runnable public-domain code*, use Lawlor's repo (§6).

---

## 8. Motion — fluid drapery vs. the real-time fake

The characteristic tightly-folded "drapery" of an active curtain is a **fluid instability**, and Lawlor & Genetti simulate it as such (offline / precompute quality): the curtain footprint is a hand-animated 2D spline whose small-scale fold complexity is grown by a **2D Stam-style stable-fluids advection** solving a **Kelvin–Helmholtz shear instability** along the curtain's flux center, with a **multigrid Poisson solver** for the pressure projection. The turbulence of that shear layer *is* what produces the folds — this is the "stem simulator" that generates the 16384² footprint's filaments in §2, and it is the same idea as the 2D fluid solver in Steven Wittens' web aurora (NeverSeenTheSky) and the 2005 CPU ancestor.

Real-time procedural shaders cannot afford a fluid solve per frame, so they **fake the folding motion with a time-rotated domain warp** — nimitz rotates the warp gradient by time inside the fBm octave loop so the folds swirl rather than translate. That fake, and why it reads as "breathing" motion, is dissected in [02-nimitz-deep-dive.md](02-nimitz-deep-dive.md). The trade is exactly offline-fidelity fluid folds vs. cheap-but-convincing procedural swirl.

A middle path used by driver-fed pipelines: advect the footprint with an externally-supplied velocity field (e.g. an MHD or FNO surrogate's divergence-free flow) instead of solving the fluid yourself — see the driver-field discussion in [05-simulation-and-ml.md](05-simulation-and-ml.md).

---

## 9. How to build a factored PBS aurora — checklist

Putting the pieces together, in the order you would implement them:

1. **Bounding geometry & ray setup.** An inward-facing sphere shell (Sagristà) or two concentric spheres for the ~50–500 km auroral layer; ray–sphere intersect for `start`/`end`. Add the `dot(rayDir, p) > 0` ghost guard for cameras inside the volume.
2. **The footprint texture `F(uv)`** — the 2D horizontal electron-flux map. *Fake it* with splines + a Stam fluid "stem" sim (Lawlor), or *feed the real thing*: a NOAA **[OVATION Prime](https://www.swpc.noaa.gov/products/aurora-30-minute-forecast)** nowcast or an **[SWMF](https://ccmc.gsfc.nasa.gov)** run gives an actual 2D precipitation footprint. Store as a cubemap to avoid pole seams. Provenance and pipeline in [05-simulation-and-ml.md](05-simulation-and-ml.md).
3. **The deposition LUT `D(energy, altitude)`** — the 1D-in-altitude vertical profile. *Hard-code* the §4 band table (557.7 / 630 / 427.8 nm at their altitudes), or *compute it properly* with **[GLOW (NCAR)](https://github.com/NCAR/GLOW)**, which turns a precipitating-electron spectrum into altitude-resolved 557.7/630 nm volume emission rates. The physical justification for every number lives in [04-aurora-physics.md](04-aurora-physics.md).
4. **Per-sample emission** `ε = F(uv(p)) · D(E, altitude(p)) · spectralColor`, with `spectralColor` from **peak → CIE XYZ → linear sRGB** (Baranoski).
5. **March additively in linear HDR** (§3 — purely emissive, no compositing order), stepping via a **JFA distance field + Proximity Clouds** off the footprint. Keep the step **uniform-work / variable-length**, not branched (§5).
6. **Analytic atmosphere** for the haze under the curtain — the `erf`/Winitzki closed form, not a second march.
7. **Tone-map once** at the end: `color * pow(length(color), 1/2.2 − 1)`. Optional reduced-res bloom pass for glow.

The whole heavy physics chain thus reduces to **two textures** — a 2D flux footprint and a 1D-in-altitude deposition LUT. You never solve Vlasov or MHD live to render; you solve them (or fake them) *offline* to bake those two textures. That is the Lawlor–Genetti factorization in one sentence, and it is why this is the aurora renderer worth grounding in physics.

For the cheap procedural alternative when physical accuracy is *not* the goal, see [02-nimitz-deep-dive.md](02-nimitz-deep-dive.md).

---

## Related docs

- [README.md](README.md) — index of the knowledge base.
- [02-nimitz-deep-dive.md](02-nimitz-deep-dive.md) — the cheap, procedural, physically-fake alternative (triangle-noise height-plane stack, rotating-warp motion).
- [04-aurora-physics.md](04-aurora-physics.md) — why the emission numbers are what they are: quenching, metastable lifetimes, energy-vs-penetration, the upstream space-weather chain.
- [05-simulation-and-ml.md](05-simulation-and-ml.md) — where a *real* flux footprint comes from (OVATION Prime, SWMF, GLOW) and ML surrogates for the driver fields.
- [01-rendering-techniques.md](01-rendering-techniques.md) — the broader map of aurora rendering approaches this fits into.
