using UnityEngine;
using UnityEngine.Experimental.Rendering;
using UnityEngine.Rendering;

namespace Aurora
{
    /// <summary>
    /// METHOD 5 — first-principles Monte-Carlo electron precipitation.
    /// The full physical chain runs on the GPU every frame:
    /// Maxwellian electron spectrum -> guiding-center transport down a real
    /// dipole B field (mirror force, pitch-angle scattering) -> CSDA energy
    /// deposition vs an MSIS-fit atmosphere (Rees range) -> per-voxel
    /// photochemistry with real A-values and quenching rates, integrated in
    /// time (O(1D)'s 110 s lifetime makes the red top lag the curtain) ->
    /// raymarched 3D emission volume.
    /// This is the "open niche" flagged in aurora/01-rendering-techniques.md.
    /// </summary>
    public class FirstPrinciplesAuroraScene : MonoBehaviour
    {
        [Header("Precipitation")]
        [Tooltip("Characteristic energy of the Maxwellian, keV. 1 = soft/red-topped, 10 = hard/low green + violet border.")]
        [Range(0.5f, 20f)] public float characteristicEnergyKeV = 4f;
        [Tooltip("Monte-Carlo electrons per frame.")]
        public int particlesPerFrame = 131072;
        [Range(0f, 3f)] public float scatterStrength = 1f;
        [Range(0f, 0.3f)] public float curtainDrift = 0.08f;
        [Tooltip("Curtain 1/e half-thickness, km.")]
        [Range(1f, 12f)] public float arcSigma = 4f;

        [Header("Site (Breidanes ~65.7N): dip angle from tan I = 2 tan(maglat)")]
        [Range(55f, 80f)] public float magneticLatitude = 65.7f;

        [Header("Rendering")]
        [Range(0f, 10f)] public float intensity = 3f;
        [Range(32, 256)] public int steps = 128;

        // volume: x east, y altitude, z magnetic north (km)
        const int NX = 192, NY = 128, NZ = 192;
        const float X0 = -128f, X1 = 128f;
        const float Y0 = 80f, Y1 = 400f;
        const float Z0 = -64f, Z1 = 192f;
        const float TOP_ALT = 380f;

        ComputeShader cs;
        Material mat;
        RenderTexture deposit, states, emis;
        int kPart, kChem;
        uint frame;
        OverlayInfo overlay;

        void Start()
        {
            var cam = AuroraEnv.CreateCamera(new Vector3(0f, 0.05f, -50f), new Vector3(-16f, 0f, 0f), 45000f, 10f);
            AuroraEnv.AddCameraPresets(cam,
                new CameraPreset("Ground", new Vector3(0f, 0.05f, -50f), new Vector3(-16f, 0f, 0f), 10f),
                new CameraPreset("Orbit (whole globe)", new Vector3(0f, 11000f, -6000f), new Vector3(68f, 0f, 0f), 800f),
                new CameraPreset("Inside aurora (rocket)", new Vector3(0f, 110f, 70f), new Vector3(2f, 90f, 0f), 20f));
            AuroraEnv.SetupNight(false, false); // no flat plane — the globe IS the ground

            // analytic Earth: curved horizon from the ground, full night-side
            // disk + climatological auroral oval from orbit
            var planetMat = new Material(Shader.Find("Aurora/PlanetImpostor"));
            planetMat.SetVector("_MoonDir", Quaternion.Euler(38f, 140f, 0f) * Vector3.forward);
            planetMat.renderQueue = 2940; // draw before the additive aurora pass
            AuroraEnv.CreateDome(2.2f, planetMat, cam.transform);

            cs = Resources.Load<ComputeShader>("ElectronPrecip");
            kPart = cs.FindKernel("ParticleK");
            kChem = cs.FindKernel("ChemK");

            deposit = MakeVolume(GraphicsFormat.R32_UInt);
            states = MakeVolume(GraphicsFormat.R16G16B16A16_SFloat);
            emis = MakeVolume(GraphicsFormat.R16G16B16A16_SFloat, FilterMode.Bilinear);

            mat = new Material(Shader.Find("Aurora/FirstPrinciples"));
            mat.SetTexture("_EmisVol", emis);
            mat.SetVector("_BoundsMin", new Vector3(X0, Y0, Z0));
            mat.SetVector("_BoundsMax", new Vector3(X1, Y1, Z1));
            AuroraEnv.CreateDome(2f, mat, cam.transform);

            overlay = gameObject.AddComponent<OverlayInfo>();
            overlay.title = "Method 5 — First-principles electron precipitation (Monte Carlo)";
        }

        RenderTexture MakeVolume(GraphicsFormat fmt, FilterMode filter = FilterMode.Point)
        {
            var rt = new RenderTexture(NX, NY, 0, fmt)
            {
                dimension = TextureDimension.Tex3D,
                volumeDepth = NZ,
                enableRandomWrite = true,
                wrapMode = TextureWrapMode.Clamp,
                filterMode = filter
            };
            rt.Create();
            return rt;
        }

