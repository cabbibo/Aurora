using UnityEngine;

namespace Aurora
{
    /// <summary>
    /// METHOD 2 — true volume-bounded raymarch (family B): a real march through
    /// the 90-300 km auroral shell around the actual Earth radius, with
    /// parallax, fly-through, and terrain occlusion via the depth texture.
    /// </summary>
    public class VolumeRaymarchAuroraScene : MonoBehaviour
    {
        [Range(0f, 1f)] public float precipitationHardness = 0.6f;
        [Range(0f, 8f)] public float intensity = 2.2f;
        [Range(16, 128)] public int steps = 64;

        Material mat;

        void Start()
        {
            var cam = AuroraEnv.CreateCamera(new Vector3(0f, 0.05f, -40f), new Vector3(-18f, 0f, 0f), 15000f, 10f);
            AuroraEnv.AddCameraPresets(cam,
                new CameraPreset("Ground", new Vector3(0f, 0.05f, -40f), new Vector3(-18f, 0f, 0f), 10f),
                new CameraPreset("Satellite", new Vector3(0f, 1300f, -800f), new Vector3(52f, 0f, 0f), 150f),
                new CameraPreset("Inside aurora", new Vector3(0f, 130f, 55f), new Vector3(3f, 90f, 0f), 25f));
            AuroraEnv.SetupNight(true); // with ridge silhouettes -> shows occlusion

            mat = new Material(Shader.Find("Aurora/VolumeRaymarch"));
            AuroraEnv.CreateDome(2f, mat, cam.transform); // proxy dome; march is analytic

            var ov = gameObject.AddComponent<OverlayInfo>();
            ov.title = "Method 2 — Volume-bounded raymarch (family B)";
            ov.body =
                "A genuine fixed-step march between two concentric spheres at the " +
                "real luminous altitudes (90-300 km, Earth radius 6371 km; " +
                "1 unit = 1 km). Purely emissive medium: no absorption or " +
                "scattering, so the rendering equation collapses to one additive " +
                "integral along the ray.\n\n" +
                "Density = arc bands x counter-scrolled difference-of-noise ridges " +
                "(abs(a-b) crease trick) x fine striation, under a large domain " +
                "warp. Curtains lean along the geomagnetic field (dip-angle tilt). " +
                "Color from the physical altitude bands.\n\n" +
                "Uniform work, variable bounds — no data-dependent branching " +
                "(branch-skipping empty space is SLOWER on GPU: warp divergence). " +
                "The dark ridges to the north occlude the aurora via the camera " +
                "depth texture. Fly toward/through the curtains to see parallax.\n\n" +
                AuroraEnv.Controls;
        }

        void Update()
        {
            if (mat != null)
            {
                mat.SetFloat("_Hardness", precipitationHardness);
                mat.SetFloat("_Intensity", intensity);
                mat.SetFloat("_Steps", steps);
            }
        }
    }
}
