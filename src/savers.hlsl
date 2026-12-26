// Eight full-screen screensavers. Written for shader model 4.0 (Xbox One UWP, D3D feature level 10.0).
cbuffer C : register(b0) { float2 R; float T; float Fade; float Seed; float3 Pad; };

float4 VS(uint id : SV_VertexID) : SV_Position {
    float2 u = float2((id << 1) & 2, id & 2);
    return float4(u * float2(2, -2) + float2(-1, 1), 0, 1);
}

float2 P(float4 pos) { float2 p = (2 * pos.xy - R) / R.y; p.y = -p.y; return p; }
float  h1(float2 p) { float3 q = frac(float3(p.xyx) * .1031); q += dot(q, q.yzx + 33.33); return frac((q.x + q.y) * q.z); }
float2 h2(float2 p) { float3 q = frac(float3(p.xyx) * float3(.1031, .1030, .0973)); q += dot(q, q.yzx + 33.33); return frac((q.xx + q.yz) * q.zy); }
float3 pal(float t) { return .5 + .5 * cos(6.28318 * (t + float3(0, .33, .67))); }
float2x2 rot(float a) { float s = sin(a), c = cos(a); return float2x2(c, -s, s, c); }
float noise(float2 p) {
    float2 i = floor(p), f = frac(p); f = f * f * (3 - 2 * f);
    return lerp(lerp(h1(i), h1(i + float2(1, 0)), f.x), lerp(h1(i + float2(0, 1)), h1(i + 1), f.x), f.y);
}
float fbm(float2 p) { float v = 0, a = .5; for (int i = 0; i < 4; i++) { v += a * noise(p); p = p * 2.03 + 17.1; a *= .5; } return v; }
float4 fin(float3 c, float4 pos) {
    c = saturate(c) * Fade;
    c += (h1(pos.xy + frac(T) * 61) - .5) / 255;   // dither to hide banding on TVs
    return float4(c, 1);
}

float4 Starfield(float4 pos : SV_Position) : SV_Target {
    float2 p = P(pos); p += .15 * float2(sin(T * .11), cos(T * .13));
    p = mul(rot(T * .03), p);
    float3 c = float3(.004, .006, .02) + .05 * float3(.3, .15, .6) * fbm(p * 1.5 + T * .02);
    for (int i = 0; i < 12; i++) {
        float z = frac(i / 12.0 + T * .05);
        float2 q = p * lerp(11, .5, z) + i * 37.7 + Seed * 91;
        float2 id = floor(q), h = h2(id + i * 7);
        float d = length(frac(q) - .5 - (h - .5) * .7);
        float b = smoothstep(.4, 0, d) * .0016 / (d * d + .0009);
        c += b * z * smoothstep(1, .88, z) * lerp(float3(.6, .75, 1), float3(1, .85, .65), h.x) * step(.62, h.y);
    }
    return fin(c, pos);
}

float4 Plasma(float4 pos : SV_Position) : SV_Target {
    float2 p = P(pos) * 1.6; float t = T * .25 + Seed * 40;
    p += .4 * float2(sin(p.y * 1.7 + t), cos(p.x * 1.9 - t * 1.2));
    float v = sin(p.x * 2 + t) + sin(p.y * 2.3 - t * 1.3) + sin((p.x + p.y) * 1.7 + t * .7)
            + sin(length(p + float2(sin(t * .6), cos(t * .8))) * 4 - t * 2);
    float3 c = pal(v * .14 + t * .06) * (.55 + .35 * sin(v * 2.2));
    return fin(c * c * 1.25, pos);
}

