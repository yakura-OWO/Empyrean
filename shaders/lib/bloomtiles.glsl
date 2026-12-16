#define BLOOM_TILES 6
// xy: offset, zw: size, in UV of the atlas.  Tiles are laid out left to right.
vec4 bloomTile(int l) {
    float s = exp2(-float(l));
    return vec4(1.0 - s * 2.0, 0.0, s, s);
}
