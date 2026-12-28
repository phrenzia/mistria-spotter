// New recipes in the shops. A shop's stock is fixed for the day, and the game works it out the moment you open the
// shop. The mod asks for the same list with the game's own function each morning, and buys or changes nothing.
// The list shows every shop in the morning, a shop's own again when you get there, and all of them on the shortcut.

// How long the list stays, in frames, and how many recipes it names for each shop.
#macro SPOTTER_SHOP_STAY 1200
#macro SPOTTER_SHOP_NAMES 5

function spotter_shop_reset() {
    var _rt = spotter_rt();
    _rt.shop_day = undefined;      // the day the shelves were looked at
    _rt.shop_next = 0;             // the next shop to look at, one each frame
    _rt.shops = [];                // { store, where, items }
    _rt.shop_left = 0;             // frames the list still stays
    _rt.shop_where = undefined;    // only the shops in this place, or undefined for all
    _rt.shop_place = undefined;    // where you were last frame
    _rt.turn = 0;                  // when the list started turning its pages
}
// Where to find it, or undefined when it isn't there today.
function spotter_shop_place(_s) {
    var _f = todays_festival();
    switch (_s) {
        case Store.General: return string_to_location_id("general_store_store");
        case Store.Carpenter: return string_to_location_id("landens_house_f1");
        case Store.Terithia: return string_to_location_id("terithias_house");
        case Store.Blacksmith: return string_to_location_id("blacksmith_store");
        case Store.Inn: return LocationId.Inn;
        case Store.ValensClinic: return string_to_location_id("clinic_f1");
        case Store.Hayden: return string_to_location_id("haydens_house");
        case Store.Balor: return LocationId.Town;
        case Store.Louis: return SATURDAY_MARKET.stalls[NpcId.Louis] ? LocationId.Town : undefined;
        case Store.Vera: return SATURDAY_MARKET.stalls[NpcId.Vera] ? LocationId.Town : undefined;
        case Store.Darcy: return SATURDAY_MARKET.stalls[NpcId.Darcy] ? LocationId.Town : undefined;
        case Store.Merri: return SATURDAY_MARKET.stalls[NpcId.Merri] ? LocationId.Town : undefined;
        case Store.Wheedle: return SATURDAY_MARKET.stalls[NpcId.Wheedle] ? LocationId.Town : undefined;
        case Store.Zorel: return SATURDAY_MARKET.stalls[NpcId.Zorel] ? LocationId.Town : undefined;
    }
    // the festival stalls
    return _f != undefined && FESTIVALS[_f].prototype.stocks[$ store_to_string(_s)] != undefined ? LocationId.Town : undefined;
}
function spotter_shop_new(_it) {
    if (_it.item_id == ItemId.RecipeScroll || _it.item_id == ItemId.CraftingScroll) { return _it.inner_item != undefined && !ari_has_recipe_anywhere(_it.inner_item); }
    return _it.prototype.date_unlock != undefined && spotter_date_open(_it.item_id);
}
function spotter_shop_look(_s) {
    var _where = spotter_shop_place(_s), _items = [];
    if (_where == undefined) { return; }
    var _seed = random_get_seed(), _stock = create_store_stock(_s);
    random_set_seed(_seed);                                          // the game rolls its dice for this: put them back as they were
    for (var _i = 0, _n = _stock.count(); _i < _n; _i++) {
        var _l = _stock.get(_i).items;
        for (var _j = 0, _m = _l.count(); _j < _m; _j++) { if (spotter_shop_new(_l.get(_j))) { array_push(_items, _l.get(_j)); } }
    }
    if (array_length(_items) > 0) { array_push(spotter_rt().shops, { store: _s, where: _where, items: _items }); }
}
function spotter_shop_show(_where) {
    var _rt = spotter_rt(), _n = array_length(spotter_shop_rows(_where));
    if (_n == 0) { return false; }
    _rt.shop_where = _where;
    _rt.shop_left = max(SPOTTER_SHOP_STAY, _n * 100);                // time to read all of it, more than once
    _rt.turn = _rt.tick;
    return true;
}
function spotter_shop_step() {
    var _rt = spotter_rt();
    if (_rt.shop_day != CALENDAR.time) {
        spotter_shop_reset();
        _rt.shop_day = CALENDAR.time;
        _rt.shop_place = CURRENT_LOCATION_ID;
    }
    if (_rt.shop_next < Store.LEN) {
        spotter_shop_look(_rt.shop_next);
        _rt.shop_next++;
        if (_rt.shop_next == Store.LEN && spotter_shop_show(undefined) && spotter_cfg().play_sound) { TANGO.play("SoundEffects/UI/UIPopUp"); }
        return;
    }
    if (_rt.shop_place != CURRENT_LOCATION_ID) {
        _rt.shop_place = CURRENT_LOCATION_ID;
        if (_rt.shop_left <= 0 || _rt.shop_where != undefined) { _rt.shop_left = 0; spotter_shop_show(CURRENT_LOCATION_ID); }
    }
    if (_rt.shop_left > 0) { _rt.shop_left--; }
}
function spotter_shop_key() {
    var _rt = spotter_rt();
    if (!spotter_in_world() || game_paused() || !spotter_cfg().on || !spotter_cfg().recipes || _rt.shop_next < Store.LEN) { return; }
    TANGO.play("SoundEffects/UI/UIClick");
    if (_rt.shop_left > 0) { _rt.shop_left = 0; return; }
    if (!spotter_shop_show(undefined)) { create_notification(ANCHOR.wrap_for_local("No new recipes in the shops today"), 180); }
}
// The rows for the list: what you've bought in the meantime is gone.
function spotter_shop_rows(_where) {
    var _rt = spotter_rt(), _out = [];
    for (var _i = 0; _i < array_length(_rt.shops); _i++) {
        var _s = _rt.shops[_i], _n = 0;
        if (_where != undefined && _s.where != _where) { continue; }
        for (var _j = 0; _j < array_length(_s.items); _j++) {
            var _it = _s.items[_j], _own = _it.inner_item == undefined;
            if (!spotter_shop_new(_it)) { continue; }
            _n++;
            if (_n > SPOTTER_SHOP_NAMES) { continue; }
            array_push(_out, { id: 1000000 + _s.store * 10000 + (_own ? _it.item_id : _it.inner_item), group: 10 + _s.store, n: 1, why: 1, arrow: false, swim: false,
                name: local_get(ITEM_PROTOTYPES[_own ? _it.item_id : _it.inner_item].name_key), tail: _own ? "" : " recipe", icon: _own ? _it.get_ui_icon() : ITEM_PROTOTYPES[_it.inner_item].icon_sprite });
        }
        if (_n > SPOTTER_SHOP_NAMES) { array_push(_out, { id: 1000000 + _s.store * 10000 + 9000 + _n, group: 10 + _s.store, n: 1, why: 1, arrow: false, swim: false, name: "and " + string(int64(_n - SPOTTER_SHOP_NAMES)) + " more", tail: "", icon: undefined }); }
    }
    return _out;
}
