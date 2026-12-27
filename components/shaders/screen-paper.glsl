// screen-paper.glsl — what a page or a window looks like without the writing on it. Around a place it takes twelve colours of
// `pic` and gives back the one closest to most of the others: the paper, not a mean of paper and letters, which is a grey haze.
// a: how much is written there, by thin marks (a horizon or a face counts as none).
vec4 paperAt(sampler2D pic, vec2 at, vec2 reach_) {
    vec3 tap[12];
    float fine = 0.0;
    for (int i = 0; i < 12; i++) {
        float k = float(i) * 2.39996, d = sqrt((float(i) + 0.5) / 12.0);
        vec2 p = clamp(at + vec2(cos(k), sin(k)) * d * reach_, vec2(0.001), vec2(0.999));
        tap[i] = textureLod(pic, p, 0.0).rgb;
        fine += distance(tap[i], textureLod(pic, p, 2.0).rgb);
    }
    vec3 best = tap[0];
    float least = 1e9;
    for (int i = 0; i < 12; i++) {
        float sum = 0.0;
        for (int j = 0; j < 12; j++) sum += min(distance(tap[i], tap[j]), 0.14);
        if (sum < least) { least = sum; best = tap[i]; }
    }
    return vec4(best, smoothstep(0.006, 0.030, fine / 12.0));
}
