#ifdef VSH
void main() { gl_Position = vec4(-2.0, -2.0, -2.0, 1.0); }
#endif
#ifdef FSH
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outCol;
void main() { discard; }
#endif
