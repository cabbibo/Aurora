# Aurora Renderers — four GPU methods, one per scene

Four aurora renderers of increasing physical fidelity, each in its own scene
under `Assets/Scenes/`. Everything is built at runtime by a single bootstrap
script per scene (camera, star skybox, ground, bloom post, and the renderer
itself) — just open a scene and press **Play**.

**Units: 1 world unit = 1 km.** Controls in every scene:
**1/2/3 = camera presets (ground observer / satellite / inside the aurora)** ·
RMB-drag look · WASD fly · E/Q up/down · Shift boost · scroll = speed.

The presets are scientific viewpoints: **1** is the all-sky-camera ground view,
**2** is the DMSP/THEMIS-style orbital view of the arc structure from above,
**3** is the sounding-rocket view from ~110-140 km inside the curtains, looking
along the arc to the limb. (In scene 1 the presets deliberately demonstrate
that the 2.5D method has no real 3D position — the aurora looks the same from
everywhere.)

Grounding sources:

- **Main paper:** Li et al. (2025), *Fragmented Aurora-Like Emissions — a
  Visualization of Aurora Aroused Ionospheric Instability Ripples*, JGR Space
  Physics 130, e2025JA034225, doi:10.1029/2025JA034225 (PDF on the Desktop).
- The `aurora/` knowledge base in the project root (rendering-technique survey,
  nimitz deep-dive, Lawlor–Genetti physically-based rendering, aurora physics).

## Scene 1 — `01_HeightPlaneStack` (family A, 2.5D)

Port of **nimitz's "Auroras"** — the most-copied real-time aurora, which is
*not* a volume march: 50 analytic ray∩plane intersections at rising altitudes,
one 2D triangle-noise (`triNoise2d`) sample per plane, additive HDR
accumulation, per-pixel hash dither, time-*rotated* domain warp for the
"breathing" motion. Zero textures, pure ALU.

Scientific upgrade: the artist three-phase-sine ramp is replaced by the
physical altitude→color bands (`AuroraBands` in `Shaders/AuroraCommon.hlsl`).

## Scene 2 — `02_VolumeRaymarch` (family B)

A genuine fixed-step raymarch through the real auroral shell: two concentric
spheres at Earth radius + 90 km and + 300 km. Because the aurora is *purely
emissive* (no absorption/scattering), the volume-rendering equation collapses
to a single additive integral along the ray. Density = Gaussian arc bands ×
counter-scrolled `abs(noiseA − noiseB)` ridge filaments (Theunissen recipe) ×
fine striation, under a large-scale domain warp; curtains lean along the
geomagnetic field (dip-angle tilt). Buys parallax, camera fly-through, and
terrain occlusion via the camera depth texture (dark ridges to the north).
Uniform-work marching, no data-dependent branches (Lawlor's warp-divergence
lesson).

## Scene 3 — `03_FactoredPhysical` (family D — Lawlor–Genetti)

The physically-based factorization:

```
emission(p) = F(uv(p)) × D(E0(uv(p)), altitude(p))
```

