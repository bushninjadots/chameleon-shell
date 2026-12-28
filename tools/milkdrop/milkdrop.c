// milkdrop.c — draws real MilkDrop presets with projectM (libprojectM 4) for the visualiser screen (modules/visuals/).
//
// One full-screen Wayland layer of its own, which lies under the shell's window with the controls: it takes no keys and no
// clicks. It listens to what the speakers play through PipeWire. A preset that brings the engine down takes this program with
// it, never the shell. tools/milkdrop.sh builds it on the user's machine:
//   milkdrop --output NAME --size WxH --textures DIR        (size: the pixels to draw; stretched over the screen)
// It reads lines from stdin and ends with it:
//   load PATH        go over to this preset           cut PATH     the same, at once
//   open X Y R       come out of a circle (points)    close X Y R  go back into it
//   show | hide      fade in | out                    calm 0|1     softer
// It writes lines: "ready" (its layer lies on the screen), "loaded PATH", "failed PATH", "gone" (closed or hidden, all of it).
// VISUALS_PCM=file: sound from a file of 44100 Hz stereo floats, over and over, for tests.
#define _GNU_SOURCE
#include <EGL/egl.h>
#include <GL/gl.h>
#include <GL/glext.h>
#include <errno.h>
#include <fcntl.h>
#include <math.h>
#include <pipewire/pipewire.h>
#include <poll.h>
#include <projectM-4/projectM.h>
#include <spa/param/audio/format-utils.h>
#include <stdatomic.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/prctl.h>
#include <time.h>
#include <unistd.h>
#include <wayland-client.h>
#include <wayland-egl.h>

// ── the two small protocols, written out: no scanner and no protocol files are needed to build ──
extern const struct wl_interface wl_output_interface, wl_surface_interface;
static const struct wl_interface layer_surface_if, viewport_if;
static const struct wl_interface *none[8];
static const struct wl_interface *get_layer_t[] = {&layer_surface_if, &wl_surface_interface, &wl_output_interface, NULL, NULL};
static const struct wl_interface *get_viewport_t[] = {&viewport_if, &wl_surface_interface};
static const struct wl_message shell_req[] = {{"get_layer_surface", "no?ous", get_layer_t}};
static const struct wl_interface layer_shell_if = {"zwlr_layer_shell_v1", 1, 1, shell_req, 0, NULL};
static const struct wl_message surf_req[] = {{"set_size", "uu", none}, {"set_anchor", "u", none}, {"set_exclusive_zone", "i", none},
    {"set_margin", "iiii", none}, {"set_keyboard_interactivity", "u", none}, {"get_popup", "o", none}, {"ack_configure", "u", none}, {"destroy", "", none}};
static const struct wl_message surf_ev[] = {{"configure", "uuu", none}, {"closed", "", none}};
static const struct wl_interface layer_surface_if = {"zwlr_layer_surface_v1", 1, 8, surf_req, 2, surf_ev};
static const struct wl_message porter_req[] = {{"destroy", "", none}, {"get_viewport", "no", get_viewport_t}};
static const struct wl_interface viewporter_if = {"wp_viewporter", 1, 2, porter_req, 0, NULL};
static const struct wl_message port_req[] = {{"destroy", "", none}, {"set_source", "ffff", none}, {"set_destination", "ii", none}};
static const struct wl_interface viewport_if = {"wp_viewport", 1, 3, port_req, 0, NULL};
#define CALL(p, op, ...) wl_proxy_marshal_flags((struct wl_proxy *)(p), op, NULL, wl_proxy_get_version((struct wl_proxy *)(p)), 0, ##__VA_ARGS__)
enum { LAYER_OVERLAY = 3, ANCHOR_ALL = 15 };

static void die(const char *why) { fprintf(stderr, "[!] milkdrop: %s\n", why); exit(1); }
static void say(const char *word, const char *what) { printf(what ? "%s %s\n" : "%s\n", word, what); fflush(stdout); }
static double now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec + t.tv_nsec / 1e9; }

