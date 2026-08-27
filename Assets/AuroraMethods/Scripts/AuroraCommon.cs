using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;
#if ENABLE_INPUT_SYSTEM
using UnityEngine.InputSystem;
#endif

namespace Aurora
{
    /// <summary>
    /// Free-fly camera (new Input System). Hold RMB to look, WASD move,
    /// E/Q up/down, Shift boost, mouse scroll changes speed.
    /// Units: 1 world unit = 1 km.
    /// </summary>
    public class FlyCamera : MonoBehaviour
    {
        public float speed = 8f; // km/s
        float yaw, pitch;

        void Start()
        {
            var e = transform.eulerAngles;
            yaw = e.y;
            pitch = e.x > 180f ? e.x - 360f : e.x;
        }

        void Update()
        {
#if ENABLE_INPUT_SYSTEM
            var kb = Keyboard.current;
            var m = Mouse.current;
            if (kb == null) return;

            if (m != null && m.rightButton.isPressed)
            {
                Vector2 d = m.delta.ReadValue();
                yaw += d.x * 0.12f;
                pitch -= d.y * 0.12f;
                pitch = Mathf.Clamp(pitch, -89f, 89f);
                Cursor.lockState = CursorLockMode.Locked;
            }
            else
            {
                Cursor.lockState = CursorLockMode.None;
            }
            transform.rotation = Quaternion.Euler(pitch, yaw, 0f);

            Vector3 mv = Vector3.zero;
            if (kb.wKey.isPressed) mv += transform.forward;
            if (kb.sKey.isPressed) mv -= transform.forward;
            if (kb.dKey.isPressed) mv += transform.right;
            if (kb.aKey.isPressed) mv -= transform.right;
            if (kb.eKey.isPressed) mv += Vector3.up;
            if (kb.qKey.isPressed) mv -= Vector3.up;

            if (m != null)
            {
                float scroll = m.scroll.ReadValue().y;
                if (Mathf.Abs(scroll) > 0.01f)
                    speed = Mathf.Clamp(speed * Mathf.Pow(1.18f, Mathf.Sign(scroll)), 0.05f, 500f);
            }

            float sp = speed * (kb.leftShiftKey.isPressed ? 8f : 1f);
            transform.position += mv * sp * Time.deltaTime;
#endif
        }

        /// <summary>Teleport to a pose (used by CameraPresets).</summary>
        public void SetView(Vector3 pos, Vector3 euler, float sp)
        {
            transform.SetPositionAndRotation(pos, Quaternion.Euler(euler));
            pitch = euler.x > 180f ? euler.x - 360f : euler.x;
            yaw = euler.y;
            speed = sp;
        }
    }

    [System.Serializable]
    public struct CameraPreset
    {
        public string name;
        public Vector3 pos;
        public Vector3 euler;
        public float speed;
        public CameraPreset(string n, Vector3 p, Vector3 e, float s) { name = n; pos = p; euler = e; speed = s; }
    }

    /// <summary>Number keys 1/2/3 jump between viewpoint presets
    /// (ground observer / satellite / inside the aurora).</summary>
    public class CameraPresets : MonoBehaviour
    {
        public CameraPreset[] presets;
        FlyCamera fly;

        void Start() { fly = GetComponent<FlyCamera>(); }

        void Update()
        {
#if ENABLE_INPUT_SYSTEM
            var kb = Keyboard.current;
            if (kb == null || presets == null) return;
            if (kb.digit1Key.wasPressedThisFrame || kb.numpad1Key.wasPressedThisFrame) Apply(0);
            if (kb.digit2Key.wasPressedThisFrame || kb.numpad2Key.wasPressedThisFrame) Apply(1);
            if (kb.digit3Key.wasPressedThisFrame || kb.numpad3Key.wasPressedThisFrame) Apply(2);
#endif
        }

        public void Apply(int i)
        {
            if (presets == null || i < 0 || i >= presets.Length) return;
            var p = presets[i];
            if (fly != null) fly.SetView(p.pos, p.euler, p.speed);
            else transform.SetPositionAndRotation(p.pos, Quaternion.Euler(p.euler));
        }
    }

