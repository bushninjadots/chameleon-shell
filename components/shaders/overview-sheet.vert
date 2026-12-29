#version 440
// A window in the dark room (modules/overview/room/RoomWindow.qml): a flat sheet on its workspace's plane, seen from the
// middle of the screen. `pos` is where it hangs on that plane, `mid` and `yaw` where the plane stands. Pixels everywhere.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 at;        // on the sheet, from its corner
layout(location = 1) out vec3 there;     // in the room
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    float yaw; float eye; float pad; float shade; float blur; float gone; float seed; float hot; float steps; float corner; float lamp;
    vec2 size; vec2 mid; vec2 cam; vec2 light;
    vec4 pos; vec4 tint; vec2 part; float cost;
};
void main() {
    vec2 l = (qt_MultiTexCoord0 - 0.5) * (size + 2.0 * pad);
    at = l + size * 0.5;
    vec2 o = l + pos.xy;
    there = vec3(mid.x + o.x * cos(yaw), mid.y + o.y, pos.z - o.x * sin(yaw));
    float d = (eye + there.z) / eye;
    vec4 p = qt_Matrix * vec4(cam + there.xy / d, 0.0, 1.0);
    gl_Position = vec4(p.xy * d, 0.0, p.w * d);
}