// ── sound ── the newest samples; PipeWire's thread writes, the drawing one reads
#define RING 16384u                               // floats, two channels; a power of two
static float ring[RING];
static atomic_uint head;
static unsigned tail;
static struct pw_stream *stream;
static void heard(const float *s, unsigned n) {
    unsigned h = atomic_load_explicit(&head, memory_order_relaxed);
    for (unsigned i = 0; i < n; i++) ring[(h + i) & (RING - 1)] = s[i];
    atomic_store_explicit(&head, h + n, memory_order_release);
}
static void on_process(void *data) {
    (void)data;
    struct pw_buffer *b = pw_stream_dequeue_buffer(stream);
    if (!b) return;
    struct spa_data *d = &b->buffer->datas[0];
    if (d->data && d->chunk && d->chunk->offset <= d->maxsize && d->chunk->size <= d->maxsize - d->chunk->offset)
        heard((const float *)((const char *)d->data + d->chunk->offset), d->chunk->size / sizeof(float) & ~1u);
    pw_stream_queue_buffer(stream, b);
}
static const struct pw_stream_events stream_ev = {PW_VERSION_STREAM_EVENTS, .process = on_process};
static void listen(void) {
    pw_init(NULL, NULL);
    struct pw_thread_loop *loop = pw_thread_loop_new("sound", NULL);
    if (!loop) return;
    stream = pw_stream_new_simple(pw_thread_loop_get_loop(loop), "Visualiser", pw_properties_new(PW_KEY_MEDIA_TYPE, "Audio", PW_KEY_MEDIA_CATEGORY, "Capture",
        PW_KEY_MEDIA_ROLE, "Music", PW_KEY_APP_NAME, "chameleon-visuals", PW_KEY_NODE_NAME, "chameleon-visuals", PW_KEY_STREAM_CAPTURE_SINK, "true",
        PW_KEY_STREAM_MONITOR, "true", PW_KEY_NODE_PASSIVE, "true", PW_KEY_NODE_LATENCY, "735/44100", NULL), &stream_ev, NULL);
    unsigned char mem[1024];
    struct spa_pod_builder b = SPA_POD_BUILDER_INIT(mem, sizeof mem);
    const struct spa_pod *p[1] = {spa_format_audio_raw_build(&b, SPA_PARAM_EnumFormat, &SPA_AUDIO_INFO_RAW_INIT(.format = SPA_AUDIO_FORMAT_F32, .rate = 44100, .channels = 2))};
    if (!stream || pw_stream_connect(stream, PW_DIRECTION_INPUT, PW_ID_ANY, PW_STREAM_FLAG_AUTOCONNECT | PW_STREAM_FLAG_MAP_BUFFERS, p, 1) < 0
        || pw_thread_loop_start(loop) < 0) fprintf(stderr, "[!] milkdrop: no sound from PipeWire\n");
}

