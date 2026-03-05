extends Node

var tokens = {}

func get_rarity_color(rarity: String) -> Color:
    match rarity:
        "Legendary":
            return Color("#ff9900")
        "Exotic":
            return Color("#e242e2")
        "Epic":
            return Color("#5acc5a")
        "Rare":
            return Color("#648bff")
        "Common":
            return Color("#fefefe")
        _:
            return Color("#fefefe")


func get_rarity_color_normal(rarity: String) -> Color:
    match rarity:
        "Legendary":
            return Color("#ff9900")
        "Exotic":
            return Color("#cc00cc")
        "Epic":
            return Color("#00cc00")
        "Rare":
            return Color("#3366ff")
        "Common":
            return Color("#626262")
        _:
            return Color("#fefefe")


func slash_element(element: String) -> String:
    var regex = RegEx.new()
    regex.compile("([A-Z][a-z]+)([A-Z][a-z]+)")
    var result = regex.search(element)
    if result:
        return result.get_string(1) + "/" + result.get_string(2)
    return element


func get_exp_needed(level: int):
    if level > 35:
        return 9999
    return Constants.xps[level]


func sort_team(miscrits: Array, order: Array[int]) -> void :
    var order_map = {}
    for i in order.size():
        order_map[order[i]] = i

    miscrits.sort_custom( func(a, b): return order_map[a.id] < order_map[b.id])


func process_battle_buffs(action: Dictionary):
    var keys = action.buffs.keys()
    var messages = []

    if keys.size() == 0:
        return messages

    if "ea" in keys and "ed" in keys and "pa" in keys and "pd" in keys:
        if (
            action.buffs["ea"] == action.buffs["ed"]
            and action.buffs["ed"] == action.buffs["pa"]
            and action.buffs["pa"] == action.buffs["pd"]
        ):
            messages.append(tr("BUFFS_MESSAGE_ALL_STATS") % action.buffs["ea"])
        elif (
            action.buffs["ea"] == action.buffs["pa"]
            and action.buffs["pd"] == action.buffs["ed"]
            and action.buffs["pa"] != action.buffs["pd"]
        ):
            messages.append(tr("BUFFS_MESSAGE_ALL_ATTACKS") % action.buffs["ea"])
            messages.append(tr("BUFFS_MESSAGE_ALL_DEFENSES") % action.buffs["ed"])
        else:
            messages.append(tr("BUFFS_MESSAGE_ELEMENTAL_ATTACK") % action.buffs["ea"])
            messages.append(tr("BUFFS_MESSAGE_PHYSICAL_ATTACK") % action.buffs["pa"])
            messages.append(tr("BUFFS_MESSAGE_ELEMENTAL_DEFENSE") % action.buffs["ed"])
            messages.append(tr("BUFFS_MESSAGE_PHYSICAL_DEFENSE") % action.buffs["pd"])
    elif "ea" in keys and "pa" in keys:
        if action.buffs["ea"] == action.buffs["pa"]:
            messages.append(tr("BUFFS_MESSAGE_ALL_ATTACKS") % action.buffs["ea"])
        else:
            messages.append(tr("BUFFS_MESSAGE_ELEMENTAL_ATTACK") % action.buffs["ea"])
            messages.append(tr("BUFFS_MESSAGE_PHYSICAL_ATTACK") % action.buffs["pa"])
    elif "ed" in keys and "pd" in keys:
        if action.buffs["ed"] == action.buffs["pd"]:
            messages.append(tr("BUFFS_MESSAGE_ALL_DEFENSES") % action.buffs["ed"])
        else:
            messages.append(tr("BUFFS_MESSAGE_ELEMENTAL_DEFENSE") % action.buffs["ed"])
            messages.append(tr("BUFFS_MESSAGE_PHYSICAL_DEFENSE") % action.buffs["pd"])
    else:
        if "ea" in keys:
            messages.append(tr("BUFFS_MESSAGE_ELEMENTAL_ATTACK") % action.buffs["ea"])
        if "pa" in keys:
            messages.append(tr("BUFFS_MESSAGE_PHYSICAL_ATTACK") % action.buffs["pa"])
        if "ed" in keys:
            messages.append(tr("BUFFS_MESSAGE_ELEMENTAL_DEFENSE") % action.buffs["ed"])
        if "pd" in keys:
            messages.append(tr("BUFFS_MESSAGE_PHYSICAL_DEFENSE") % action.buffs["pd"])

    if "spd" in keys:
        messages.append(tr("BUFFS_MESSAGE_SPEED") % action.buffs["spd"])
    if "acc" in keys:
        messages.append(tr("BUFFS_MESSAGE_ACCURACY") % action.buffs["acc"] + "%")

    return messages