- **F — 2D precipitation footprint** (`Resources/FootprintSim.compute`,
  regenerated on the GPU every frame): arc splines + rotating-warp fold growth
  (a procedural stand-in for Lawlor's spline + Stam-fluid "stem sim"). Stores
  energy flux Q and characteristic energy E0. This texture is exactly the slot
  a real **NOAA OVATION Prime** nowcast or **SWMF** MHD run would plug into.
- **D — deposition LUT** (`FactoredAuroraScene.BuildDepositionLUT`, CPU-baked
  once): energy-dependent penetration depth (higher energy → deeper), Chapman
  layer shape, and the lifetime/quenching color model — 557.7 nm O(¹S) green,
  630.0 nm O(¹D) red only above ~200 km, N₂⁺/N₂ violet fringe for hard
  precipitation. Line colors are CIE 1931 → linear sRGB.

Simplifications vs the original paper: fixed-step march instead of JFA
distance-field skipping; parameterized deposition instead of full MSIS/GLOW;
no analytic `erf` airmass term. All three are noted upgrade paths.

## Scene 4 — `04_AuroraRipples_GDI` (the main paper)

Reproduces **Li et al. 2025 "Aurora Ripples"** with a live compute-shader
plasma sim (`Resources/GDISim.compute`): a reduced two-field electrostatic
E×B model of the **Gradient Drift Instability** (Gondarenko & Guzdar lineage) —
variable-coefficient Poisson (Jacobi) + semi-Lagrangian advection at 512².

Paper-faithful behavior:

| Paper finding | In the scene |
|---|---|
| Ripples appear only while the arc **retreats** from max expansion | scripted keogram timeline; GDI driver V_L switches on at retreat |
| Growth rate γ₀ = V_L / L (Eq. 1), 0.25–2.9 s⁻¹ | emerges from the model; live readout in the overlay |
| Gap spacing 4–5 km | seeded mode λ = 4.5 km at the arc edge |
| Green-only 557.7 nm, no 630.0 nm red | ripples render with the green line only |
| Low E-region sheet, no field-aligned extension | thin Chapman layer at ~105 km, sampled without the dip lean (the arc itself keeps full field-aligned curtains + full color bands) |
| Drift 1–2 km/s along the arc | `alongArcDrift` advection term |
| Poleward edge of a strong (~40 km wide) arc | gated to the poleward side; arcSigma = 14 km |

Honest scope: this is a qualitative demonstrator of the paper's mechanism, not
their PIC simulation. The `driveSign` inspector field flips the unstable edge
if needed.

## Scene 5 — `05_FirstPrinciples` (Monte-Carlo electron precipitation)

The "open niche" flagged in `aurora/01-rendering-techniques.md`: a GPU renderer
that actually integrates electron trajectories down the geomagnetic field and
deposits altitude-banded emission — no noise curtain, no color ramp, no
factorization. Every visible property emerges from simulated physics:

1. **Electrons** — Maxwellian flux spectrum (Gamma(2) sampling around a
   characteristic energy E₀), loss-cone pitch angles, ~131k particles/frame,
   injected at 380 km over a drifting procedural arc footprint.
2. **Transport** — guiding-center descent along a **real dipole B field**
   oriented for the site's magnetic latitude (65.7°N → dip 77.3°, from
   tan I = 2 tan λ). The curtain's field-aligned lean and vertical ray
   structure *emerge* from the field geometry. Magnetic mirroring via the
   sin²α/B invariant; Highland-type Monte-Carlo multiple scattering applied to
   **pitch angle only** (gyroradius ~ meters ⇒ cross-field transport is
   physically suppressed).
3. **Energy deposition** — continuous-slowing-down (CSDA) against an MSIS-fit
   N₂/O₂/O atmosphere, using the Rees electron range
   R(E) = 4.3×10⁻⁷ + 5.36×10⁻⁶ E^1.67 g/cm²; atomic adds into a 192×128×192
   volume (256×320×256 km).
4. **Photochemistry (time-integrated, per voxel)** — energy → ion pairs
   (35 eV/pair) → excitation partitioned by species electron count; then
   steady-state-free integration with exact exponential updates:
   O(¹S) A = 1.35 s⁻¹ (557.7 nm, quenched by O₂/O below ~100 km);
   O(¹D) A = 0.0093 s⁻¹ (630.0/636.4 nm, k(N₂)=2.3×10⁻¹¹,
   k(O₂)=3.2×10⁻¹¹ cm³/s ⇒ quenched below ~200 km); ¹S→¹D radiative cascade;
   prompt N₂⁺ 427.8 nm and N₂ 1PG lower border.
   **The 110 s O(¹D) lifetime makes the red top lag the drifting curtain by
   minutes — a real metastable afterglow almost never rendered.**
