// The list on the left, under your health and energy. It hangs off the game's own HUD, so it hides with it
// during menus, dialogue and scenes. Clicks go through it, and it fades when you or a speech bubble are behind it.
// When there's more than fits, it turns its own pages.

#macro SPOTTER_Y 72
#macro SPOTTER_ROW 16
#macro SPOTTER_HEAD 13
#macro SPOTTER_NAME_MAX 140

function spotter_panel_step(_now = false) {
    var _rt = spotter_rt(), _hud = ANCHOR.get_menu(Menu.InfoHud), _p = _rt.panel;
    if (_p != undefined && (_hud == undefined || _p.hud != _hud || _p.box.freed || _p.box.marked_for_death)) { _p = undefined; _rt.panel = undefined; }
    if (_hud == undefined || _hud.canvas == undefined) { return; }
    if (_p == undefined || _now || _rt.tick % 6 == 0) {
        var _pages = spotter_cfg().on && spotter_cfg().show_list ? spotter_pages() : [], _n = array_length(_pages);
        var _at = _n == 0 ? 0 : floor(max(0, _rt.tick - _rt.turn) / SPOTTER_TURN) mod _n, _s = _n == 0 ? "" : spotter_panel_sig(_pages[_at], _at, _n);
        if (_p == undefined || _p.sig != _s) {
            var _x = _p == undefined ? undefined : _p.x + _p.w, _a = _p == undefined ? 1 : _p.alpha;
            if (_p != undefined) { ANCHOR.free_node(_p.box); _p = undefined; _rt.panel = undefined; }
            if (_s == "") { return; }
            _p = spotter_panel_make(_hud, _s, _pages[_at], _at, _n);
            _p.x = _x == undefined ? -_p.w : min(0, _x - _p.w);      // slides in when it's new, stays put when only the text changes
            _p.alpha = _a;
            _p.box.set_x(round(_p.x)).set_alpha(_a);
            _rt.panel = _p;
        }
        spotter_panel_look(_p);
    }
    if (_p.x < 0) { _p.x = _p.x > -0.6 ? 0 : _p.x * 0.8; _p.box.set_x(round(_p.x)); }
    if (_p.alpha != _p.goal) {
        _p.alpha = _p.goal > _p.alpha ? min(_p.goal, _p.alpha + 0.1) : max(_p.goal, _p.alpha - 0.1);
        _p.box.set_alpha(_p.alpha);
    }
}
// How far down there's room: the hotbar, the buttons of my other mods beside it, and the game's key hints.
function spotter_floor() {
    var _y = ANCHOR.screen_canvas_size.y - 48, _mods = ["__extrabag", "__giftchest", "__speedboost", "__itemchest"], _g = GLYPH_GUIDE;
    for (var _i = 0; _i < array_length(_mods); _i++) {
        var _m = global[$ _mods[_i]], _b = _m == undefined ? undefined : _m[$ "button"], _n = _b == undefined ? undefined : _b[$ "node"];
        if (_n != undefined && !_n.freed && _n.cache_y > SPOTTER_Y && _n.cache_x < 220) { _y = min(_y, _n.cache_y - 3); }
    }
    var _way = global[$ "__waystone"], _home = _way == undefined || _way[$ "buttons"] == undefined ? undefined : _way.buttons.home;
    if (_home != undefined && !_home.freed && _home.cache_y > SPOTTER_Y && _home.cache_x < 220) { _y = min(_y, _home.cache_y - 3); }
    if (_g != undefined && _g.canvas != undefined && _g.canvas.get_enabled() && _g.canvas.get_alpha() > 0) { _y = min(_y, ANCHOR.screen_canvas_size.y - 7 - _g.backplate.get_height()); }
    return _y;
}
// How far down it starts: the game slides its own messages in at the same place, and the list goes below them.
function spotter_top() {
    var _y = SPOTTER_Y, _m = ANCHOR.get_menu(Menu.InfoToasts), _l = _m == undefined ? undefined : _m[$ "toasts"];
    if (_l != undefined) { for (var _i = 0, _n = _l.count(); _i < _n; _i++) { _y += _l.get(_i).get_height(); } }
    return _y;
}
// Each page is a list of kinds. The groups share one page when they fit, or else each gets its own.
function spotter_pages() {
    var _rt = spotter_rt(), _k = array_concat(_rt.kinds, spotter_shop_now()),          // what is around you first
         _n = array_length(_k), _out = [];
    if (_n == 0) { return _out; }
    var _room = spotter_floor() - spotter_top() - 10, _groups = 1;
    for (var _i = 1; _i < _n; _i++) { if (_k[_i].group != _k[_i - 1].group) { _groups++; } }
    if (_n * SPOTTER_ROW + _groups * SPOTTER_HEAD <= _room) { return [_k]; }
    var _fit = max(1, floor((_room - SPOTTER_HEAD) / SPOTTER_ROW)), _page = undefined;
    for (var _i = 0; _i < _n; _i++) {
        if (_page == undefined || array_length(_page) >= _fit || _page[0].group != _k[_i].group) { _page = []; array_push(_out, _page); }
        array_push(_page, _k[_i]);
    }
    return _out;
}
function spotter_panel_sig(_page, _at, _of) {
    var _s = string(int64(_at)) + "/" + string(int64(_of));
    for (var _i = 0; _i < array_length(_page); _i++) { _s += "|" + string(_page[_i].id) + "x" + string(_page[_i].n) + "w" + string(_page[_i].group) + (_page[_i].swim ? "s" : ""); }
    return _s;
}
function spotter_head(_group) {
    static _heads = ["", "Not found yet", "Not donated yet", "Could be hiding here"];
    return _group < 10 ? _heads[_group] : "New at " + local_get(STORES[_group - 10].name);
}
function spotter_panel_make(_hud, _sig, _page, _at, _of) {
    var _rows = array_length(_page), _t = [], _w = 0, _no = _of > 1 ? string(int64(_at + 1)) + "/" + string(int64(_of)) : "";
    draw_set_font(ANCHOR.get_text_font());
    for (var _i = 0; _i < _rows; _i++) {
        var _name = _page[_i].name, _tail = _page[_i].tail + (_page[_i].swim ? " (swim)" : ""), _most = SPOTTER_NAME_MAX - string_width(_tail);
        if (string_width(_name) > _most) {                // some recipe names would reach halfway across the screen
            while (string_length(_name) > 1 && string_width(_name + "...") > _most) { _name = string_copy(_name, 1, string_length(_name) - 1); }
            _name += "...";
        }
        _t[_i] = _name + _tail + (_page[_i].n > 1 ? " x" + string(int64(_page[_i].n)) : "");
        _w = max(_w, 20 + string_width(_t[_i]) + 14, string_width(spotter_head(_page[_i].group)) + (_no == "" ? 0 : string_width(_no) + 10));
    }
    _w += 14;
    var _box = ANCHOR.nine_slice(_hud.canvas)
        .set_align(Align.LeftIn, Align.TopIn)
        .set_xy(0, SPOTTER_Y)
        .set_sprite(spr_ui_hud_quest_toast_box)
        .set_size(_w, 20)
        .set_label("mistria_spotter");
    var _y = 5, _arrows = [], _spr = try_string_to_asset("spr_spotter_arrow"), _group = 0;
    if (_no != "") { ANCHOR.text(_box).set_align(Align.RightIn, Align.TopIn).set_xy(-6, 5).set_text(_no).set_lut(COMMON_LUT, CommonLutIndex.Gray); }
    for (var _i = 0; _i < _rows; _i++) {
        if (_page[_i].group != _group) {
            _group = _page[_i].group;
            ANCHOR.text(_box).set_align(Align.LeftIn, Align.TopIn).set_xy(7, _y).set_text(spotter_head(_group)).set_lut(COMMON_LUT, CommonLutIndex.Blue);
            _y += SPOTTER_HEAD;
        }
        if (_page[_i].icon != undefined) { ANCHOR.sprite(_box).set_align(Align.LeftIn, Align.TopIn).set_xy(5, _y - 1).set_sprite(_page[_i].icon); }
        ANCHOR.text(_box).set_align(Align.LeftIn, Align.TopIn).set_xy(25, _y + 2).set_text(_t[_i]).set_lut(COMMON_LUT, CommonLutIndex.Standard);
        if (_spr != undefined && _page[_i].arrow) { array_push(_arrows, { id: _page[_i].id, node: ANCHOR.sprite(_box).set_align(Align.RightIn, Align.TopIn).set_xy(-6, _y + 3).set_sprite(_spr).set_speed(0) }); }
        _y += SPOTTER_ROW;
    }
    _box.set_height(_y + 5);
    return { hud: _hud, box: _box, w: _w, h: _y + 5, sig: _sig, x: 0, y: SPOTTER_Y, alpha: 1, goal: 1, arrows: _arrows, rows: _rows };
}
// Ten times a second: the arrows, room for the game's own messages, and the fade.
function spotter_panel_look(_p) {
    var _k = spotter_rt().kinds, _y = spotter_top();
    for (var _i = 0; _i < array_length(_p.arrows); _i++) {
        var _a = _p.arrows[_i], _e = undefined;
        for (var _j = 0; _j < array_length(_k); _j++) { if (_k[_j].id == _a.id) { _e = _k[_j]; break; } }
        if (_e == undefined || (_e.inst != undefined && !instance_exists(_e.inst))) { _a.node.set_enabled(false); continue; }
        if (_e.inst != undefined) { _e.x = _e.inst.x; _e.y = _e.inst.y; }
        _a.node.set_enabled(true);
        _a.node.set_index(floor(((point_direction(obj_ari.x, obj_ari.y, _e.x, _e.y) + 22.5) mod 360) / 45));
    }
    // its pages get smaller when there's a message above it; only when not even one row fits does it step aside
    if (_y != _p.y) { _p.y = _y; _p.box.set_y(_y); }
    _p.goal = _y > SPOTTER_Y && _y + _p.h > spotter_floor() ? 0 : 1;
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
