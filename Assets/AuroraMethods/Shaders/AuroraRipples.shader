// METHOD 4 — "Aurora Ripples" renderer, built to the observations in the main
// paper: Li et al. (2025), "Fragmented Aurora-Like Emissions — a Visualization
// of Aurora Aroused Ionospheric Instability Ripples", JGR Space Physics 130,
// e2025JA034225, doi:10.1029/2025JA034225.
//
// The footprint texture is produced live by a 2D E×B / gradient-drift-
// instability plasma sim (GDISim.compute):  R = arc precipitation, G = ripple
// density perturbation at the arc's poleward edge.
//
// Paper-faithful rendering choices:
//  - the ARC renders with the full altitude-banded color model (a real aurora),
//  - the RIPPLES render GREEN-ONLY (557.7 nm; the paper documents NO 630.0 nm
//    red counterpart) in a thin low-E-region layer (~95–120 km) with NO
//    field-aligned vertical extension (also per the paper),
//  - ripples exist only poleward of the arc, appearing during arc retreat.
// Units: 1 world unit = 1 km. x = east (along arc), z = geomagnetic north.
Shader "Aurora/GDIRipples"
{
    Properties
    {
        _Intensity  ("Intensity", Range(0,8)) = 2.6
        _Foot       ("GDI footprint (arc, ripples)", 2D) = "black" {}
        _DomainKm   ("Sim domain (km)", Float) = 256
        _OriginZ    ("World z of sim-domain center", Float) = 0
        _DipTan     ("Field-line lean (arc only)", Range(0,0.5)) = 0.23
        _ArcGain    ("Arc gain", Range(0,4)) = 1.0
        _RippleGain ("Ripple gain", Range(0,8)) = 3.0
        _Steps      ("March steps", Range(16,128)) = 72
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

            TEXTURE2D(_Foot); SAMPLER(sampler_Foot);
            float _Intensity, _DomainKm, _OriginZ, _DipTan, _ArcGain, _RippleGain, _Steps;

            static const float RE = 6371.0;
            static const float ALT_MIN = 85.0;
            static const float ALT_MAX = 320.0;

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
                float t = _Time.y;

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

                t1 = min(t1, t0 + 1400.0);

                int   N  = (int)_Steps;
                float dt = (t1 - t0) / N;
                float jit = hash12(i.positionCS.xy);
                float3 col = 0;

                [loop] for(int k=0; k<N; k++)
                {
                    float3 p = ro + rd*(t0 + (k + jit)*dt);
                    float alt = length(p - C) - RE;

                    // --- ARC: full field-aligned curtain, physical color bands ---
                    float2 xzArc = float2(p.x, p.z - _OriginZ);
                    xzArc.y -= (alt - 110.0)*_DipTan;         // curtains lean along B
                    float2 uvA = xzArc/_DomainKm + 0.5;
                    float efA = smoothstep(0.0,0.03,uvA.x)*smoothstep(1.0,0.97,uvA.x)
                              * smoothstep(0.0,0.03,uvA.y)*smoothstep(1.0,0.97,uvA.y);
                    float arcQ = SAMPLE_TEXTURE2D_LOD(_Foot, sampler_Foot, uvA, 0).r * efA;
                    // along-arc curtain striation
                    float stri = 0.45 + 0.55*fbm(float2(xzArc.x*0.35, xzArc.y*0.10) + float2(t*0.06, 0));
                    col += arcQ * _ArcGain * stri * AuroraBands(alt, 0.62);

                    // --- RIPPLES: green-only, thin E-region sheet, NO field-line
                    //     extension (sampled without the dip lean) ---
                    float2 xzRip = float2(p.x, p.z - _OriginZ);
                    float2 uvR = xzRip/_DomainKm + 0.5;
                    float efR = smoothstep(0.0,0.03,uvR.x)*smoothstep(1.0,0.97,uvR.x)
                              * smoothstep(0.0,0.03,uvR.y)*smoothstep(1.0,0.97,uvR.y);
                    float ripQ = SAMPLE_TEXTURE2D_LOD(_Foot, sampler_Foot, uvR, 0).g * efR;
                    // 557.7 nm only, centered ~105 km (low E region), sharp layer
                    col += ripQ * _RippleGain * C_5577 * AuroraChapman(alt, 105.0, 4.0, 9.0);
                }

                col *= dt * _Intensity * 0.05;
                return half4(col, 1);
            }
            ENDHLSL
        }
    }
}
