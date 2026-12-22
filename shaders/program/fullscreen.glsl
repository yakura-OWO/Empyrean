out vec2 texcoord;
void main() {
    gl_Position = ftransform();
#ifndef FULL_SIZE
    gl_Position = toPart(gl_Position);
#endif
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
}
