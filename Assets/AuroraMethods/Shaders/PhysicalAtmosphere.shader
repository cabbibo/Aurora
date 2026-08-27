// METHOD 6 — Physically-based whole-globe atmosphere (quality-first).
//
// Brute-force Nishita-style volumetric single scattering with the coefficient
// set from Hillaire 2020 ("A Scalable and Production Ready Sky and Atmosphere
// Rendering Technique") — but with NO LUTs: for every view-ray sample we march
// a secondary ray to the sun through the atmosphere (nested integral), so the
// day side, the sunset/terminator ring, the blue limb band, and twilight all
// EMERGE from the transport. Not optimized for real time by design.
//
//   Rayleigh: beta = (5.802, 13.558, 33.1)e-3 /km, H = 8 km, phase 3/16pi(1+mu^2)
//   Mie:      scatter 3.996e-3 /km, absorb 4.44e-4 /km, H = 1.2 km,
//             Cornette-Shanks phase, g = 0.80
//   Ozone:    absorption (0.650, 1.881, 0.085)e-3 /km, tent profile centered
//             25 km, half-width 15 km (keeps twilight blue)
//   Atmosphere shell: 6371 -> 6471 km. Rays fast-forward analytically to the
//   shell, so empty space costs nothing.
//
// Composited with Blend One SrcAlpha: output alpha = mean view transmittance,
// so the star skybox behind is correctly attenuated by the atmosphere.
// Surface: sun-lit procedural continents/ocean (specular glint), clouds, ice
// caps, night-side city lights; aerial perspective falls out of the march.
Shader "Aurora/PhysicalAtmosphere"
{
    Properties
    {
        _SunDir      ("Sun direction", Vector) = (0, 0.15, 0.99, 0)
        _SunIntensity("Sun intensity", Range(1,100)) = 25
        _Exposure    ("Exposure", Range(0.05,8)) = 1.0
        _ViewSteps   ("View steps", Range(32,512)) = 160
        _LightSteps  ("Light steps", Range(8,64)) = 24
        _MieG        ("Mie g", Range(0,0.99)) = 0.80
        _MSBoost     ("Multi-scatter approx", Range(0,2)) = 0.6
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "RenderPipeline"="UniversalPipeline" }
        Pass
        {
            Blend One SrcAlpha      // dst = src + T * dst  (T attenuates stars)
            ZWrite Off
            ZTest Always
            Cull Front

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "AuroraCommon.hlsl"

            float4 _SunDir;
            float _SunIntensity, _Exposure, _ViewSteps, _LightSteps, _MieG, _MSBoost;

            static const float  RB = 6371.0;               // planet radius, km
            static const float  RT = 6471.0;               // atmosphere top
            static const float3 PC = float3(0, -6371.0, 0);
            static const float3 POLE = float3(0.0, 0.9110, 0.4123);

            static const float3 BETA_R = float3(5.802e-3, 13.558e-3, 33.100e-3); // /km
            static const float  BETA_MS = 3.996e-3;
            static const float  BETA_MA = 4.440e-4;
            static const float3 BETA_O  = float3(0.650e-3, 1.881e-3, 0.085e-3);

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

            // altitude -> (rayleigh, mie, ozone) relative densities
            float3 Densities(float h)
            {
                float dR = exp(-max(h,0.0)/8.0);
                float dM = exp(-max(h,0.0)/1.2);
                float dO = max(0.0, 1.0 - abs(h - 25.0)/15.0);
                return float3(dR, dM, dO);
            }

            float3 Extinction(float3 d)
            {
                return BETA_R*d.x + (BETA_MS + BETA_MA)*d.y + BETA_O*d.z;
            }

            // optical depth from p to the top of the atmosphere along dir
            float3 SunOpticalDepth(float3 p, float3 sunDir, int steps)
            {
                float tExit = RaySphereFar(p, sunDir, PC, RT);
                float ds = tExit / steps;
                float3 od = 0;
                for (int i = 0; i < steps; i++)
                {
                    float3 q = p + sunDir*(i + 0.5)*ds;
                    od += Extinction(Densities(length(q - PC) - RB)) * ds;
                }
                return od;
            }

            // procedural sun-lit surface radiance
            float3 SurfaceRadiance(float3 p, float3 rd, float3 sunDir)
            {
                float3 n = normalize(p - PC);
                float diffRaw = dot(n, sunDir);
                float diff = saturate(diffRaw);

                float2 sc = float2(atan2(n.z, n.x)*1.6, asin(clamp(n.y,-1.0,1.0))*3.2);
                float landm = smoothstep(0.45, 0.62, fbm(sc*2.0));
                float variety = fbm(sc*7.0 + 4.2);

                float3 ocean = float3(0.012, 0.032, 0.075);
                float3 land = lerp(float3(0.050,0.058,0.028), float3(0.110,0.085,0.050), variety);
                float3 alb = lerp(ocean, land, landm);

                float caps = smoothstep(0.80, 0.92, abs(dot(n, POLE)));
                alb = lerp(alb, float3(0.80,0.83,0.88), caps);

                // clouds (~coverage field, slow drift)
                float cl = smoothstep(0.50, 0.72,
                    fbm(sc*3.0 + float2(fbm(sc*6.0 + _Time.y*0.002), 0)*1.5 + _Time.y*0.001));
                alb = lerp(alb, float3(0.85,0.87,0.90), cl*0.9);

                float3 L = alb * diff * _SunIntensity / 3.14159;

                // ocean specular sun glint
                float3 h = normalize(sunDir - rd);
                float spec = pow(saturate(dot(n, h)), 400.0) * (1.0-landm) * (1.0-cl) * (caps < 0.5 ? 1.0 : 0.0);
                L += spec * diff * _SunIntensity * 0.6;

                // night-side city lights on land
                float night = smoothstep(0.0, -0.15, diffRaw);
                float li = pow(vnoise(sc*220.0), 9.0) * smoothstep(0.4, 0.7, fbm(sc*11.0));
                L += float3(1.0, 0.75, 0.45) * li * landm * (1.0-cl) * night * 3.0;

                return L;
            }

            half4 frag(Varyings i) : SV_Target
            {
                float3 ro = _WorldSpaceCameraPos;
                float3 rd = normalize(i.positionWS - ro);
                float3 sunDir = normalize(_SunDir.xyz);
                float mu = dot(rd, sunDir);

                // sun disc (angular radius ~0.267 deg), seen where not blocked
                float sunDisc = smoothstep(0.99989, 0.99996, mu) * _SunIntensity * 120.0;

                // atmosphere shell entry/exit — fast-forward through empty space
                float3 oc = ro - PC;
                float b = dot(oc, rd);
                float discT = b*b - (dot(oc,oc) - RT*RT);
                if (discT < 0.0)   // never touches the atmosphere: stars + sun only
                    return half4(float3(1,1,1)*sunDisc*_Exposure, 1);

                float t0 = max(-b - sqrt(discT), 0.0);
                float t1 = -b + sqrt(discT);

                float tp = RaySphereNear(ro, rd, PC, RB);
                bool hitPlanet = tp > 0.0;
                if (hitPlanet) t1 = tp;
                if (t1 <= t0) return half4(float3(1,1,1)*sunDisc*_Exposure, 1);

                int   N  = (int)_ViewSteps;
                int   NL = (int)_LightSteps;
                float dt = (t1 - t0) / N;
                float jit = hash12(i.positionCS.xy);

                float phaseR = 3.0/(16.0*3.14159)*(1.0 + mu*mu);
                float g = _MieG;
                float phaseM = 3.0/(8.0*3.14159) * ((1.0-g*g)*(1.0+mu*mu))
                             / ((2.0+g*g) * pow(1.0 + g*g - 2.0*g*mu, 1.5));

                float3 tau = 0;         // view optical depth
                float3 inscatter = 0;

                [loop] for (int k = 0; k < N; k++)
                {
                    float3 p = ro + rd*(t0 + (k + jit)*dt);
                    float h = length(p - PC) - RB;
                    float3 d = Densities(h);

                    float3 Tview = exp(-tau);

                    // sun visibility: planet shadow gives the terminator
                    float tShadow = RaySphereNear(p, sunDir, PC, RB*0.9999);
                    if (tShadow < 0.0)
                    {
                        float3 Tsun = exp(-SunOpticalDepth(p, sunDir, NL));
                        float3 S = BETA_R*d.x*phaseR + BETA_MS*d.y*phaseM;
                        inscatter += Tview * Tsun * S * dt * _SunIntensity;
                    }

                    // cheap isotropic multiple-scattering uplift (documented approx)
                    inscatter += Tview * (BETA_R*d.x + BETA_MS*d.y) * (0.25/3.14159)
                               * _MSBoost * dt * _SunIntensity * 0.05;

                    tau += Extinction(d) * dt;
                }

                float3 Tend = exp(-tau);
                float3 col = inscatter;

                if (hitPlanet)
                    col += Tend * SurfaceRadiance(ro + rd*tp, rd, sunDir);
                else
                    col += Tend * sunDisc;

                // alpha = mean transmittance -> stars attenuate correctly
                float aT = hitPlanet ? 0.0 : dot(Tend, 1.0/3.0);
                return half4(col * _Exposure, aT);
            }
            ENDHLSL
        }
    }
}
