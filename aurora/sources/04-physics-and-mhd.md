# Source — Aurora physics chain + MHD/PINN modeling notes (raw)

> Composite source: (a) the project's own physics chain write-up, (b) technical
> corrections/additions, (c) the NVIDIA PhysicsNeMo-MHD HF Space investigation,
> (d) the "PINN in MHD" literature review. Feeds docs 04 and 05.

---

## A. The physics chain (as drafted in the project)

### solar wind → magnetosphere coupling
- kinetic energy of solar-wind plasma transfers to Earth's magnetosphere
- interplanetary magnetic field (IMF) `B_z` component turns southward
- magnetic reconnection at the dayside magnetopause
- open field lines dragged to the nightside magnetotail
- the **Dungey cycle** drives large-scale convective flow

### particle acceleration & electrodynamics
- **Birkeland field-aligned currents** bridge magnetosphere and ionosphere
- current continuity `∇·J = 0` dictates current closure in the lower conductive ionosphere
- electrons accelerate downward via parallel electric fields `E∥`
- collisionless plasma distribution governed by the **Vlasov equation**:

  `∂f/∂t + v·∇f + (q/m)(E + v×B)·∇_v f = 0`

- Alfvén-wave dispersion in the auroral acceleration region provides transient stochastic acceleration
- quasi-static U-shaped potential drops form at ~1–2 Earth-radii altitude

### atmospheric collisions & photon emission
- precipitating keV electrons collide with the neutral thermosphere
- excitation of oxygen and nitrogen: `O + e⁻ → O* + e⁻`
- decay emits discrete photons:
  - **557.7 nm green** from `O(¹S)`
  - **630.0 nm red** from `O(¹D)`
  - **blue/red bands** from `N₂⁺`

### state-of-the-art simulation & modeling
- coupled global MHD models for meso/macro-scale dynamics
- **Space Weather Modeling Framework (SWMF)** links solar corona to upper atmosphere — https://ccmc.gsfc.nasa.gov
- ideal-MHD momentum equation: `ρ(∂v/∂t + v·∇v) = −∇p + J×B`
- **particle-in-cell (PIC)** simulations resolve micro-scale electron kinetic physics in the acceleration zone
- **AMIE** (Assimilative Mapping of Ionospheric Electrodynamics) uses distributed ground radar + magnetometer data
- **PINNs** solve inverse problems for non-uniform ionospheric conductances
- ML surrogate models replace MHD computations for real-time nowcasting
- deep neural networks trained on multi-mission empirical data
- missions: **MMS** (Magnetospheric Multiscale), **THEMIS** (Time History of Events and Macroscale Interactions during Substorms), **Swarm** satellite constellation

## B. Technical corrections & additions to the chain

1. **Energy transfer is electromagnetic, not principally kinetic.** The solar wind's
   bulk kinetic energy couples in only weakly and *only when reconnection opens the
   gate*; the actual transfer is electromagnetic (Poynting flux along newly-opened
   field lines), gated by southward `B_z`. The field does the work.

2. **Substorms are the missing beat — and the most important one for bright aurora.**
   The Dungey cycle drives slow convection and the *diffuse* aurora. The bright,
   structured, dancing *discrete* curtains are **substorm-driven**: tail flux loads,
   magnetotail reconnection fires, dipolarization injects and accelerates electrons →
   onset + poleward expansion. THEMIS exists specifically to time substorm onset.
   Insert a "magnetotail reconnection / dipolarization / substorm onset" step between
   convection and acceleration.

3. **Two distinct acceleration mechanisms (correctly split in the draft):**
   - **Quasi-static** — U/S-shaped potential structures at ~1–2 R_E; governed by the
     **Knight relation** (linear current–voltage), producing monoenergetic
     "inverted-V" electron spectra → sharp discrete arcs.
   - **Alfvénic / dispersive** — kinetic/inertial Alfvén waves accelerate electrons
     (broadband spectra) → flickering, fast-moving Alfvénic aurora.

