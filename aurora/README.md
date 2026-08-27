# Aurora — GPU simulation knowledge base

A deep, multi-document reference on **how the aurora borealis is simulated and
rendered on the GPU** — the shader techniques, the physically-based renderers,
the underlying space-physics, and the MHD/ML modeling that feeds them. Built for
the **aurora** R&D thread of *Breiðanes smiðja studiolab* (a real aurora-visible
site at ~65.7°N in north Iceland), to decide and guide what we actually build.

**Provenance.** Synthesised from web research across GitHub, Shadertoy, YouTube,
and technical blogs (three research sweeps), plus a physics chain write-up and an
investigation of NVIDIA's PhysicsNeMo-MHD and a PINN-in-MHD literature review. The
raw research is preserved verbatim under [`sources/`](sources/) so every claim is
traceable; the numbered docs are the synthesis.

---

## TL;DR — the landscape

Almost everything in the wild is one of **four families**, which cluster into two
"lineages": **A. raymarched volumetric emission** (physically-honest) and **B.
curtain-mesh + panning noise** (the VFX-artist shortcut).

| Family | What it is | Cost | Physical? | Lineage |
|---|---|---|---|---|
| **Procedural height-plane stack** | Screen-space; per pixel, ~50 stacked ray-plane hits sampling 2D noise, additive | Very cheap | No | A |
| **Volume-bounded raymarch** | March a real 3D bound (box or sphere shell), sample noise, additive | Medium | Loosely | A |
| **Curtain mesh / ribbon + panning noise** | Displaced plane/ribbon, scrolled layered noise, gradient color, bloom | Cheapest | No | B |
| **Physically-based factored volume** | 2D electron-flux map × 1D altitude-deposition function, distance-field accelerated | Heavy precompute | **Yes** | A |

The most-copied aurora on the internet — **nimitz's "Auroras"** — is the first row,
and it is a *2.5D height-plane stack, not a true volume march* (a persistent
misconception; see [02](02-nimitz-deep-dive.md)). The one genuinely physics-grounded
real-time renderer is **Lawlor & Genetti** (the fourth row; see [03](03-physically-based-rendering.md)).

## The unifying idea — how the aurora factors

The entire physical chain collapses, for rendering, into a **product of two textures**:

```
     3D aurora emission  ≈   2D precipitation footprint   ×   1D altitude → emission/color
                              (where + how hard electrons     (green ~100–150 km, red >200 km,
                               rain down — the "driver")        violet fringe — the "color")
```

This is the **Lawlor–Genetti factorization**. It means you never have to solve the
plasma physics live to render a convincing, physically-correct aurora — the heavy
[physics](04-aurora-physics.md) and [MHD/ML driver models](05-simulation-and-ml.md)
only need to produce the 2D footprint, and the [renderer](03-physically-based-rendering.md)
turns it into pixels. The left factor is where the "real vs faked" decision lives.

## The one decision that determines everything

Where does the **2D flux footprint** come from?

- **Faked** — a noise/fluid field (nimitz's triangle-noise, Theunissen's
  `abs(a−b)`, or a stable-fluids sim). Gorgeous, real-time, trivial. Not real.
- **Real** — driven by data or physics: NOAA **OVATION Prime** nowcast, or a
  magnetosphere **MHD** model, optionally through **GLOW** for true emission bands.

Everything else — color ramp, glow, motion, compositing — is *shared* between the
two. This single choice is the whole difference between a **beautiful sky** and a
**space-weather visualizer**.

**Recommendation for this project:** start from **nimitz** ([02](02-nimitz-deep-dive.md))
to get a real-time aurora over the Breiðanes terrain quickly, architected around the
factorization so the faked footprint can later be swapped for an **OVATION/GLOW**
feed ([05](05-simulation-and-ml.md)) — turning a beauty shot into a live visualizer
of the sky actually overhead. There is also a genuinely **open niche** (no known
open-source implementation; re-verified July 2026): a GPU compute-shader aurora
that traces electrons down the dipole field and deposits altitude-banded O/N
emission — the pieces all exist separately.

---

## Documents

| # | Document | What's in it |
|---|---|---|
| — | **[README](README.md)** | This index, the landscape, the decision |
| 01 | **[Rendering techniques](01-rendering-techniques.md)** | The four families, the shared 6-step anatomy, noise recipes, the decision/tradeoff table |
| 02 | **[The nimitz shader — deep dive](02-nimitz-deep-dive.md)** | Annotated GLSL of "Auroras": height-plane stack, `triNoise2d`, time-rotated warp, color ramp — the "copy this first" doc |
| 03 | **[Physically-based rendering](03-physically-based-rendering.md)** | Lawlor–Genetti factored volume, MSIS deposition, spectral color, distance-field acceleration, Gaia Sky re-implementation |
| 04 | **[Aurora physics](04-aurora-physics.md)** | Solar wind → magnetosphere → substorm → acceleration → emission; why the color bands by altitude |
| 05 | **[Simulation & ML](05-simulation-and-ml.md)** | SWMF/GLOW/OVATION, PIC, PhysicsNeMo-MHD, PINN-in-MHD; the driver layer, honestly appraised |
| 06 | **[Tools & engines](06-tools-and-engines.md)** | Per-tool guide: Shadertoy/GLSL, Unity, Unreal, Blender, Houdini, web/three.js/WebGPU |
| 07 | **[Resources](07-resources.md)** | The full annotated link index — every shader, repo, video, paper, model |

**Raw research** ([`sources/`](sources/)): [Shadertoy/demoscene](sources/01-shadertoy-demoscene.md) ·
[GitHub/engines](sources/02-github-engines.md) · [YouTube/DCC](sources/03-youtube-dcc.md) ·
[Physics/MHD](sources/04-physics-and-mhd.md).

## Reading paths

- **"A beautiful real-time sky, soon"** → [02](02-nimitz-deep-dive.md) → [01](01-rendering-techniques.md) → [06](06-tools-and-engines.md)
- **"Physically grounded / data-driven"** → [04](04-aurora-physics.md) → [03](03-physically-based-rendering.md) → [05](05-simulation-and-ml.md)
- **"Just the science"** → [04](04-aurora-physics.md) → [05](05-simulation-and-ml.md)
- **"Where do I click?"** → [07](07-resources.md)
