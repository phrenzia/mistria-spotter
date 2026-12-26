// Finds the fish, bugs and dive spots in this area that hold something you haven't caught yet.
// The game decides what each one is the moment it appears; the mod only reads that and changes nothing.

function spotter_rt() {
    if (global[$ "__spotter"] == undefined) {
        global.__spotter = {
            registered: false,
            hotkeys: false,
            cfg: undefined,
            tick: 0,
            grid: undefined,       // the area that was looked at last
            marks: [],             // { inst, glow, body }, see SpotterGlow
            kinds: [],             // { id, n, inst, legendary, worth, name }
            told: {},              // kinds you've heard the sound for today
            day: undefined,
            wanted: undefined,     // item -> belongs to the almanac's Fish or Bugs pages
            panel: undefined,
        };
    }
    return global.__spotter;
}
function spotter_reset(_ctx) {
    var _rt = spotter_rt();
    _rt.grid = undefined;
    _rt.marks = [];
    _rt.kinds = [];
    _rt.told = {};
    _rt.day = undefined;
    _rt.panel = undefined;
}

// Settings live in mod_data/spotter/spotter.json
function spotter_cfg() {
    var _rt = spotter_rt();
    if (_rt.cfg != undefined) { return _rt.cfg; }
    var _src = mmapi_config_read_valid(SPOTTER_NAME, 1), _k = _src[$ "key"];
    _rt.cfg = {
        on: mmapi_config_bool(_src, "on", true),
        key: (is_string(_k) && mmapi_hotkey_binding_from_name(_k) != undefined) ? _k : "F7",
        show_list: mmapi_config_bool(_src, "show_list", true),
        show_outline: mmapi_config_bool(_src, "show_outline", true),
        dive_spots: mmapi_config_bool(_src, "dive_spots", true),
        play_sound: mmapi_config_bool(_src, "play_sound", true),
    };
    mmapi_config_write(SPOTTER_NAME, 1, _rt.cfg);
    return _rt.cfg;
}

// ---- what counts ----
// The almanac's own Fish and Bugs pages, and anything else in the water the museum collects (the Void Pearl).
// Wood and fiber are on those pages too, but nobody needs an alert for them.
function spotter_in_almanac(_id) {
    var _rt = spotter_rt();
    if (_rt.wanted == undefined) {
        var _w = array_create(ItemId.LEN, false), _c = fiddle_get("ui/menus/sub_menus/almanac/categories");
        for (var _i = 0; _i < array_length(_c); _i++) {
            if (_c[_i].key != "fish" && _c[_i].key != "bugs") { continue; }
            for (var _id2 = 0; _id2 < ItemId.LEN; _id2++) {
                if (ITEM_PROTOTYPES[_id2] == undefined) { continue; }
                for (var _j = 0; _j < array_length(_c[_i].tags); _j++) { if (ITEM_PROTOTYPES[_id2].tags.contains(_c[_i].tags[_j])) { _w[_id2] = true; break; } }
            }
        }
        for (var _id2 = 0; _id2 < ItemId.LEN; _id2++) {
            var _t = ITEM_PROTOTYPES[_id2] == undefined ? undefined : ITEM_PROTOTYPES[_id2].tags;
            if (_t == undefined) { continue; }
            if (_t.contains("material") && !_t.contains("dive")) { _w[_id2] = false; }
            if (MUSEUM_DATA.museum_items[_id2]) { _w[_id2] = true; }
        }
        _rt.wanted = _w;
    }
    return _rt.wanted[_id];
}
// Copies from the Item Chest mod don't count as a catch. That mod keeps the honest list.
function spotter_caught(_id) {
    var _chest = global[$ "__itemchest"];
    if (_chest != undefined && _chest[$ "is_found"] != undefined) { return _chest.is_found(_id); }
    return ARI.items_acquired[_id];
}
function spotter_new(_id) { return _id != undefined && spotter_in_almanac(_id) && !spotter_caught(_id); }