5. **Rendering** — plain additive raymarch of the resulting 3D emission volume.

Try the E₀ slider: soft ~1 keV → tall red-topped curtains; hard 10+ keV → low,
sharp green with a violet/N₂ lower border. Declared approximations: CSDA (no
straggling), analytic MSIS fit, literature-typical excitation yields per ion
pair, tuned absolute brightness normalization.

**Globe view (preset 2):** scene 5 has no flat ground plane — the ground is an
analytic **ray-traced Earth** (`PlanetImpostor.shader`: R = 6371 km sphere,
moonlit night side, polar cap, limb-atmosphere glow), so the horizon curves
correctly from the ground and from ~11,000 km you see the whole night-side
disk. A **climatological auroral oval** (OVATION-style context, green band +
red poleward rim at 24.3° magnetic colatitude with folded arc structure) rings
the geomagnetic pole; the Monte-Carlo simulation domain is the bright segment
sitting on it. The oval fades out below ~300 km camera altitude so it never
doubles as fake sky from the ground. All five aurora shaders also clamp their
march at the planet limb, so no shell segment ever shows through the Earth.

## Scene 6 — `06_FullAtmosphere` (whole-globe physical atmosphere, quality-first)

Not an aurora scene — the atmosphere itself, done as honest transport with
**no LUTs and no sky textures** (`PhysicalAtmosphere.shader`). Brute-force
Nishita-style volumetric single scattering: for every sample along the view
ray, a second ray is marched to the sun through the atmosphere, so the blue
sky, red sunsets, the day/night **terminator**, the thin sunset ring around
the dark limb, and blue twilight all *emerge* from the integral. Coefficients
from Hillaire 2020:

- **Rayleigh** β = (5.802, 13.558, 33.1)×10⁻³ /km, H = 8 km
- **Mie** 3.996×10⁻³ /km scatter + 4.44×10⁻⁴ /km absorption, H = 1.2 km,
  Cornette-Shanks phase g = 0.8
- **Ozone** absorption tent centered 25 km (keeps twilight blue)
- Per-sample planet shadow → terminator; surface radiance × transmittance →
  aerial perspective for free
- Composited `Blend One SrcAlpha` with α = mean transmittance, so the star
  field behind is physically attenuated

Rays fast-forward analytically to the 100-km atmosphere shell (empty space
costs nothing), and the same math works from the ground (preset 1: a real
sky), ISS altitude (preset 3: the limb shot), and full-disk orbit (preset 2).
**Arrow keys move the sun**; sun just below the horizon from the ISS preset
gives the sunrise-ring-on-the-limb photo. Quality knobs (view/light steps) are
meant to be cranked — this scene is deliberately not real-time-optimized.
Declared approximations: single scattering + a constant isotropic
multiple-scatter uplift; Bruneton/Hillaire LUT multiple scattering is the
flagged upgrade path.

## File map

```
Assets/AuroraMethods/
  Shaders/AuroraCommon.hlsl      shared noise + spectral emission model
  Shaders/StarSkybox.shader      night sky (stars, Milky Way, 557.7 nm airglow)
  Shaders/AuroraHeightPlanes.shader   method 1
  Shaders/AuroraVolumeRaymarch.shader method 2
  Shaders/AuroraFactored.shader       method 3
  Shaders/AuroraRipples.shader        method 4
  Shaders/AuroraFirstPrinciples.shader method 5 (volume raymarcher)
  Shaders/PlanetImpostor.shader        scene 5 analytic Earth + context oval
  Shaders/PhysicalAtmosphere.shader    method 6 whole-globe scattering
  Resources/FootprintSim.compute      method 3 footprint generator
  Resources/GDISim.compute            method 4 GDI plasma sim
  Resources/ElectronPrecip.compute    method 5 Monte-Carlo transport + chemistry
  Scripts/AuroraCommon.cs        fly camera, environment builder, overlay
  Scripts/*Scene.cs              one bootstrap per scene
```
