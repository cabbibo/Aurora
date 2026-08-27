// Procedural night-sky skybox: hashed star field (two depth layers, blackbody
// tints, slow twinkle), a faint fbm Milky Way band, and a weak 557.7 nm
// airglow layer near the horizon (real nightglow is the same O(1S) line as the
// aurora, so it shares the aurora's green).
Shader "Skybox/AuroraStars"
{
    Properties
    {
        _StarIntensity("Star Intensity", Range(0,4)) = 1.6
        _MilkyWay("Milky Way", Range(0,2)) = 1.0
        _Airglow("Airglow", Range(0,2)) = 1.0
    }
    SubShader
    {
        Tags { "Queue"="Background" "RenderType"="Background" "PreviewType"="Skybox" "RenderPipeline"="UniversalPipeline" }
        Cull Off ZWrite Off

        Pass
        {
            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "AuroraCommon.hlsl"

            float _StarIntensity, _MilkyWay, _Airglow;

            struct Attributes { float4 positionOS : POSITION; };
            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float3 dir        : TEXCOORD0;
            };

            Varyings vert(Attributes v)
            {
                Varyings o;
                o.positionCS = TransformObjectToHClip(v.positionOS.xyz);
                o.dir = v.positionOS.xyz;
                return o;
            }

            half4 frag(Varyings i) : SV_Target
            {
                float3 d = normalize(i.dir);
                float3 col = 0;

                // deep night gradient
                float horiz = saturate(d.y);
                col += lerp(float3(0.020,0.026,0.048), float3(0.004,0.006,0.014), pow(horiz, 0.45));
                if (d.y < 0.0) col *= saturate(1.0 + d.y*4.0);

                // 557.7 nm airglow layer just above the horizon
                float ag = exp(-pow((d.y-0.06)*9.0, 2.0));
                col += C_5577 * ag * 0.012 * _Airglow;

                // Milky Way band
                float3 mwN = normalize(float3(0.35, 0.72, 0.25));
                float3 mwU = normalize(cross(mwN, float3(0,0,1)));
                float3 mwV = cross(mwN, mwU);
                float band = exp(-pow(dot(d, mwN)*4.5, 2.0));
                float2 mwUV = float2(dot(d, mwU), dot(d, mwV));
                float mw = 0.010 + 0.035*fbm(mwUV*6.0) + 0.020*fbm(mwUV*20.0);
                col += float3(0.55,0.60,0.75) * band * mw * (0.4 + 0.6*fbm(mwUV*2.3)) * _MilkyWay;

                // stars: two cell layers
                [unroll] for(int L=0; L<2; L++)
                {
                    float sc  = (L==0) ? 90.0  : 220.0;
                    float thr = (L==0) ? 0.90  : 0.965;
                    float3 q = d*sc;
                    float3 idc = floor(q);
                    float3 f = q - idc - 0.5;
                    float h = hash13(idc);
                    if (h > thr)
                    {
                        float3 off = (hash33(idc) - 0.5)*0.7;
                        float dist2 = dot(f-off, f-off);
                        float b = pow((h-thr)/(1.0-thr), 3.0) * ((L==0) ? 3.0 : 1.0);
                        float s = exp(-dist2 * ((L==0) ? 550.0 : 900.0));
                        float tw = 0.75 + 0.25*sin(_Time.y*(2.0+4.0*frac(h*57.0)) + h*100.0);
                        float3 tint = lerp(float3(1.00,0.82,0.62), float3(0.72,0.82,1.00), frac(h*13.7));
                        col += tint * s * b * tw * 2.2 * _StarIntensity;
                    }
                }

                return half4(col, 1);
            }
            ENDHLSL
        }
    }
}
