#ifndef SUN_GLSL
#define SUN_GLSL
// Sunlight, or moonlight, that arrives at a surface. thick: blocks of matter on its way, for what light shines through. Needs shadow.glsl and clouds.glsl
vec3 sunShadow(vec3 scene, vec3 N, vec3 gN, float sss, float skyl, out float thick) {
    vec3 sh = vec3(0.0); thick = 100.0;
#ifndef DIM_NETHER
    vec3 L = lightDirW;
    float ndl = dot(N, L), gndl = dot(gN, L);
    float fade = shadowFade(scene);
    vec2 nz = vec2(ditherT(gl_FragCoord.xy), ditherT(gl_FragCoord.yx + 71.0));     // evenly spread noise settles faster under TAA than white noise
    if ((ndl > 0.0 && gndl > -0.01) || sss > 0.0) {
        bool plant = sss > 0.9;       // crossed quads: push towards the light, not along the fake normal
        sh = vec3(1.0);
        if (fade < 1.0) sh = shadowSoft(plant ? scene + L * 0.28 : scene, plant ? L : gN, gndl, nz, thick);
        if (gndl <= 0.0) sh = vec3(0.0);
#ifdef DIM_OW
        float lmS = smoothstep(0.80, 0.96, skyl);
#else
        float lmS = 1.0;
#endif
        sh = mix(sh, vec3(lmS), fade);
        thick = mix(thick, 2.0 * (1.0 - lmS) + 0.4, fade);
        float cs = cloudShadow(scene + cameraPosition, L);
        sh *= cs; thick += (1.0 - cs) * 1.6;
    }
#endif
    return sh;
}
#endif