        void Update()
        {
            frame++;
            float dt = Mathf.Min(Time.deltaTime, 0.05f);

            // dipole moment direction for this magnetic latitude:
            // local radial = +y, magnetic colatitude theta_m; m points at the
            // south magnetic pole so the NH field has a downward component.
            float thetaM = (90f - magneticLatitude) * Mathf.Deg2Rad;
            Vector3 mDir = new Vector3(0f, -Mathf.Cos(thetaM), -Mathf.Sin(thetaM));
            float dipDeg = Mathf.Atan(2f * Mathf.Tan(magneticLatitude * Mathf.Deg2Rad)) * Mathf.Rad2Deg;
            // top-of-line horizontal displacement between 110 km and TOP_ALT
            float topOffset = (TOP_ALT - 110f) / Mathf.Tan(dipDeg * Mathf.Deg2Rad);

            // ---- common uniforms ----
            cs.SetInt("_NumParticles", particlesPerFrame);
            cs.SetInt("_NX", NX); cs.SetInt("_NY", NY); cs.SetInt("_NZ", NZ);
            cs.SetFloat("_X0", X0); cs.SetFloat("_X1", X1);
            cs.SetFloat("_Y0", Y0); cs.SetFloat("_Y1", Y1);
            cs.SetFloat("_Z0", Z0); cs.SetFloat("_Z1", Z1);
            cs.SetFloat("_Time", Time.time);
            cs.SetFloat("_Dt", dt);
            cs.SetFloat("_E0", characteristicEnergyKeV);
            cs.SetFloat("_FluxScale", 1f);
            cs.SetFloat("_ArcSigma", arcSigma);
            cs.SetFloat("_DriftSpeed", curtainDrift);
            cs.SetVector("_MDir", mDir);
            cs.SetFloat("_TopAlt", TOP_ALT);
            cs.SetFloat("_TopOffsetZ", topOffset);
            cs.SetFloat("_ScatterMul", scatterStrength);
            cs.SetInt("_FrameSeed", unchecked((int)frame));
            // fixed-point + normalization (documented tuned constants)
            cs.SetFloat("_DepScale", 200f);
            cs.SetFloat("_QNorm", 1f / (200f * Mathf.Max(particlesPerFrame, 1) / 131072f) * 6e-3f);
            cs.SetFloat("_EmisGain", 40f);

            // ---- 1) Monte-Carlo electron transport + deposition ----
            cs.SetTexture(kPart, "_Deposit", deposit);
            cs.Dispatch(kPart, Mathf.CeilToInt(particlesPerFrame / 256f), 1, 1);

            // ---- 2) photochemistry + emission volume ----
            cs.SetTexture(kChem, "_Deposit", deposit);
            cs.SetTexture(kChem, "_States", states);
            cs.SetTexture(kChem, "_Emis", emis);
            cs.Dispatch(kChem, NX / 4, NY / 4, NZ / 4);

            mat.SetFloat("_Intensity", intensity);
            mat.SetFloat("_Steps", steps);

            overlay.body =
                "Nothing in the renderer shapes this aurora — every visible " +
                "property emerges from simulated physics:\n\n" +
                "1. Maxwellian flux spectrum (E0 = " + characteristicEnergyKeV.ToString("F1") +
                " keV), loss-cone pitch angles, " + (particlesPerFrame / 1024) + "k electrons/frame\n" +
                "2. Guiding-center descent along a REAL dipole B field (dip " +
                dipDeg.ToString("F1") + " deg at " + magneticLatitude.ToString("F1") +
                "N) — the curtain lean and vertical ray structure emerge from " +
                "the field geometry, incl. mirror force\n" +
                "3. CSDA energy loss vs MSIS-fit N2/O2/O atmosphere (Rees range " +
                "R = 4.3e-7 + 5.36e-6 E^1.67 g/cm2) + Highland pitch-angle " +
                "scattering (pitch only: gyroradius ~ meters)\n" +
                "4. Per-voxel photochemistry, integrated in time: ion pairs " +
                "(35 eV) -> excitation by species share -> O(1S) A=1.35/s " +
                "(557.7 green), O(1D) A=0.0093/s quenched by N2/O2 below " +
                "~200 km (630.0 red), prompt N2+ 427.8 + N2 1PG border, " +
                "1S->1D cascade included\n" +
                "5. Raymarch of the resulting 3D emission volume (no noise, " +
                "no color ramp, no factorization)\n\n" +
                "<b>Watch the physics:</b>\n" +
                "  - E0 slider: soft 1 keV -> tall red-topped curtains; hard " +
                "10+ keV -> low sharp green with violet lower border\n" +
                "  - the RED TOP LAGS the drifting curtain by minutes — the " +
                "real 110 s O(1D) metastable afterglow\n" +
                "  - lower-border sharpness responds to the scattering slider\n" +
                "  - press 2 for ORBIT: analytic ray-traced Earth (curved horizon, " +
                "limb atmosphere) with a climatological auroral oval around the " +
                "geomagnetic pole; the bright segment on the oval is the actual " +
                "Monte-Carlo sim domain. Oval fades out below ~300 km altitude " +
                "(it is orbit-view context, not simulation)\n\n" +
                "Declared approximations: CSDA (no straggling), analytic MSIS " +
                "fit, literature-typical excitation yields, tuned absolute " +
                "brightness.\n\n" + AuroraEnv.Controls;
        }

        void OnDestroy()
        {
            foreach (var rt in new[] { deposit, states, emis })
                if (rt != null) rt.Release();
        }
    }
}
