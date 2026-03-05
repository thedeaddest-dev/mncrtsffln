extends Node

var mobile: bool = OS.has_feature("mobile")
var initial_window_size: Vector2 = Vector2i(1152, 648)
var settings_file = "user://settings.json"
var settings = {}
var ui_zoom_scale: float
var fresh_account_settings: Dictionary = {"fx": true, "epilepsy_warning": false, "ui": true}

var TEAM_SAVE_DIR = "user://team_save"

signal ui_zoom_scale_changed(new_zoom_scale_value)

func _ready() -> void :
    if not DirAccess.dir_exists_absolute(TEAM_SAVE_DIR):
        DirAccess.make_dir_absolute(TEAM_SAVE_DIR)

    settings = load_settings()
    if !settings.get("accounts", null):
        settings["accounts"] = []

    if mobile or Settings.get_setting("fullscreen", false):
        DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
    else:
        DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)

    check_settings(true)
    get_tree().get_root().size_changed.connect(resize_ui)


func load_settings() -> Dictionary:
    if FileAccess.file_exists(settings_file):
        var file = FileAccess.open(settings_file, FileAccess.READ)
        var content = file.get_as_text()
        file.close()
        var data = JSON.parse_string(content)
        if data:
            return data
        else:
            push_error("Failed to parse JSON: %s" % data)
            return fresh_account_settings
    else:
        return fresh_account_settings


func save_settings() -> void :
    var file = FileAccess.open(settings_file, FileAccess.WRITE)
    file.store_string(JSON.stringify(settings))
    file.close()
    check_settings()


func check_settings(first_check: bool = false):
    if not "locale" in settings:
        ctr.set_locale(OS.get_locale_language())
    else:
        ctr.set_locale(settings["locale"])

    SoundManager.mute_bus("SFX", settings.get("sfx", false))
    SoundManager.mute_bus("World", settings.get("sfx", false))
    SoundManager.mute_bus("Main", settings.get("music", false))
    SoundManager.mute_bus("Footstep", settings.get("footstep", false))
    AudioServer.set_bus_volume_linear(0, settings.get("volume", 1.0))
    AudioServer.set_bus_volume_linear(1, settings.get("volume_sfx", 1.0))
    AudioServer.set_bus_volume_linear(2, settings.get("volume_sfx", 1.0))
    AudioServer.set_bus_volume_linear(4, settings.get("volume_sfx", 1.0))

    update_viewport_scale(settings.get("ui_zoom", 0.8))
    Settings.update_fps_limit(settings.get("fps_limit", "Unlimited"))

    if first_check:
        await Utils.sleep(2.0)
    if not "ui" in settings:
        settings["ui"] = true
    Ui.change_ui_visibility(settings.get("ui", false))


func get_setting(key: String, default: Variant) -> Variant:
    return settings.get(key, default)

func set_volume(value: float):
    settings["volume"] = value
    AudioServer.set_bus_volume_linear(0, value)
    save_settings()

func set_volume_sfx(value: float):
    settings["volume_sfx"] = value
    AudioServer.set_bus_volume_linear(1, value)
    AudioServer.set_bus_volume_linear(2, value)
    AudioServer.set_bus_volume_linear(4, value)
    save_settings()

func add_setting(key: String, value: Variant):
    settings[key] = value
    save_settings()

    if key == "fullscreen":
        if value:
            DisplayServer.window_set_mode(DisplayServer.WindowMode.WINDOW_MODE_FULLSCREEN)
        else:
            DisplayServer.window_set_mode(DisplayServer.WindowMode.WINDOW_MODE_WINDOWED)


func update_setting(settings_dict: Dictionary) -> void :
    settings.merge(settings_dict, true)
    save_settings()

func add_email_account(_account: Dictionary):
    var account = _account.duplicate()
    if !settings.has("accounts"):
        settings["accounts"] = []

    if !account["email"].contains("@"):
        account["username"] = account["email"]
        account.erase("email")

    var found = false
    for i in settings.accounts.size():
        var curr: Dictionary = settings.accounts[i]
        if account.has("email") and curr.get("email", "invalid") == account["email"]:
            curr["password"] = account["password"]
            found = true
        elif account.has("username") and curr.get("username", "$#") == account["username"]:
            curr["password"] = account["password"]
            found = true

    if !found:
        settings.accounts.append(account)

    save_settings()


func add_account(_account: Dictionary) -> void :
    var account = _account.duplicate()
    if !settings.has("accounts"):
        settings["accounts"] = []

    var found = false
    for i in settings.accounts.size():
        var curr: Dictionary = settings.accounts[i]
        if curr.has("email") and curr["email"] and curr["email"] == account["email"]:
            curr.merge(account, true)
            found = true
        if curr.has("username") and curr["username"] and curr["username"] == account["username"]:
            curr.merge(account, true)
            found = true

    if !found:
        settings.accounts.append(account)

    save_settings()

func remove_duplicate_accounts():
    var ids = []
    for account in settings.accounts:
        if !account.has("user_id"):
            settings.accounts.erase(account)
        elif ids.has(account.user_id):
            settings.accounts.erase(account)
        else:
            ids.append(account.user_id)
    save_settings()

func remove_account(user_id: String):
    settings.accounts = settings.accounts.filter( func(acc: Dictionary): return acc.user_id != user_id)
    save_settings()

func _input(event):
    if event.is_action_pressed("esc"):
        add_setting("fullscreen", !settings.get("fullscreen", true))

func update_viewport_scale(ui_zoom_value: float):
    ui_zoom_scale = ui_zoom_value
    resize_ui()
    ui_zoom_scale_changed.emit(ui_zoom_scale)

func resize_ui():
    await get_tree().process_frame
    var viewport_size = get_viewport().size
    var width_ratio = viewport_size.x / initial_window_size.x
    var height_ratio = viewport_size.y / initial_window_size.y
    var scale_factor = min(width_ratio, height_ratio)
    scale_factor = scale_factor * ui_zoom_scale
    get_window().content_scale_factor = scale_factor

func update_fps_limit(value: String) -> void :
    if value.is_valid_int():
        Engine.max_fps = int(value)
    else:
        Engine.max_fps = DisplayServer.screen_get_refresh_rate()

func get_player_teams():
    var path: String = TEAM_SAVE_DIR + "/" + Server.Player.username + ".json"
    if FileAccess.file_exists(path):
        var file = FileAccess.open(path, FileAccess.READ)
        var teams: Array = file.get_var()
        file.close()
        return teams
    return []

func toggle_filters(mode: bool):
    add_setting("filters", mode)