func sleep(time: float) -> void :
    await self.get_tree().create_timer(time).timeout


func get_rating_color(rating: String):
    if rating == "":
        return Color("#FFFFFF")
    rating = rating.replace("+", "").replace("-", "")
    return Constants.rating_colors[rating]


func get_filtered_text(regex: RegEx, text: String, cursor_pos: int):
    var valid = ""
    var offset = 0

    for i in text.length():
        if regex.search(text[i]):
            valid += text[i]
        elif i < cursor_pos:
            offset += 1
    return [valid, offset]


func format_time_left(total_seconds: int) -> String:
    var days = total_seconds / 86400
    var hours = (total_seconds % 86400) / 3600
    var minutes = (total_seconds % 3600) / 60
    var seconds = total_seconds % 60

    var day_text = tr("TIME_" + ("DAYS" if days > 1 else "DAY"))
    var hour_text = tr("TIME_" + ("HOURS" if hours > 1 else "HOUR"))
    var minute_text = tr("TIME_" + ("MINUTES" if minutes > 1 else "MINUTE"))
    var second_text = tr("TIME_" + ("SECOND" if seconds > 1 else "SECOND"))

    if days > 0:
        return "%d %s, %02d %s, %02d %s" % [days, day_text, hours, hour_text, minutes, minute_text]
    elif hours > 0:
        return "%02d %s, %02d %s, %02d %s" % [hours, hour_text, minutes, minute_text, seconds, second_text]
    else:
        return "%02d %s, %02d %s" % [minutes, minute_text, seconds, second_text]

func format_time_left_small(total_seconds: int) -> String:
    var hours = (total_seconds % 86400) / 3600
    var minutes = (total_seconds % 3600) / 60
    var seconds = total_seconds % 60

    if hours > 0:
        return "%02d:%02d:%02d" % [hours, minutes, seconds]
    else:
        return "%02d:%02d" % [minutes, seconds]


func to_spaced_pascal(input: String) -> String:
    var words = input.split("_")
    var result = []
    for word in words:
        result.append(word.capitalize())
    return " ".join(result)


func get_http(url: String, data: Variant = null):
    var error
    var http = HTTPRequest.new()
    http.accept_gzip = true
    add_child(http)

    if data:
        error = http.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_POST, data)
    else:
        error = http.request(url)

    if error != OK:
        push_error("Failed to start request")
        return null

    var result = await http.request_completed
    var response_code = result[1]
    var body = result[3]

    if response_code != 200:
        push_error("Request failed with code: " + str(response_code))
        return null

    http.queue_free()
    return body

func download_texture(url: String) -> Texture2D:
    var body = await get_http(url)
    if not body:
        push_error("Failed to download texture")
        return null

    var image = Image.new()
    var error_code = image.load_png_from_buffer(body)
    if error_code != OK:
        push_error("Failed to load image")
        return null

    var texture = ImageTexture.create_from_image(image)

    return texture


func purchase_miscrit(miscrit: MiscritShop, type: String, cost: int):
    var currency = miscrit.currency
    var balance = Server.Player.get(currency)
    UiManager.block_all_inputs("miscrit_shop")
    var res = await Server.rpc_call("buy_miscrit", {"id": miscrit.id, "type": type}, true)
    if not res["success"]:
        await Main.show_popup(tr("GERRORS_LAST_PURCHASE_ERROR"))
    else:
        await Main.show_popup(tr("GMISCRIT_HAS_BEEN_ADDED_TO_YOUR_COLLECTION") % miscrit.miscrit.get_display_name(0), tr("GSUCCESS"))
        var new_miscrit = Server.Player.insert_miscrit(res["data"])
        await Main.show_miscrit(new_miscrit, "new")
        Server.Player.set_prop(currency, balance - cost)
    UiManager.release_inputs_block("miscrit_shop")