// ---- looking around ----
function spotter_look() {
    var _rt = spotter_rt(), _kinds = {}, _keep = [];
    spotter_look_at(obj_bug, _kinds, _keep, function(_o) { return [_o.item_id]; });
    spotter_look_at(obj_fishy, _kinds, _keep, function(_o) { return _o[$ "fish_loot"] == undefined ? [] : [_o.fish_loot.item.item_id]; });
    spotter_look_at(obj_fish_school, _kinds, _keep, function(_o) {
        var _l = _o[$ "fish_in_school"], _out = [];
        if (_l != undefined) { for (var _i = 0, _n = _l.count(); _i < _n; _i++) { array_push(_out, _l.get(_i).item.item_id); } }
        return _out;
    });
    if (spotter_cfg().dive_spots) {
        spotter_look_at(obj_divespot, _kinds, _keep, function(_o) { return _o[$ "dive_loot"] == undefined ? [] : [_o.dive_loot.item.item_id]; });
    }
    // whatever isn't wanted any more loses its outline
    for (var _i = 0; _i < array_length(_rt.marks); _i++) { if (!spotter_has_mark(_keep, _rt.marks[_i])) { spotter_glow_off(_rt.marks[_i]); } }
    _rt.marks = _keep;

    var _names = struct_get_names(_kinds), _list = [];
    for (var _i = 0; _i < array_length(_names); _i++) { array_push(_list, _kinds[$ _names[_i]]); }
    array_sort(_list, function(_a, _b) { return _a.worth != _b.worth ? sign(_b.worth - _a.worth) : _a.id - _b.id; });
    _rt.kinds = _list;
    spotter_tell();
}
function spotter_has_mark(_l, _m) {
    for (var _i = 0; _i < array_length(_l); _i++) { if (_l[_i] == _m) { return true; } }
    return false;
}
function spotter_look_at(_obj, _kinds, _keep, _ids_of) {
    for (var _i = 0, _n = instance_number(_obj); _i < _n; _i++) {
        var _o = instance_find(_obj, _i);
        if (_o == undefined || !instance_exists(_o)) { continue; }
        var _ids = _ids_of(_o), _any = false, _d = point_distance(obj_ari.x, obj_ari.y, _o.x, _o.y);
        for (var _j = 0; _j < array_length(_ids); _j++) {
            var _id = _ids[_j], _k = string(_id);
            if (!spotter_new(_id)) { continue; }
            _any = true;
            if (_kinds[$ _k] == undefined) {
                var _it = new LiveItem(_id);
                _kinds[$ _k] = { id: _id, n: 0, inst: _o, dist: _d, worth: _it.bin_value(), name: _it.get_display_name(), icon: _it.get_ui_icon() };
            }
            var _e = _kinds[$ _k];
            _e.n++;
            if (_d < _e.dist) { _e.inst = _o; _e.dist = _d; }
        }
        if (_any) { array_push(_keep, spotter_mark(_o)); }
    }
}
// One soft sound for each new kind, once a day.
function spotter_tell() {
    var _rt = spotter_rt(), _new = false;
    if (_rt.day != CALENDAR.time) { _rt.day = CALENDAR.time; _rt.told = {}; }
    for (var _i = 0; _i < array_length(_rt.kinds); _i++) {
        var _k = string(_rt.kinds[_i].id);
        if (_rt.told[$ _k] == undefined) { _rt.told[$ _k] = true; _new = true; }
    }
    if (_new && spotter_cfg().play_sound) { TANGO.play("SoundEffects/UI/UIPopUp"); }
}

// ---- every frame ----
function spotter_in_world() {
    return instance_exists(Game) && instance_exists(obj_ari) && is_world_room(room()) && ARI != undefined && GRID != undefined && ITEM_PROTOTYPES != undefined;
}
function spotter_tick() {
    var _rt = spotter_rt();
    _rt.tick++;
    if (!_rt.hotkeys) {
        _rt.hotkeys = true;
        var _b = mmapi_hotkey_binding_from_name(spotter_cfg().key);
        if (_b != undefined) { mmapi_hotkey_register_binding(_b, spotter_key); }
    }
    if (!spotter_in_world()) { return; }
    if (_rt.grid != GRID) { _rt.grid = GRID; _rt.marks = []; _rt.kinds = []; _rt.tick = 0; }      // a new area: everything from the old one is gone
    if (!spotter_cfg().on) { return; }
    if (_rt.tick % SPOTTER_LOOK == 5 && !game_paused() && !MIST.is_running()) { spotter_look(); }
    spotter_glow_step();
    spotter_panel_step();
}
// The same outlines again once everything has moved, so they never trail behind.
function spotter_after_step(_ctx) {
    if (spotter_cfg().on && spotter_in_world() && spotter_rt().grid == GRID) { spotter_glow_step(); }
}
function spotter_key() {
    if (!spotter_in_world() || game_paused()) { return; }
    var _rt = spotter_rt(), _c = spotter_cfg();
    _c.on = !_c.on;
    mmapi_config_write(SPOTTER_NAME, 1, _c);
    TANGO.play("SoundEffects/UI/UIClick");
    if (_c.on) { _rt.tick = 4; return; }
    for (var _i = 0; _i < array_length(_rt.marks); _i++) { spotter_glow_off(_rt.marks[_i]); }
    _rt.marks = [];
    _rt.kinds = [];
    spotter_panel_step();
}
