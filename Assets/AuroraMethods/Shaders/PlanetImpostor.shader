// Analytic Earth for Scene 5: a ray-traced sphere (R = 6371 km, center at
// (0,-6371,0)) rendered on the camera-following proxy dome. Gives the correct
// curved horizon from the ground and the full night-side disk from orbit —
// no giant mesh, no precision issues.
//
// Includes:
//  - moonlit night-side shading (subtle land/ocean fbm, polar snow cap)
//  - limb atmosphere glow (disk rim + halo past the limb)
//  - a CLIMATOLOGICAL AURORAL OVAL around the geomagnetic pole (~24 deg
//    colatitude, matching the site latitude used by the Monte-Carlo sim, so
//    the simulated high-res patch sits ON the oval as its bright segment).
//    This is OVATION-style *context*, faded out below ~300 km camera altitude
//    so it never doubles as fake sky from the ground (approximation: painted
//    at the surface instead of 110 km — negligible except at the limb).
Shader "Aurora/PlanetImpostor"
{
    Properties
    {
        _MoonDir ("Moon direction", Vector) = (0.3,-0.7,0.5,0)
        _OvalGain ("Aurora oval gain", Range(0,4)) = 1.0
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "RenderPipeline"="UniversalPipeline" }
        Pass
        {
            Blend SrcAlpha OneMinusSrcAlpha
            ZWrite Off
            ZTest Always
            Cull Front

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "AuroraCommon.hlsl"

            float4 _MoonDir;
            float _OvalGain;

            static const float  RE = 6371.0;
            static const float3 PC = float3(0, -6371.0, 0);
            // geomagnetic pole direction (site at 65.7N -> colatitude 24.3 deg)
            static const float3 POLE = float3(0.0, 0.9110, 0.4123);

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

            half4 frag(Varyings i) : SV_Target
            {
                float3 ro = _WorldSpaceCameraPos;
                float3 rd = normalize(i.positionWS - ro);
                float t = _Time.y;

                float3 oc = ro - PC;
                float b = dot(oc, rd);
                float disc = b*b - (dot(oc,oc) - RE*RE);

                float3 col = 0;
                float alpha = 0;

                if (disc < 0.0)
                {
                    // miss: atmosphere halo past the limb (closest approach ahead)
                    if (b < 0.0)
                    {
                        float hmin = sqrt(max(dot(oc,oc) - b*b, 0.0)) - RE;
                        float glow = exp(-max(hmin, 0.0)/60.0);
                        col = float3(0.10,0.32,0.28)*glow*0.35
                            + float3(0.15,0.25,0.50)*exp(-max(hmin,0.0)/25.0)*0.30;
                        alpha = saturate(glow*0.55);
                    }
                }
                else
                {
                    float sq = sqrt(disc);
                    float tHit = -b - sq;
                    float tFar = -b + sq;
                    if (tHit > 0.0)
                    {
                        float3 p = ro + rd*tHit;
                        float3 n = normalize(p - PC);

                        // night surface: dark ocean/land + polar snow
                        float2 sc = float2(atan2(n.z, n.x)*1.6, asin(clamp(n.y,-1.0,1.0))*3.2);
                        float landm = smoothstep(0.45, 0.65, fbm(sc*2.0));
                        float3 albedo = lerp(float3(0.015,0.020,0.030), float3(0.035,0.038,0.040), landm);
                        float snow = smoothstep(0.86, 0.96, dot(n, POLE));
                        albedo = lerp(albedo, float3(0.16,0.18,0.22), snow);

                        float3 L = -normalize(_MoonDir.xyz);      // toward the moon
                        float diff = saturate(dot(n, L)*0.6 + 0.4);
                        col = albedo * diff * 1.2;

                        // limb atmosphere on the disk edge
                        float rim = pow(1.0 - saturate(dot(n, -rd)), 4.0);
                        col += float3(0.10,0.30,0.28)*rim*0.5;

                        // ---- climatological auroral oval (orbit-view context) ----
                        float camAlt = length(oc) - RE;
                        float ovalFade = smoothstep(300.0, 1200.0, camAlt) * _OvalGain;
                        if (ovalFade > 0.001)
                        {
                            float th = acos(clamp(dot(n, POLE), -1.0, 1.0)); // magnetic colatitude
                            float3 e1 = normalize(cross(POLE, float3(1,0,0)));
                            float3 e2 = cross(POLE, e1);
                            float phi = atan2(dot(n, e2), dot(n, e1));

                            // oval at 24.3 deg colatitude, ~2 deg wide, folded arcs
                            float band = exp(-pow((th - 0.424)/0.030, 2.0));
                            float folds = 0.35 + 0.65*fbm(float2(phi*5.0 + t*0.04, th*40.0));
                            folds *= 0.6 + 0.4*fbm(float2(phi*17.0 - t*0.06, 1.7));
                            // dim slightly where the Monte-Carlo patch sits (phi ~ 0)
                            float patchDim = 1.0 - 0.55*exp(-pow(phi/0.06, 2.0));
                            float oval = band * folds * patchDim * ovalFade;

                            col += C_5577 * oval * 1.6;                          // green band
                            float bandR = exp(-pow((th - 0.408)/0.040, 2.0));    // red poleward rim
                            col += C_6300 * bandR * folds * patchDim * ovalFade * 0.35;
                        }

                        alpha = 1.0;
                    }
                    else if (tFar > 0.0)
                    {
                        // camera below the surface: opaque dark
                        col = float3(0.005, 0.006, 0.008);
                        alpha = 1.0;
                    }
                }

                return half4(col, alpha);
            }
            ENDHLSL
        }
    }
}
