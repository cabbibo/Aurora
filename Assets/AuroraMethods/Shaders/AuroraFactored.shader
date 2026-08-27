// METHOD 3 — Lawlor–Genetti factored volume (family D, the physically-based
// one). The 3D emission field is factored into
//
//     emission(p) = F(uv(p)) x D(E0(uv(p)), altitude(p))
//
// F  = 2D electron-precipitation footprint (flux Q + characteristic energy E0),
//      generated each frame on the GPU (FootprintSim.compute) — the slot a real
//      OVATION Prime / SWMF flux map would plug into.
// D  = deposition LUT (energy x altitude -> spectral emission), precomputed on
//      the CPU from the quenching/lifetime + energy-penetration model
//      (stand-in for MSIS/GLOW; see FactoredAuroraScene.BuildDepositionLUT).
//
// March is uniform-step through the real 85–400 km shell, purely additive.
// Units: 1 world unit = 1 km.
Shader "Aurora/FactoredPhysical"
{
    Properties
    {
        _Intensity ("Intensity", Range(0,8)) = 2.4
        _Footprint ("Footprint (Q, E0)", 2D) = "black" {}
        _DepositionLUT ("Deposition LUT", 2D) = "black" {}
        _DomainKm  ("Footprint domain (km)", Float) = 1024
        _DipTan    ("Field-line lean", Range(0,0.5)) = 0.23
        _Steps     ("March steps", Range(16,160)) = 80
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "RenderPipeline"="UniversalPipeline" }
        Pass
        {
            Blend One One
            ZWrite Off
            ZTest Always
            Cull Front

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"
            #include "AuroraCommon.hlsl"

            TEXTURE2D(_Footprint);      SAMPLER(sampler_Footprint);
            TEXTURE2D(_DepositionLUT);  SAMPLER(sampler_DepositionLUT);
            float _Intensity, _DomainKm, _DipTan, _Steps;

            static const float RE = 6371.0;
            static const float ALT_MIN = 85.0;
            static const float ALT_MAX = 400.0;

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
                float3 C = float3(0, -RE, 0);

                float altC = length(ro - C) - RE;
                float t0, t1;
                if (altC < ALT_MIN)
                {
                    t0 = RaySphereFar(ro, rd, C, RE + ALT_MIN);
                    t1 = RaySphereFar(ro, rd, C, RE + ALT_MAX);
                }
                else if (altC < ALT_MAX)
                {
                    t0 = 0.0;
                    t1 = RaySphereFar(ro, rd, C, RE + ALT_MAX);
                    float ti = RaySphereNear(ro, rd, C, RE + ALT_MIN);
                    if (ti > 0.0) t1 = min(t1, ti);
                }
                else
                {
                    t0 = RaySphereNear(ro, rd, C, RE + ALT_MAX);
                    t1 = RaySphereFar (ro, rd, C, RE + ALT_MAX);
                    if (t0 < 0.0) return half4(0,0,0,1);
                }
                if (t1 <= t0) return half4(0,0,0,1);

                // occlusion vs scene depth
                float2 suv = i.positionCS.xy / _ScreenParams.xy;
                float rawD = SampleSceneDepth(suv);
                float eyeD = LinearEyeDepth(rawD, _ZBufferParams);
                if (eyeD < _ProjectionParams.z * 0.98)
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

                t1 = min(t1, t0 + 2000.0);

                int   N  = (int)_Steps;
                float dt = (t1 - t0) / N;
                float jit = hash12(i.positionCS.xy);
                float3 col = 0;

                [loop] for(int k=0; k<N; k++)
                {
                    float3 p = ro + rd*(t0 + (k + jit)*dt);
                    float alt = length(p - C) - RE;

                    // uv(p): project the march point down the (leaned) field line
                    float2 xz = p.xz;
                    xz.y -= (alt - 110.0)*_DipTan;
                    float2 uv = xz/_DomainKm + 0.5;

                    // edge fade so the footprint border doesn't cut hard
                    float ef = smoothstep(0.0,0.03,uv.x)*smoothstep(1.0,0.97,uv.x)
                             * smoothstep(0.0,0.03,uv.y)*smoothstep(1.0,0.97,uv.y);

                    float4 f = SAMPLE_TEXTURE2D_LOD(_Footprint, sampler_Footprint, uv, 0);
                    float Q  = f.r * ef;        // energy flux
                    float E0 = max(f.g, 0.5);   // characteristic energy, keV

                    // D(E0, alt): energy axis is log 0.5..20 keV, altitude 80..400 km
                    float lu = saturate(log2(E0/0.5)/log2(40.0));
                    float lv = saturate((alt - 80.0)/320.0);
                    float3 dep = SAMPLE_TEXTURE2D_LOD(_DepositionLUT, sampler_DepositionLUT, float2(lu, lv), 0).rgb;

                    col += Q * dep;
                }

                col *= dt * _Intensity * 0.05;
                return half4(col, 1);
            }
            ENDHLSL
        }
    }
}
