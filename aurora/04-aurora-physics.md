# Aurora physics: from a southward IMF to green and red light

*What this covers: the rigorous physical chain that turns a southward
interplanetary magnetic field into green and red light in the sky over Breiðanes
(~65.7°N) — solar-wind/magnetosphere coupling, substorms, particle acceleration,
and atmospheric emission — followed by how that whole chain factors, for
rendering, into just two textures.*

Part of the [aurora R&D index](README.md).

The aurora is the visible end of a long causal chain that begins ~1 AU upstream
in the solar wind and ends with a photon leaving an excited oxygen atom ~100–250
km over your head. The chain has four links. Each is governed by different
physics — electromagnetic coupling, then explosive energy release, then
collisionless kinetics, then collisional atomic physics — and the honest story
has to change gears at each boundary. The payoff, at the end, is that for
*rendering* purposes the entire chain collapses to a 2D map times a 1D lookup.

---

## Stage 1 — Solar wind → magnetosphere coupling

The solar wind is a magnetized plasma streaming out of the Sun at ~400 km/s,
carrying the Sun's magnetic field frozen into it as the **interplanetary magnetic
field (IMF)**. The single most important control variable for the aurora is the
north–south component of that field, `B_z` (measured in GSM coordinates). When
`B_z` turns **southward** (negative), the IMF at the nose of the magnetosphere is
antiparallel to Earth's own field, which points *northward* at the subsolar
magnetopause.

Antiparallel fields reconnect. **Dayside magnetopause reconnection** splices an
IMF line onto a geomagnetic line, producing an *open* field line with one foot
planted in Earth's polar cap and the other trailing out into the solar wind. The
solar-wind flow then drags these open field lines antisunward, up and over the
poles, and packs them into the two lobes of the nightside **magnetotail**. This
is the loading half of the **Dungey cycle** (Dungey, 1961): flux opened on the
dayside is carried tailward, eventually reconnects again in the deep tail, and
returns to the dayside as closed flux. Mapped down to the ionosphere, the Dungey
cycle appears as **two-cell convection** — antisunward plasma flow across the
polar cap, with return flow toward the dayside at auroral latitudes on the dawn
and dusk flanks.

**The energy transfer is electromagnetic, not principally kinetic.** It is
tempting to picture solar-wind particles slamming into the atmosphere, but that
is wrong at the level of the energy budget. The solar wind's bulk kinetic energy
couples in only weakly, and *only when reconnection opens the gate*. The actual
transfer is **Poynting flux** — electromagnetic energy flux — carried along and
across the newly-opened field lines:

```
S = (1/μ₀) · E × B
```

Dayside merging imposes a convection electric field `E = −v × B` that maps down
the open field lines; the associated Poynting flux `S` transports energy from the
solar-wind dynamo into the magnetosphere–ionosphere system, where it is
ultimately dissipated as Joule heating and particle precipitation. **The field
does the work, and southward `B_z` is the gate that lets it.** When `B_z` is
northward the gate is nearly shut and geomagnetic activity is quiet; this
`B_z`-gated reconnection efficiency, not the raw solar-wind speed or density, is
why some fast streams produce little aurora and some modest ones produce a lot.

