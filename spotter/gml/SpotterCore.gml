// Finds what you still miss in this area: anything you can catch, pick or pick up that you've never found before,
// anything the museum still wants that you don't have, and the places that could hide something like that.
// The mod only reads what the game has decided and changes nothing.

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
            kinds: [],             // { id, group, n, why, inst, x, y, dist, worth, name, tail, icon, arrow, swim }
            told: {},              // kinds you've heard the sound for today
            day: undefined,
            wanted: undefined,     // item -> in the almanac or the museum
            own: undefined,        // item -> how many you have, counted at most once a second
            own_until: 0,
            grows: undefined,      // object -> the item you pick from it
            trees: undefined,      // object -> is a tree
            hides: undefined,      // object -> 1: a dig spot, 2: a tree you can shake something out of, 3: breaks open, 4: a chest in the mines
            jumps: undefined,      // object -> a bug can jump out of it, 1: rock, 2: tall grass
            jump_why: [0, 0, 0],   // and whether that can be one you need, looked up once for each round
            jump: undefined,       // the nearest of those, { x, y, d } by kind
            seen_jump: undefined,
            holds: {},             // what can come out of the things that break open here
            hold_want: [],         // and what of that you need, looked up once for each round over the map
            plants: [],            // what of that stands in this area
            hiding: [],            // the dig spots, trees and rocks
            seen: [],              // the same lists while they're being made
            seen_hiding: [],
            cell: 0,
            panel: undefined,
            reach_seeds: {},       // area -> cells you've stood on, one for each part of it, see SpotterReach
        };
        spotter_shop_reset();
        spotter_reach_reset();
    }
    return global.__spotter;
}
function spotter_reset(_ctx) {
    var _rt = spotter_rt();
    _rt.told = {};
    _rt.day = undefined;
    _rt.panel = undefined;
    spotter_shop_reset();
    _rt.reach_seeds = {};
    spotter_new_area(undefined);
}
function spotter_new_area(_grid) {
    var _rt = spotter_rt();
    _rt.grid = _grid;
    spotter_reach_reset();
    _rt.marks = [];
    _rt.kinds = [];
    _rt.plants = [];
    _rt.hiding = [];
    _rt.seen = [];
    _rt.seen_hiding = [];
    _rt.holds = {};
    _rt.hold_want = [];
    _rt.jump = [undefined, undefined, undefined];
    _rt.seen_jump = [undefined, undefined, undefined];
    _rt.cell = 0;
    _rt.own = undefined;
    _rt.tick = 0;
    _rt.turn = 0;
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
        reachable_only: mmapi_config_bool(_src, "reachable_only", true),
        swim_places: mmapi_config_bool(_src, "swim_places", true),
        dive_spots: mmapi_config_bool(_src, "dive_spots", true),
        dig_spots: mmapi_config_bool(_src, "dig_spots", true),
        tree_shakes: mmapi_config_bool(_src, "tree_shakes", true),
        rocks: mmapi_config_bool(_src, "rocks", true),
        items: mmapi_config_bool(_src, "items", true),
        mist_spots: mmapi_config_bool(_src, "mist_spots", true),
        monsters: mmapi_config_bool(_src, "monsters", true),
        jumping_bugs: mmapi_config_bool(_src, "jumping_bugs", true),
        date_items: mmapi_config_bool(_src, "date_items", true),
        recipes: mmapi_config_bool(_src, "recipes", true),
        recipes_key: (is_string(_src[$ "recipes_key"]) && mmapi_hotkey_binding_from_name(_src.recipes_key) != undefined) ? _src.recipes_key : "SHIFT+F7",
        play_sound: mmapi_config_bool(_src, "play_sound", true),
    };
    mmapi_config_write(SPOTTER_NAME, 1, _rt.cfg);
    return _rt.cfg;
}

