// The triangle itself, a part of main() in terrain_gs.glsl
    if (keep) {
        for (int i = 0; i < 3; i++) {
            g0 = vec4(v_scenePos[i], v_lm[i].x); g1 = vec4(v_tint[i].rgb, v_lm[i].y); g2 = v_uv[i];
            g3 = packFlat(face, grown, v_nrm[2], v_tangent[2], v_oreHost[2]); g4 = packSprite(v_sprite[2]);
            gl_Position = toPart(gl_in[i].gl_Position);
#ifdef CROWNS
            if (curved) { vec3 w = i == 0 ? A : i == 1 ? B : C; g0.xyz = w; gl_Position = gl_ProjectionMatrix * vec4(sceneToView(w), 1.0); gl_Position = toPart(jittered(gl_Position)); }
#endif
            EmitVertex();
        }
        EndPrimitive();
    }
