// The list on the left, under your health and energy. It hangs off the game's own HUD, so it hides with it
// during menus, dialogue and scenes. Clicks go through it, and it fades when you or a speech bubble are behind it.

#macro SPOTTER_Y 72
#macro SPOTTER_ROW 17

function spotter_panel_step() {
    var _rt = spotter_rt(), _hud = ANCHOR.get_menu(Menu.InfoHud), _p = _rt.panel;
    if (_p != undefined && (_hud == undefined || _p.hud != _hud || _p.box.freed || _p.box.marked_for_death)) { _p = undefined; _rt.panel = undefined; }
    if (_hud == undefined || _hud.canvas == undefined) { return; }
    var _on = spotter_cfg().on && spotter_cfg().show_list, _s = _on ? spotter_panel_sig() : "";
    if (_p == undefined || _p.sig != _s) {
        var _x = _p == undefined ? undefined : _p.x + _p.w, _a = _p == undefined ? 1 : _p.alpha;
        if (_p != undefined) { ANCHOR.free_node(_p.box); _p = undefined; _rt.panel = undefined; }
        if (_s == "") { return; }
        _p = spotter_panel_make(_hud, _s);
        _p.x = _x == undefined ? -_p.w : min(0, _x - _p.w);          // slides in when it's new, stays put when only the text changes
        _p.alpha = _a;
        _p.box.set_x(round(_p.x)).set_alpha(_a);
        _rt.panel = _p;
    }
    if (_p.x < 0) { _p.x = _p.x > -0.6 ? 0 : _p.x * 0.8; _p.box.set_x(round(_p.x)); }
    if (_rt.tick % 6 == 0) { spotter_panel_look(_p); }
    if (_p.alpha != _p.goal) {
        _p.alpha = _p.goal > _p.alpha ? min(_p.goal, _p.alpha + 0.1) : max(_p.goal, _p.alpha - 0.1);
        _p.box.set_alpha(_p.alpha);
    }
}
function spotter_panel_sig() {
    var _k = spotter_rt().kinds, _s = "";
    for (var _i = 0; _i < array_length(_k); _i++) { _s += string(_k[_i].id) + "x" + string(_k[_i].n) + "|"; }
    return _s == "" ? "" : _s + string(ANCHOR.screen_canvas_size.y);
}
function spotter_panel_make(_hud, _sig) {
    var _k = spotter_rt().kinds, _n = array_length(_k), _title = "Not caught yet";
    // the hotbar and its buttons need the bottom of the screen
    var _fit = max(1, floor((ANCHOR.screen_canvas_size.y - SPOTTER_Y - 48 - 23) / SPOTTER_ROW)), _rows = _n > _fit ? max(1, _fit - 1) : _n;
    draw_set_font(ANCHOR.get_text_font());
    var _w = string_width(_title) + 8, _t = [];
    for (var _i = 0; _i < _rows; _i++) {
        _t[_i] = _k[_i].name + (_k[_i].n > 1 ? " x" + string(int64(_k[_i].n)) : "");
        _w = max(_w, 20 + string_width(_t[_i]) + 14);
    }
    _w += 14;
    var _box = ANCHOR.nine_slice(_hud.canvas)
        .set_align(Align.LeftIn, Align.TopIn)
        .set_xy(0, SPOTTER_Y)
        .set_sprite(spr_ui_hud_quest_toast_box)
        .set_size(_w, 20)
        .set_label("mistria_spotter");
    ANCHOR.text(_box).set_align(Align.LeftIn, Align.TopIn).set_xy(7, 5).set_text(_title).set_lut(COMMON_LUT, CommonLutIndex.Blue);
    var _y = 18, _arrows = [], _spr = try_string_to_asset("spr_spotter_arrow");
    for (var _i = 0; _i < _rows; _i++) {
        ANCHOR.sprite(_box).set_align(Align.LeftIn, Align.TopIn).set_xy(5, _y).set_sprite(_k[_i].icon);
        ANCHOR.text(_box).set_align(Align.LeftIn, Align.TopIn).set_xy(25, _y + 3).set_text(_t[_i]).set_lut(COMMON_LUT, CommonLutIndex.Standard);
        if (_spr != undefined) { array_push(_arrows, ANCHOR.sprite(_box).set_align(Align.RightIn, Align.TopIn).set_xy(-6, _y + 4).set_sprite(_spr).set_speed(0)); }
        _y += SPOTTER_ROW;
    }
    if (_n > _rows) { ANCHOR.text(_box).set_align(Align.LeftIn, Align.TopIn).set_xy(25, _y + 2).set_text("+" + string(int64(_n - _rows)) + " more").set_lut(COMMON_LUT, CommonLutIndex.Gray); _y += SPOTTER_ROW; }
    _box.set_height(_y + 5);
    return { hud: _hud, box: _box, w: _w, h: _y + 5, sig: _sig, x: 0, y: SPOTTER_Y, alpha: 1, goal: 1, arrows: _arrows, rows: _rows };
}
// Ten times a second: the arrows, room for the game's own messages, and the fade.
function spotter_panel_look(_p) {
    var _k = spotter_rt().kinds, _y = SPOTTER_Y;
    for (var _i = 0; _i < array_length(_p.arrows) && _i < array_length(_k); _i++) {
        var _o = _k[_i].inst, _a = _p.arrows[_i];
        if (_o == undefined || !instance_exists(_o)) { _a.set_enabled(false); continue; }
        _a.set_enabled(true);
        _a.set_index(floor(((point_direction(obj_ari.x, obj_ari.y, _o.x, _o.y) + 22.5) mod 360) / 45));
    }
    // the game slides its own messages in at the same place: step below them, or away when there's no room
    var _m = ANCHOR.get_menu(Menu.InfoToasts), _l = _m == undefined ? undefined : _m[$ "toasts"];
    if (_l != undefined) { for (var _i = 0, _n = _l.count(); _i < _n; _i++) { _y += _l.get(_i).get_height(); } }
    if (_y != _p.y) { _p.y = _y; _p.box.set_y(_y); }
    _p.goal = _y > SPOTTER_Y && _y + _p.h > ANCHOR.screen_canvas_size.y - 40 ? 0 : 1;
    if (_p.goal == 0) { return; }
    var _r = _p.w + 4, _b = _y + _p.h + 4;
    if (spotter_behind(obj_ari.x, obj_ari.y - 14, _r, _y - 4, _b, 12)) { _p.goal = 0.25; }
    for (var _i = 0, _n = ACTIVE_BARKS.count(); _i < _n; _i++) {
        var _s = ACTIVE_BARKS.get(_i);
        if (_s.is_barking() && instance_exists(_s.owner) && spotter_behind(_s.owner.x, _s.owner.y - 40, _r, _y - 4, _b, 18)) { _p.goal = 0; break; }
    }
}
function spotter_behind(_wx, _wy, _r, _t, _b, _pad) {
    var _x = _wx - CAMERA.left(), _y = _wy - CAMERA.top();
    return _x < _r + _pad && _x > -_pad && _y > _t - _pad && _y < _b + _pad;
}