float4 Rain(float4 pos : SV_Position) : SV_Target {
    float cell = R.y / 42; float2 g = pos.xy / float2(cell * .72, cell);
    float2 id = floor(g), f = frac(g); float3 c = 0;
    for (int k = 0; k < 2; k++) {
        float s = h1(float2(id.x, k * 19 + Seed * 77));
        float y = frac(T * (.035 + .07 * s) + s * 13.7) * 1.9 * 42;
        float d = y - id.y;
        if (d >= 0 && s > .15) {
            float2 gp = floor((f - float2(.12, .08)) / float2(.76, .84) * float2(5, 7));
            float inside = step(0, gp.x) * step(gp.x, 4) * step(0, gp.y) * step(gp.y, 6);
            float swap = floor(T * (1 + 5 * h1(id + 3)) * .6 + h1(id) * 9);
            float mir = min(gp.x, 4 - gp.x);
            float on = step(.48, h1(float2(mir + swap * 7, gp.y) + id * 11.3)) * inside;
            float tail = exp(-d * .11);
            c += on * (tail * float3(.08, .95, .32) + smoothstep(1.2, 0, d) * float3(.7, .8, .8));
        }
    }
    return fin(c + float3(0, .012, .006), pos);
}

float4 Lava(float4 pos : SV_Position) : SV_Target {
    float2 p = P(pos); float v = 0; float2 g = 0;
    for (int i = 0; i < 11; i++) {
        float2 h = h2(float2(i * 3.1, Seed * 50 + 2));
        float2 o = float2((h.x - .5) * 3 + .3 * sin(T * .17 + i * 2.1), 1.15 * sin(T * (.07 + .09 * h.y) + i * 1.7));
        float2 d = p - o; float r = .17 + .16 * h.y, k = r * r / (dot(d, d) + .002);
        v += k; g -= 2 * k * d / (dot(d, d) + .002);
    }
    float e = smoothstep(.95, 1.08, v);
    float2 nx = -g / (v * v) * .11; float nl = min(length(nx), .98); nx *= nl / (length(nx) + .0001);
    float3 n = float3(nx, sqrt(1 - nl * nl));   // rounds each blob like a ball
    float hue = .02 + T * .006 + p.y * .1;
    float3 blob = pal(hue) * (.35 + .75 * saturate(dot(n, normalize(float3(-.4, .7, .6)))));
    blob += pow(saturate(dot(n, normalize(float3(-.3, .6, .9)))), 40) * .5;
    float3 bg = pal(hue + .55) * .07 * (1.3 - p.y * .5) + pal(hue) * .22 * smoothstep(.2, 1, v);
    return fin(lerp(bg, blob, e), pos);
}

float4 Tunnel(float4 pos : SV_Position) : SV_Target {
    float2 p = P(pos); p += .35 * float2(sin(T * .31), cos(T * .23));
    float r = length(p) + .0001, a = atan2(p.y, p.x) / 6.28318, z = .55 / r + T * .55;
    float tw = a + .06 * sin(z * .7) + T * .015;
    float2 g = float2(tw * 16, z * 3), id = floor(g), f = abs(frac(g) - .5);
    id.x = id.x - 16 * floor(id.x / 16);
    float aa = saturate(.03 / r) * .5 + .02;
    float edge = smoothstep(.5 - .06 - aa, .5 - .02, max(f.x, f.y));
    float lit = pow(h1(id + Seed * 30), 3) * (.5 + .5 * sin(T * 1.7 + h1(id + 9) * 40));
    float3 c = pal(z * .035 + h1(id) * .12) * (lit * .8 + edge * .75 + .05);
    return fin(c * smoothstep(.05, .75, r) * (1.1 - .25 * r), pos);
}

