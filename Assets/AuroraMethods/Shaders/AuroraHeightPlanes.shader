// METHOD 1 — Height-plane stack (nimitz "Auroras", family A; 2.5D, NOT a
// volume march). 50 analytic ray-plane intersections at rising altitudes, one
// 2D triangle-noise sample per plane, additive HDR accumulation.
// See aurora/02-nimitz-deep-dive.md for the line-by-line source annotation.
//
// Scientific upgrade over the original: the artist three-phase-sine color ramp
// is replaced by the physical altitude->emission bands (AuroraBands), so the
// vertical color order is the real one: violet/N2 fringe low, 557.7 nm green
// middle, 630.0 nm red top (quenching/lifetime model).
Shader "Aurora/HeightPlaneStack"
{
    Properties
    {
        _Intensity ("Intensity", Range(0,6)) = 1.4
        _Hardness  ("Precipitation hardness", Range(0,1)) = 0.55
        _NoiseScale("Noise scale", Range(0.2,4)) = 1.0
        _TimeScale ("Time scale", Range(0,4)) = 1.0
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "RenderPipeline"="UniversalPipeline" }
        Pass
        {
            Blend One One          // purely emissive medium -> strictly additive
            ZWrite Off
            Cull Front             // inward-facing dome

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "AuroraCommon.hlsl"

            float _Intensity, _Hardness, _NoiseScale, _TimeScale;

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
                float3 rd = normalize(i.positionWS - _WorldSpaceCameraPos);
                float t = _Time.y * _TimeScale;

                // horizon fade (also kills below-horizon work)
                float fade = saturate(rd.y*15.0 + 0.4);
                if (fade <= 0.002) return half4(0,0,0,1);

                float3 ro = float3(0,0,0);           // virtual origin — this IS the sky
                float3 col = 0;
                float3 avg = 0;
                float2 pix = i.positionCS.xy;

                [loop] for(int k=0; k<50; k++)
                {
                    float fi = (float)k;
                    // per-pixel dither, ramped in over the first 15 planes
                    float of = 0.006*hash12(pix)*smoothstep(0.0,15.0,fi);
                    // ray ∩ plane at super-linearly rising height; the rd.y*2+0.4
                    // denominator bends the plane stack into an overhead dome
                    float pt = ((0.8 + pow(fi,1.4)*0.002) - ro.y) / (rd.y*2.0 + 0.4) - of;
                    float3 bpos = ro + pt*rd;
                    float rzt = triNoise2d(bpos.zx*_NoiseScale, 0.06, t);

                    // map plane index -> physical altitude band (90..270 km)
                    float altKm = 90.0 + 180.0*pow(fi/49.0, 1.15);
                    float3 c2 = AuroraBands(altKm, _Hardness) * rzt;

                    avg = lerp(avg, c2, 0.5);                          // vertical low-pass
                    col += avg * exp2(-fi*0.05 - 2.4) * smoothstep(0.0,5.0,fi);
                }

                col *= fade;
                return half4(col * _Intensity * 2.2, 1);
            }
            ENDHLSL
        }
    }
}
