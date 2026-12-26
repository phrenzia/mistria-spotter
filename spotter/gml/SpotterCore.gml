// Finds what you still miss in this area: fish, bugs and dive finds you haven't caught yet, and anything the
// museum still wants that you don't have.
// The game decides what each one is the moment it appears; the mod only reads that and changes nothing.

function spotter_rt() {
    if (global[$ "__spotter"] == undefined) {
        global.__spotter = {
            registered: false,
            hotkeys: false,
            cfg: undefined,
            tick: 0,
            after: -9,             // the last frame the camera gave its signal
            grid: undefined,       // the area that was looked at last
            marks: [],             // { inst, glow, body, fruit, why }, see SpotterGlow
            kinds: [],             // { id, n, why, inst, x, y, dist, worth, name, icon }
            told: {},              // kinds you've heard the sound for today
            day: undefined,
            wanted: undefined,     // item -> on the almanac's Fish or Bugs pages
            own: undefined,        // item -> how many you have, counted at most once a second
            own_until: 0,
            grows: undefined,      // object -> the museum item you pick from it
            trees: undefined,      // object -> is a tree
            plants: [],            // what of that stands in this area
            seen: [],              // the same list while it's being made
            cell: 0,
            panel: undefined,
        };
    }
    return global.__spotter;
}
function spotter_reset(_ctx) {
    var _rt = spotter_rt();
    _rt.told = {};
    _rt.day = undefined;
    _rt.panel = undefined;
    spotter_new_area(undefined);
}
function spotter_new_area(_grid) {
    var _rt = spotter_rt();
    _rt.grid = _grid;
    _rt.marks = [];
    _rt.kinds = [];
    _rt.plants = [];
    _rt.seen = [];
    _rt.cell = 0;
    _rt.own = undefined;
    _rt.tick = 0;
    _rt.after = -9;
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
        not_donated: mmapi_config_bool(_src, "not_donated", true),
        plants: mmapi_config_bool(_src, "plants", true),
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

// The museum wants it and you don't have one. What lies in the shipping bin is as good as sold, and a copy from
// the Item Chest only counts for things you've found, because the museum turns the others down.
function spotter_undonated(_id) {
    if (_id == undefined || !spotter_cfg().not_donated || !MUSEUM_DATA.museum_items[_id] || MUSEUM_PROGRESS[_id]) { return false; }
    return spotter_own(_id) == 0;
}
function spotter_own(_id) {
    var _rt = spotter_rt();
    if (_rt.own == undefined || _rt.tick >= _rt.own_until) {
        var _c = array_create(ItemId.LEN, 0);
        spotter_count(_c, ARI.inventory);
        for (var _i = 0, _n = STORAGE_NODES.count(); _i < _n; _i++) {
            var _node = STORAGE_NODES.get(_i), _box = _node[$ "prototype"] == undefined ? undefined : _node.prototype[$ "interaction_chest"];
            if (_box != undefined && _box[$ "shipping_bin"] == true) { continue; }
            spotter_count(_c, _node.inventory);
        }
        _rt.own = _c;
        _rt.own_until = _rt.tick + 60;
    }
    return _rt.own[_id];
}
function spotter_count(_c, _inv) {
    if (_inv == undefined) { return; }
    for (var _i = 0, _n = _inv.slots.count(); _i < _n; _i++) {
        var _s = _inv.slots.get(_i);
        if (_s.item == undefined || _s.count <= 0) { continue; }
        if (_s.item[$ "gold_to_gain"] == -1 && !spotter_caught(_s.item.item_id)) { continue; }
        _c[_s.item.item_id] += _s.count;
    }
}
// 1: not caught yet. 2: caught or not, the museum still needs it. 0: nothing to do.
function spotter_why(_id) { return spotter_new(_id) ? 1 : (spotter_undonated(_id) ? 2 : 0); }

// ---- plants ----
// Every plant, bush and fruit tree that gives something the museum collects.
function spotter_grows() {
    var _rt = spotter_rt();
    if (_rt.grows == undefined) {
        var _g = array_create(ObjectId.LEN, undefined), _t = array_create(ObjectId.LEN, false);
        for (var _i = 0; _i < ObjectId.LEN; _i++) {
            var _p = NODE_PROTOTYPES[_i], _id = undefined;
            if (_p == undefined) { continue; }
            switch (object_id_to_object_category(_i)) {
                case ObjectCategory.Crop:
                case ObjectCategory.Bush: _id = _p.harvest; break;
                case ObjectCategory.Tree: _t[_i] = true; _id = _p.fruit_data == undefined ? undefined : _p.fruit_data.harvest; break;
            }
            if (_id != undefined && MUSEUM_DATA.museum_items[_id]) { _g[_i] = _id; }
        }
        _rt.grows = _g;
        _rt.trees = _t;
    }
    return _rt.grows;
}
// Goes over the map a bit at a time, round and round: a big area takes about a second or two.
function spotter_walk() {
    if (GRID[$ "node_len"] == undefined) { return; }
    var _rt = spotter_rt(), _g = spotter_grows(), _end = min(_rt.cell + SPOTTER_CELLS, GRID.node_len), _ids = GRID.node_object_id, _tree = _rt.trees;
    for (var _i = _rt.cell; _i < _end; _i++) {
        var _o = _ids[_i];
        if (_o == undefined || _g[_o] == undefined) { continue; }
        var _node = GRID.node_parent[_i];
        // a plant covers several cells: count it at its first one (a tree has none at its corner)
        if (_node != undefined && _i == _node.top_left_y * GRID.dims.x + _node.top_left_x + (_tree[_o] ? 2 : 0)) { array_push(_rt.seen, _node); }
    }
    _rt.cell = _end;
    if (_end >= GRID.node_len) { _rt.plants = _rt.seen; _rt.seen = []; _rt.cell = 0; }
}
function spotter_ripe(_node) {
    var _ni = GRID.node_index_for_cell(_node.top_left_x, _node.top_left_y);
    if (object_id_to_object_category(_node.object_id) == ObjectCategory.Tree) { return _node.has_fruit == true; }     // its corner cells are free
    return GRID.node_parent[_ni] == _node && can_interact(_node);
}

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
    if (spotter_cfg().plants && spotter_cfg().not_donated) {
        var _g = spotter_grows(), _need = {};                        // one answer per kind: a field can hold hundreds of the same
        for (var _i = 0; _i < array_length(_rt.plants); _i++) {
            var _p = _rt.plants[_i], _id = _g[_p.object_id];
            if (_id == undefined) { continue; }
            if (_need[$ string(_id)] == undefined) { _need[$ string(_id)] = spotter_undonated(_id); }
            if (!_need[$ string(_id)] || !spotter_ripe(_p)) { continue; }
            var _size = _p.prototype[$ "size"], _x = _p.top_left_x * 8 + (_size == undefined ? 24 : _size.x * 4), _y = _p.top_left_y * 8 + (_size == undefined ? 32 : _size.y * 4);
            spotter_add(_kinds, _id, 2, undefined, _x, _y);
            // the game only keeps the plants near the screen awake; the others get their outline when you come closer
            if (_p.renderer != undefined && instance_exists(_p.renderer)) { array_push(_keep, spotter_mark(_p.renderer, 2)); }
        }
    }
    // whatever isn't wanted any more loses its outline; what's asleep is looked at again when it wakes up
    for (var _i = 0; _i < array_length(_rt.marks); _i++) {
        var _m = _rt.marks[_i];
        if (spotter_has_mark(_keep, _m)) { continue; }
        if (instance_exists(_m.inst)) { spotter_glow_off(_m); }
        else if (instance_is_alive(_m.inst)) { array_push(_keep, _m); }
    }
    _rt.marks = _keep;

    var _names = struct_get_names(_kinds), _list = [];
    for (var _i = 0; _i < array_length(_names); _i++) { array_push(_list, _kinds[$ _names[_i]]); }
    array_sort(_list, function(_a, _b) { return _a.why != _b.why ? _a.why - _b.why : (_a.worth != _b.worth ? sign(_b.worth - _a.worth) : _a.id - _b.id); });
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
        var _ids = _ids_of(_o), _best = 0;
        for (var _j = 0; _j < array_length(_ids); _j++) {
            var _why = spotter_why(_ids[_j]);
            if (_why == 0) { continue; }
            _best = _best == 0 ? _why : min(_best, _why);
            spotter_add(_kinds, _ids[_j], _why, _o, _o.x, _o.y);
        }
        if (_best > 0) { array_push(_keep, spotter_mark(_o, _best)); }
    }
}
function spotter_add(_kinds, _id, _why, _inst, _x, _y) {
    var _k = string(_id), _d = point_distance(obj_ari.x, obj_ari.y, _x, _y), _e = _kinds[$ _k];
    if (_e == undefined) {
        var _it = new LiveItem(_id);
        _e = { id: _id, n: 0, why: _why, inst: _inst, x: _x, y: _y, dist: _d, worth: _it.bin_value(), name: _it.get_display_name(), icon: _it.get_ui_icon() };
        _kinds[$ _k] = _e;
    }
    _e.n++;
    if (_d < _e.dist) { _e.inst = _inst; _e.x = _x; _e.y = _y; _e.dist = _d; }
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
    if (_rt.grid != GRID) { spotter_new_area(GRID); }                // everything from the old area is gone
    if (!spotter_cfg().on) { return; }
    if (!game_paused() && !MIST.is_running()) {
        if (spotter_cfg().plants && spotter_cfg().not_donated) { spotter_walk(); }
        if (_rt.tick % SPOTTER_LOOK == 5) { spotter_look(); }
    }
    if (_rt.tick - _rt.after > 2) { spotter_glow_step(); }           // small rooms have no camera signal, see below
    spotter_panel_step();
}
// Every frame, once everything has moved, so the outlines never trail behind.
function spotter_after_step(_ctx) {
    if (spotter_cfg().on && spotter_in_world() && spotter_rt().grid == GRID) {
        spotter_rt().after = spotter_rt().tick;
        spotter_glow_step();
    }
}
function spotter_key() {
    if (!spotter_in_world() || game_paused()) { return; }
    var _rt = spotter_rt(), _c = spotter_cfg();
    _c.on = !_c.on;
    mmapi_config_write(SPOTTER_NAME, 1, _c);
    TANGO.play("SoundEffects/UI/UIClick");
    if (_c.on) { _rt.tick = 4; _rt.after = -9; _rt.own = undefined; return; }
    for (var _i = 0; _i < array_length(_rt.marks); _i++) { spotter_glow_off(_rt.marks[_i]); }
    _rt.marks = [];
    _rt.kinds = [];
    spotter_panel_step(true);
}
