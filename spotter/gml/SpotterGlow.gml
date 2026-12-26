// The outline: four flat copies of the creature's own picture, one pixel to each side, right behind it.
// They belong to the creature, so the game clears them away together with it.

function spotter_mark(_o) {
    if (_o[$ "spotter_mark"] != undefined) { return _o.spotter_mark; }
    var _m = { inst: _o, glow: [], body: undefined };
    if (spotter_cfg().show_outline) {
        for (var _i = 0; _i < 4; _i++) {
            var _r = _o.create_renderable();
            _r.draw_kind = DrawKind.Flat;
            array_push(_m.glow, _r);
        }
        // schools and dive spots lie at the very depth of the water, so they're lifted by one and drawn again on top
        if (_o.object_index == obj_fish_school || _o.object_index == obj_divespot) { _m.body = _o.create_renderable(); }
    }
    _o.spotter_mark = _m;
    spotter_glow_place(_m, true);
    return _m;
}
function spotter_glow_off(_m) {
    if (!instance_exists(_m.inst)) { return; }
    for (var _i = 0; _i < array_length(_m.glow); _i++) { _m.glow[_i].animation = undefined; }
    if (_m.body != undefined) { _m.body.animation = undefined; }
}
function spotter_glow_step() {
    var _l = spotter_rt().marks;
    for (var _i = 0; _i < array_length(_l); _i++) { if (instance_exists(_l[_i].inst)) { spotter_glow_place(_l[_i], false); } }
}
function spotter_glow_color() {
    var _t = 0.5 + 0.5 * sin(spotter_rt().tick / 14);
    return make_color_rgb(255, round(lerp(200, 246, _t)), round(lerp(60, 190, _t)));
}
function spotter_glow_place(_m, _first) {
    static _dx = [-1, 1, 0, 0], _dy = [0, 0, -1, 1];
    var _o = _m.inst, _c = spotter_glow_color(), _show = _o.visible && _o.image_alpha > 0;
    for (var _i = 0; _i < array_length(_m.glow); _i++) {
        spotter_copy(_m.glow[_i], _o, _dx[_i], _dy[_i], _m.body == undefined ? 0 : 1, _m.body == undefined ? 1 : 2, _show, _first);
        _m.glow[_i].tint = _c;
    }
    if (_m.body != undefined) { spotter_copy(_m.body, _o, 0, 0, 1, 1, _show, _first); }
}
function spotter_copy(_r, _o, _x, _y, _lift, _behind, _show, _first) {
    _r.animation = _show ? _o.sprite_index : undefined;
    if (!_show) { return; }
    _r.animation_frame = _o.image_index;
    _r.speed = 0;
    _r.x = _o.x + _o.draw_x_offset + _x;
    _r.y = _o.y + _o.draw_y_offset + _y;
    _r.x_scale = _o.image_xscale;
    _r.y_scale = _o.image_yscale;
    _r.rotation = _o.image_angle;
    _r.previous_rotation = _o.image_angle;
    _r.alpha = _o.image_alpha;
    _r.depth = _o.depth - _lift;
    _r.depth_sub_offset = _behind;
    if (_first) { _r.teleport(); }
}
