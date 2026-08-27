# Simulation & the machine-learning landscape (the driver side)

What produces the aurora's electron-flux *footprint* — the upstream plasma-physics simulation stack (global MHD, particle-in-cell, assimilative mapping, the GLOW emission bridge, the OVATION nowcast) and the ML surrogates that claim to accelerate it — with an honest account of what that machinery is and is not good for. Back to [the index](README.md).

> **Scope.** This doc is the **driver** side: producing the 2D precipitation footprint and understanding the plasma physics behind it. Turning a footprint into pixels is [03-physically-based-rendering.md](03-physically-based-rendering.md); the emission physics itself lives in [04-aurora-physics.md](04-aurora-physics.md). Read this doc for *where the light gets told to appear*, not *how it looks*.

## The one thing to get straight: emission is not MHD

Magnetohydrodynamics treats a plasma as a single electrically-conducting fluid. The ideal-MHD momentum equation

```
ρ(∂v/∂t + v·∇v) = −∇p + J×B
```

is excellent for the **macro/meso-scale** dynamics of the magnetosphere: how the solar wind stresses the field, how convection cells form, where field-aligned (Birkeland) currents close through the ionosphere under `∇·J = 0`. That is genuinely the *driver* of aurora — it decides *where* and *how hard* electrons will eventually rain down.

But the aurora you photograph is **not** an MHD phenomenon. Two later stages break the fluid picture:

1. **Acceleration** of the precipitating electrons is **kinetic**, governed by the collisionless Vlasov equation

   ```
   ∂f/∂t + v·∇f + (q/m)(E + v×B)·∇_v f = 0
   ```

   with the parallel electric field `E∥` doing the work — quasi-static U-shaped potential drops (Knight relation, monoenergetic inverted-V spectra → sharp arcs) and dispersive Alfvén waves (broadband → flickering aurora). MHD has no `f(v)`; it cannot represent an inverted-V.

2. **Emission** is **collisional**: keV electrons excite thermospheric O and N₂, and metastable states decay as photons (557.7 nm green, 630.0 nm red, 427.8 nm blue). Which color radiates where is set by radiative lifetime versus collisional quenching, not by any fluid equation.

So everything in this document — global MHD, PINNs, Fourier neural operators — is, for aurora, **the upstream driver layer at most**. It can hand you a 2D flux footprint or a swirling motion field. It cannot produce a single photon. The photon-producing steps belong to [04-aurora-physics.md](04-aurora-physics.md), and they are what GLOW (below) actually computes.

## The classical driver chain: MHD → precipitation → emission

The physically honest pipeline is a chain of models, each feeding the next, collapsing at the end into the two textures a renderer wants:

```
solar wind / IMF B_z
   → [global MHD: SWMF / BATS-R-US]  convection, currents, tail loading
   → [substorm: magnetotail reconnection → dipolarization → onset]
   → [acceleration: quasi-static + Alfvénic  (kinetic / PIC)]
   → 2D precipitation footprint   ← OVATION Prime gives this empirically
   → [GLOW: precip spectrum → altitude-resolved volume emission rates]
   → render  (doc 03)
```

### Global magnetosphere MHD — SWMF / BATS-R-US

The reference global model is the **Space Weather Modeling Framework (SWMF)** and its MHD core **BATS-R-US** (U. Michigan), which couples the solar corona through the inner magnetosphere to the upper atmosphere. You do not have to run it yourself: NASA's **Community Coordinated Modeling Center (CCMC)** hosts SWMF and many other space-weather models as runs-on-request — [ccmc.gsfc.nasa.gov](https://ccmc.gsfc.nasa.gov). Global MHD gives you the convection pattern and the field-aligned currents; it is weakest exactly where aurora is brightest — the substorm. The **Dungey cycle** that global MHD captures drives slow convection and the *diffuse* aurora, but the bright, dancing *discrete* curtains are **substorm-driven**: tail flux loads, magnetotail reconnection fires, dipolarization injects and accelerates electrons. That reconnection step is turbulent and multi-scale, and it is precisely the regime where both grid MHD and (below) neural surrogates struggle.

General-purpose grid MHD solvers — **PLUTO**, **FLASH**, **FARGO3D** — are not magnetosphere models but appear throughout this landscape as the astrophysical-MHD codes that produce ground-truth snapshots and serve as validation references for the ML work in the next sections.

### PIC — the micro-scale acceleration MHD can't see

