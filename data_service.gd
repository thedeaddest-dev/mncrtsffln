extends Node

var CACHE_DIR = "user://image_cache"
var CACHE_FILE = "user://cache.json"
var http: HTTPRequest

signal finished(success: bool)

func _ready():
    Server.is_dev.connect( func():
        CACHE_DIR = "user://image_cache_dev"
        DirAccess.make_dir_absolute(CACHE_DIR)
    )

func request(data: String, payload: Dictionary = {}):
    var cache_file = "%s/%s.json" % [CACHE_DIR, data]

    if FileAccess.file_exists(cache_file):
        var file = FileAccess.open(cache_file, FileAccess.READ)
        var res = file.get_var()
        return res
    else:
        var res_json = await Server.rpc_call("get_%s" % data, payload)
        if not res_json["success"]:
            push_error("Failed to load %s Data" % data)
            return null

        var file = FileAccess.open(cache_file, FileAccess.WRITE)
        file.store_var(res_json["data"])
        file.close()
        return res_json["data"]


func get_current_cache():
    if not FileAccess.file_exists(CACHE_FILE):
        return {}
    var file = FileAccess.open(CACHE_FILE, FileAccess.READ)
    var body_bytes = file.get_buffer(file.get_length())
    file.close()
    var body_text = body_bytes.get_string_from_utf8()
    return JSON.parse_string(body_text)

func check_cache():
    http = HTTPRequest.new()
    add_child(http)

    http.request_completed.connect(_on_cache_retrieved)
    http.request(Server.CDN_URL + "/cache.json")

func _on_cache_retrieved(result, _response_code, _headers, body):
    if result != HTTPRequest.RESULT_SUCCESS:
        finished.emit(false)
        return

    var current_cache: Dictionary = get_current_cache()
    if !current_cache is Dictionary:
        DirAccess.remove_absolute(CACHE_FILE)
        finished.emit(false)
        return

    var body_text = body.get_string_from_utf8()
    var cache: Dictionary = JSON.parse_string(body_text)
    if !cache:
        finished.emit(false)
        return

    Notifications.announcement = current_cache.get("announcement", null)
    Notifications.announcement_action = current_cache.get("action", {})

    if cache["announcement"] != current_cache.get("announcement", null):
        current_cache["shown"] = false
        cache["shown"] = false
        Notifications.announcement = cache["announcement"]
        Notifications.announcement_action = cache.get("action", {})
    else:
        cache["shown"] = current_cache.get("shown", false)

    Notifications.show_announcement = !current_cache.get("shown", false)
    cache["version"] = current_cache.get("version", "")

    for key in cache.keys():
        if cache[key] != current_cache.get(key, null):
            var dir = "%s/%s" % [CACHE_DIR, key]
            if DirAccess.dir_exists_absolute(dir):
                delete_cache(dir)
            elif FileAccess.file_exists(dir):
                DirAccess.remove_absolute(dir)

    Server.tournament = cache.get("tournament", false)

    var file = FileAccess.open(CACHE_FILE, FileAccess.WRITE)
    file.store_string(JSON.stringify(cache))
    file.close()
    finished.emit(true)
    http.queue_free()


func get_miscrits_data():
    var cache_file = "%s/miscrits.json" % CACHE_DIR

    if FileAccess.file_exists(cache_file):
        var file = FileAccess.open(cache_file, FileAccess.READ)
        var body_bytes = file.get_buffer(file.get_length())
        file.close()
        var body_text = body_bytes.get_string_from_utf8()
        return JSON.parse_string(body_text)
    else:
        var ver = get_cache_key("miscrits.json")
        var body = await Utils.get_http(Server.CDN_URL + "/miscrits.json?v=%d" % ver)
        if body == null:
            push_error("Failed to load Miscrits Data from CDN")
            return null

        var body_text = body.get_string_from_utf8()
        var file = FileAccess.open(cache_file, FileAccess.WRITE)
        file.store_string(body_text)
        file.close()

        return JSON.parse_string(body_text)

func delete_cache(path: String) -> void :
    if path.contains(".json"):
        DirAccess.remove_absolute(path)
        return
    var dir = DirAccess.open(path)
    if dir:
        dir.list_dir_begin()
        var filename = dir.get_next()

        while filename != "":
            if dir.current_is_dir():
                continue
            else:
                dir.remove(filename)
                filename = dir.get_next()

    dir.list_dir_end()


func set_cache_announcement():
    var current_cache: Dictionary = get_current_cache()
    current_cache["shown"] = true
    var file = FileAccess.open(CACHE_FILE, FileAccess.WRITE)
    file.store_string(JSON.stringify(current_cache))
    file.close()

func set_cache_version(version: String):
    var current_cache: Dictionary = get_current_cache()
    current_cache["version"] = version
    var file = FileAccess.open(CACHE_FILE, FileAccess.WRITE)
    file.store_string(JSON.stringify(current_cache))
    file.close()

func get_cache_version():
    var current_cache: Dictionary = get_current_cache()
    return current_cache.get("version", "")

func get_cache_key(key: String):
    var current_cache: Dictionary = get_current_cache()
    return current_cache.get(key, 1)
