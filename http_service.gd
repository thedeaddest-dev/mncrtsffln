extends Node

const CACHE_DIR = "user://image_cache/"
const CACHE_FOLDERS = {
	"sprites": "/sprites/", 
	"miscrits": "/sprites/", 
	"relics": "/relics/", 
	"potions": "/potions/", 
	"dialogues": "/dialogues/", 
	"house": "/sprites/", 
	"avatars": "/miscrits/"
}
const TYPE_MAP = {"miscrits": "_back", "avatars": "_avatar", "house": "_house"}

signal image_loaded(id: int)

var _active_requests = {}
var avatars = {}

var use_preloaded_assets: bool = Server.staging


func _ready():
	_ensure_cache_dirs()


func load_relic(node, parameter, relic_name: String):
	relic_name = relic_name.replace(" ", "_").replace("'", "").to_lower()
	var url = Server.CDN_URL + "/relics/" + relic_name + ".png"
	_load_image(node, parameter, url, 1.0, -1, "relics")


func load_potion(node, parameter, potion_name: String, large: bool = false):
	potion_name = potion_name.replace(" ", "_").replace("'", "").to_lower()
	if large:
		potion_name = "large/" + potion_name
	var url = Server.CDN_URL + "/items/" + potion_name + ".png"
	_load_image(node, parameter, url, 1.0, -1, "potions")


func load_miscrit(node, parameter, miscrit: Miscrit, evo_id: int, type: String, bypass: bool = true):
	var suffix = TYPE_MAP[type]
	evo_id = min(3, evo_id)
	var url = miscrit.names[evo_id].replace(" ", "_").to_lower() + suffix + ".png"
	if use_preloaded_assets and ResourceLoader.exists("res://assets/preloaded/%s/%s" % [type, url]):
		if node is TextureButton:
			node.texture_normal = load("res://assets/preloaded/%s/%s" % [type, url])
		else:
			node.texture = load("res://assets/preloaded/%s/%s" % [type, url])
		return
	url = Server.CDN_URL + "/%s/" % type + url
	_load_image(node, parameter, url, 1.0, -1, type, bypass)


func load_texture(node, parameter, path: String, type: String):
	var suffix = TYPE_MAP[type]
	var url = path + suffix + ".png"
	url = Server.CDN_URL + "/%s/" % type + url
	_load_image(node, parameter, url, 1.0, -1, type)


func load_avatar(node, user_id: String, friend: Variant = null, button: bool = false):
	var parameter = "texture" if not button else "texture_normal"
	if friend and friend.texture:
		node.set(parameter, friend.texture)
		return
	if Server.Player and Server.Player.user_id == user_id and Server.Player.texture:
		node.set(parameter, Server.Player.texture)
		image_loaded.emit(1)
		return
	if avatars.has(user_id):
		node.set(parameter, avatars[user_id])
		image_loaded.emit(1)
		return
	var url = Server.CDN_URL + "/uploads/%s.png" % user_id
	_load_image_normal(node, parameter, url, friend, user_id)

func get_dialogue(dialogue_node: Node, npc_name: String):
	var url_npc_name = npc_name.to_lower().replace(" ", "_")
	var url = Server.CDN_URL + "/dialogues/" + url_npc_name + ".json"

	if use_preloaded_assets:
		var dialogue_path: String = "res://assets/preloaded/dialogues/%s.json" % url_npc_name
		if ResourceLoader.exists(dialogue_path):
			var dialogue_data: String = FileAccess.open(dialogue_path, FileAccess.READ).get_as_text()
			_set_dialogue(dialogue_node, npc_name, dialogue_data)
			print("Preloaded Dialogue")
			return

	var cache_file = CACHE_DIR + CACHE_FOLDERS.dialogues + url.sha256_text()
	if FileAccess.file_exists(cache_file):
		var data = _get_cached_image(cache_file)
		_set_dialogue(dialogue_node, npc_name, data)
		return
	var _http = HTTPRequest.new()
	_http.accept_gzip = true
	_http.request_completed.connect(
		_on_dialogue_request_completed.bind(npc_name, dialogue_node, cache_file)
	)
	add_child(_http)
	_http.request(url)


