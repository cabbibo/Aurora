// METHOD 5 — raymarcher for the first-principles emission volume.
// Unlike methods 1-4, NOTHING here shapes the aurora: the 3D texture already
// contains per-voxel line emission (linear sRGB) produced by the Monte-Carlo
// electron transport + photochemistry compute pass (ElectronPrecip.compute).
// This pass just integrates it along the ray (purely emissive medium ->
// a single additive integral; no absorption, no scattering, no ordering).
// Units: 1 world unit = 1 km.
Shader "Aurora/FirstPrinciples"
{
    Properties
    {
        _Intensity ("Intensity", Range(0,10)) = 3.0
        _EmisVol   ("Emission volume", 3D) = "black" {}
        _Steps     ("March steps", Range(32,256)) = 128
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

            TEXTURE3D(_EmisVol); SAMPLER(sampler_EmisVol);
            float _Intensity, _Steps;
            float3 _BoundsMin, _BoundsMax;   // world-km AABB of the sim volume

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

            // slab test
            bool RayBox(float3 ro, float3 rd, out float t0, out float t1)
            {
                float3 inv = 1.0 / rd;
                float3 ta = (_BoundsMin - ro) * inv;
                float3 tb = (_BoundsMax - ro) * inv;
                float3 tmin = min(ta, tb);
                float3 tmax = max(ta, tb);
                t0 = max(max(tmin.x, tmin.y), tmin.z);
                t1 = min(min(tmax.x, tmax.y), tmax.z);
                t0 = max(t0, 0.0);
                return t1 > t0;
            }

            half4 frag(Varyings i) : SV_Target
            {
                float3 ro = _WorldSpaceCameraPos;
                float3 rd = normalize(i.positionWS - ro);

                float t0, t1;
                if (!RayBox(ro, rd, t0, t1)) return half4(0,0,0,1);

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
                // planet occlusion: no aurora from behind the limb
                float tp = RaySphereNear(ro, rd, float3(0,-6371.0,0), 6371.0);
                if (tp > 0.0)
                {
                    if (tp < t0) return half4(0,0,0,1);
                    t1 = min(t1, tp);
                }
                if (t1 <= t0) return half4(0,0,0,1);

                int   N  = (int)_Steps;
                float dt = (t1 - t0) / N;
                float jit = hash12(i.positionCS.xy);
                float3 inv = 1.0 / (_BoundsMax - _BoundsMin);
                float3 col = 0;

                [loop] for(int k=0; k<N; k++)
                {
                    float3 p = ro + rd*(t0 + (k + jit)*dt);
                    float3 uvw = (p - _BoundsMin) * inv;
                    col += SAMPLE_TEXTURE3D_LOD(_EmisVol, sampler_EmisVol, uvw, 0).rgb;
                }

                col *= dt * _Intensity * 0.05;
                return half4(col, 1);
            }
            ENDHLSL
        }
    }
}
