// The outline: four flat copies of the thing's own picture, one pixel to each side, right behind it.
// They belong to the thing itself, so the game clears them away together with it.
// Gold: not found yet. Pink: not donated yet.

// A fruit tree can have two: one around its fruit, and one around the whole tree when there's something in it.
function spotter_mark(_o, _why, _hiding = false) {
    var _slot = _hiding ? "spotter_mark_hiding" : "spotter_mark", _m = _o[$ _slot];
    if (_m == undefined) {
        _m = { inst: _o, glow: [], body: undefined, fruit: undefined, ring: undefined, plant: _o.object_index == obj_node_renderer, why: _why, at: 0 };
        var _copies = 4;
        // a fruit tree goes see-through when you walk behind it, so its fruit is outlined, not the whole tree
        if (_m.plant && !_hiding && object_id_to_object_category(_o.object_id) == ObjectCategory.Tree) {
            var _p = _o.node.prototype.fruit_data;
            _m.fruit = { pos: _p.positions, spr: ITEM_PROTOTYPES[_p.harvest].icon_sprite_outline };
            _copies = array_length(_p.positions);
        }
        // a dig spot is only a faint shadow on the ground, so it gets a ring around it
        if (_m.plant && _o.object_id == ObjectId.DigSite) { _m.ring = try_string_to_asset("spr_spotter_ring"); }
        if (_m.ring != undefined) { _copies = 1; }
        if (spotter_cfg().show_outline) {
            for (var _i = 0; _i < _copies; _i++) {
                var _r = _o.create_renderable();
                _r.draw_kind = DrawKind.Flat;
                array_push(_m.glow, _r);
            }
            // schools and dive spots lie at the very depth of the water, so they're lifted by one and drawn again on top
            if (_o.object_index == obj_fish_school || _o.object_index == obj_divespot) { _m.body = _o.create_renderable(); }
        }
        _o[$ _slot] = _m;
        spotter_glow_place(_m, true);
    }
    _m.why = _why;
    _m.at = spotter_rt().tick;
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
function spotter_glow_color(_why) {
    var _t = 0.5 + 0.5 * sin(spotter_rt().tick / 14);
    if (_why == 2) { return make_color_rgb(255, round(lerp(110, 190, _t)), round(lerp(200, 235, _t))); }
    return make_color_rgb(255, round(lerp(200, 246, _t)), round(lerp(60, 190, _t)));
}
function spotter_glow_place(_m, _first) {
    static _dx = [-1, 1, 0, 0], _dy = [0, 0, -1, 1];
    var _o = _m.inst, _c = spotter_glow_color(_m.why), _show = _o.visible && _o.image_alpha > 0;
    if (_m.plant && _m.fruit == undefined && _o[$ "overriden_draw"] == true) { _show = false; }     // you're behind the tree and it's see-through
    for (var _i = 0; _i < array_length(_m.glow); _i++) {
        var _r = _m.glow[_i];
        if (_m.fruit != undefined) {
            spotter_copy(_r, _o, _m.fruit.pos[_i].x, _m.fruit.pos[_i].y, 1, 1, _show && _o.fruit_sprite != undefined, _first);
            if (_r.animation != undefined) { _r.animation = _m.fruit.spr; _r.animation_frame = 0; _r.x_scale = 1; _r.y_scale = 1; _r.rotation = 0; _r.previous_rotation = 0; }
        } else if (_o.object_index == obj_item) {
            spotter_copy(_r, _o, _dx[_i], _dy[_i], 0, 3, _show, _first);      // around the white edge the game gives it
            if (_show && !_o.items.is_empty()) { _r.animation = _o.items.first().prototype.icon_sprite_outline; }
        } else if (_m.ring != undefined) {
            spotter_copy(_r, _o, -2, 2, 0, 1, _show, _first);
            if (_show) { _r.animation = _m.ring; _r.animation_frame = 0; }
        } else {
            spotter_copy(_r, _o, _dx[_i], _dy[_i], _m.body == undefined ? 0 : 1, _m.body == undefined ? 1 : 2, _show, _first);
        }
        if (_m.plant) { _r.alpha = 1; }                              // the game uses a plant's own see-through value for its glow when you're near
        _r.tint = _c;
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
