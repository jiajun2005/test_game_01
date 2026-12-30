extends SceneTree
func _initialize():
    call_deferred("run")
func snap(file):
    for i in 4: await process_frame
    await RenderingServer.frame_post_draw
    var img = root.get_texture().get_image()
    img.save_png(ProjectSettings.globalize_path("res://../art/room/"+file+".png"))
func tab(on):
    var key = InputEventKey.new()
    key.keycode = KEY_TAB
    key.pressed = on
    root.push_input(key)
func run():
    change_scene_to_file("res://player_table.tscn")
    await scene_changed
    await snap("Table")
    tab(true)
    assert(current_scene.room_camera.current and not current_scene.hud.visible)
    await snap("Room")
    tab(false)
    assert(current_scene.camera.current and current_scene.hud.visible)
    current_scene._toggle_view()
    await snap("Top")
    current_scene._toggle_view()
    await snap("Mirror")
    tab(true)
    tab(false)
    assert(current_scene.view == 2 and current_scene.camera.current)
    current_scene.enemy_timer.wait_time = 0.15
    current_scene._end_player_turn()
    for count in range(current_scene.enemy_hand.size() - 1, -1, -1):
        await current_scene.enemy_timer.timeout
        await process_frame
        assert(current_scene.enemy_hand.size() == count)
        assert(current_scene.mirror_glass.get_child_count() == count)
        assert(current_scene.enemy_backs.get_child_count() == count)
    while current_scene.phase == current_scene.Phase.ENEMY:
        await current_scene.enemy_timer.timeout
        await process_frame
    assert(current_scene.round_no == 2)
    await snap("MirrorRound2")
    print("Room view and mirror queue checks passed.")
    quit()