Where MHD's fluid closure fails, **particle-in-cell (PIC)** simulations resolve the kinetic electron physics of the acceleration region directly, pushing macro-particles under the Lorentz force and self-consistent fields. PIC is how you actually get an inverted-V or an Alfvénic broadband spectrum out of first principles. It is expensive HPC work and does not scale to a global oval, so in practice it informs the *shape* of precipitation spectra rather than producing a live footprint.

### AMIE and the empirical spine

**AMIE** (Assimilative Mapping of Ionospheric Electrodynamics) inverts distributed ground magnetometer and radar data into ionospheric conductances, currents, and potentials — a data-assimilation product rather than a forward simulation. It, and the ML nowcasts, lean on decades of in-situ mission data: **MMS** ([mms.gsfc.nasa.gov](https://mms.gsfc.nasa.gov)) for reconnection micro-physics, **THEMIS** ([themis.ssl.berkeley.edu](https://themis.ssl.berkeley.edu)) built specifically to *time substorm onset*, and the **Swarm** constellation ([earth.esa.int/eogateway/missions/swarm](https://earth.esa.int/eogateway/missions/swarm)) for field-aligned currents. THEMIS's reason for existing — pinning the substorm-onset sequence — is the empirical anchor of the one MHD problem that genuinely matters for bright aurora.

### The emission bridge — GLOW

None of the above emits light. **GLOW** (Stan Solomon, NCAR) is the piece that does: it takes a *precipitating-electron spectrum* and returns **altitude-resolved volume emission rates** for the auroral/airglow lines — the 557.7 nm and 630.0 nm brightness as a function of height. It is open source: [github.com/NCAR/GLOW](https://github.com/NCAR/GLOW). GLOW is the concrete realization of the "1D altitude → emission" half of the render factorization; it is the physics oracle a hand-tuned altitude LUT is approximating.

### The nowcast you can actually pull — OVATION Prime

For a footprint *today*, you skip the whole MHD chain and pull the empirical product. **OVATION Prime** (NOAA SWPC) is the operational auroral-precipitation nowcast: it outputs the 2D electron-energy-flux map directly — the auroral oval as a texture — from real-time solar-wind input. That is the [aurora 30-minute forecast](https://www.swpc.noaa.gov/products/aurora-30-minute-forecast). A worked example of pulling OVATION flux and rendering it exists: ["Cinematic Visualization of Real-Time Aurora Forecasts Using Houdini"](https://www.researchgate.net/publication/395102174_Cinematic_Visualization_of_Real-Time_Aurora_Forecasts_Using_Houdini) drives Houdini Karma Pyro straight from OVATION. For this project, **OVATION Prime is the pragmatic footprint source**, and GLOW (or a hardcoded band LUT) is the altitude model.

### How the chain fits together

| Model | Regime / what it solves | Scale | Output | Pullable today? |
|---|---|---|---|---|
| **SWMF / BATS-R-US** (via CCMC) | Single-fluid global (ideal/Hall) MHD | Whole magnetosphere | Convection, currents, precipitation drivers | Runs-on-request via [CCMC](https://ccmc.gsfc.nasa.gov) |
| **PLUTO / FLASH / FARGO3D** | General grid MHD | Configurable | Ground-truth MHD snapshots | Open-source codes (validation refs) |
| **PIC** | Kinetic Vlasov–Maxwell | Micro acceleration region | Accelerated electron distributions | Research/HPC only |
| **AMIE** | Assimilative inversion of ground/space data | Ionospheric electrodynamics | Conductances, currents, potentials | Data-assimilation product |
| **GLOW** (NCAR) | Collisional airglow/auroral emission | 1D altitude column | Altitude-resolved 557.7/630 nm VER | [Open source](https://github.com/NCAR/GLOW) |
| **OVATION Prime** (NOAA) | Empirical precipitation nowcast | 2D auroral oval | Electron energy-flux map | [Live product](https://www.swpc.noaa.gov/products/aurora-30-minute-forecast) |

The clean insight — the **Lawlor–Genetti factorization** used by the renderer — is that this whole chain collapses to `(2D precipitation footprint) × (1D altitude → emission/color)`. The driver side of this doc produces the first texture (OVATION, SWMF, or an art-directed fake); GLOW/MSIS produce the second. You never solve Vlasov or MHD *live* to render. See [03-physically-based-rendering.md](03-physically-based-rendering.md) for what happens to those two textures.

## ML surrogates I — NVIDIA PhysicsNeMo-MHD

The most concrete ML-for-MHD artifact you can inspect is NVIDIA's Hugging Face Space, [huggingface.co/spaces/nvidia/PhysicsNeMo-MHD](https://huggingface.co/spaces/nvidia/PhysicsNeMo-MHD) (Docker SDK, `cpu-basic`, paused at time of investigation). It reproduces Rosofsky & Huerta (2023), [*Magnetohydrodynamics with physics-informed neural operators*](https://iopscience.iop.org/article/10.1088/2632-2153/ace30a) (Mach. Learn.: Sci. Technol. **4** 035002). Read it as a **teaching example**, not an aurora tool.

**What it is.** A fast neural **surrogate** for the **2D incompressible MHD equations** on a periodic domain. Given the initial state, it predicts the full space-time evolution in one shot — about **246× faster** than the classical solver (0.15 s vs 37 s) at **<4% L2 error** at Reynolds number Re = 100.

**Architecture.** A 3D **Tensor-Factorized Fourier Neural Operator (TFNO)**: 4 Fourier layers, 8 retained modes, GELU activations, latent width 8, with the spectral weight tensors **CP-decomposed** (TensorLy, rank 0.5) — the "tensor-factorized" part, which shrinks the parameter count of the spectral convolutions. Input is 6 channels (`t`, `x`, `y` coordinate grids plus the `u`, `v`, `A` initial condition); output is 3 channels (`u`, `v`, `A`).

**Physics-informed loss.** A weighted sum of four terms:

```
L = w_data · L_data          (relative Lp vs teacher snapshots)
  + w_pde  · L_PDE           (Fourier spatial derivs + 2nd-order FD time derivs, MSE vs 0)
  + w_div  · L_divergence    (∇·u = 0 incompressibility; ∇·B = 0)
  + w_ic   · L_IC            (initial condition)
```

**The vector-potential trick.** Rather than evolve `B` and fight magnetic monopoles, it evolves the magnetic **vector potential A** with `B = ∇×A`, so `∇·B ≡ 0` **structurally**, to machine precision — the `∇·B = 0` penalty is then near-trivially satisfied. The residual associated with the vector-potential evolution is weighted **1,000,000** in the config, the dominant term.

**Data generation.** Ground truth comes from **Dedalus**, a spectral PDE solver ([dedalus-project.org](https://dedalus-project.org)). Initial conditions are **Gaussian random fields** (RBF kernel mapped to Fourier space for periodicity), made divergence-free: 1000 simulations × 101 timesteps at Re = 100, plus 100 each at Re = 250 and Re = 1000.

**Transfer learning and its ceiling.** The Re = 100 (laminar) model is fine-tuned toward Re = 250 and 1000 (turbulent). It **breaks down at high Re**, where energy migrates into high-wavenumber features the 8 retained Fourier modes cannot represent — the generic failure of spectral surrogates on turbulence.

**Aurora relevance: none, directly.** It is 2D incompressible fluid MHD — no emission, no altitude, no aurora anywhere in it. The only conceivable use here is as a source of **swirling, divergence-free motion fields** — the `u, v` output as an advection field to push a *visual* aurora around. That is an aesthetic borrow, not physics.

## ML surrogates II — the PINN-in-MHD methodology

One level up from that single example is the broader physics-informed-neural-network (PINN) literature for MHD. The pattern is generic: write the governing equations (mass, momentum, energy, induction, `∇·B = 0`) as **residuals evaluated at collocation points**, and minimize them alongside data. The interesting content is in the three places it goes wrong.

### Divergence: soft penalty vs hard vector potential (and the gauge catch)

- **Soft** — add a penalty `λ_div‖∇·B‖²`. Cheap, but trivially minimized by `B = const` and it *leaks divergence exactly at current sheets*, where you most need it clean.
- **Hard** — set `B = ∇×A` from a learned vector potential, giving `∇·B ≡ 0` by construction (what PhysicsNeMo does).

The catch the tidy Space glosses over: **gauge freedom**. `A → A + ∇χ` leaves `B` unchanged, so the optimizer sees flat, degenerate directions and wanders. The fix is a **gauge-fixing loss** (Coulomb `∇·A = 0`, or Weyl). PhysicsNeMo's brute-force `DA_weight = 1e6` is one way of pinning that freedom down.

### Stiffness and the NTK spectral-bias problem

MHD spans Alfvén, viscous, and resistive timescales differing by orders of magnitude — a stiff, multi-scale system that produces "gradient pathology" in training. Analyzed through the **Neural Tangent Kernel**, the spectral spread between the boundary-loss block and the PDE-residual block can exceed **10⁸**. The consequence: the network fits boundaries and low frequencies and **never resolves the current sheets** — the thin structures that matter. Mitigations, roughly in order of sophistication:

- learning-rate annealing and **dynamic NTK weighting** (AW-PINN) to rebalance the loss blocks,
- stepwise initialization,
- **residual-driven adaptive resampling** (IRDR / IDW) to put collocation points where the residual is large,
- optimizer escalation **Adam → L-BFGS → MUON**, where MUON orthogonalizes the gradient onto the Stiefel manifold for relativistic/supersonic stability.

### The 2D → 3D scaling wall

Everything above is 2D. In 3D the collocation volume explodes as `N³·N_t`; high Lundquist/Reynolds number turns the equations into singularly-perturbed convection-diffusion with **razor-thin Hartmann/Shercliff boundary layers** that neural spectral bias smooths away; and **3D turbulent reconnection** (plasmoid chains, flux ropes) is exactly where PINNs **underperform classical grid solvers**. This is not a tuning problem; it is the current frontier, and the open gaps (gauge-equivariant architectures, scalable 3D vector-potential nets, multi-GPU adaptive collocation, hybrid neural-in-solver, long-horizon temporal stability) are unsolved.

### Benchmarks and where PhysicsNeMo sits

Standard test problems are the **Orszag–Tang vortex**, the **Brio–Wu shock tube**, and the **GEM magnetic-reconnection challenge**, validated against **FLASH / PLUTO / FARGO3D** and scored with MSE, relative L2, and **SSIM**. In that landscape PhysicsNeMo sits in the **FNO / PINO row**:

| Family | `∇·B` handling | Typical accuracy | Speedup | Needs teacher data? | 3D-ready? |
|---|---|---|---|---|---|
| Soft-penalty PINN | `λ‖∇·B‖²` | leaks at current sheets | mesh-free | No | Struggles |
| Hard vector-potential PINN | `B = ∇×A` + gauge fix | clean by construction | mesh-free | No | Struggles at high Lundquist |
| **FNO / PINO** (incl. PhysicsNeMo) | via `A` channel | **O(10⁻³–10⁻⁴) L2** (periodic domains) | **24.75×–100×** | **Yes** (teacher snapshots) | 2D-proven, 3D open |

The FNO/PINO row is fast and accurate *in periodic 2D domains* and *requires teacher simulation snapshots* — it accelerates a solver you already have; it does not replace one you don't.

## Does any of this touch aurora? Honestly:

Barely, and never the light. The single closest touchpoint is the **GEM reconnection challenge**: magnetotail reconnection drives dipolarization, which drives substorm onset, which drives the bright **discrete** aurora — so a good, fast reconnection surrogate would be a genuinely useful aurora *driver*. But the same review that surveys these methods says plainly that **PINNs are not production-grade for 3D turbulent reconnection** — the exact regime that matters. And even a perfect reconnection model stops at the electron *distribution*; the aurora's photons come from collisional excitation (GLOW's job), which is not MHD at all. So the ML-for-MHD stack is, for this project, an interesting-but-immature *upstream driver* — at most a faster way to a footprint or a motion field — and not a rendering technology. Do not overclaim it.

## The open niche — a GPU electron-precipitation aurora

There is a real gap worth flagging, and it sits between this doc and the renderer. **No open-source project simulates auroral electron precipitation as GPU particles traveling down field lines and emitting light** *(re-verified against the public literature and code landscape, July 2026 — code search on the distinctive physics terms returns nothing beyond Lawlor derivatives)*. The convincing aurora work all fakes the curtain with noise or precomputed flux (see [01-rendering-techniques.md](01-rendering-techniques.md)); even the physically-grounded reference — Lawlor & Genetti's [*Interactive Volume Rendering of the Aurora on the GPU*](https://www.cs.uaf.edu/~olawlor/2011/aurora_WSCG_2011.pdf), ported public-domain as [olawlor/AuroraRendererUnity](https://github.com/olawlor/AuroraRendererUnity) — uses a *fluid hack* for the horizontal footprint and only its *vertical* deposition profile is real physics (a 1024² texture from particle-scattering against the MSIS density model; higher-energy electrons penetrate deeper).

One precision: *GPU-compute-shader auroras* per se do exist — the gap is specifically the electron-trajectory + physical-deposition combination. The two closest attempts each miss half:

- **[Kvaleya/AuroraRenderer](https://gitlab.com/Kvaleya/aurorarenderer)** (2020, C#/OpenGL 4.5, no license) runs its *entire* pipeline in compute shaders — multiple GPU-Gems-style fluid sims as 2-D array textures driving spline curtains, a quarter-res raymarch, HDR with atmospheric-scattering LUTs — in real time. But it is Lawlor's fluid hack all the way down: no particles, and the vertical color is an artist-set bottom/top ramp, not deposition physics.
- **Sekiguchi, Fujisawa & Mikawa, ["Artist Control for Simulation of Aurora"](https://pbcglab.jp/files/pdf/vcws2017_sekiguchi.pdf)** (VC Workshop 2017, U. Tsukuba) is the closest conceptual match anywhere: CUDA moves ~100k charged particles by the Lorentz force in the curtain plane, then drops them field-aligned through ~100 stochastic collisions whose emission wavelength depends on the atmospheric species hit. But it runs at *seconds per frame* on a GTX 1080, the fall is a vertical random walk rather than dipole `v×B` integration, and no code was released. Its lineage — Kojima et al. (2012, *芸術科学会論文誌* 12(1), Lorentz-force curtain motion), Yoneyama & Kondo (2005, the species/altitude emission model), and Baranoski et al. ("Simulating the Aurora", *J. Vis. Comput. Animat.* 14(1), 2003 — the original CPU Monte-Carlo electron-beam deposition with spectral emission, the academic root Lawlor descends from) — is all closed-source and offline.

The missing renderer would instead **integrate electron trajectories** down the inclined dipole field under the Lorentz force

```
dv/dt = (q/m)(v × B)
```

and **deposit altitude-banded O/N emission** (557.7 green / 630.0 red / 427.8 blue) via an MSIS/GLOW-derived deposition LUT. Every piece exists **separately**:

- **GPU Lorentz integration in a magnetic field** — charged-particle-in-magnetosphere physics sims (["Simulation of charged particles in Earth's magnetosphere / Van Allen belts", arXiv 2403.00778](https://arxiv.org/abs/2403.00778); ALICE magnetic-field GPU propagation, [arXiv 2212.03627](https://arxiv.org/abs/2212.03627)) integrate `dv/dt = q(v×B)` but stop at trajectories, un-rendered.
- **GPU particle scaffolding** to build on — [Marcel-G/webgl-particle-simulation](https://github.com/Marcel-G/webgl-particle-simulation) (Biot–Savart magnetic force per particle, all on GPU), [MauriceGit/Partikel_accelleration_on_GPU](https://github.com/MauriceGit/Partikel_accelleration_on_GPU) (OpenGL 4.3 compute), [piellardj/particles-webgpu](https://github.com/piellardj/particles-webgpu) and [psincf/WebGPU-particles](https://github.com/psincf/WebGPU-particles) (WebGPU storage-buffer ping-pong compute), [mavity/mavity](https://github.com/mavity/mavity) (browser astrophysical particle GPU), and **ShaderVine** (WebGPU editor shipping magnetic-field-visualization and particle-swarm compute demos).
- **The deposition LUT and banding** — GLOW / MSIS for altitude-resolved emission, and Lawlor's public-domain code to build the renderer on. [egavazzi/AURORA.jl](https://github.com/egavazzi/AURORA.jl) — an open-source time-dependent electron-transport model of auroral precipitation (CPU, unrendered) — is an alternative generator for the LUT alongside GLOW.

Nobody visible has **assembled** them into a real-time renderer. That assembly — GPU Lorentz push down a dipole, MSIS/GLOW deposition, altitude-banded oxygen/nitrogen emission — is the open, physically-motivated niche this project is positioned to fill.

## Related docs

- [04-aurora-physics.md](04-aurora-physics.md) — the plasma and emission physics these models are approximating (Dungey cycle, substorms, Knight relation, quenching/lifetime color model).
- [03-physically-based-rendering.md](03-physically-based-rendering.md) — how the 2D footprint × 1D deposition factorization becomes pixels.
- [01-rendering-techniques.md](01-rendering-techniques.md) — the noise-raymarch lineage the open niche would replace with real physics.
- [06-tools-and-engines.md](06-tools-and-engines.md) — Houdini/Blender/engine paths for driving a renderer from an OVATION footprint.