// ---- what counts ----
// On one of the almanac's own pages, or something the museum collects.
function spotter_in_almanac(_id) {
    var _rt = spotter_rt();
    if (_rt.wanted == undefined) {
        var _w = array_create(ItemId.LEN, false), _c = fiddle_get("ui/menus/sub_menus/almanac/categories");
        for (var _id2 = 0; _id2 < ItemId.LEN; _id2++) {
            if (ITEM_PROTOTYPES[_id2] == undefined) { continue; }
            _w[_id2] = MUSEUM_DATA.museum_items[_id2] == true;
            for (var _i = 0; _i < array_length(_c) && !_w[_id2]; _i++) {
                for (var _j = 0; _j < array_length(_c[_i].tags); _j++) { if (ITEM_PROTOTYPES[_id2].tags.contains(_c[_i].tags[_j])) { _w[_id2] = true; break; } }
            }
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
function spotter_new(_id) { return _id != undefined && !spotter_caught(_id) && spotter_own(_id) == 0; }
// An artifact you haven't found before is wrapped up as an unidentified one, with the real one inside.
function spotter_inside(_item) { return _item.item_id == ItemId.UnidentifiedArtifact && _item.inner_item != undefined ? _item.inner_item : _item.item_id; }
function spotter_is_secret(_id) { return ITEM_PROTOTYPES[_id].tags.contains("archaeology") && !spotter_caught(_id); }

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
        // an artifact nobody has looked at yet: you do have it, so there's no need to dig for it again
        if (_s.item.item_id == ItemId.UnidentifiedArtifact && _s.item.inner_item != undefined) { _c[_s.item.inner_item] += _s.count; }
    }
}
// 1: never found. 2: found or not, the museum still needs it. 0: nothing to do.
function spotter_why(_id) { return spotter_new(_id) ? 1 : (spotter_undonated(_id) ? 2 : 0); }

// ---- plants ----
// Every plant, bush and fruit tree you can pick something from.
function spotter_grows() {
    var _rt = spotter_rt();
    if (_rt.grows == undefined) {
        var _g = array_create(ObjectId.LEN, undefined), _t = array_create(ObjectId.LEN, false), _h = array_create(ObjectId.LEN, 0), _j = array_create(ObjectId.LEN, 0);
        _h[ObjectId.DigSite] = 1;
        for (var _i = 0; _i < ObjectId.LEN; _i++) {
            var _p = NODE_PROTOTYPES[_i], _id = undefined;
            if (_p == undefined) { continue; }
            switch (object_id_to_object_category(_i)) {
                case ObjectCategory.Crop:
                case ObjectCategory.Bush: _id = _i == ObjectId.MysteryBag ? undefined : _p.harvest; break;      // the game has a made-up answer for the bag
                case ObjectCategory.Rock: _h[_i] = 3; _j[_i] = 1; break;
                case ObjectCategory.Grass: _h[_i] = 3; _j[_i] = 2; break;
                case ObjectCategory.Stump: _h[_i] = 3; break;
                case ObjectCategory.Breakable: _h[_i] = _p.chest == undefined ? 3 : (_p.dungeon_only ? 4 : 0); break;
                case ObjectCategory.Tree:
                    _t[_i] = true;
                    if (_p.spawns_bugs || _p.shake_item != undefined) { _h[_i] = 2; }
                    _id = _p.fruit_data == undefined ? undefined : _p.fruit_data.harvest;
                    break;
            }
            _g[_i] = _id;
        }
        _rt.grows = _g;
        _rt.trees = _t;
        _rt.hides = _h;
        _rt.jumps = _j;
    }
    return _rt.grows;
}
// Goes over the map a bit at a time, round and round: a big area takes about a second or two.
function spotter_walk() {
    if (GRID[$ "node_len"] == undefined) { return; }
    var _rt = spotter_rt(), _g = spotter_grows(), _end = min(_rt.cell + SPOTTER_CELLS, GRID.node_len), _ids = GRID.node_object_id, _tree = _rt.trees, _h = _rt.hides;
    if (_rt.cell == 0) {
        var _on = spotter_cfg().jumping_bugs;
        _rt.hold_want = array_create(ObjectId.LEN, undefined);
        _rt.jump_why = [0, _on ? spotter_bug_why(BugSpawnType.Rock) : 0, _on ? spotter_bug_why(BugSpawnType.Grass) : 0];
    }
    var _want = _rt.hold_want, _jumps = _rt.jumps, _jw = _rt.jump_why, _wide = GRID.dims.x, _ax = obj_ari.x, _ay = obj_ari.y, _clear = spotter_cfg().reachable_only ? _rt.reach_clear : undefined;
    for (var _i = _rt.cell; _i < _end; _i++) {
        var _o = _ids[_i];
        if (_o == undefined || (_g[_o] == undefined && _h[_o] == 0)) { continue; }
        if (_h[_o] == 3) {                                          // a farm is full of grass and stones: leave out the ones with nothing new
            if (_clear != undefined && !_clear[_o]) { continue; }   // your tools can't break it yet
            if (_jw[_jumps[_o]] > 0) {
                var _jx = (_i mod _wide) * 8 + 4, _jy = (_i div _wide) * 8 + 4, _jd = (_jx - _ax) * (_jx - _ax) + (_jy - _ay) * (_jy - _ay), _jn = _rt.seen_jump[_jumps[_o]];
                if ((_jn == undefined || _jd < _jn.d) && spotter_can_get(_i mod _wide, _i div _wide, 1, 1, 1) > 0) { _rt.seen_jump[_jumps[_o]] = { x: _jx, y: _jy, d: _jd }; }
            }
            if (_want[_o] == undefined) { _want[_o] = array_length(spotter_hold_want(_o)) > 0; }
            if (!_want[_o]) { continue; }
        }
        var _node = GRID.node_parent[_i];
        // a plant covers several cells: count it at its first one (a tree has none at its corner)
        if (_node == undefined || _i != _node.top_left_y * GRID.dims.x + _node.top_left_x + (_tree[_o] ? 2 : 0)) { continue; }
        if (spotter_can_get_node(_node, _tree[_o]) == 0) { continue; }
        if (_g[_o] != undefined) { array_push(_rt.seen, _node); }
        if (_h[_o] != 0) { array_push(_rt.seen_hiding, _node); }
    }
    _rt.cell = _end;
    if (_end >= GRID.node_len) {
        _rt.plants = _rt.seen;
        _rt.hiding = _rt.seen_hiding;
        _rt.jump = _rt.seen_jump;
        _rt.seen_jump = [undefined, undefined, undefined];
        _rt.seen = [];
        _rt.seen_hiding = [];
        _rt.cell = 0;
    }
}
function spotter_can_get_node(_node, _is_tree) {
    if (_is_tree) { return spotter_can_get(_node.top_left_x + 2, _node.top_left_y + 2, 2, 2, 2); }      // its trunk
    var _size = _node.prototype[$ "size"], _w = _size == undefined ? 2 : _size.x, _h = _size == undefined ? 2 : _size.y;
    return spotter_can_get(_node.top_left_x, _node.top_left_y, _w, _h, _w > 2 || _h > 2 ? 1 : 2);
}
function spotter_ripe(_node) {
    var _ni = GRID.node_index_for_cell(_node.top_left_x, _node.top_left_y);
    if (object_id_to_object_category(_node.object_id) == ObjectCategory.Tree) { return _node.has_fruit == true; }     // its corner cells are free
    return GRID.node_parent[_ni] == _node && can_interact(_node);
}

// ---- dig spots, trees and rocks ----
// What can come out of a rock, stump, crate or tuft of grass: { id, sure, rare }.
function spotter_holds(_o) {
    var _rt = spotter_rt(), _k = string(_o);
    if (_rt.holds[$ _k] == undefined) {
        var _p = NODE_PROTOTYPES[_o], _b = _p.drop_bundle, _l = [];
        if (is_array(_b)) { _b = _b[_p.dungeon_only ? (current_dungeon_biome() ?? DungeonBiome.Upper) : CALENDAR.season()]; }
        if (_b != undefined) {
            for (var _i = 0, _n = _b.drops.count(); _i < _n; _i++) { spotter_hold_add(_l, _b.drops.get(_i), true); }
            for (var _i = 0, _n = _b.exclusive_drops.count(); _i < _n; _i++) {                     // the game takes one of these at most
                var _x = _b.exclusive_drops.get(_i), _m = _x.count();
                for (var _j = 0; _j < _m; _j++) { spotter_hold_add(_l, _x.get(_j), _i == 0 && _m == 1); }
                if (_x.first().chance >= 100) { break; }
            }
        }
        _rt.holds[$ _k] = _l;
    }
    return _rt.holds[$ _k];
}
function spotter_hold_add(_l, _d, _alone) {
    if (_d.chance <= 0 || !spotter_in_almanac(_d.item_id)) { return; }
    var _sure = _alone && _d.chance >= 100 && _d.count_range[0] > 0;
    for (var _i = 0; _i < array_length(_l); _i++) {
        if (_l[_i].id == _d.item_id) { _l[_i].sure = _l[_i].sure || _sure; _l[_i].rare = _l[_i].rare && _d.chance < 10; return; }
    }
    array_push(_l, { id: _d.item_id, sure: _sure, rare: _d.chance < 10 });
}
function spotter_hold_want(_o) {
    var _l = spotter_holds(_o), _out = [];
    for (var _i = 0; _i < array_length(_l); _i++) {
        var _why = spotter_why(_l[_i].id);
        if (_why > 0) { array_push(_out, { id: _l[_i].id, sure: _l[_i].sure, rare: _l[_i].rare, why: _why }); }
    }
    return _out;
}
// Where it is, in words. The number keeps the rows apart.
function spotter_place(_o) {
    static _parts = ["barrel", "coral", "crystal", "obsidian", "voidite", "weed", "leaf_pile", "branch", "box", "debris", "pot", "wilted"],
        _says = [" in a barrel", " in coral", " in a crystal", " in obsidian", " in voidite", " in weeds", " in a leaf pile", " in a branch", " in a box", " in debris", " in a pot", " in a wilted plant"];
    var _c = object_id_to_object_category(_o), _n = object_id_to_string(_o);
    if (_c == ObjectCategory.Rock) { return [1, " in a rock"]; }
    if (_c == ObjectCategory.Grass) { return [2, " in tall grass"]; }
    for (var _i = 0; _i < array_length(_parts); _i++) { if (string_pos(_parts[_i], _n) > 0) { return [4 + _i, _says[_i]]; } }
    return _c == ObjectCategory.Stump ? [3, " in a stump"] : [16, " in a crate"];
}
// All rocks of one kind at once: a farm can have a thousand. _b: { o, want, best, n, x, y, d }
function spotter_look_breaks(_kinds, _b) {
    if (_b.n == 0) { return; }
    for (var _i = 0; _i < array_length(_b.want); _i++) {
        var _w = _b.want[_i];
        if (_w.sure) { spotter_add(_kinds, _w.id, _w.why, undefined, _b.x, _b.y, undefined, _b.n); continue; }
        var _it = new LiveItem(_w.id), _place = spotter_place(_b.o);
        spotter_add(_kinds, -10000 * _place[0] - _w.id, _w.why, undefined, _b.x, _b.y, { worth: 0, name: _it.get_display_name(), tail: _place[1], icon: _it.get_ui_icon() }, _b.n);
    }
}
function spotter_break_kind(_o) {
    var _want = spotter_hold_want(_o), _best = 0, _size = NODE_PROTOTYPES[_o][$ "size"];
    // one in a hundred: it's on the list, but it's no reason to light up every rock in the mines
    for (var _i = 0; _i < array_length(_want); _i++) { if (!_want[_i].rare) { _best = _best == 0 ? _want[_i].why : min(_best, _want[_i].why); } }
    return { o: _o, want: _want, best: _best, n: 0, x: 0, y: 0, d: infinity, mx: _size == undefined ? 8 : _size.x * 4, my: _size == undefined ? 8 : _size.y * 4 };
}
// The best thing the game could pick right now. It uses the game's own list and odds, and never rolls the dice.
function spotter_could_be(_table, _why_of) {
    var _l = _table.spawnable_candidates, _best = 0;
    for (var _i = 0, _n = _l.count(); _i < _n; _i++) {
        var _e = _l.get(_i), _why = _why_of(_e.candidate_id);
        if (_why == 0 || (_best != 0 && _why >= _best)) { continue; }
        if (_e.spawn_conditions.get_votes_at_cell(GRID, 0, 0) > 0) { _best = _why; }
        if (_best == 1) { break; }
    }
    return _best;
}
function spotter_dig_why() {
    var _t = is_dungeon_room(room()) ? ARCHAEOLOGY.dungeon_biome_tables[DUNGEON_BIOME] : ARCHAEOLOGY.location_loot_tables[CURRENT_LOCATION_ID];
    return _t == undefined ? 0 : spotter_could_be(_t, spotter_why);
}
// Could a bug you need jump out of a tree, a rock or tall grass here, today, at this hour?
function spotter_bug_why(_from) {
    BUG_CONDITION_DATA.spawn_type = _from;
    var _why = spotter_could_be(BUG_DISTRIBUTION, spotter_why);
    reset_bug_condition_data();
    return _why;
}
function spotter_look_hidden(_kinds, _keep) {
    var _rt = spotter_rt(), _c = spotter_cfg(), _dig = undefined, _bug = undefined, _items = {};     // one answer for the whole area
    spotter_grows();
    var _breaks = array_create(ObjectId.LEN, undefined), _hides = _rt.hides, _parent = GRID.node_parent, _wide = GRID.dims.x, _ax = obj_ari.x, _ay = obj_ari.y;
    for (var _i = 0; _i < array_length(_rt.hiding); _i++) {
        var _n = _rt.hiding[_i], _sort = _hides[_n.object_id];
        if (_sort == 4) {
            if (_n.is_open || _parent[_n.top_left_y * _wide + _n.top_left_x] != _n || !spotter_date_open(ItemId.RoughGemstone)) { continue; }
            // no arrow: it would give away which chests are really monsters
            spotter_add_date(_kinds, ItemId.RoughGemstone, " in a chest", undefined, 0, 0, false);
            continue;
        }
        if (_sort == 3) {
            if (!_c.rocks) { continue; }
            var _b = _breaks[_n.object_id];
            if (_b == undefined) { _b = spotter_break_kind(_n.object_id); _breaks[_n.object_id] = _b; }
            if (array_length(_b.want) == 0 || _parent[_n.top_left_y * _wide + _n.top_left_x] != _n) { continue; }
            var _bx = _n.top_left_x * 8 + _b.mx, _by = _n.top_left_y * 8 + _b.my, _d = (_bx - _ax) * (_bx - _ax) + (_by - _ay) * (_by - _ay);
            _b.n++;
            if (_d < _b.d) { _b.d = _d; _b.x = _bx; _b.y = _by; }
            // only what's near enough to be on screen
            if (_b.best > 0 && _d < SPOTTER_NEAR * SPOTTER_NEAR && _n.renderer != undefined && instance_exists(_n.renderer)) { array_push(_keep, spotter_mark(_n.renderer, _b.best, true)); }
            continue;
        }
        var _is_dig = _sort == 1;
        if (!(_is_dig ? _c.dig_spots || _c.date_items : _c.tree_shakes) || GRID.node_parent[GRID.node_index_for_cell(_n.top_left_x + (_sort == 2 ? 2 : 0), _n.top_left_y)] != _n) { continue; }
        var _r = _n.renderer, _best = 0;
        if (_r == undefined || !instance_is_alive(_r)) { continue; }
        if (_is_dig) {
            // a few spots, in quests, have their find laid out already
            if (_n.artifact_override != undefined) { _best = is_struct(_n.artifact_override) ? 0 : spotter_why(_n.artifact_override); }
            else { if (_dig == undefined) { _dig = spotter_dig_why(); } _best = _dig; }
            if (CURRENT_LOCATION_ID == LocationId.EasternRoad && spotter_date_open(ItemId.DollhouseBench)) { spotter_add_date(_kinds, ItemId.DollhouseBench, " in a dig spot", undefined, _n.top_left_x * 8 + 8, _n.top_left_y * 8 + 8); }
            if (!_c.dig_spots) { continue; }
            if (_best > 0) { spotter_add(_kinds, -1, _best, undefined, _n.top_left_x * 8 + 8, _n.top_left_y * 8 + 8, { worth: 2, name: "Dig spot", icon: string_to_asset("spr_ui_journal_almanac_icon_artifacts") }); }
        } else {
            // the game has decided whether there's a bug or an acorn in the tree, but not which bug
            var _has_bug = _r[$ "has_bug"] == true, _has_item = _r[$ "has_shake_item"] == true;
            if ((!_has_bug && !_has_item) || !can_interact(_n)) { continue; }
            var _x = _n.top_left_x * 8 + 24, _y = _n.top_left_y * 8 + 32;
            if (_has_bug) {
                if (_bug == undefined) { _bug = spotter_bug_why(BugSpawnType.Canopy); }
                _best = _bug;
                if (_bug > 0) { spotter_add(_kinds, -2, _bug, undefined, _x, _y, { worth: 1, name: "Bug in a tree", icon: string_to_asset("spr_ui_journal_almanac_icon_bugs") }); }
            }
            if (_has_item) {
                var _id = _n.prototype.shake_item, _k = string(_id);
                if (_items[$ _k] == undefined) { _items[$ _k] = spotter_why(_id); }
                var _why = _items[$ _k];
                if (_why > 0) {
                    var _it = new LiveItem(_id);
                    spotter_add(_kinds, -10 - _id, _why, undefined, _x, _y, { worth: 0, name: _it.get_display_name(), tail: " in a tree", icon: _it.get_ui_icon() });
                    _best = _best == 0 ? _why : min(_best, _why);
                }
            }
        }
        if (_best > 0 && instance_exists(_r)) { array_push(_keep, spotter_mark(_r, _best, true)); }
    }
    for (var _i = 0; _i < ObjectId.LEN; _i++) { if (_breaks[_i] != undefined) { spotter_look_breaks(_kinds, _breaks[_i]); } }
}

// ---- things on the ground, mist spots and monsters ----
function spotter_item_why(_it) {
    switch (_it.item_id) {
        case ItemId.Cosmetic: return ARI.cosmetic_unlocks.contains(_it.cosmetic) ? 0 : 1;
        case ItemId.AnimalCosmetic: return ARI.animal_cosmetic_unlocks[_it.animal_cosmetic.animal].contains(_it.animal_cosmetic.cosmetic) ? 0 : 1;
        case ItemId.PetCosmetic: return array_contains(ARI.pet_cosmetic_sets_unlocked, _it.pet_cosmetic_set_name) ? 0 : 1;
        case ItemId.RecipeScroll:
        case ItemId.CraftingScroll: return _it.inner_item == undefined || ARI.recipe_unlocks[_it.inner_item] ? 0 : 1;
    }
    if (_it.gold_to_gain == -1 && !spotter_caught(_it.item_id)) { return 0; }        // a copy from the Item Chest mod
    return spotter_why(spotter_inside(_it));
}
// Only what stays there: most things jump into your bag on their own.
function spotter_look_items(_kinds, _keep) {
    for (var _i = 0, _n = instance_number(obj_item); _i < _n; _i++) {
        var _o = instance_find(obj_item, _i);
        if (_o == undefined || !instance_exists(_o) || _o.wait_time < 90 || _o.kill_timer != -1 || _o.items.is_empty() || spotter_can_get_to(_o, 3) == 0) { continue; }
        var _it = _o.items.first(), _why = _it.auto_use == true ? 0 : spotter_item_why(_it);
        if (_why == 0) { continue; }
        var _scroll = _it.item_id == ItemId.RecipeScroll || _it.item_id == ItemId.CraftingScroll;
        spotter_add(_kinds, _scroll ? 100000 + _it.inner_item : _it.item_id, _why, _o, _o.x, _o.y, { worth: 0, name: _it.get_display_name(), icon: _it.get_ui_icon() });
        array_push(_keep, spotter_mark(_o, _why));
    }
}
// A mist spot gives one thing out of a fixed list, and never clothes you already have.
function spotter_look_mist(_kinds, _keep) {
    for (var _i = 0, _n = instance_number(obj_mist_spot); _i < _n; _i++) {
        var _o = instance_find(obj_mist_spot, _i), _best = 0;
        if (_o == undefined || !instance_exists(_o) || !_o.in_idle || spotter_can_get_to(_o, 2) == 0) { continue; }
        for (var _j = 0; _j < array_length(MIST_SIGHT) && _best != 1; _j++) {
            var _e = MIST_SIGHT[_j], _why = 0;
            switch (_e.item_id) {
                case ItemId.Cosmetic: _why = ari_has_cosmetic_anywhere(_e.inner_data) ? 0 : 1; break;
                case ItemId.RecipeScroll: _why = ari_has_recipe_anywhere(_e.inner_data) ? 0 : 1; break;
                case ItemId.UnidentifiedArtifact: _why = spotter_why(_e.inner_data); break;
                default: _why = spotter_why(_e.item_id); break;
            }
            if (_why > 0) { _best = _best == 0 ? _why : min(_best, _why); }
        }
        if (_best == 0) { continue; }
        spotter_add(_kinds, -3, _best, _o, _o.x, _o.y, { worth: 3, name: "Mist spot", icon: ITEM_PROTOTYPES[ItemId.UnidentifiedArtifact].icon_sprite });
        array_push(_keep, spotter_mark(_o, _best));
    }
}
// Monsters only get a row: you can see them well enough, and a chest that's really a monster stays a surprise.
function spotter_look_monsters(_kinds) {
    var _known = {};
    for (var _i = 0, _n = instance_number(par_monster); _i < _n; _i++) {
        var _o = instance_find(par_monster, _i);
        if (_o == undefined || !instance_exists(_o) || !_o.visible || _o[$ "config"] == undefined || _o.config.monster_category == MonsterCategory.Mimic || spotter_can_get_to(_o, 3) == 0) { continue; }
        var _k = string(_o.config.monster_id);
        if (_known[$ _k] == undefined) {
            var _w = [], _b = _o.config.drops, _all = [_b.drops];
            for (var _j = 0, _m = _b.exclusive_drops.count(); _j < _m; _j++) { array_push(_all, _b.exclusive_drops.get(_j)); }
            for (var _j = 0; _j < array_length(_all); _j++) {
                for (var _z = 0, _m = _all[_j].count(); _z < _m; _z++) {
                    var _r = _all[_j].get(_z).item_id;                // a reward, which can also be clothes
                    if (_r.type != RewardType.Item || !spotter_in_almanac(_r.item) || array_contains(_w, _r.item)) { continue; }
                    if (spotter_why(_r.item) > 0) { array_push(_w, _r.item); }
                }
            }
            _known[$ _k] = _w;
        }
        for (var _j = 0; _j < array_length(_known[$ _k]); _j++) {
            var _id = _known[$ _k][_j], _it = new LiveItem(_id);
            spotter_add(_kinds, -500000 - _id, spotter_why(_id), _o, _o.x, _o.y, { worth: 0, name: _it.get_display_name(), tail: " from a monster", icon: _it.get_ui_icon() });
        }
    }
}

// ---- bugs that jump out, and date items ----
// A rock or a tuft of grass rarely has one, so there's a row and an arrow to the nearest, and no outline.
function spotter_look_jumps(_kinds) {
    static _says = ["", "Bug in a rock", "Bug in tall grass"];
    var _rt = spotter_rt();
    for (var _i = 1; _i < 3; _i++) {
        var _j = _rt.jump[_i];
        if (_j == undefined || _rt.jump_why[_i] == 0) { continue; }
        spotter_add(_kinds, -3 - _i, _rt.jump_why[_i], undefined, _j.x, _j.y, { worth: 1, name: _says[_i], icon: string_to_asset("spr_ui_journal_almanac_icon_bugs") });
    }
}
// The game gives a date item only while you don't know that date yet and don't have the item.
function spotter_date_open(_id) {
    return spotter_cfg().date_items && !ARI.date_unlocks[ITEM_PROTOTYPES[_id].date_unlock] && spotter_own(_id) == 0;
}
function spotter_add_date(_kinds, _id, _tail, _inst, _x, _y, _arrow = true) {
    var _it = new LiveItem(_id);
    spotter_add(_kinds, -600000 - _id, 1, _inst, _x, _y, { worth: 4, name: _it.get_display_name(), tail: _tail, icon: _it.get_ui_icon(), arrow: _arrow }, 0);
}
// The first fish you catch at the beach always brings the seashell along.
function spotter_look_seashell(_kinds) {
    if (CURRENT_LOCATION_ID != LocationId.Beach || !spotter_date_open(ItemId.LovelySeashell)) { return; }
    static _from = [obj_fishy, obj_fish_school];
    for (var _k = 0; _k < 2; _k++) {
        for (var _i = 0, _n = instance_number(_from[_k]); _i < _n; _i++) {
            var _o = instance_find(_from[_k], _i);
            if (_o != undefined && instance_exists(_o) && spotter_can_fish(_o)) { spotter_add_date(_kinds, ItemId.LovelySeashell, " with any fish", _o, _o.x, _o.y); }
        }
    }
}

// ---- looking around ----
function spotter_look() {
    var _rt = spotter_rt(), _kinds = {}, _keep = [];
    spotter_look_at(obj_bug, _kinds, _keep, 3, function(_o) { return [_o.item_id]; });
    spotter_look_at(obj_fishy, _kinds, _keep, -1, function(_o) { return _o[$ "fish_loot"] == undefined ? [] : [spotter_inside(_o.fish_loot.item)]; });
    spotter_look_at(obj_fish_school, _kinds, _keep, -1, function(_o) {
        var _l = _o[$ "fish_in_school"], _out = [];
        if (_l != undefined) { for (var _i = 0, _n = _l.count(); _i < _n; _i++) { array_push(_out, spotter_inside(_l.get(_i).item)); } }
        return _out;
    });
    if (spotter_cfg().dive_spots) {
        spotter_look_at(obj_divespot, _kinds, _keep, 2, function(_o) { return _o[$ "dive_loot"] == undefined ? [] : [spotter_inside(_o.dive_loot.item)]; });
    }
    if (spotter_cfg().plants) {
        var _g = spotter_grows(), _need = {};                        // one answer per kind: a field can hold hundreds of the same
        for (var _i = 0; _i < array_length(_rt.plants); _i++) {
            var _p = _rt.plants[_i], _id = _g[_p.object_id];
            if (_id == undefined) { continue; }
            if (_need[$ string(_id)] == undefined) { _need[$ string(_id)] = spotter_why(_id); }
            var _why = _need[$ string(_id)];
            if (_why == 0 || !spotter_ripe(_p)) { continue; }
            var _size = _p.prototype[$ "size"], _x = _p.top_left_x * 8 + (_size == undefined ? 24 : _size.x * 4), _y = _p.top_left_y * 8 + (_size == undefined ? 32 : _size.y * 4);
            spotter_add(_kinds, _id, _why, undefined, _x, _y);
            // the game only keeps the plants near the screen awake; the others get their outline when you come closer
            if (_p.renderer != undefined && instance_exists(_p.renderer)) { array_push(_keep, spotter_mark(_p.renderer, _why)); }
        }
    }
    spotter_look_at(obj_weathervane_item, _kinds, _keep, 2, function(_o) { return [ItemId.HaydensWeathervane]; });
    if (spotter_cfg().items) { spotter_look_items(_kinds, _keep); }
    if (spotter_cfg().mist_spots) { spotter_look_mist(_kinds, _keep); }
    if (spotter_cfg().monsters) { spotter_look_monsters(_kinds); }
    if (spotter_cfg().jumping_bugs) { spotter_look_jumps(_kinds); }
    spotter_look_seashell(_kinds);
    spotter_look_hidden(_kinds, _keep);
    // whatever isn't wanted any more loses its outline; what's asleep is looked at again when it wakes up
    for (var _i = 0; _i < array_length(_rt.marks); _i++) {
        var _m = _rt.marks[_i];
        if (_m.at == _rt.tick) { continue; }                         // it was seen just now
        if (instance_exists(_m.inst)) { spotter_glow_off(_m); }
        else if (instance_is_alive(_m.inst)) { array_push(_keep, _m); }
    }
    _rt.marks = _keep;

    var _names = struct_get_names(_kinds), _list = [];
    for (var _i = 0; _i < array_length(_names); _i++) { array_push(_list, _kinds[$ _names[_i]]); }
    array_sort(_list, function(_a, _b) { return _a.group != _b.group ? _a.group - _b.group : (_a.worth != _b.worth ? sign(_b.worth - _a.worth) : _a.id - _b.id); });
    _rt.kinds = _list;
    spotter_tell();
}
// _near: how many cells away you can still get it, or -1 for fish.
function spotter_look_at(_obj, _kinds, _keep, _near, _ids_of) {
    for (var _i = 0, _n = instance_number(_obj); _i < _n; _i++) {
        var _o = instance_find(_obj, _i);
        if (_o == undefined || !instance_exists(_o) || !(_near < 0 ? spotter_can_fish(_o) : spotter_can_get_to(_o, _near) > 0)) { continue; }
        var _ids = _ids_of(_o), _best = 0;
        for (var _j = 0; _j < array_length(_ids); _j++) {
            var _why = spotter_why(_ids[_j]);
            if (_why == 0) { continue; }
            _best = _best == 0 ? _why : min(_best, _why);
            // the game keeps an artifact's name to itself until it's identified, and so does the list
            spotter_add(_kinds, spotter_is_secret(_ids[_j]) ? ItemId.UnidentifiedArtifact : _ids[_j], _why, _o, _o.x, _o.y);
        }
        if (_best > 0) { array_push(_keep, spotter_mark(_o, _best)); }
    }
}
// Dig spots and trees bring their own name and picture, a number below zero as id, and go in a group of their own.
function spotter_add(_kinds, _id, _why, _inst, _x, _y, _own = undefined, _count = 1) {
    var _k = string(_id), _d = point_distance(obj_ari.x, obj_ari.y, _x, _y), _e = _kinds[$ _k];
    var _swim = (_own == undefined || (_own[$ "arrow"] ?? true)) && spotter_needs_swim(floor(_x / 8), floor(_y / 8));
    if (_e == undefined) {
        if (_own == undefined) {
            var _it = new LiveItem(_id);
            _own = { worth: _it.bin_value(), name: _it.get_display_name(), icon: _it.get_ui_icon() };
        }
        _e = { id: _id, group: _id < 0 ? 3 : _why, n: 0, why: _why, inst: _inst, x: _x, y: _y, dist: _d, worth: _own.worth, name: _own.name, tail: _own[$ "tail"] ?? "", icon: _own.icon, arrow: _own[$ "arrow"] ?? true, swim: _swim };
        _kinds[$ _k] = _e;
    }
    _e.n += _count;
    if (_swim && !_e.swim) { return; }                               // there's one you can walk to
    if (_d < _e.dist || (_e.swim && !_swim)) {
        _e.swim = _swim; _e.inst = _inst; _e.x = _x; _e.y = _y; _e.dist = _d; }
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
        _b = mmapi_hotkey_binding_from_name(spotter_cfg().recipes_key);
        if (_b != undefined) { mmapi_hotkey_register_binding(_b, spotter_shop_key); }
    }
    if (!spotter_in_world()) { return; }
    if (_rt.grid != GRID) { spotter_new_area(GRID); }                // everything from the old area is gone
    if (!spotter_cfg().on) { return; }
    if (!game_paused() && !MIST.is_running()) {
        var _c = spotter_cfg();
        if (_c.reachable_only) { spotter_reach_step(); }
        if (_c.plants || _c.dig_spots || _c.tree_shakes || _c.rocks || _c.jumping_bugs || _c.date_items) { spotter_walk(); }
        if (_rt.tick % SPOTTER_LOOK == 5) { spotter_look(); }
        if (_c.recipes) { spotter_shop_step(); }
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
    if (_c.on) { _rt.tick = 4; _rt.turn = 0; _rt.after = -9; _rt.own = undefined; return; }
    for (var _i = 0; _i < array_length(_rt.marks); _i++) { spotter_glow_off(_rt.marks[_i]); }
    _rt.marks = [];
    _rt.kinds = [];
    spotter_panel_step(true);
}