// ── the screen ──
static struct wl_compositor *compositor;
static struct wl_proxy *shell, *porter, *viewport;
static struct wl_surface *surface;
static struct { struct wl_output *out; char name[64]; } outs[16];
static int nouts, view_w, view_h;                // points
static bool gone, due;                           // the screen went away; the compositor wants a picture
static void configure(void *d, struct wl_proxy *s, uint32_t serial, uint32_t w, uint32_t h) {
    (void)d;
    view_w = (int)w; view_h = (int)h;
    CALL(s, 6, serial);
    if (viewport && w && h) CALL(viewport, 2, (int)w, (int)h);
}
static void closed(void *d, struct wl_proxy *s) { (void)d; (void)s; gone = true; }
static void (*surface_ev[])(void) = {(void (*)(void))configure, (void (*)(void))closed};
static void o_geometry(void *d, struct wl_output *o, int32_t a, int32_t b, int32_t c, int32_t e, int32_t f, const char *g, const char *h, int32_t i) { (void)d; (void)o; (void)a; (void)b; (void)c; (void)e; (void)f; (void)g; (void)h; (void)i; }
static void o_mode(void *d, struct wl_output *o, uint32_t a, int32_t b, int32_t c, int32_t e) { (void)d; (void)o; (void)a; (void)b; (void)c; (void)e; }
static void o_done(void *d, struct wl_output *o) { (void)d; (void)o; }
static void o_scale(void *d, struct wl_output *o, int32_t a) { (void)d; (void)o; (void)a; }
static void o_name(void *d, struct wl_output *o, const char *n) { (void)o; snprintf(d, 64, "%s", n); }
static void o_description(void *d, struct wl_output *o, const char *n) { (void)d; (void)o; (void)n; }
static const struct wl_output_listener output_ev = {o_geometry, o_mode, o_done, o_scale, o_name, o_description};
static void global(void *d, struct wl_registry *r, uint32_t id, const char *i, uint32_t v) {
    (void)d;
    if (!strcmp(i, "wl_compositor")) compositor = wl_registry_bind(r, id, &wl_compositor_interface, v < 4 ? v : 4);
    else if (!strcmp(i, "zwlr_layer_shell_v1")) shell = wl_registry_bind(r, id, &layer_shell_if, 1);
    else if (!strcmp(i, "wp_viewporter")) porter = wl_registry_bind(r, id, &viewporter_if, 1);
    else if (!strcmp(i, "wl_output") && v >= 4 && nouts < 16) {
        outs[nouts].out = wl_registry_bind(r, id, &wl_output_interface, 4);
        wl_output_add_listener(outs[nouts].out, &output_ev, outs[nouts].name);
        nouts++;
    }
}
static void global_gone(void *d, struct wl_registry *r, uint32_t id) { (void)d; (void)r; (void)id; }
static const struct wl_registry_listener registry_ev = {global, global_gone};
static void frame(void *d, struct wl_callback *c, uint32_t t) { (void)d; (void)t; wl_callback_destroy(c); due = true; }
static const struct wl_callback_listener frame_ev = {frame};

// ── the last step: projectM's picture, cut to the circle and faded ──
#define GLF(X) X(PFNGLCREATESHADERPROC, glCreateShader) X(PFNGLSHADERSOURCEPROC, glShaderSource) X(PFNGLCOMPILESHADERPROC, glCompileShader) \
    X(PFNGLCREATEPROGRAMPROC, glCreateProgram) X(PFNGLATTACHSHADERPROC, glAttachShader) X(PFNGLLINKPROGRAMPROC, glLinkProgram) \
    X(PFNGLGETPROGRAMIVPROC, glGetProgramiv) X(PFNGLUSEPROGRAMPROC, glUseProgram) X(PFNGLGETUNIFORMLOCATIONPROC, glGetUniformLocation) \
    X(PFNGLUNIFORM4FPROC, glUniform4f) X(PFNGLUNIFORM1IPROC, glUniform1i) X(PFNGLGENVERTEXARRAYSPROC, glGenVertexArrays) \
    X(PFNGLBINDVERTEXARRAYPROC, glBindVertexArray) X(PFNGLBINDFRAMEBUFFERPROC, glBindFramebuffer) X(PFNGLBINDSAMPLERPROC, glBindSampler)