    /// <summary>Keeps the sky proxy dome centered on the camera.</summary>
    public class DomeFollow : MonoBehaviour
    {
        public Transform target;
        void LateUpdate() { if (target) transform.position = target.position; }
    }

    /// <summary>Simple IMGUI overlay with the method description + live readout.</summary>
    public class OverlayInfo : MonoBehaviour
    {
        public string title = "";
        [TextArea(3, 20)] public string body = "";
        GUIStyle style;

        void OnGUI()
        {
            if (style == null)
            {
                style = new GUIStyle(GUI.skin.box)
                {
                    alignment = TextAnchor.UpperLeft,
                    fontSize = 12,
                    wordWrap = true,
                    richText = true,
                    padding = new RectOffset(10, 10, 8, 8)
                };
                style.normal.textColor = new Color(0.85f, 0.95f, 1f);
            }
            GUILayout.BeginArea(new Rect(10, 10, 440, 640));
            GUILayout.Box("<b>" + title + "</b>\n\n" + body, style, GUILayout.MaxWidth(440));
            GUILayout.EndArea();
        }
    }

    /// <summary>
    /// Builds the shared night environment: camera, star skybox, ground,
    /// faint moonlight, URP post-processing (bloom + ACES) — all from code so
    /// scenes stay minimal. Units: 1 world unit = 1 km.
    /// </summary>
    public static class AuroraEnv
    {
        public const string Controls =
            "1/2/3: ground / satellite / inside-aurora views\n" +
            "RMB drag: look · WASD: fly · E/Q: up/down · Shift: boost · scroll: speed";

        public static void AddCameraPresets(Camera cam, params CameraPreset[] presets)
        {
            var cp = cam.gameObject.AddComponent<CameraPresets>();
            cp.presets = presets;
        }

        public static Camera CreateCamera(Vector3 pos, Vector3 euler, float farKm = 4000f, float flySpeed = 8f)
        {
            var go = new GameObject("Aurora Camera") { tag = "MainCamera" };
            var cam = go.AddComponent<Camera>();
            go.AddComponent<AudioListener>();
            cam.nearClipPlane = 0.01f;
            cam.farClipPlane = farKm;
            cam.fieldOfView = 65f;
            cam.allowHDR = true;
            cam.transform.SetPositionAndRotation(pos, Quaternion.Euler(euler));
            var data = cam.GetUniversalAdditionalCameraData();
            data.renderPostProcessing = true;
            var fly = go.AddComponent<FlyCamera>();
            fly.speed = flySpeed;
            return cam;
        }

        public static void SetupNight(bool mountains, bool createGround = true)
        {
            EnableDepthTexture();

            // sky + ambient
            var skyShader = Shader.Find("Skybox/AuroraStars");
            if (skyShader != null) RenderSettings.skybox = new Material(skyShader);
            RenderSettings.ambientMode = AmbientMode.Flat;
            RenderSettings.ambientLight = new Color(0.018f, 0.025f, 0.045f);
            RenderSettings.fog = false;

            // faint bluish moonlight
            var moonGO = new GameObject("Moonlight");
            var moon = moonGO.AddComponent<Light>();
            moon.type = LightType.Directional;
            moon.intensity = 0.25f;
            moon.color = new Color(0.70f, 0.80f, 1.00f);
            moon.shadows = LightShadows.Soft;
            moonGO.transform.rotation = Quaternion.Euler(38f, 140f, 0f);

            // snow ground plane (4000 x 4000 km); scenes with an analytic
            // planet impostor skip this and use the real curved surface
            if (createGround)
            {
                var ground = GameObject.CreatePrimitive(PrimitiveType.Plane);
                ground.name = "Ground (snow)";
                ground.transform.localScale = new Vector3(400f, 1f, 400f);
                var gm = new Material(Shader.Find("Universal Render Pipeline/Lit"));
                gm.SetColor("_BaseColor", new Color(0.10f, 0.12f, 0.16f));
                gm.SetFloat("_Smoothness", 0.35f);
                ground.GetComponent<MeshRenderer>().sharedMaterial = gm;
            }

            if (mountains) CreateMountains();
            SetupPost();
        }