The microphysics of the reconnection sites themselves — how the frozen-in
condition breaks in a thin current sheet — is exactly what the four-spacecraft
[**MMS** (Magnetospheric Multiscale)](https://mms.gsfc.nasa.gov) mission was built
to resolve, at both the dayside magnetopause and in the tail. Global
[coupled MHD models such as SWMF / BATS-R-US, distributed via NASA's
CCMC](https://ccmc.gsfc.nasa.gov), simulate the large-scale version of this whole
coupling as a fluid.

---

## Stage 2 — Substorms: the beat that lights the discrete aurora

The Dungey cycle by itself drives slow, steady convection and the broad, faint
**diffuse aurora**. It does *not*, on its own, explain the bright, structured,
dancing curtains — the **discrete aurora** that people travel to Iceland to see.
Those are driven by **substorms**, and inserting the substorm step between
convection and particle acceleration is what makes the chain physically honest.

A substorm is a loading–unloading cycle of the magnetotail:

1. **Growth phase.** Dayside reconnection keeps loading open flux into the tail
   lobes. The tail stretches, the near-Earth field becomes increasingly
   tail-like (stretched, non-dipolar), and the cross-tail current sheet thins and
   intensifies — magnetic energy accumulates.
2. **Expansion-phase onset.** The stressed configuration becomes unstable and
   **magnetotail reconnection** fires at a near-Earth neutral line (~20–30 R_E
   down-tail), explosively converting stored magnetic energy.
3. **Dipolarization.** The stretched field snaps back toward a dipolar shape — a
   **dipolarization front** collapses earthward.
4. **Injection & acceleration.** That collapse **injects and accelerates**
   electrons (and ions) earthward into the inner magnetosphere.
5. **Auroral onset.** The equatorward-most arc suddenly brightens, then the
   auroral bulge **expands poleward** with a westward-travelling surge — the light
   show.

Distinguishing the two aurora families cleanly:

- **Diffuse aurora — convection-driven.** Convection continuously supplies the
  central plasma sheet with electrons; wave–particle interactions (whistler-mode
  chorus and electron-cyclotron-harmonic waves) scatter them into the loss cone,
  and they precipitate as a broad, relatively structureless glow. Large in area,
  low in contrast.
- **Discrete aurora — substorm-driven.** Sharp, bright arcs and curtains produced
  where an *additional* field-aligned acceleration (Stage 3) is switched on,
  strongly enhanced during substorm expansion.

A long-standing question was the causal order at onset: does mid-tail
reconnection fire first (outside-in), or does a near-Earth current disruption go
first (inside-out)? The [**THEMIS** (Time History of Events and Macroscale
Interactions during Substorms)](https://themis.ssl.berkeley.edu) mission — five
spacecraft strung down the tail — exists specifically to *time* substorm onset.
THEMIS found tail reconnection preceding auroral brightening by ~90 s, evidence
favouring the reconnection-first picture. It is worth being honest that the
onset-trigger debate is not considered fully closed, but the reconnection →
dipolarization → injection → onset sequence is the working consensus.

---

## Stage 3 — Particle acceleration & electrodynamics

Injection delivers electrons to the inner magnetosphere, but to make a sharp arc
they must be **accelerated along the field** and funnelled into the atmosphere.
This is where the magnetosphere and ionosphere become a single wired circuit.

### Birkeland currents and their closure

**Birkeland field-aligned currents (FACs)** flow along geomagnetic field lines,
carrying the coupling between the two systems. They organize into two nested
sheets around the auroral oval:

- **Region 1 (R1)** — the poleward sheet, connected to the outer boundary /
  solar-wind dynamo. It flows *into* the ionosphere on the dawn side and *out* on
  the dusk side.
- **Region 2 (R2)** — the equatorward sheet, connected to the inner magnetosphere
  and partial ring current, flowing in the *opposite* sense to R1 at each local
  time.

Charge cannot pile up, so current continuity must hold:

```
∇·J = 0
```

The vertical (field-aligned) currents close **horizontally through the
ionosphere** via **Pedersen currents** — the component of ionospheric current
parallel to the electric field, joining R1 and R2 at each local time. (The
perpendicular **Hall** current, in the `E × B` direction, forms the auroral
electrojet but does not close the FACs.) The load-bearing consequence:
**upward field-aligned current is carried by downward-moving electrons**, so the
upward-current sheets are exactly where electrons must be pulled down — and, if
the available current-carrying population is insufficient, where a parallel
electric field must build to *force* the required current. That is the auroral
accelerator.

### Two acceleration mechanisms

The settled account recognizes two physically distinct accelerators, and they
paint different kinds of aurora:

- **Quasi-static (U/S-shaped potential drops).** At ~1–2 R_E altitude, upward-current
  regions develop stable parallel electric fields `E∥` in **U-shaped** and
  **S-shaped** potential structures (double layers). The current a given source
  plasma can carry is limited by magnetic mirroring, giving a nearly *linear*
  current–voltage law, the **Knight relation**:

  ```
  j∥ = K · ΔΦ        (linear regime; conductance K set by source density & temperature)
  ```

  A required field-aligned current thus demands a specific field-aligned voltage
  `ΔΦ`, which accelerates electrons through a well-defined potential drop. The
  result is a nearly **monoenergetic** electron beam whose peak energy rises and
  falls with latitude — the classic **"inverted-V"** spectrogram signature — and
  it produces **sharp, stable, discrete arcs**.

- **Alfvénic / dispersive.** **Kinetic** and **inertial Alfvén waves** carry a
  parallel electric-field component once their perpendicular scale approaches the
  ion gyroradius (kinetic regime) or the electron inertial length (inertial
  regime). They accelerate electrons over a *range* of energies, giving
  **broadband** spectra, and they produce the **flickering, fast-moving,
  rapidly-restructuring "Alfvénic" aurora** — the dancing, not the drapery. Both
  mechanisms operate; their relative contribution varies with conditions and is
  an active research question.

### The kinetic description

The acceleration region is essentially **collisionless**, so a fluid picture is
not enough — the electron velocity distribution itself matters (monoenergetic vs
broadband is a statement about `f`). The distribution function `f(x, v, t)`
evolves by the collisionless **Vlasov equation**:

```
∂f/∂t  +  v·∇f  +  (q/m)(E + v×B)·∇_v f  =  0
```

Reading the terms left to right: local change in time; spatial streaming; and
acceleration by the Lorentz force acting in velocity space — with **no
right-hand-side collision term**, expressing that phase-space density is conserved
along particle trajectories. Coupled to Maxwell's equations for the
self-consistent `E` and `B`, this Vlasov–Maxwell system is what
**particle-in-cell (PIC)** codes integrate to resolve the acceleration
microphysics.

It is worth keeping the scale separation explicit and honest. The *global*
dynamics of Stages 1–2 are well described as a magnetized fluid by **ideal MHD**,
e.g. the momentum equation

```
ρ(∂v/∂t + v·∇v) = −∇p + J×B
```

but the *acceleration* of Stage 3 is kinetic, and — crucially — the *emission* of
Stage 4 is neither: it is collisional atomic physics. No single equation set spans
the chain, which is why models are coupled rather than unified. The
low-Earth-orbit [**Swarm**](https://earth.esa.int/eogateway/missions/swarm)
constellation measures the ionospheric magnetic signature of these Birkeland
currents directly.

---

## Stage 4 — Atmospheric collisions & photon emission

The accelerated electrons — now with energies of ~0.1–20+ keV — plunge into the
neutral thermosphere and collide with atomic oxygen (O) and molecular nitrogen
(N₂). Impact **excitation** kicks a bound electron into an excited state, e.g.

```
O + e⁻(fast)  →  O*  +  e⁻(slower)
```

and impact **ionization** (`N₂ + e⁻ → N₂⁺* + 2e⁻`) populates excited ions. The
excited species then decay, each emitting a photon at a characteristic wavelength.
So far this only explains a set of *colours*. What explains the aurora's
distinctive **vertical banding** is a second fact layered on top:

### The banding is set by metastable lifetime × collisional quenching

An excited state has a **radiative lifetime** — how long, on average, before it
emits. If a collision arrives *first*, the energy is carried off non-radiatively:
the state is **quenched**, and no photon is produced. Collisions are frequent in
dense low air and rare in thin high air. So a **long-lived (metastable)** state
can only radiate where the air is thin enough that it survives long enough to
emit — i.e., only at high altitude. A **short-lived** state radiates almost
anywhere. This single competition, together with the fact that **higher-energy
electrons penetrate deeper** before stopping, fixes the entire colour-with-height
structure.

| Emission | Colour | Emitter / transition | Radiative lifetime | Altitude | Why it bands there |
|---|---|---|---|---|---|
| 427.8 nm | blue / violet | N₂⁺ **First Negative** (B²Σ → X²Σ) | prompt (allowed) | ≲ 100 km | tracks the ionization rate; needs energetic, deep-penetrating electrons; emits immediately, marking the lowest, hardest precipitation |
| red/near-IR band | deep red / magenta | neutral N₂ **First Positive** (B³Π → A³Σ) | prompt | ~90–100 km | the red **lower border** of very active aurora; hard electrons into dense air — **not** N₂⁺ |
| 557.7 nm | green | O(¹S) → O(¹D) | ~0.7 s | ~100–150 km | short-ish metastable life survives moderate quenching; the dominant, brightest auroral line |
| 630.0 / 636.4 nm | red | O(¹D) → O(³P) | ~110 s | ≳ 200 km | very long life ⇒ collisionally quenched below ~200 km; only thin high air lets it radiate — the red **top** |

Walking the table as a vertical column:

- **Red top (O ¹D, 630.0 nm).** The metastable `O(¹D)` state lives ~110 s. Below
  ~200 km, collisions with N₂ and O₂ quench it long before it can radiate, so the
  red line is suppressed down low and only lights the *thin* air above ~200 km. It
  is also fed by soft (sub-keV) electrons, which deposit their energy high. Both
  effects put it on top.
- **Green middle (O ¹S, 557.7 nm).** The `O(¹S)` state lives only ~0.7 s, short
  enough to radiate before quenching across ~100–150 km, where medium-energy (few
  keV) electrons deposit most of their energy. This is the bright green that
  dominates the visual aurora.
- **Violet/red bottom (N₂⁺ and N₂).** The hardest (tens of keV) electrons
  penetrate below ~100 km. There, prompt N₂⁺ **First Negative** emission
  (427.8 nm) tracks the ionization and gives the blue/violet, while neutral N₂
  **First Positive** bands give the pink/red **lower border** of the most active
  displays. (N₂⁺ also emits near-IR Meinel bands.)

Hence the canonical visible order, bottom to top: **violet-bottom / green-middle /
red-top.** The quenching-vs-lifetime logic above is not a footnote — *it is the
colour model.* Turning a given precipitating-electron spectrum into
altitude-resolved **volume emission rates** for each line is exactly what
[**GLOW** (Stan Solomon, NCAR)](https://github.com/NCAR/GLOW) computes, and it is
the piece of the chain that yields directly renderable output.

---

## From physics to pixels

The reason all of the above matters for a renderer — and the reason you do **not**
have to solve Vlasov or MHD live to draw an aurora — is that the entire chain
**factors**. In rendering terms it collapses to the **Lawlor–Genetti
factorization**:

```
aurora  ≈  (2D precipitation footprint)  ×  (1D altitude → emission / colour)
```

- **The 2D footprint** — *where* electrons precipitate and with what energy and
  flux — is the net output of Stages 1–3 (solar wind → coupling → substorm →
  acceleration). You can get it from an empirical nowcast like
  [**OVATION Prime** (NOAA SWPC)](https://www.swpc.noaa.gov/products/aurora-30-minute-forecast),
  from a global MHD run like [**SWMF / BATS-R-US**](https://ccmc.gsfc.nasa.gov), or
  from a hand-painted / fluid-sim fake. It is a 2D map (position, and often a
  characteristic energy).
- **The 1D altitude LUT** — *given* a precipitation spectrum, how emission and
  colour distribute with height — is the whole of Stage 4. You can get it from
  [**GLOW**](https://github.com/NCAR/GLOW), or hardcode the
  557.7 / 630.0 / 427.8 nm behaviour straight from the quenching/lifetime table
  above.

The heavy physics reduces to **two textures**: a 2D footprint and a 1D
altitude→colour lookup. The renderer's job is then to lift the footprint into a
curtain along field lines and integrate the emission along each view ray — no
kinetic or magnetohydrodynamic solve in the hot loop.

- **[03-physically-based-rendering.md](03-physically-based-rendering.md)** consumes
  this doc: it takes the two textures and does the volumetric light transport that
  turns them into pixels.
- **[05-simulation-and-ml.md](05-simulation-and-ml.md)** produces the footprint:
  OVATION, SWMF/BATS-R-US, and ML surrogates that generate or accelerate the 2D
  flux map from real space-weather models and data.

---

## Related docs

- [README.md](README.md) — the aurora R&D index.
- [03-physically-based-rendering.md](03-physically-based-rendering.md) — consumes the
  factorization; volumetric emission and light transport.
- [05-simulation-and-ml.md](05-simulation-and-ml.md) — produces the 2D precipitation
  footprint from physical models, empirical nowcasts, and ML surrogates.
- [01-rendering-techniques.md](01-rendering-techniques.md) — the broader survey of
  how aurorae have been drawn.
- [07-resources.md](07-resources.md) — links, missions, and further reading.