#define DECLARE(T, n) static T my_##n;
GLF(DECLARE)
static GLuint program, vao, shot;
static GLint u_cut;
static void prepare(int w, int h) {
#define GET(T, n) if (!(my_##n = (T)eglGetProcAddress(#n))) die("this OpenGL is too old: no " #n);
    GLF(GET)
    const char *vs = "#version 330 core\nout vec2 at; void main() { at = vec2(gl_VertexID & 1, gl_VertexID >> 1) * 2.0; gl_Position = vec4(at * 2.0 - 1.0, 0.0, 1.0); }";
    // cut: middle, radius (below 0: no circle), all in shares of the height; how much of it is there
    const char *fs = "#version 330 core\nin vec2 at; out vec4 c; uniform sampler2D shot; uniform vec4 cut; void main() { vec2 s = vec2(textureSize(shot, 0));\n"
        "float d = cut.z < 0.0 ? 1.0 : clamp((cut.z - distance(vec2(at.x * s.x / s.y, 1.0 - at.y), cut.xy)) * s.y + 0.5, 0.0, 1.0); c = vec4(texture(shot, at).rgb, 1.0) * d * cut.w; }";
    program = my_glCreateProgram();
    for (int i = 0; i < 2; i++) {
        GLuint s = my_glCreateShader(i ? GL_FRAGMENT_SHADER : GL_VERTEX_SHADER);
        my_glShaderSource(s, 1, i ? &fs : &vs, NULL);
        my_glCompileShader(s);
        my_glAttachShader(program, s);
    }
    my_glLinkProgram(program);
    GLint good = 0;
    my_glGetProgramiv(program, GL_LINK_STATUS, &good);
    if (!good) die("the last shader did not build");
    u_cut = my_glGetUniformLocation(program, "cut");
    my_glGenVertexArrays(1, &vao);
    glGenTextures(1, &shot);
    glBindTexture(GL_TEXTURE_2D, shot);
    glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, w, h, 0, GL_RGBA, GL_UNSIGNED_BYTE, NULL);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_NEAREST);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_NEAREST);
}
static void finish(int w, int h, float x, float y, float r, float much) {
    my_glBindFramebuffer(GL_FRAMEBUFFER, 0);
    glViewport(0, 0, w, h);
    glDisable(GL_BLEND); glDisable(GL_DEPTH_TEST); glDisable(GL_CULL_FACE); glDisable(GL_SCISSOR_TEST); glDisable(GL_STENCIL_TEST);
    glColorMask(1, 1, 1, 1);
    glPolygonMode(GL_FRONT_AND_BACK, GL_FILL);
    glActiveTexture(GL_TEXTURE0);
    my_glBindSampler(0, 0);
    glBindTexture(GL_TEXTURE_2D, shot);
    glReadBuffer(GL_BACK);
    glCopyTexSubImage2D(GL_TEXTURE_2D, 0, 0, 0, 0, 0, w, h);
    my_glUseProgram(program);
    my_glUniform4f(u_cut, x, y, r, much);
    my_glBindVertexArray(vao);
    glDrawArrays(GL_TRIANGLES, 0, 3);
    my_glBindVertexArray(0);
    my_glUseProgram(0);
}

// ── what it shows now ──
enum { NOTHING, OPENING, CLOSING, SHOWING, HIDING, WHOLE };
static int doing = NOTHING;
static double since;
static float cx, cy, cr, from;                   // the circle, in points; from: how much was there when a fade began
static bool calm;
static projectm_handle pm;
static bool bad;
static void failed(const char *file, const char *why, void *d) { (void)d; (void)file; bad = true; fprintf(stderr, "milkdrop: %s\n", why ? why : "?"); }
static void load(const char *path, bool smooth) {
    bad = false;
    if (access(path, R_OK)) bad = true; else projectm_load_preset_file(pm, path, smooth);
    say(bad ? "failed" : "loaded", path);
}
static float amount(void) {
    float t = (float)fmin(1, (now() - since) / 0.6);
    return doing == SHOWING ? from + (1 - from) * t : doing == HIDING ? from * (1 - t) : doing == NOTHING ? 0 : 1;
}
static void begin(int what) { from = amount(); doing = what; since = now(); }
static void obey(char *l) {
    char *rest = strchr(l, ' ');
    if (rest) *rest++ = 0; else rest = l + strlen(l);
    if (!strcmp(l, "load")) load(rest, doing != NOTHING);
    else if (!strcmp(l, "cut")) load(rest, false);
    else if (!strcmp(l, "open") || !strcmp(l, "close")) { sscanf(rest, "%f %f %f", &cx, &cy, &cr); begin(*l == 'o' ? OPENING : CLOSING); }
    else if (!strcmp(l, "show")) begin(SHOWING);
    else if (!strcmp(l, "hide")) begin(HIDING);
    else if (!strcmp(l, "calm")) { calm = *rest == '1'; projectm_set_beat_sensitivity(pm, calm ? 0.4f : 1.0f); }
}
static void feed(double dt, FILE *file) {
    static float s[2048];
    if (file) {
        size_t n = (size_t)(fmin(dt, 0.02) * 44100) * 2;
        if (fread(s, sizeof(float), n, file) < n) rewind(file); else heard(s, (unsigned)n);
    }
    unsigned h = atomic_load_explicit(&head, memory_order_acquire), n = h - tail;
    if (n > 2048) { tail = h - 2048; n = 2048; }
    for (unsigned i = 0; i < n; i++) s[i] = ring[(tail + i) & (RING - 1)] * (calm ? 0.5f : 1.0f);
    tail += n;
    if (n) projectm_pcm_add_float(pm, s, n / 2, PROJECTM_STEREO);
}

