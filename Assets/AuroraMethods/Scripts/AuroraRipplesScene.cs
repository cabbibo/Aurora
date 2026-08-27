using UnityEngine;

namespace Aurora
{
    /// <summary>
    /// METHOD 4 — "Aurora Ripples" (the main paper): Li et al. 2025, JGR Space
    /// Physics 130, e2025JA034225, doi:10.1029/2025JA034225.
    ///
    /// A GPU compute sim of the Gradient Drift Instability (GDI) at an aurora
    /// arc's poleward edge drives the renderer. Scripted arc timeline follows
    /// the paper's keogram statistics: the arc expands poleward, peaks, then
    /// RETREATS — and only during retreat does the GDI driver (V_L) switch on,
    /// growing green-only ripples poleward of the arc with the observed
    /// ~4-5 km spacing that drift ~1-2 km/s along the arc.
    /// Growth rate gamma_0 = V_L / L (paper Eq. 1).
    /// </summary>
    public class AuroraRipplesScene : MonoBehaviour
    {
        [Header("Paper-anchored physics")]
        [Tooltip("Arc retreat drift driving the GDI, km/s. Paper range: 3-35.")]
        [Range(0f, 35f)] public float VL = 12f;
        [Tooltip("Along-arc ripple drift, km/s. Paper: 1-2 km/s.")]
        [Range(0f, 4f)] public float alongArcDrift = 1.6f;
        [Tooltip("Seeded perturbation wavelength, km. Paper gap distances: 4-5 km.")]
        public float seedLambda = 4.5f;
        [Tooltip("Arc Gaussian half-width, km (strong arc ~40 km wide).")]
        public float arcSigma = 14f;
        [Tooltip("Flip if ripples grow on the equatorward edge on your setup.")]
        public float driveSign = 1f;

        [Header("Rendering")]
        [Range(0f, 8f)] public float intensity = 2.6f;
        [Range(0f, 8f)] public float rippleGain = 3f;

        const int RES = 512;
        const float DOMAIN = 256f;   // km
        const float SIM_ARC_Y = -30f; // arc center in the sim frame (poleward = +y)

        ComputeShader cs;
        Material mat;
        RenderTexture nA, nB, phiA, phiB, foot;
        int kInit, kJacobi, kAdvect, kFoot;

        // timeline
        const float T_EXPAND = 30f, T_HOLD = 6f, T_RETREAT = 54f, T_PERIOD = 100f;
        float cycleStart;
        string phaseName = "";
        float curVL, arcWorldZ, tSinceMax = -1f;
        OverlayInfo overlay;

        void Start()
        {
            var cam = AuroraEnv.CreateCamera(new Vector3(0f, 0.05f, -70f), new Vector3(-14f, 0f, 0f), 15000f, 10f);
            AuroraEnv.AddCameraPresets(cam,
                new CameraPreset("Ground", new Vector3(0f, 0.05f, -70f), new Vector3(-14f, 0f, 0f), 10f),
                new CameraPreset("Satellite (ASC-like)", new Vector3(0f, 1000f, -600f), new Vector3(55f, 0f, 0f), 120f),
                new CameraPreset("Inside aurora", new Vector3(0f, 105f, 60f), new Vector3(2f, 90f, 0f), 20f));
            AuroraEnv.SetupNight(false);

            cs = Resources.Load<ComputeShader>("GDISim");
            kInit = cs.FindKernel("InitK");
            kJacobi = cs.FindKernel("JacobiK");
            kAdvect = cs.FindKernel("AdvectK");
            kFoot = cs.FindKernel("FootK");

            nA = MakeRT(RenderTextureFormat.RFloat);
            nB = MakeRT(RenderTextureFormat.RFloat);
            phiA = MakeRT(RenderTextureFormat.RFloat);
            phiB = MakeRT(RenderTextureFormat.RFloat);
            foot = MakeRT(RenderTextureFormat.ARGBHalf);

            mat = new Material(Shader.Find("Aurora/GDIRipples"));
            mat.SetTexture("_Foot", foot);
            mat.SetFloat("_DomainKm", DOMAIN);
            AuroraEnv.CreateDome(2f, mat, cam.transform);

            overlay = gameObject.AddComponent<OverlayInfo>();
            overlay.title = "Method 4 — Aurora Ripples / GDI (Li et al. 2025, JGR)";

            cycleStart = Time.time;
            ResetSim();
        }

        RenderTexture MakeRT(RenderTextureFormat fmt)
        {
            var rt = new RenderTexture(RES, RES, 0, fmt)
            {
                enableRandomWrite = true,
                wrapMode = TextureWrapMode.Clamp,
                filterMode = FilterMode.Bilinear
            };
            rt.Create();
            return rt;
        }

        void SetSimParams()
        {
            cs.SetInt("_Res", RES);
            cs.SetFloat("_DomainKm", DOMAIN);
            cs.SetFloat("_Time", Time.time);
            cs.SetFloat("_VL", curVL);
            cs.SetFloat("_Vdrift", alongArcDrift);
            cs.SetFloat("_Diff", 0.05f);
            cs.SetFloat("_ArcY", SIM_ARC_Y);
            cs.SetFloat("_ArcSigma", arcSigma);
            cs.SetFloat("_ArcAmp", 4f);
            cs.SetFloat("_SrcRate", 2.5f);
            cs.SetFloat("_SeedLambda", seedLambda);
            cs.SetFloat("_DriveSign", driveSign);
        }

