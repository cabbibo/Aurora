#ifndef AURORA_COMMON_INCLUDED
#define AURORA_COMMON_INCLUDED

// ============================================================================
// Shared noise + physically-grounded auroral emission model.
//
// Emission bands are hard-coded from the quenching/lifetime table
// (see aurora/03-physically-based-rendering.md §4 and 04-aurora-physics.md):
//   557.7 nm  O(1S->1D)  green   ~100-150 km  (lifetime ~0.7 s)
//   630.0 nm  O(1D->3P)  red     >200 km      (lifetime ~110 s, quenched below)
//   427.8 nm  N2+ 1NG    violet  <~100 km     (prompt, hard precipitation)
//   ~650-680  N2 1PG     deep red lower fringe (prompt)
// Line colors are CIE 1931 2-deg -> linear sRGB (Baranoski-style), normalized.
// ============================================================================

// ---------------- hashes ----------------
float hash11(float p){ p = frac(p*0.1031); p *= p+33.33; p *= p+p; return frac(p); }
float hash12(float2 p){ float3 p3 = frac(float3(p.xyx)*0.1031); p3 += dot(p3, p3.yzx+33.33); return frac((p3.x+p3.y)*p3.z); }
float2 hash22(float2 p){ float3 p3 = frac(float3(p.xyx)*float3(0.1031,0.1030,0.0973)); p3 += dot(p3, p3.yzx+33.33); return frac((p3.xx+p3.yz)*p3.zy); }
float hash13(float3 p3){ p3 = frac(p3*0.1031); p3 += dot(p3, p3.zyx+31.32); return frac((p3.x+p3.y)*p3.z); }
float3 hash33(float3 p3){ p3 = frac(p3*float3(0.1031,0.1030,0.0973)); p3 += dot(p3, p3.yxz+33.33); return frac((p3.xxy+p3.yxx)*p3.zyx); }

// ---------------- value noise + fbm ----------------
float vnoise(float2 p){
    float2 i = floor(p), f = frac(p);
    f = f*f*(3.0-2.0*f);
    float a = hash12(i);
    float b = hash12(i+float2(1,0));
    float c = hash12(i+float2(0,1));
    float d = hash12(i+float2(1,1));
    return lerp(lerp(a,b,f.x), lerp(c,d,f.x), f.y);
}

float fbm(float2 p){
    float s = 0.0, a = 0.5;
    [unroll] for(int i=0;i<5;i++){
        s += a*vnoise(p);
        p = mul(float2x2(1.6,1.2,-1.2,1.6), p);
        a *= 0.5;
    }
    return s;
}

// ---------------- nimitz triangle noise (see aurora/02-nimitz-deep-dive.md) ----------------
float tri(float x){ return clamp(abs(frac(x)-0.5), 0.01, 0.49); }
float2 tri2(float2 p){ return float2(tri(p.x)+tri(p.y), tri(p.y+tri(p.x))); }
float2x2 mm2(float a){ float c = cos(a), s = sin(a); return float2x2(c,s,-s,c); }

// 5-octave triangle-wave fBm with per-octave domain warp; the warp gradient is
// ROTATED by time (not scrolled) which gives the swirling "breathing" motion.
float triNoise2d(float2 p, float spd, float t){
    float z = 1.8, z2 = 2.5, rz = 0.0;
    const float2x2 m2 = float2x2(0.95534,0.29552,-0.29552,0.95534); // ~17.2 deg
    p = mul(mm2(p.x*0.06), p);
    float2 bp = p;
    [loop] for(int i=0;i<5;i++){
        float2 dg = tri2(bp*1.85)*0.75;
        dg = mul(mm2(t*spd), dg);       // time-rotated warp = the animation trick
        p -= dg/z2;                     // domain warp
        bp *= 1.3;
        z2 *= 0.45;  z *= 0.42;
        p *= 1.21 + (rz-1.0)*0.02;      // intensity feedback -> irregular fold spacing
        rz += tri(p.x + tri(p.y))*z;
        p = -mul(m2, p);                // per-octave rotation, decorrelates octaves
    }
    return clamp(1.0/pow(rz*29.0, 1.3), 0.0, 0.55); // sharpen into filaments
}

// ---------------- spectral line colors (linear sRGB, normalized) ----------------
static const float3 C_5577 = float3(0.20, 1.00, 0.00); // O(1S) green
static const float3 C_6300 = float3(1.00, 0.00, 0.00); // O(1D) red
static const float3 C_4278 = float3(0.13, 0.00, 1.00); // N2+ first negative, violet-blue
static const float3 C_N21P = float3(1.00, 0.06, 0.05); // N2 first positive, deep red

// Chapman-type layer profile: peak at 'peak' km, asymmetric scale heights
// (sharp lower edge, long upward tail — the universal auroral vertical shape).
float AuroraChapman(float altKm, float peak, float hBelow, float hAbove){
    float z = (altKm-peak) / lerp(hBelow, hAbove, step(peak, altKm));
    z = clamp(z, -30.0, 30.0);
    return exp(1.0 - z - exp(-z));
}

// Altitude-banded emission color. 'hard' in [0,1] = precipitation hardness:
// harder (higher-energy) electrons penetrate deeper -> lower green peak,
// stronger violet/N2 lower fringe, weaker red top.
float3 AuroraBands(float altKm, float hard){
    // 557.7 nm green: deposition peak sinks with hardness (energy-penetration)
    float gPeak = lerp(150.0, 106.0, hard);
    float g = AuroraChapman(altKm, gPeak, 7.0, 45.0);

    // 630.0 nm red: O(1D) lifetime ~110 s -> collisionally quenched below ~200 km
    float quenchRed = smoothstep(150.0, 230.0, altKm);
    float r = AuroraChapman(altKm, 240.0, 45.0, 110.0) * quenchRed * (0.45 - 0.30*hard);

    // N2+ 427.8 + N2 1PG lower fringe: only hard precipitation reaches <110 km
    float lowFringe = AuroraChapman(altKm, lerp(112.0, 96.0, hard), 4.0, 12.0) * hard;

    return C_5577*g + C_6300*r + (C_4278*0.75 + C_N21P*0.45)*lowFringe*0.5;
}

// Ray vs sphere: returns far intersection distance (or -1 if none).
float RaySphereFar(float3 ro, float3 rd, float3 c, float R){
    float3 oc = ro - c;
    float b = dot(oc, rd);
    float disc = b*b - (dot(oc,oc) - R*R);
    if(disc < 0.0) return -1.0;
    return -b + sqrt(disc);
}
float RaySphereNear(float3 ro, float3 rd, float3 c, float R){
    float3 oc = ro - c;
    float b = dot(oc, rd);
    float disc = b*b - (dot(oc,oc) - R*R);
    if(disc < 0.0) return -1.0;
    return -b - sqrt(disc);
}

#endif // AURORA_COMMON_INCLUDED