int main(int argc, char **argv) {
    const char *output = "", *textures = "";
    int w = 1280, h = 720;
    for (int i = 1; i + 1 < argc; i += 2) {
        if (!strcmp(argv[i], "--output")) output = argv[i + 1];
        else if (!strcmp(argv[i], "--textures")) textures = argv[i + 1];
        else if (!strcmp(argv[i], "--size") && sscanf(argv[i + 1], "%dx%d", &w, &h) != 2) die("--size WxH");
    }
    if (w < 16 || h < 16 || w > 7680 || h > 7680) die("--size is out of bounds");
    prctl(PR_SET_PDEATHSIG, SIGTERM);

    struct wl_display *display = wl_display_connect(NULL);
    if (!display) die("no Wayland");
    struct wl_registry *registry = wl_display_get_registry(display);
    wl_registry_add_listener(registry, &registry_ev, NULL);
    wl_display_roundtrip(display);
    wl_display_roundtrip(display);
    if (!compositor || !shell || !porter) die("this desktop has no layers (wlr-layer-shell) or no viewporter");
    struct wl_output *out = NULL;
    for (int i = 0; i < nouts; i++) if (!strcmp(outs[i].name, output)) out = outs[i].out;

    surface = wl_compositor_create_surface(compositor);
    struct wl_proxy *layer = wl_proxy_marshal_flags(shell, 0, &layer_surface_if, 1, 0, NULL, surface, out, LAYER_OVERLAY, "chameleon-visuals-picture");
    wl_proxy_add_listener(layer, surface_ev, NULL);
    viewport = wl_proxy_marshal_flags(porter, 1, &viewport_if, 1, 0, NULL, surface);
    CALL(layer, 1, ANCHOR_ALL);
    CALL(layer, 2, -1);
    struct wl_region *nowhere = wl_compositor_create_region(compositor);
    wl_surface_set_input_region(surface, nowhere);
    wl_surface_commit(surface);
    while (!view_w && !gone) if (wl_display_dispatch(display) < 0) die("the desktop went away");

    EGLDisplay egl = eglGetDisplay((EGLNativeDisplayType)display);
    EGLint n = 0;
    EGLConfig config;
    const EGLint want[] = {EGL_SURFACE_TYPE, EGL_WINDOW_BIT, EGL_RENDERABLE_TYPE, EGL_OPENGL_BIT, EGL_RED_SIZE, 8, EGL_GREEN_SIZE, 8, EGL_BLUE_SIZE, 8, EGL_ALPHA_SIZE, 8, EGL_NONE};
    const EGLint version[] = {EGL_CONTEXT_MAJOR_VERSION, 3, EGL_CONTEXT_MINOR_VERSION, 3, EGL_CONTEXT_OPENGL_PROFILE_MASK, EGL_CONTEXT_OPENGL_CORE_PROFILE_BIT, EGL_NONE};
    if (!eglInitialize(egl, NULL, NULL) || !eglBindAPI(EGL_OPENGL_API) || !eglChooseConfig(egl, want, &config, 1, &n) || n < 1) die("no OpenGL");
    EGLContext context = eglCreateContext(egl, config, EGL_NO_CONTEXT, version);
    struct wl_egl_window *window = wl_egl_window_create(surface, w, h);
    EGLSurface target = eglCreateWindowSurface(egl, config, (EGLNativeWindowType)window, NULL);
    if (context == EGL_NO_CONTEXT || target == EGL_NO_SURFACE || !eglMakeCurrent(egl, target, target, context)) die("no OpenGL 3.3");
    eglSwapInterval(egl, 0);                     // its own frame callback, so a hidden screen never holds the commands up
    prepare(w, h);

    if (!(pm = projectm_create())) die("projectM did not start");
    projectm_set_window_size(pm, (size_t)w, (size_t)h);
    projectm_set_mesh_size(pm, 48, 32);
    projectm_set_fps(pm, 60);
    projectm_set_soft_cut_duration(pm, 2.5);
    projectm_set_preset_duration(pm, 1e6);       // the shell chooses
    projectm_set_preset_locked(pm, true);
    projectm_set_hard_cut_enabled(pm, false);
    projectm_set_preset_switch_failed_event_callback(pm, failed, NULL);
    if (*textures) projectm_set_texture_search_paths(pm, &textures, 1);

    FILE *file = getenv("VISUALS_PCM") ? fopen(getenv("VISUALS_PCM"), "rb") : NULL;
    if (!file) listen();

    static char line[8192];
    size_t have = 0;
    bool told = false, over = false;             // over: a line too long to be one, until its end
    double last = now(), next = 0;
    due = true;
    fcntl(0, F_SETFL, fcntl(0, F_GETFL) | O_NONBLOCK);
    while (!gone) {
        double t = now();
        if (due && t >= next - 0.002) {
            double dt = t - last;
            last = t;
            next = fmax(next + 1 / 60.0, t - 1 / 120.0);        // sixty a second on any screen
            due = false;
            wl_callback_add_listener(wl_surface_frame(surface), &frame_ev, NULL);
            float r = -1, much = amount(), sx = (float)view_h;
            feed(dt, file);
            if (doing != NOTHING) {
                double k = (t - since) / (doing == OPENING ? 0.75 : 0.45);
                if (doing == OPENING || doing == CLOSING) {
                    float far = hypotf(fmaxf(cx, (float)view_w - cx), fmaxf(cy, (float)view_h - cy)) + 2, e = (float)fmin(1, k);
                    e = doing == CLOSING ? 1 - e * e * e : e < 0.5f ? 4 * e * e * e : 1 - powf(2 - 2 * e, 3) / 2;
                    r = (cr + (far - cr) * e) / sx;
                } else k = (t - since) / 0.6;
                my_glBindFramebuffer(GL_FRAMEBUFFER, 0);
                projectm_opengl_render_frame(pm);
                if (k >= 1 && (doing == CLOSING || doing == HIDING)) { doing = NOTHING; much = 0; say("gone", NULL); }
                else if (k >= 1 && doing != WHOLE) { doing = WHOLE; r = -1; much = 1; }
            }
            finish(w, h, cx / sx, cy / sx, r, much);
            eglSwapBuffers(egl, target);
            if (!told) { told = true; wl_display_roundtrip(display); say("ready", NULL); }
        }
        while (wl_display_prepare_read(display) != 0) wl_display_dispatch_pending(display);
        wl_display_flush(display);
        struct pollfd p[2] = {{wl_display_get_fd(display), POLLIN, 0}, {0, POLLIN, 0}};
        int wait = due ? (int)fmax(0, ceil((next - 0.002 - now()) * 1000)) : -1;
        if (poll(p, 2, wait) < 0 && errno != EINTR) { wl_display_cancel_read(display); break; }
        if (p[0].revents & POLLIN) wl_display_read_events(display); else wl_display_cancel_read(display);
        if (p[0].revents & (POLLERR | POLLHUP) || wl_display_dispatch_pending(display) < 0) break;
        if (p[1].revents & (POLLIN | POLLHUP)) {
            ssize_t got = read(0, line + have, sizeof line - 1 - have);
            if (got == 0 || (got < 0 && errno != EAGAIN && errno != EINTR)) break;
            if (got > 0) have += (size_t)got;
            char *start = line, *end;
            while ((end = memchr(start, '\n', have - (size_t)(start - line)))) { *end = 0; if (!over) obey(start); over = false; start = end + 1; }
            have -= (size_t)(start - line);
            memmove(line, start, have);
            if (have == sizeof line - 1) { have = 0; over = true; }
        }
    }
    // the system takes back the rest; projectM and the driver have nothing to save
    _exit(0);
}