4. **Emission-section fixes:**
   - The red *bottom* fringe is mostly **neutral N₂ First Positive**, not N₂⁺. N₂⁺
     gives the **blue/violet 427.8 nm** (First Negative) and near-IR Meinel bands.
   - The load-bearing fact for color is **metastable lifetime + collisional
     quenching**: `O(¹D)` (630 nm red) has ~110 s lifetime, so it only radiates high
     (>~200 km) where thin air avoids quenching; `O(¹S)` (557.7 nm green) has ~0.7 s
     and dominates ~100–150 km. Combined with higher-energy electrons penetrating
     *deeper*, this is the entire reason aurora is "violet-bottom / green-middle /
     red-top." This quenching/lifetime logic **is** the render color model.

5. **SOTA list — the two codes missing that matter most for rendering:**
   - **GLOW** (Stan Solomon, NCAR) — turns a precipitating-electron spectrum into
     altitude-resolved 557.7/630 nm **volume emission rates**. The piece that yields
     renderable output. https://github.com/NCAR/GLOW
   - **OVATION Prime** — NOAA's operational empirical auroral-precipitation nowcast;
     yields the 2D flux map directly. https://www.swpc.noaa.gov/products/aurora-30-minute-forecast

6. **The rendering factorization.** In rendering terms the whole chain collapses to
   the **Lawlor–Genetti factorization**: `(2D precipitation footprint) × (1D altitude
   → emission/color)`. §A "solar wind → acceleration" produces the 2D flux map
   (OVATION, SWMF, or a hand-painted/fluid-sim fake); §A "collisions & emission"
   becomes the 1D altitude LUT (GLOW, or hardcoded 557.7/630/427.8 numbers). The heavy
   physics reduces to two textures — you never solve Vlasov/MHD live to render.

## C. NVIDIA PhysicsNeMo-MHD (HF Space investigation)

Space: https://huggingface.co/spaces/nvidia/PhysicsNeMo-MHD (Docker SDK, port 7860,
`cpu-basic`, PAUSED at time of investigation). It is a **teaching example**, not an
aurora tool, reproducing Rosofsky & Huerta (2023), *Magnetohydrodynamics with
physics-informed neural operators*, Mach. Learn.: Sci. Technol. 4 035002 —
https://iopscience.iop.org/article/10.1088/2632-2153/ace30a

- **What it is:** a fast neural **surrogate** for the **2D incompressible MHD
  equations** on a periodic domain. Given the initial state, predicts the full
  space-time evolution in one shot, ~**246× faster** than the classical solver
  (0.15 s vs 37 s), <4% L2 error at Re=100.
- **Model:** a 3D **Tensor-Factorized Fourier Neural Operator (TFNO/tFNO)** — 4
  Fourier layers, 8 modes, GELU, latent width 8, spectral weight tensors
  **CP-decomposed** (TensorLy, rank 0.5). Input = 6 channels (t/x/y grids + u,v,A
  initial condition); output = 3 channels (u, v, A).
- **Physics-informed loss** = weighted sum of: **data** (relative Lp), **PDE
  residual** (Fourier spatial derivatives + 2nd-order finite-difference time
  derivatives, MSE vs 0), **divergence constraints** (`∇·u = 0`, `∇·B = 0`), and
  **initial-condition** loss.
- **Key trick:** evolve the **magnetic vector potential A** (with `B = ∇×A`) instead
  of B, so `∇·B ≡ 0` automatically — no magnetic monopoles. Its residual `DA` is
  weighted 1,000,000 in the config.
- **Data:** ground truth from **Dedalus** (spectral PDE solver). Gaussian-random-field
  initial conditions (RBF kernel → Fourier space for periodicity), divergence-free.
  1000 sims × 101 timesteps at Re=100, plus 100 each at Re=250 and Re=1000.
- **Transfer learning** across Reynolds number (laminar Re=100 → turbulent 250/1000);
  breaks down at high Re where energy sits in high-wavenumber features.
- **Relevance to aurora:** none directly — 2D incompressible fluid MHD, no emission,
  no altitude, no aurora. At most it is the *upstream driver-field* layer, and even
  then only the swirling divergence-free velocity/vector-potential fields (usable as
  a motion field to advect a visual aurora).

## D. "PINN in MHD" — literature-review digest (from `pinn-mhd.html`)

A dense technical review of physics-informed neural networks for MHD (AI-generated,
~85 sources). One level above the PhysicsNeMo example — the whole methodology map.