        void ResetSim()
        {
            SetSimParams();
            cs.SetTexture(kInit, "_NOut", nA);
            cs.SetTexture(kInit, "_PhiOut", phiA);
            cs.Dispatch(kInit, RES / 8, RES / 8, 1);
        }

        void Timeline()
        {
            float tl = (Time.time - cycleStart) % T_PERIOD;
            if (Time.time - cycleStart >= T_PERIOD)
            {
                cycleStart = Time.time;
                tl = 0f;
                ResetSim();
            }

            const float zStart = 45f, zMax = 110f, zEnd = 10f;
            if (tl < T_EXPAND)
            {
                phaseName = "EXPANSION (poleward) — GDI driver off, no ripples";
                arcWorldZ = Mathf.Lerp(zStart, zMax, tl / T_EXPAND);
                curVL = 0f;
                tSinceMax = -1f;
            }
            else if (tl < T_EXPAND + T_HOLD)
            {
                phaseName = "MAX EXPANSION (0-epoch)";
                arcWorldZ = zMax;
                curVL = 0f;
                tSinceMax = 0f;
            }
            else
            {
                float tr = (tl - T_EXPAND - T_HOLD) / T_RETREAT;
                phaseName = "RETREAT — GDI driver ON, ripples grow at poleward edge";
                arcWorldZ = Mathf.Lerp(zMax, zEnd, tr);
                curVL = VL;
                tSinceMax = tl - T_EXPAND;
            }
        }

        void Update()
        {
            Timeline();

            float dt = Mathf.Min(Time.deltaTime, 0.033f);
            const int SUB = 2;
            float sdt = dt / SUB;

            SetSimParams();
            cs.SetFloat("_Dt", sdt);

            for (int s = 0; s < SUB; s++)
            {
                // variable-coefficient Poisson: warm-started Jacobi
                for (int j = 0; j < 30; j++)
                {
                    cs.SetTexture(kJacobi, "_NTex", nA);
                    cs.SetTexture(kJacobi, "_PhiTex", phiA);
                    cs.SetTexture(kJacobi, "_PhiOut", phiB);
                    cs.Dispatch(kJacobi, RES / 8, RES / 8, 1);
                    Swap(ref phiA, ref phiB);
                }
                cs.SetTexture(kAdvect, "_NTex", nA);
                cs.SetTexture(kAdvect, "_PhiTex", phiA);
                cs.SetTexture(kAdvect, "_NOut", nB);
                cs.Dispatch(kAdvect, RES / 8, RES / 8, 1);
                Swap(ref nA, ref nB);
            }

            cs.SetTexture(kFoot, "_NTex", nA);
            cs.SetTexture(kFoot, "_Foot", foot);
            cs.Dispatch(kFoot, RES / 8, RES / 8, 1);

            // world placement: sim y = SIM_ARC_Y maps to world z = arcWorldZ
            mat.SetFloat("_OriginZ", arcWorldZ - SIM_ARC_Y);
            mat.SetFloat("_Intensity", intensity);
            mat.SetFloat("_RippleGain", rippleGain);

            float gamma = curVL / Mathf.Max(arcSigma, 0.01f);
            overlay.body =
                "Reproduces the paper's Fragmented Aurora-like Emissions (FAEs / " +
                "\"aurora ripples\") via a live 2D ExB gradient-drift-instability " +
                "compute sim feeding the volume renderer.\n\n" +
                "Paper-faithful behavior:\n" +
                "  - ripples ONLY while the arc retreats from max expansion\n" +
                "  - green-only 557.7 nm (no 630.0 nm red), thin ~105 km E-region " +
                "sheet, no field-aligned extension\n" +
                "  - poleward edge only; seeded gap 4-5 km; drift ~1-2 km/s along arc\n\n" +
                "<b>Live state</b>\n" +
                "  phase: " + phaseName + "\n" +
                "  arc position z = " + arcWorldZ.ToString("F0") + " km" +
                (tSinceMax >= 0f ? " · t since 0-epoch = " + tSinceMax.ToString("F0") + " s" : "") + "\n" +
                "  V_L (driver) = " + curVL.ToString("F0") + " km/s (paper: 3-35)\n" +
                "  gamma_0 = V_L / L = " + gamma.ToString("F2") + " 1/s -> growth time " +
                (gamma > 0f ? (1f / gamma).ToString("F1") + " s" : "inf") + "  (paper: 0.25-2.9 1/s)\n\n" +
                "Model: reduced two-field electrostatic ExB fluid (Gondarenko & " +
                "Guzdar 1999 lineage), Jacobi Poisson + semi-Lagrangian advection " +
                "at 512^2 — a qualitative demonstrator of the paper's mechanism, " +
                "not their PIC run.\n\n" +
                AuroraEnv.Controls;
        }

        static void Swap(ref RenderTexture a, ref RenderTexture b)
        {
            (a, b) = (b, a);
        }

        void OnDestroy()
        {
            foreach (var rt in new[] { nA, nB, phiA, phiB, foot })
                if (rt != null) rt.Release();
        }
    }
}