func load_miscrit_sprite(
	node: Node, miscrit: Miscrit, evo_id: int, max_width: int = -1, max_height: int = -1, type: String = "miscrits"
):
	var suffix = TYPE_MAP[type]
	var url = miscrit.names[evo_id].replace(" ", "_").to_lower() + suffix + ".png"
	if use_preloaded_assets and ResourceLoader.exists("res://assets/preloaded/%s/%s" % [type, url]):
		var image = load("res://assets/preloaded/%s/%s" % [type, url]).get_image()
		if image:
			var height = image.get_height()
			var width = image.get_width()

			if max_height > 0 and height > max_height:
				var new_width = int(width * max_height / height)
				image.resize(new_width, max_height, Image.INTERPOLATE_LANCZOS)

			var texture = ImageTexture.create_from_image(image)
			node.texture = texture
		return
	url = Server.CDN_URL + "/%s/" % [type] + url
	var scale = 1.0

	var temp_img = Image.new()
	var cache_file = CACHE_DIR + CACHE_FOLDERS["sprites"] + url.sha256_text()

	if FileAccess.file_exists(cache_file):
		var buffer = _get_cached_image(cache_file)
		if temp_img.load_png_from_buffer(buffer) == OK:
			scale = _calculate_sprite_scale(
				temp_img.get_width(), temp_img.get_height(), max_width, max_height
			)
	else:
		_load_image(node, "texture", url, max_width, max_height, "sprites")
		return

	_load_image(node, "texture", url, scale, -1, "sprites")

func cancel_request_for_node(node, parameter: String):
	var request_key = str(node.get_instance_id()) + parameter

	if request_key in _active_requests:
		var request = _active_requests[request_key]
		request.queue_free()
		_active_requests.erase(request_key)

func _calculate_sprite_scale(width: int, height: int, max_width: int, max_height: int) -> float:
	if max_width <= 0 and max_height <= 0:
		return 1.0

	var width_scale = max_width / float(width) if max_width > 0 else 1.0
	var height_scale = max_height / float(height) if max_height > 0 else 1.0
	var scale = min(width_scale, height_scale)

	return scale if scale < 1.0 else 1.0


func _ensure_cache_dirs():
	if not DirAccess.dir_exists_absolute(CACHE_DIR):
		DirAccess.make_dir_absolute(CACHE_DIR)

	for folder in CACHE_FOLDERS.values():
		if not DirAccess.dir_exists_absolute(CACHE_DIR + folder):
			DirAccess.make_dir_absolute(CACHE_DIR + folder)


func _get_cached_image(cache_file: String):
	var file = FileAccess.open(cache_file, FileAccess.READ)
	var buffer = file.get_var()
	file.close()
	return buffer


func _cache_image(cache_file: String, buffer: Variant):
	var file = FileAccess.open(cache_file, FileAccess.WRITE)
	file.store_var(buffer, true)
	var to_delete = file.get_length() == 0
	file.close()
	if to_delete:
		DirAccess.remove_absolute(cache_file)


func _load_image(node, parameter, url: String, scale_or_width = 1.0, max_height: int = -1, cache_type: String = "sprites", bypass: bool = true) -> void :
	var request_key = str(node.get_instance_id()) + parameter

	if request_key in _active_requests:
		var old_request = _active_requests[request_key]
		old_request.queue_free()
		_active_requests.erase(request_key)

	var cache_file = CACHE_DIR + CACHE_FOLDERS[cache_type] + url.sha256_text()
	if FileAccess.file_exists(cache_file):
		var buffer = _get_cached_image(cache_file)
		if typeof(scale_or_width) == TYPE_FLOAT:
			_set_node_texture(node, parameter, buffer, scale_or_width)
		else:
			_set_node_texture(node, parameter, buffer, 1.0, scale_or_width, max_height)
		return

	var _http = HTTPRequest.new()
	_http.accept_gzip = true
	_http.request_completed.connect(
		_on_request_completed.bind(node, parameter, cache_file, _http, request_key, scale_or_width, max_height, bypass)
	)
	add_child(_http)
	_active_requests[request_key] = _http
	_http.request(url)

