// METHOD 2 — Volume-bounded raymarch (family B). A genuine march through the
// real auroral shell: two concentric spheres around the actual Earth radius
// (layer 90–300 km, the true luminous altitude range), fixed-step sampling of
// a curtain density field, additive HDR emission (no absorption/scattering —
// the rendering equation collapses to a single integral along the ray).
//
// vs Method 1: real 3D placement, parallax, camera fly-through, and terrain
// occlusion via the camera depth texture.
// Density recipe: counter-scrolled difference-of-noise ridges (Theunissen)
// under a large-scale domain warp; curtains lean along the geomagnetic field
// (dip-angle tilt). Color from the physical altitude bands.
// Units: 1 world unit = 1 km.
Shader "Aurora/VolumeRaymarch"
{
    Properties
    {
        _Intensity ("Intensity", Range(0,8)) = 2.2
        _Hardness  ("Precipitation hardness", Range(0,1)) = 0.6
        _AltMin    ("Layer bottom (km)", Float) = 90
        _AltMax    ("Layer top (km)", Float) = 300
        _DipTan    ("Field-line lean (tan of 90-dip)", Range(0,0.5)) = 0.23
        _Steps     ("March steps", Range(16,128)) = 64
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "RenderPipeline"="UniversalPipeline" }
        Pass
        {
            Blend One One
            ZWrite Off
            ZTest Always            // proxy dome; occlusion done vs depth texture
            Cull Front

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"
            #include "AuroraCommon.hlsl"

            float _Intensity, _Hardness, _AltMin, _AltMax, _DipTan;
            float _Steps;

            static const float RE = 6371.0; // km

            struct Attributes { float4 positionOS : POSITION; };
            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float3 positionWS : TEXCOORD0;
            };

            Varyings vert(Attributes v)
            {
                Varyings o;
                o.positionWS = TransformObjectToWorld(v.positionOS.xyz);
                o.positionCS = TransformWorldToHClip(o.positionWS);
                return o;
            }

            // horizontal curtain density: arcs (Gaussian bands in magnetic north z)
            // x filament ridges x fine along-arc striation
            float CurtainDensity(float2 xz, float t)
            {
                // large-scale drapery folds via domain warp
                float2 q = xz*0.012;
                float2 w = float2(fbm(q + t*0.010), fbm(q + float2(5.2,1.3) - t*0.008)) - 0.5;
                float2 xw = xz + w*55.0;

                // two auroral arcs
                float z1 = 55.0 + 22.0*sin(xw.x*0.006 + t*0.03) + 30.0*(fbm(float2(xw.x*0.008, t*0.015)) - 0.5);
                float z2 = -25.0 + 16.0*sin(xw.x*0.004 - t*0.02 + 2.0);
                float band = exp(-0.5*pow((xw.y-z1)/13.0, 2.0))
                           + 0.5*exp(-0.5*pow((xw.y-z2)/9.0, 2.0));

                // Theunissen ridges: abs(noiseA - noiseB), counter-scrolled
                float a = fbm(float2(xw.x*0.045, xw.y*0.020) + t*0.035);
                float b = fbm(float2(xw.x*0.075, xw.y*0.033) - t*0.028 + 3.7);
                float ridge = pow(saturate(1.0 - abs(a-b)*2.6), 5.0);

                // ~1.5 km along-arc striation
                float stri = 0.55 + 0.45*vnoise(float2(xw.x*0.7, xw.y*0.25) + float2(t*0.05, 0));

                return band * (0.15 + ridge) * stri;
            }

            half4 frag(Varyings i) : SV_Target
            {
                float3 ro = _WorldSpaceCameraPos;
                float3 rd = normalize(i.positionWS - ro);
                float3 C = float3(0, -RE, 0);              // planet center
                float t = _Time.y;

                // shell entry/exit
                float altC = length(ro - C) - RE;
                float t0, t1;
                if (altC < _AltMin)
                {
                    t0 = RaySphereFar(ro, rd, C, RE + _AltMin);
                    t1 = RaySphereFar(ro, rd, C, RE + _AltMax);
                }
                else if (altC < _AltMax)
                {
                    t0 = 0.0;
                    t1 = RaySphereFar(ro, rd, C, RE + _AltMax);
                    float ti = RaySphereNear(ro, rd, C, RE + _AltMin);
                    if (ti > 0.0) t1 = min(t1, ti);        // ray dives back under the layer
                }
                else
                {
                    t0 = RaySphereNear(ro, rd, C, RE + _AltMax);
                    t1 = RaySphereFar (ro, rd, C, RE + _AltMax);
                    if (t0 < 0.0) return half4(0,0,0,1);
                }
                if (t1 <= t0) return half4(0,0,0,1);

                // occlusion against scene depth (terrain hides the aurora)
                float2 suv = i.positionCS.xy / _ScreenParams.xy;
                float rawD = SampleSceneDepth(suv);
                float eyeD = LinearEyeDepth(rawD, _ZBufferParams);
                bool isSky = eyeD > _ProjectionParams.z * 0.98;
                if (!isSky)
                {
                    float3 fwd = -normalize(float3(UNITY_MATRIX_V._m20, UNITY_MATRIX_V._m21, UNITY_MATRIX_V._m22));
                    float sceneT = eyeD / max(dot(rd, fwd), 1e-3);
                    if (sceneT < t0) return half4(0,0,0,1);
                    t1 = min(t1, sceneT);
                }

                // planet occlusion: kill shell segments behind the limb
                float tp = RaySphereNear(ro, rd, C, RE);
                if (tp > 0.0)
                {
                    if (tp < t0) return half4(0,0,0,1);
                    t1 = min(t1, tp);
                }

                t1 = min(t1, t0 + 1600.0);                 // bound grazing/limb rays

                int   N  = (int)_Steps;
                float dt = (t1 - t0) / N;
                float jit = hash12(i.positionCS.xy);       // start jitter kills banding
                float3 col = 0;

                // uniform work, no data-dependent branches (Lawlor's GPU lesson:
                // branching to skip empty space is SLOWER than sampling it)
                [loop] for(int k=0; k<N; k++)
                {
                    float3 p = ro + rd*(t0 + (k + jit)*dt);
                    float alt = length(p - C) - RE;

                    // field-aligned lean: displace the horizontal sample along
                    // magnetic north with altitude (dip ~77 deg at auroral lat)
                    float2 xz = p.xz;
                    xz.y -= (alt - 110.0)*_DipTan;

                    float dens = CurtainDensity(xz, t);
                    col += AuroraBands(alt, _Hardness) * dens;
                }

                col *= dt * _Intensity * 0.05;
                return half4(col, 1);
            }
            ENDHLSL
        }
    }
}
