using UnityEngine;

namespace Aurora
{
    /// <summary>
    /// METHOD 3 — Lawlor–Genetti factored volume (family D, physically based).
    /// emission(p) = F(uv(p)) x D(E0, altitude): a GPU-generated 2D
    /// precipitation footprint (flux + characteristic energy) times a CPU-baked
    /// deposition LUT derived from the energy-penetration + quenching/lifetime
    /// model (stand-in for MSIS/GLOW), with spectral-line -> linear sRGB color.
    /// </summary>
    public class FactoredAuroraScene : MonoBehaviour
    {
        [Range(0f, 8f)] public float intensity = 2.4f;
        [Range(16, 160)] public int steps = 80;

        const int FOOT_RES = 1024;
        const float DOMAIN_KM = 1024f;

        ComputeShader cs;
        RenderTexture footprint;
        Material mat;
        int kernel;

        void Start()
        {
            var cam = AuroraEnv.CreateCamera(new Vector3(0f, 0.05f, -60f), new Vector3(-18f, 0f, 0f), 15000f, 12f);
            AuroraEnv.AddCameraPresets(cam,
                new CameraPreset("Ground", new Vector3(0f, 0.05f, -60f), new Vector3(-18f, 0f, 0f), 12f),
                new CameraPreset("Satellite", new Vector3(0f, 1500f, -1000f), new Vector3(50f, 0f, 0f), 200f),
                new CameraPreset("Inside aurora", new Vector3(0f, 140f, 120f), new Vector3(2f, 90f, 0f), 30f));
            AuroraEnv.SetupNight(false);

            cs = Resources.Load<ComputeShader>("FootprintSim");
            kernel = cs.FindKernel("GenFootprint");

            footprint = new RenderTexture(FOOT_RES, FOOT_RES, 0, RenderTextureFormat.ARGBHalf)
            {
                enableRandomWrite = true,
                wrapMode = TextureWrapMode.Clamp,
                filterMode = FilterMode.Bilinear
            };
            footprint.Create();

            mat = new Material(Shader.Find("Aurora/FactoredPhysical"));
            mat.SetTexture("_Footprint", footprint);
            mat.SetTexture("_DepositionLUT", BuildDepositionLUT(160, 160));
            mat.SetFloat("_DomainKm", DOMAIN_KM);
            AuroraEnv.CreateDome(2f, mat, cam.transform);

            var ov = gameObject.AddComponent<OverlayInfo>();
            ov.title = "Method 3 — Lawlor-Genetti factored volume (family D)";
            ov.body =
                "The one physics-grounded lineage (Lawlor & Genetti, WSCG 2011): " +
                "instead of a 3D voxel volume, emission factors into\n" +
                "   (2D electron-flux footprint) x (1D altitude deposition)\n\n" +
                "FOOTPRINT: generated per-frame on the GPU — arc splines + " +
                "rotating-warp fold growth (stand-in for their Stam-fluid stem " +
                "sim). Stores energy flux Q and characteristic energy E0. This " +
                "texture is exactly the slot a real NOAA OVATION Prime nowcast or " +
                "SWMF MHD run would plug into.\n\n" +
                "DEPOSITION LUT (CPU-baked): higher-energy electrons penetrate " +
                "deeper; each altitude's emission mix follows the lifetime/" +
                "quenching model — 557.7 nm green (O 1S, ~0.7 s), 630.0 nm red " +
                "only above ~200 km (O 1D, ~110 s, quenched below), N2+/N2 violet " +
                "fringe for hard >5 keV precipitation. Line colors converted " +
                "CIE 1931 -> linear sRGB. Soft ~1 keV regions get tall red tops; " +
                "hard filaments get sharp low green + violet edges.\n\n" +
                AuroraEnv.Controls;
        }

        void Update()
        {
            cs.SetFloat("_Time", Time.time);
            cs.SetFloat("_DomainKm", DOMAIN_KM);
            cs.SetInt("_Res", FOOT_RES);
            cs.SetTexture(kernel, "_FootprintRW", footprint);
            cs.Dispatch(kernel, FOOT_RES / 8, FOOT_RES / 8, 1);

            mat.SetFloat("_Intensity", intensity);
            mat.SetFloat("_Steps", steps);
        }

        /// <summary>
        /// D(E0, altitude) -> linear-sRGB emission per unit flux.
        /// x-axis: characteristic energy, log 0.5..20 keV. y-axis: 80..400 km.
        /// Simplified numerically from: (a) an MSIS-style deposition peak that
        /// sinks with energy, alt_peak ~ 90 + 90 E^-0.8 km (10 keV -> ~104 km,
        /// 1 keV -> ~180 km); (b) Chapman-type layer shape (sharp below, long
        /// tail above, softer electrons spread higher); (c) collisional
        /// quenching: O(1S) floor ~97 km, O(1D) suppressed below ~200 km;
        /// (d) ionization share below ~108 km -> N2+/N2 violet for hard precip.
        /// </summary>
        Texture2D BuildDepositionLUT(int nE, int nA)
        {
            var tex = new Texture2D(nE, nA, TextureFormat.RGBAFloat, false, true)
            {
                wrapMode = TextureWrapMode.Clamp,
                filterMode = FilterMode.Bilinear,
                name = "DepositionLUT"
            };
            var px = new Color[nE * nA];

            // spectral line colors, CIE 1931 -> linear sRGB (normalized)
            Vector3 c5577 = new Vector3(0.20f, 1f, 0f);
            Vector3 c6300 = new Vector3(1f, 0f, 0f);
            Vector3 c4278 = new Vector3(0.13f, 0f, 1f);
            Vector3 cN21P = new Vector3(1f, 0.06f, 0.05f);

            for (int e = 0; e < nE; e++)
            {
                float E = 0.5f * Mathf.Pow(40f, e / (float)(nE - 1)); // 0.5..20 keV
                float peak = 90f + 90f * Mathf.Pow(E, -0.8f);
                float hAbove = 25f + 120f / (E + 0.8f);

                for (int a = 0; a < nA; a++)
                {
                    float alt = 80f + 320f * a / (nA - 1);
                    float dep = Chapman(alt, peak, 7f, hAbove);

                    float qG = 1f / (1f + Mathf.Exp(-(alt - 97f) / 6f));   // O(1S) quench floor
                    float qR = 1f / (1f + Mathf.Exp(-(alt - 200f) / 16f)); // O(1D) ~110 s quenching

                    float g = dep * qG;
                    float r = dep * qR * 1.6f * Mathf.Clamp01(2.0f / (E + 0.6f)); // soft precip -> red
                    float ion = dep * (1f - 1f / (1f + Mathf.Exp(-(alt - 108f) / 6f)));
                    float v = ion * Mathf.Clamp01(E / 10f);                       // hard precip -> violet

                    Vector3 rgb = c5577 * g + c6300 * (0.55f * r) + (c4278 * 0.8f + cN21P * 0.5f) * (0.7f * v);
                    px[a * nE + e] = new Color(rgb.x, rgb.y, rgb.z, 1f);
                }
            }
            tex.SetPixels(px);
            tex.Apply(false, false);
            return tex;
        }

        static float Chapman(float alt, float peak, float hb, float ha)
        {
            float z = (alt - peak) / (alt < peak ? hb : ha);
            z = Mathf.Clamp(z, -30f, 30f);
            return Mathf.Exp(1f - z - Mathf.Exp(-z));
        }

        void OnDestroy()
        {
            if (footprint != null) footprint.Release();
        }
    }
}