- **Governing equations + residual losses.** Full compressible, non-ideal,
  visco-resistive MHD (mass, momentum, energy, induction, `∇·B=0`) as PINN residuals
  over collocation points; plus **relativistic MHD** (solved in primitive variables
  via analytic Jacobians to dodge the non-bijective conservative→primitive inversion)
  and **quasi-static resistive MHD** for tokamak disruptions.
- **Divergence-free constraint — soft vs hard.** Soft = penalty `λ_div‖∇·B‖²` (cheap,
  but trivially minimized by B=const and leaks divergence at current sheets). Hard =
  `B = ∇×A` from a learned vector potential → `∇·B≡0` to machine precision. **Catch
  the PhysicsNeMo Space glosses:** gauge freedom (`A → A+∇χ`) creates degenerate flat
  optimization directions → needs a gauge-fixing loss (Coulomb `∇·A=0`, or Weyl). The
  Space's `DA_weight=1e6` is the brute-force version of managing that.
- **Optimization for stiff multi-scale physics.** MHD spans Alfvén / viscous /
  resistive timescales differing by orders of magnitude → "gradient pathology."
  Analyzed via the **Neural Tangent Kernel**: spectral spread between boundary and
  PDE-residual blocks can exceed **10⁸**, so the net fits boundaries and low
  frequencies and never resolves current sheets. Fixes: learning-rate annealing,
  dynamic NTK weighting, AW-PINN, stepwise initialization, residual-driven adaptive
  resampling (IRDR/IDW), and **Adam → L-BFGS → MUON** (MUON orthogonalizes the
  gradient onto the Stiefel manifold for relativistic/supersonic stability).
- **2D → 3D scaling wall.** Collocation volume explodes as N³·N_t; high
  Lundquist/Reynolds → singularly-perturbed convection-diffusion with razor-thin
  Hartmann/Shercliff boundary layers that neural spectral bias smooths away; 3D
  turbulent reconnection (plasmoid chains, flux ropes) is where PINNs underperform
  grid solvers.
- **Benchmarks:** Orszag–Tang vortex, Brio–Wu shock tube, **GEM magnetic-reconnection
  challenge**, validated vs FLASH/PLUTO/FARGO3D, scored with MSE / relative L2 /
  **SSIM**. The PhysicsNeMo Space is the **FNO/PINO row**: O(10⁻³–10⁻⁴) L2 in periodic
  domains, 24.75×–100× speedup, "requires teacher simulation snapshots."
- **Open gaps:** gauge-equivariant architectures, scalable 3D vector-potential nets,
  multi-GPU adaptive collocation, hybrid neural-in-solver, long-horizon temporal
  stability (state-space / transformer autoregression).
- **Aurora relevance:** the closest touchpoint is the **GEM reconnection challenge**
  (magnetotail reconnection → substorms → aurora), but the review says plainly PINNs
  are not production-grade for exactly that 3D turbulent-reconnection regime. Aurora
  *emission* is not even MHD — it is collisional/kinetic. This stack is the *driver*
  layer at most.

## E. Key model/code/mission links (space-weather side)

- SWMF / BATS-R-US (U. Michigan) via CCMC — https://ccmc.gsfc.nasa.gov
- GLOW (airglow/auroral emission, NCAR) — https://github.com/NCAR/GLOW
- OVATION Prime (NOAA SWPC aurora nowcast) — https://www.swpc.noaa.gov/products/aurora-30-minute-forecast
- NVIDIA PhysicsNeMo-MHD Space — https://huggingface.co/spaces/nvidia/PhysicsNeMo-MHD
- Rosofsky & Huerta 2023 (PINO for MHD) — https://iopscience.iop.org/article/10.1088/2632-2153/ace30a
- Dedalus spectral solver — https://dedalus-project.org
- Missions: MMS — https://mms.gsfc.nasa.gov · THEMIS — https://themis.ssl.berkeley.edu · Swarm — https://earth.esa.int/eogateway/missions/swarm
- "Cinematic Visualization of Real-Time Aurora Forecasts Using Houdini" (OVATION → Karma Pyro) — https://www.researchgate.net/publication/395102174_Cinematic_Visualization_of_Real-Time_Aurora_Forecasts_Using_Houdini