func requires_update(server_version: String, local_version: String):
    var server_parts = server_version.split(".")
    var local_parts = local_version.split(".")

    if int(server_parts[0]) > int(local_parts[0]):
        return 1

    if int(server_parts[0]) == int(local_parts[0]) and int(server_parts[1]) > int(local_parts[1]):
        return 1

    if int(server_parts[1]) == int(local_parts[1]) && int(server_parts[2]) > int(local_parts[2]):
        if DataService.get_cache_version() != server_version:
            DataService.set_cache_version(server_version)
            return 2
        else:
            return 0

    DataService.set_cache_version(server_version)
    return 0

func set_token(token: String, email: String):
    tokens[email] = {"token": token, "time": Time.get_unix_time_from_system()}

func get_token(email: String):
    var data = tokens.get(email, null)
    if data and Time.get_unix_time_from_system() - data["time"] < 3 * 60:
        return data["token"]
    return null

func sort_shop(miscrits: Array):
    miscrits.sort_custom( func(a, b):
        if a.special and not b.special:
            return true
        if b.special and not a.special:
            return false

        return a.cost > b.cost
    )
    return miscrits

func sort_shop_rarity(miscrits: Array[MiscritShop]):
    miscrits.sort_custom( func(a: MiscritShop, b: MiscritShop):
        return Constants.rating_points[a.miscrit.rarity] > Constants.rating_points[b.miscrit.rarity]
    )
    return miscrits

func get_campaign_property(level: int, property: String):
    var current_campaign: String = get_current_campaign(level)
    var current_point: int = get_current_point(level)
    return Constants.available_campaigns[current_campaign]["points"][current_point][property]


func get_current_campaign(level: int):
    var campaing_ordered_level_keys = Constants.campaigns.keys()
    campaing_ordered_level_keys.sort()
    campaing_ordered_level_keys.reverse()
    for max_level in campaing_ordered_level_keys:
        if level >= max_level:
            return Constants.campaigns[max_level]
    return Constants.campaigns[0]

func get_current_point(level: int):
    var current_campaign: String = get_current_campaign(level)
    var current_campaign_index: int = Constants.campaigns_order.find(current_campaign)
    for point_data_index in Constants.available_campaigns[current_campaign]["points"].size():
        var inversed_index: int = Constants.available_campaigns[current_campaign]["points"].size() - point_data_index - 1
        if level >= get_point_start(current_campaign_index, inversed_index):
            return inversed_index
    return 0

func get_point_start(campaign_index: int, point_index: int):
    return 1 + (campaign_index * 100) + (point_index * 10)

func get_point_end(campaign_index: int, point_index: int):
    return 10 + (campaign_index * 100) + (point_index * 10)

func get_utc_day():
    var date = Time.get_datetime_dict_from_unix_time(Time.get_unix_time_from_system())
    return date["weekday"]

func convert_npc_name(npc_name: String) -> String:
    return npc_name.to_lower().replace(" ", "_")

func get_npc_name_offset(npc_name: String) -> Vector2:
    var converted_npc_name: String = convert_npc_name(npc_name)
    if converted_npc_name in Constants.converted_npc_name_offsets:
        var vector_data = Constants.converted_npc_name_offsets[converted_npc_name]
        return Vector2(vector_data["x"], vector_data["y"])
    return Vector2(45, -140)

func get_talk_achievement_for_npc_name(npc_name: String) -> void :
    var converted_npc_name: String = Utils.convert_npc_name(npc_name)
    if Constants.converted_npc_name_to_talk_achievement.has(converted_npc_name):
        var achievement_key: String = Constants.converted_npc_name_to_talk_achievement[converted_npc_name]
        Server.rpc_call("npc_quest", {"npc": achievement_key}, true)

func is_vi_location(location_id: int):
    return location_id in Constants.vi_locations

func is_sk_location(location_id: int):
    return location_id in Constants.sk_locations

func is_travel_agency_location(location_id: int):
    return location_id in Constants.travel_agency_locations

func get_previous_home():
    var current_location_id: int = Server.Player.location.id
    var previous_location_id: int = LocalData.previous_location_id
    var location = "village"
    if Utils.is_travel_agency_location(current_location_id):
        if Utils.is_vi_location(previous_location_id):
            location = "vi_town"
    else:
        if Utils.is_vi_location(current_location_id):
            location = "vi_town"
    return location
