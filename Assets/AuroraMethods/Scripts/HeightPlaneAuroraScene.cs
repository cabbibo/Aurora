using UnityEngine;

namespace Aurora
{
    /// <summary>
    /// METHOD 1 — nimitz height-plane stack (family A). Builds the whole scene
    /// at runtime: camera, night environment, and a large inward dome carrying
    /// the 2.5D screen-space aurora shader.
    /// </summary>
    public class HeightPlaneAuroraScene : MonoBehaviour
    {
        [Range(0f, 1f)] public float precipitationHardness = 0.55f;
        [Range(0f, 6f)] public float intensity = 1.4f;

        Material mat;

        void Start()
        {
            var cam = AuroraEnv.CreateCamera(new Vector3(0f, 0.05f, 0f), new Vector3(-22f, 0f, 0f), 15000f, 6f);
            AuroraEnv.AddCameraPresets(cam,
                new CameraPreset("Ground", new Vector3(0f, 0.05f, 0f), new Vector3(-22f, 0f, 0f), 6f),
                new CameraPreset("Satellite", new Vector3(0f, 1200f, -700f), new Vector3(55f, 0f, 0f), 150f),
                new CameraPreset("Inside aurora", new Vector3(0f, 105f, 40f), new Vector3(-5f, 0f, 0f), 30f));
            AuroraEnv.SetupNight(false);

            mat = new Material(Shader.Find("Aurora/HeightPlaneStack"));
            mat.SetFloat("_Hardness", precipitationHardness);
            mat.SetFloat("_Intensity", intensity);
            AuroraEnv.CreateDome(9000f, mat, cam.transform);

            var ov = gameObject.AddComponent<OverlayInfo>();
            ov.title = "Method 1 — Height-plane stack (nimitz, family A, 2.5D)";
            ov.body =
                "The most-copied real-time aurora: NOT a volume march. 50 analytic " +
                "ray-plane intersections at rising altitudes; one 2D triangle-noise " +
                "sample per plane; additive HDR accumulation. Zero textures, pure ALU. " +
                "Motion comes from a TIME-ROTATED domain warp (folds swirl in place " +
                "instead of scrolling).\n\n" +
                "Scientific upgrade: the artist sine color ramp is replaced by the " +
                "physical altitude bands — N2+/N2 violet fringe low (<110 km), " +
                "557.7 nm O(1S) green middle (~100-150 km), 630.0 nm O(1D) red top " +
                "(>200 km, lifetime/quenching model).\n\n" +
                "Limits (by construction): no parallax, no terrain occlusion, no " +
                "fly-through — it IS the sky. Try presets 2/3: the aurora looks " +
                "IDENTICAL from orbit or from 'inside', because there is no 3D " +
                "position — this is the limitation methods 2-5 exist to fix.\n\n" +
                AuroraEnv.Controls;
        }

        void Update()
        {
            if (mat != null)
            {
                mat.SetFloat("_Hardness", precipitationHardness);
                mat.SetFloat("_Intensity", intensity);
            }
        }
    }
}
