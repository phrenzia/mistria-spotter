// Where can you get to? A place behind a broken bridge or stairs shouldn't show up on the list.
// It spreads out from where you stand over the game's own map of walls, a bit each frame, the way you can move:
// walk and swim, jump over low things and down ledges, and clear away rocks and trees your tools can handle.
// First everything you can get to on foot, then what's across the water. Things over there say so on the list.
// Whatever hasn't been reached yet is left out, so right after you arrive the nearest things show up first.

// How far a line reaches, in cells, to be on the safe side.
#macro SPOTTER_CAST 5
// Map cells each frame.
#macro SPOTTER_REACH 700

function spotter_reach_reset() {
    var _rt = spotter_rt();
    _rt.reach = undefined;         // cell -> 0: no. 1: on foot. 2: you have to swim
    _rt.reach_todo = [[], []];     // cells still to go on from: on foot, and across the water
    _rt.reach_next = [0, 0];
    _rt.reach_clear = undefined;   // object -> it isn't in your way for good
}
// You arrived somewhere: start over. The places you were standing on earlier today in the same area count too,
// because some areas have parts you can only get to from another side.
function spotter_reach_start() {
    var _rt = spotter_rt();
    spotter_reach_reset();
    _rt.reach = array_create(GRID.node_len, 0);
    _rt.reach_clear = spotter_reach_objects();
    if (is_dungeon_room(room())) { return; }
    var _k = string(CURRENT_LOCATION_ID), _l = _rt.reach_seeds[$ _k];
    if (_l == undefined) { return; }
    for (var _i = 0; _i < array_length(_l); _i++) { if (_l[_i] < GRID.node_len) { spotter_reach_add(_l[_i]); } }
}
function spotter_reach_add(_ni) {
    var _rt = spotter_rt(), _how = GRID.node_terrain_kind[_ni] == TerrainKind.Water ? 2 : 1;
    if (_rt.reach[_ni] == 1 || _rt.reach[_ni] == _how) { return; }
    _rt.reach[_ni] = _how;
    array_push(_rt.reach_todo[_how - 1], _ni);
}
// What stands on a cell can be cleared away, unless it takes a better tool than you have, or it's a building.
function spotter_reach_objects() {
    var _o = array_create(ObjectId.LEN, true), _pick = spotter_tool(ToolType.PickAxe), _axe = spotter_tool(ToolType.Axe);
    for (var _i = 0; _i < ObjectId.LEN; _i++) {
        if (NODE_PROTOTYPES[_i] == undefined) { continue; }
        switch (object_id_to_object_category(_i)) {
            case ObjectCategory.Building: _o[_i] = false; break;
            case ObjectCategory.Rock: _o[_i] = _pick >= NODE_PROTOTYPES[_i].minimum_quality; break;
            case ObjectCategory.Stump:
            case ObjectCategory.Tree: _o[_i] = _axe >= NODE_PROTOTYPES[_i].minimum_quality; break;
        }
    }
    return _o;
}
// The best one you have, with you or in a chest.
function spotter_tool(_type) {
    var _best = QualityId.Tier1, _l = [ARI.inventory];
    for (var _i = 0, _n = STORAGE_NODES.count(); _i < _n; _i++) { array_push(_l, STORAGE_NODES.get(_i).inventory); }
    for (var _i = 0; _i < array_length(_l); _i++) {
        if (_l[_i] == undefined) { continue; }
        for (var _j = 0, _n = _l[_i].slots.count(); _j < _n; _j++) {
            var _s = _l[_i].slots.get(_j);
            if (_s.item != undefined && _s.count > 0 && _s.item.prototype.tool_type == _type) { _best = max(_best, _s.item.prototype.quality); }
        }
    }
    return _best;
}
// 0: you can stand there. 1: in the way, but you can jump over it. 2: a ledge or a wall.
function spotter_reach_kind(_ni) {
    if (!GRID.node_collideable[_ni]) { return 0; }
    var _o = GRID.node_object_id[_ni];
    if (_o != undefined && GRID.node_is_room_editor_collision[_ni] == RoomEditorCollision.None && spotter_rt().reach_clear[_o]) { return 0; }
    return GRID.node_can_jump_over[_ni] == true ? 1 : 2;
}
function spotter_reach_step() {
    static _dx = [1, 0, -1, 0], _dy = [0, -1, 0, 1], _angle = [0, 90, 180, 270];
    var _rt = spotter_rt();
    if (_rt.reach == undefined) { spotter_reach_start(); }
    // where you stand: also when you got somewhere this didn't expect
    var _here = GRID.try_node_index_for_room_position(obj_ari.x, obj_ari.y);
    if (_here != undefined && _rt.reach[_here] != 1 && (_rt.reach[_here] == 0 || GRID.node_terrain_kind[_here] != TerrainKind.Water) && !GRID.node_collideable[_here] && matches(obj_ari.fsm.current_state_id(), PlayerState.Default, PlayerState.MountDefault, PlayerState.Swim)) {
        spotter_reach_add(_here);
        var _k = string(CURRENT_LOCATION_ID);
        if (_rt.reach_seeds[$ _k] == undefined) { _rt.reach_seeds[$ _k] = []; }
        array_push(_rt.reach_seeds[$ _k], _here);
    }
    var _p = _rt.reach_next[0] < array_length(_rt.reach_todo[0]) ? 0 : 1, _how = _p + 1, _todo = _rt.reach_todo[_p], _wet_todo = _rt.reach_todo[1], _start = _rt.reach_next[_p], _end = _start + SPOTTER_REACH, _i = _start;
    if (_start == array_length(_todo)) { return; }
    var _w = GRID.dims.x, _h = GRID.dims.y, _reach = _rt.reach, _col = GRID.node_collideable, _force = GRID.node_force, _land = GRID.node_terrain_kind;
    for (; _i < _end && _i < array_length(_todo); _i++) {
        var _c = _todo[_i], _x = _c mod _w, _y = _c div _w;
        for (var _d = 0; _d < 4; _d++) {
            var _nx = _x + _dx[_d], _ny = _y + _dy[_d];
            if (_nx < 0 || _ny < 0 || _nx >= _w || _ny >= _h) { continue; }
            var _ni = _ny * _w + _nx;
            if (_reach[_ni] == 1 || _reach[_ni] == _how) { continue; }
            if (!_col[_ni] || spotter_reach_kind(_ni) == 0) {
                if (_p == 1 || _land[_ni] != TerrainKind.Water) { _reach[_ni] = _how; array_push(_todo, _ni); }
                else if (_reach[_ni] == 0) { _reach[_ni] = 2; array_push(_wet_todo, _ni); }
                continue;
            }
            // a jump goes five cells far, four out of the water, and ledges only work from the land
            var _wet = _land[_c] == TerrainKind.Water, _far = _wet ? 4 : 5;
            for (var _j = 1; _j <= _far; _j++) {
                _nx = _x + _dx[_d] * _j;
                _ny = _y + _dy[_d] * _j;
                if (_nx < 0 || _ny < 0 || _nx >= _w || _ny >= _h) { break; }
                _ni = _ny * _w + _nx;
                var _kind = spotter_reach_kind(_ni);
                if (_kind == 0) {
                    if (_p == 0 && _land[_ni] != TerrainKind.Water) { if (_reach[_ni] != 1) { _reach[_ni] = 1; array_push(_todo, _ni); } }
                    else if (_reach[_ni] == 0) { _reach[_ni] = 2; array_push(_wet_todo, _ni); }
                    continue;
                }
                if (_kind == 1) { continue; }
                var _f = _force[_ni];
                if (_wet || _f == undefined || _f <= 0 || tile_forces_to_level(_f) != 0 || abs(tile_forces_to_dir(_f) - _angle[_d]) > 90) { break; }
            }
        }
    }
    _rt.reach_next[_p] = _i;
    if (_i == array_length(_todo)) { _rt.reach_todo[_p] = []; _rt.reach_next[_p] = 0; }          // done, until you turn up somewhere new
}
// Can you get close enough? 0: no. 1: on foot. 2: you have to swim, unless it's in the water itself.
// _x and _y are the first cell, _w and _h how many it covers.
function spotter_can_get(_x, _y, _w, _h, _near) {
    var _rt = spotter_rt();
    if (!spotter_cfg().reachable_only) { return 1; }
    if (_rt.reach == undefined) { return 0; }
    var _reach = _rt.reach, _gw = GRID.dims.x, _gh = GRID.dims.y, _swim = false;
    if (_x < 0 || _y < 0 || _x >= _gw || _y >= _gh) { return 0; }
    var _r = _reach[_y * _gw + _x];
    if (_r == 1) { return 1; }
    if (_r == 2 && GRID.node_terrain_kind[_y * _gw + _x] == TerrainKind.Water) { return 1; }
    var _x1 = max(0, _x - _near), _y1 = max(0, _y - _near), _x2 = min(_gw - 1, _x + _w - 1 + _near), _y2 = min(_gh - 1, _y + _h - 1 + _near);
    for (var _j = _y1; _j <= _y2; _j++) {
        for (var _i = _x1; _i <= _x2; _i++) {
            _r = _reach[_j * _gw + _i];
            if (_r == 1) { return 1; }
            if (_r == 2) { _swim = true; }
        }
    }
    if (!_swim) { return 0; }
    return GRID.node_terrain_kind[_y * _gw + _x] == TerrainKind.Water || spotter_cfg().swim_places ? 2 : 0;
}
function spotter_can_get_to(_o, _near) { return spotter_can_get(floor(_o.x / 8), floor(_o.y / 8), 1, 1, _near); }
// A fish: you can swim up to it, or stand close enough on land to cast at it.
function spotter_can_fish(_o) {
    var _x = floor(_o.x / 8), _y = floor(_o.y / 8);
    return spotter_can_get(_x, _y, 1, 1, 1) > 0 || spotter_can_get(_x, _y, 1, 1, SPOTTER_CAST) == 1;
}
// Is it on land you can only swim to? For things in the water that goes without saying.
function spotter_needs_swim(_x, _y) {
    var _ni = GRID.try_node_index_for_cell(_x, _y);
    return _ni != undefined && GRID.node_terrain_kind[_ni] != TerrainKind.Water && spotter_can_get(_x, _y, 1, 1, 3) == 2;
}
