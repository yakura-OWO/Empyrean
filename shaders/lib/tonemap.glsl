// All operators take exposed linear Rec.709 and return sRGB-encoded values.

// AgX base transform, polynomial fit after Benjamin Wrensch (MIT); look tuned for this pack
vec3 agxCurve(vec3 x) {
    vec3 x2 = x * x, x4 = x2 * x2;
    return 15.5 * x4 * x2 - 40.14 * x4 * x + 31.96 * x4 - 6.868 * x2 * x + 0.4298 * x2 + 0.1191 * x - 0.00232;
}
vec3 agx(vec3 c) {
    const mat3 m = mat3(0.842479062253094, 0.0423282422610123, 0.0423756549057051,
                        0.0784335999999992, 0.878468636469772, 0.0784336,
                        0.0792237451477643, 0.0791661274605434, 0.879142973793104);
    const mat3 mi = mat3(1.19687900512017, -0.0528968517574562, -0.0529716355144438,
                        -0.0980208811401368, 1.15190312990417, -0.0980434501171241,
                        -0.0990297440797205, -0.0989611768448433, 1.15107367264116);
    c = m * max(c, 1e-10);
    c = sat((log2(c) + 12.47393) / (4.026069 + 12.47393));
    c = agxCurve(c);
    float l = luma(c);                      // punchy look
    c = pow(max(c, 0.0), vec3(1.08));
    c = mix(vec3(pow(max(l, 0.0), 1.08)), c, 1.34);
    return sat(mi * c);
}
// ACES fit (Stephen Hill)
vec3 aces(vec3 c) {
    const mat3 a = mat3(0.59719, 0.07600, 0.02840, 0.35458, 0.90834, 0.13383, 0.04823, 0.01566, 0.83777);
    const mat3 b = mat3(1.60475, -0.10208, -0.00327, -0.53108, 1.10813, -0.07276, -0.07367, -0.00605, 1.07602);
    c = a * (c * 1.5);
    c = (c * (c + 0.0245786) - 0.000090537) / (c * (0.983729 * c + 0.4329510) + 0.238081);
    return toSrgb(sat(b * c));
}
vec3 filmic(vec3 c) {                       // Hable
    c *= 2.6;
    vec3 x = (c * (0.22 * c + 0.03) + 0.002) / (c * (0.22 * c + 0.3) + 0.06) - 0.0333;
    const float w = 11.2;
    return toSrgb(sat(x / ((w * (0.22 * w + 0.03) + 0.002) / (w * (0.22 * w + 0.3) + 0.06) - 0.0333)));
}
vec3 tonemapDisplay(vec3 c) {
#if TONEMAP == 0
    return agx(c);
#elif TONEMAP == 1
    return aces(c);
#else
    return filmic(c);
#endif
}