        static void CreateMountains()
        {
            // dark ridge silhouettes to the north — demonstrate depth occlusion
            var mm = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            mm.SetColor("_BaseColor", new Color(0.05f, 0.06f, 0.08f));
            mm.SetFloat("_Smoothness", 0.1f);
            Random.InitState(12345);
            for (int i = 0; i < 10; i++)
            {
                var c = GameObject.CreatePrimitive(PrimitiveType.Cube);
                c.name = "Ridge_" + i;
                float h = Random.Range(1.5f, 3.5f);
                c.transform.localScale = new Vector3(Random.Range(15f, 40f), h, Random.Range(6f, 16f));
                c.transform.position = new Vector3(Random.Range(-90f, 90f), h * 0.5f - 0.2f, Random.Range(20f, 90f));
                c.transform.rotation = Quaternion.Euler(0f, Random.Range(-25f, 25f), 0f);
                c.GetComponent<MeshRenderer>().sharedMaterial = mm;
            }
        }

        static void SetupPost()
        {
            var go = new GameObject("PostFX Volume");
            var vol = go.AddComponent<Volume>();
            vol.isGlobal = true;
            vol.priority = 10f;
            var profile = ScriptableObject.CreateInstance<VolumeProfile>();
            var bloom = profile.Add<Bloom>(true);
            bloom.intensity.value = 1.4f;
            bloom.threshold.value = 0.8f;
            bloom.scatter.value = 0.65f;
            var tone = profile.Add<Tonemapping>(true);
            tone.mode.value = TonemappingMode.ACES;
            var vig = profile.Add<Vignette>(true);
            vig.intensity.value = 0.22f;
            vol.sharedProfile = profile;
        }

        static void EnableDepthTexture()
        {
            if (GraphicsSettings.currentRenderPipeline is UniversalRenderPipelineAsset rp)
                rp.supportsCameraDepthTexture = true;
            if (QualitySettings.renderPipeline is UniversalRenderPipelineAsset qrp)
                qrp.supportsCameraDepthTexture = true;
        }

        public static GameObject CreateDome(float radius, Material mat, Transform follow)
        {
            var go = new GameObject("Aurora Dome");
            var mf = go.AddComponent<MeshFilter>();
            mf.sharedMesh = InvertedSphere(24, 48);
            var mr = go.AddComponent<MeshRenderer>();
            mr.sharedMaterial = mat;
            mr.shadowCastingMode = ShadowCastingMode.Off;
            mr.receiveShadows = false;
            go.transform.localScale = Vector3.one * radius;
            var df = go.AddComponent<DomeFollow>();
            df.target = follow;
            return go;
        }

        public static Mesh InvertedSphere(int latSeg, int lonSeg)
        {
            var verts = new Vector3[(latSeg + 1) * (lonSeg + 1)];
            var tris = new int[latSeg * lonSeg * 6];
            int vi = 0;
            for (int la = 0; la <= latSeg; la++)
            {
                float theta = Mathf.PI * la / latSeg;
                for (int lo = 0; lo <= lonSeg; lo++)
                {
                    float phi = 2f * Mathf.PI * lo / lonSeg;
                    verts[vi++] = new Vector3(
                        Mathf.Sin(theta) * Mathf.Cos(phi),
                        Mathf.Cos(theta),
                        Mathf.Sin(theta) * Mathf.Sin(phi));
                }
            }
            int ti = 0;
            for (int la = 0; la < latSeg; la++)
            {
                for (int lo = 0; lo < lonSeg; lo++)
                {
                    int a = la * (lonSeg + 1) + lo;
                    int b = a + lonSeg + 1;
                    // reversed winding -> faces point inward
                    tris[ti++] = a; tris[ti++] = a + 1; tris[ti++] = b;
                    tris[ti++] = a + 1; tris[ti++] = b + 1; tris[ti++] = b;
                }
            }
            var m = new Mesh { name = "InvertedSphere" };
            m.vertices = verts;
            m.triangles = tris;
            m.RecalculateBounds();
            // huge bounds so the dome never frustum-culls while following the camera
            m.bounds = new Bounds(Vector3.zero, Vector3.one * 100000f);
            return m;
        }
    }
}