func _load_image_normal(node, parameter, url: String, friend: Friend, user_id: String) -> void :
	var request_key = str(node.get_instance_id()) + parameter

	if request_key in _active_requests:
		var old_request = _active_requests[request_key]
		old_request.queue_free()
		_active_requests.erase(request_key)

	var player = Server.Player and url.contains(Server.Player.user_id)
	var _http = HTTPRequest.new()
	_http.accept_gzip = true
	_http.request_completed.connect(
		_on_request_completed_normal.bind(node, _http, request_key, friend, parameter, player, user_id)
	)
	add_child(_http)
	_active_requests[request_key] = _http
	_http.request(url)

func _on_request_completed(
	_result: int, 
	_response_code: int, 
	_headers: PackedStringArray, 
	body: PackedByteArray, 
	node, 
	parameter: String, 
	cache_file: String, 
	_http_node: HTTPRequest, 
	request_key: String, 
	scale_or_width = 1.0, 
	max_height: int = -1, 
	bypass: bool = true
):
	if request_key in _active_requests:
		_active_requests.erase(request_key)

	_http_node.queue_free()
	if _response_code != 200:
		return

	var check = true if bypass else (is_instance_valid(node) and node.is_inside_tree())
	if is_instance_valid(node) and check:
		if typeof(scale_or_width) == TYPE_FLOAT:
			_set_node_texture(node, parameter, body, scale_or_width)
		else:
			_set_node_texture(node, parameter, body, 1.0, scale_or_width, max_height)

	_cache_image(cache_file, body)

func _on_request_completed_normal(
	_result: int, 
	_response_code: int, 
	_headers: PackedStringArray, 
	body: PackedByteArray, 
	node, 
	_http_node: HTTPRequest, 
	request_key: String, 
	friend: Friend, 
	parameter: String, 
	player: bool, 
	user_id: String
):
	if request_key in _active_requests:
		_active_requests.erase(request_key)

	_http_node.queue_free()
	if _response_code != 200:
		return

	if is_instance_valid(node) and node.is_inside_tree():
		_set_node_texture(node, parameter, body, 1.0)
		if friend:
			friend.texture = node.get(parameter)
		if player:
			Server.Player.texture = node.get(parameter)
		avatars[user_id] = node.get(parameter)

func _on_dialogue_request_completed(
	_result: int, 
	_response_code: int, 
	_headers: PackedStringArray, 
	body: PackedByteArray, 
	npc_name: String, 
	dialogue_node: Node, 
	cache_file: String
):
	if _response_code != 200:
		UiManager.delete_dialogue()
		return

	var body_string = body.get_string_from_utf8()
	_cache_image(cache_file, body_string)
	_set_dialogue(dialogue_node, npc_name, body_string)


func _set_dialogue(node: Node, npc_name: String, data: String):
	var parsed = str_to_var(data)

	Constants.dialogue_data[npc_name] = parsed
	node.spawn_continue(npc_name)


func _set_node_texture(node: Node, parameter: String, buffer, scale: float = 1.0, max_width: int = -1, max_height: int = -1):
	var img = Image.new()
	var loaded = false

	if buffer.size() > 8 and buffer[0] == 137 and buffer[1] == 80 and buffer[2] == 78 and buffer[3] == 71:
		loaded = img.load_png_from_buffer(buffer) == OK
	else:
		loaded = img.load_jpg_from_buffer(buffer) == OK

	if not loaded:
		return

	if max_width > 0 or max_height > 0:
		scale = _calculate_sprite_scale(img.get_width(), img.get_height(), max_width, max_height)

	if scale != 1.0:
		var new_width = int(img.get_width() * scale)
		var new_height = int(img.get_height() * scale)
		img.resize(new_width, new_height)

	node.set(parameter, ImageTexture.create_from_image(img))
	image_loaded.emit(node.get_instance_id())


func _exit_tree():
	for request in _active_requests.values():
		request.queue_free()
	_active_requests.clear()
