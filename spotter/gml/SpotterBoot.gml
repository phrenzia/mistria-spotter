// Mistria Spotter - boot. Only declarations and registrations run here; the game is still loading.

#macro SPOTTER_VERSION "0.6.0"
#macro SPOTTER_NAME "spotter"
// Frames between two looks around. The outlines follow every frame.
#macro SPOTTER_LOOK 20
// Map cells looked at for plants, trees, rocks and dig spots each frame.
#macro SPOTTER_CELLS 1000
// How far away rocks still get an outline, in pixels.
#macro SPOTTER_NEAR 700
// Frames before the list turns to its next page.
#macro SPOTTER_TURN 240

function spotter_register_callbacks() {
    var _rt = spotter_rt();
    if (_rt.registered) { return; }
    _rt.registered = true;
    mmapi_on("save.game_loaded", spotter_reset);
    mmapi_on("game.title_entered", spotter_reset);
    mmapi_on("camera.culls_processed", spotter_after_step);
    mmapi_register(spotter_tick);
}

mmapi_mod_declare(SPOTTER_NAME, SPOTTER_VERSION);
spotter_register_callbacks();
