using UnityEngine;
#if ENABLE_INPUT_SYSTEM
using UnityEngine.InputSystem;
#endif

namespace Aurora
{
    /// <summary>
    /// METHOD 6 — physically-based whole-globe atmosphere, quality-first.
    /// Brute-force Nishita single scattering (nested sun-transmittance march
    /// per view sample, Hillaire-2020 Rayleigh/Mie/ozone coefficients) — the
    /// terminator, sunset ring, blue limb, and twilight all emerge from the
    /// transport integral. Works from the ground, from ISS altitude, and from
    /// a full-disk orbit. Arrow keys move the sun.
    /// </summary>
    public class FullAtmosphereScene : MonoBehaviour
    {
        [Header("Sun")]
        [Range(-30f, 90f)] public float sunElevationDeg = 10f;
        [Range(-180f, 180f)] public float sunAzimuthDeg = 25f;
        [Tooltip("Automatic sun drift, deg/s (0 = off). Watch the terminator sweep the disk.")]
        [Range(0f, 3f)] public float autoSunDegPerSec = 0.15f;

        [Header("Quality (crank freely — this scene is not built for real time)")]
        [Range(32, 512)] public int viewSteps = 160;
        [Range(8, 64)] public int lightSteps = 24;
        [Range(0.05f, 8f)] public float exposure = 1f;
        [Range(1f, 100f)] public float sunIntensity = 25f;
        [Range(0f, 2f)] public float multiScatterApprox = 0.6f;

        Material mat;
        OverlayInfo overlay;

        void Start()
        {
            var cam = AuroraEnv.CreateCamera(new Vector3(0f, 0.05f, 0f), new Vector3(-10f, 0f, 0f), 60000f, 5f);
            AuroraEnv.AddCameraPresets(cam,
                new CameraPreset("Ground (real sky)", new Vector3(0f, 0.05f, 0f), new Vector3(-10f, 0f, 0f), 5f),
                new CameraPreset("Orbit (whole globe)", new Vector3(0f, 24000f, -10000f), new Vector3(70f, 0f, 0f), 1500f),
                new CameraPreset("ISS limb (420 km)", new Vector3(0f, 420f, -200f), new Vector3(8f, 0f, 0f), 60f));
            AuroraEnv.SetupNight(false, false); // stars + post only; the shader IS the world

            mat = new Material(Shader.Find("Aurora/PhysicalAtmosphere"));
            AuroraEnv.CreateDome(2.2f, mat, cam.transform);

            overlay = gameObject.AddComponent<OverlayInfo>();
            overlay.title = "Method 6 — Physical atmosphere, whole globe (quality-first)";
        }

        void Update()
        {
#if ENABLE_INPUT_SYSTEM
            var kb = Keyboard.current;
            if (kb != null)
            {
                float d = 12f * Time.deltaTime;
                if (kb.leftArrowKey.isPressed) sunAzimuthDeg -= d;
                if (kb.rightArrowKey.isPressed) sunAzimuthDeg += d;
                if (kb.upArrowKey.isPressed) sunElevationDeg += d;
                if (kb.downArrowKey.isPressed) sunElevationDeg -= d;
            }
#endif
            sunAzimuthDeg += autoSunDegPerSec * Time.deltaTime;
            if (sunAzimuthDeg > 180f) sunAzimuthDeg -= 360f;
            sunElevationDeg = Mathf.Clamp(sunElevationDeg, -30f, 90f);

            float el = sunElevationDeg * Mathf.Deg2Rad;
            float az = sunAzimuthDeg * Mathf.Deg2Rad;
            Vector3 sun = new Vector3(Mathf.Cos(el)*Mathf.Sin(az), Mathf.Sin(el), Mathf.Cos(el)*Mathf.Cos(az));

            mat.SetVector("_SunDir", sun);
            mat.SetFloat("_SunIntensity", sunIntensity);
            mat.SetFloat("_Exposure", exposure);
            mat.SetFloat("_ViewSteps", viewSteps);
            mat.SetFloat("_LightSteps", lightSteps);
            mat.SetFloat("_MSBoost", multiScatterApprox);

            overlay.body =
                "Brute-force volumetric single scattering — no LUTs, no sky " +
                "textures. Per view sample, a second ray is marched to the sun " +
                "through the atmosphere, so everything you see is transport:\n\n" +
                "  - Rayleigh (5.802, 13.558, 33.1)e-3/km, H = 8 km -> blue sky, " +
                "red sunsets\n" +
                "  - Mie 3.996e-3/km scatter + absorption, H = 1.2 km, " +
                "Cornette-Shanks g = 0.8 -> haze + the bright forward glow " +
                "around the sun\n" +
                "  - Ozone absorption tent at 25 km -> keeps twilight blue\n" +
                "  - Planet shadow per sample -> the day/night TERMINATOR and " +
                "the thin sunset ring around the dark limb\n" +
                "  - Surface radiance x transmittance -> aerial perspective for " +
                "free; ocean sun glint, clouds, ice caps, night city lights\n\n" +
                "<b>Live:</b> sun elevation " + sunElevationDeg.ToString("F1") +
                " deg, azimuth " + sunAzimuthDeg.ToString("F0") + " deg · " +
                viewSteps + " view x " + lightSteps + " light steps (" +
                (viewSteps*lightSteps/1000) + "k samples/px)\n\n" +
                "ARROW KEYS move the sun — set it just below the horizon from " +
                "the ISS preset for the full sunrise-ring-on-the-limb shot.\n" +
                "Declared approximations: single scattering + constant isotropic " +
                "multi-scatter uplift; procedural surface; no LUT-based multiple " +
                "scattering (Hillaire/Bruneton) — flagged as the upgrade path.\n\n" +
                AuroraEnv.Controls;
        }
    }
}