float4 Fireworks(float4 pos : SV_Position) : SV_Target {
    float2 p = P(pos); float3 c = lerp(float3(.012, .012, .035), float3(.0, .0, .01), saturate(p.y * .5 + .5));
    for (int i = 0; i < 5; i++) {
        float t = T * .32 + i * .2, n = floor(t), u = frac(t); float2 h = h2(float2(n + Seed * 60, i * 5.3));
        float2 o = float2((h.x - .5) * 2.8, .1 + h.y * .65); float3 col = pal(h1(float2(n, i + 3)));
        if (u < .22) {
            float s = u / .22; float2 q = p - float2(o.x, lerp(-1.1, o.y, 1 - (1 - s) * (1 - s)));
            c += .0012 / (q.x * q.x * 6 + (q.y < 0 ? q.y * q.y * .25 : q.y * q.y * 6) + .0006) * float3(1, .7, .4) * (1 - s) * .8;
        } else {
            float s = (u - .22) / .78, grow = 1 - pow(1 - s, 3);
            float rim = smoothstep(.85, .5, length(p - o - float2(0, -.3 * s * s)));
            if (rim > 0) {
                for (int j = 0; j < 30; j++) {
                    float2 k = h2(float2(j * 1.7, n * 3 + i)); float an = k.x * 6.28318;
                    float2 q = p - o - float2(cos(an), sin(an)) * grow * (.18 + .5 * sqrt(k.y)) + float2(0, .3 * s * s);
                    float tw = .6 + .4 * sin(T * 24 + j * 5);
                    c += (col + .15) * .0006 / (dot(q, q) + .00012) * (1 - s * s) * tw * rim;
                }
                c += col * .25 * exp(-dot(p - o, p - o) * 5) * exp(-s * 14) * rim;
            }
        }
    }
    return fin(1 - exp(-c * 1.4), pos);
}

float4 Aurora(float4 pos : SV_Position) : SV_Target {
    float2 p = P(pos); float up = p.y * .5 + .5; float3 c = lerp(float3(.01, .035, .06), float3(.004, .006, .025), up);
    float2 sg = pos.xy / R.y * 70, sid = floor(sg), sh = h2(sid);
    c += smoothstep(.12, 0, length(frac(sg) - .2 - sh * .6)) * step(.86, sh.x) * (.35 + .35 * sin(T * (1 + 2 * sh.y) + sh.y * 50));
    for (int i = 0; i < 3; i++) {
        float x = p.x * (.8 + .25 * i) + i * 4.7 + Seed * 20;
        float base = -.3 + .22 * i + .38 * (fbm(float2(x * .8 + T * .035, T * .045 + i * 3)) - .5) * 2;
        float d = p.y - base;
        float ray = .45 + .55 * noise(float2(x * 9 + noise(float2(x * 3, T * .15)) * 4, T * .35 + i));
        float cur = smoothstep(-.05, .03, d) * exp(-max(d, 0) * (2.6 + 1.6 * ray)) * ray;
        c += cur * lerp(float3(.08, .95, .45), float3(.55, .18, .9), saturate(d * 1.5 + .12 * i)) * (.62 - .08 * i);
    }
    float hill = -.78 + .22 * fbm(float2(p.x * 1.3 + Seed * 9, 2)) + .03 * noise(float2(p.x * 26, 5));
    c = lerp(c, float3(.003, .006, .01), smoothstep(.006, -.006, p.y - hill));
    return fin(c, pos);
}

float4 Kaleido(float4 pos : SV_Position) : SV_Target {
    float2 p = P(pos); float r0 = length(p); p = mul(rot(T * .04), p);
    float a = atan2(p.y, p.x), w = 6.28318 / 8; a = abs(a - w * floor(a / w + .5)); p = length(p) * float2(cos(a), sin(a));
    float3 c = 0; float s = 1;
    for (int i = 0; i < 6; i++) {
        p = abs(p) - float2(.42 + .12 * sin(T * .13 + i), .24 + .1 * cos(T * .17 + Seed * 6));
        p = mul(rot(.55 + T * .037 + i * .3), p) * 1.28; s *= 1.28;
        float d = abs(sin(length(p) * 4 - T * .5)) / s;
        c += pal(i * .13 + r0 * .3 + T * .03) * .0075 / (d + .012);
    }
    return fin(1 - exp(-c * c * 1.5), pos);
}
