extends MarginContainer

signal license_accepted
signal license_declined
signal consent_revoked

@onready var decline_accept_box := $VBoxContainer/DeclineAcceptBox
@onready var revoke_box := $VBoxContainer/RevokeBox
@onready var player_id_edit := $VBoxContainer/Grid/PlayerIdVBox/PlayerIdEdit as TextEdit
@onready var player_name_edit := $VBoxContainer/Grid/PlayerNameVBox/HBoxContainer/PlayerNameEdit as TextEdit
@onready var accept_button := $VBoxContainer/DeclineAcceptBox/Accept as Button
@onready var player_name_available := $VBoxContainer/Grid/PlayerNameVBox/HBoxContainer/PlayerNameAvailable as TextureRect
@onready var player_name_unavailable := $VBoxContainer/Grid/PlayerNameVBox/HBoxContainer/PlayerNameUnavailable as TextureRect
@onready var change_name_button := $VBoxContainer/RevokeBox/ChangeName
@onready var download_data_dump_button := $VBoxContainer/RevokeBox/DownloadDataDump

@onready var http_request := $HTTPRequest as HTTPRequest
@onready var confirmation_dialog := $ConfirmationDialog as ConfirmationDialog

const uuid_util := preload('res://addons/uuid/uuid.gd')

var operation: Operation = Operation.None
var new_player: bool
var next_is_valid: bool
var next: Callable

enum Operation {
	None,
	Revoke,
	ChangeName,
	CheckName
}


func _ready() -> void:
	http_request.request_completed.connect(_on_request_completed)
	confirmation_dialog.confirmed.connect(_on_confirmed_revoke)
	
	
func prepare() -> void:
	new_player = Application.is_new_player()
	
	player_id_edit.editable = new_player
	if new_player:
		player_id_edit.placeholder_text = uuid_util.v4()
	else:
		change_name_button.disabled = true
		player_name_available.visible = true
		player_name_unavailable.visible = false
		download_data_dump_button.uri = "%s/download-player-data?player_hash=%s" % [Application.api_base_url, Application.player_hash]
		print(download_data_dump_button.uri)
		
	decline_accept_box.visible = new_player
	revoke_box.visible = not new_player
	
	player_id_edit.text = Application.player_id
	player_name_edit.text = Application.player_name


func _on_player_id_edit_text_changed() -> void:
	accept_button.disabled = not (
		(len(player_id_edit.text) == 0 or len(player_id_edit.text) >= 12) and
		is_valid_player_name(player_name_edit.text.strip_edges())
	)


func _on_accept_pressed() -> void:
	var player_name := (player_name_edit.text as String).strip_edges()
	if not is_valid_player_name(player_name):
		return
		
	var player_id := player_id_edit.placeholder_text if player_id_edit.text == "" else player_id_edit.text
	if len(player_id) < 12:
		return
	
	Application.set_player_id(player_id)
	Application.player_name = player_name
	Application.save_config()
	
	license_accepted.emit()
	if next_is_valid:
		next_is_valid = false
		next.call()


func is_valid_player_name(n: String) -> bool:
	if n == "":
		return true
	if len(n) < 2 or len(n) > 20:
		return false
	for c in n:
		var code := c.unicode_at(0)
		if code < 0x20 or code > 0x7E:
			return false
	return true


func _on_decline_pressed() -> void:
	license_declined.emit()
	next_is_valid = false


func _on_revoke_consent_pressed() -> void:
	confirmation_dialog.dialog_text = "Are you sure to delete your player and all of your programs?\n\nThis cannot be undone. Please be completely sure."
	confirmation_dialog.get_ok_button().text = "Yes"
	confirmation_dialog.get_cancel_button().text = "No"
	confirmation_dialog.popup_centered()


func _on_confirmed_revoke() -> void:
	var query := {
		"player_hash": Application.player_hash,
		"player_name": Application.player_name,
	}
	
	var qs := HTTPClient.new().query_string_from_dict(query)
	var url := "%s/delete-player-data?%s" % [Application.api_base_url, qs]
	
	operation = Operation.Revoke
	http_request.cancel_request()
	http_request.request(url, PackedStringArray(), HTTPClient.METHOD_POST)


func _on_request_completed(result, response_code, _headers, body):
	if operation == Operation.Revoke:
		# A 404 means that the player is not registered on the server anyway by player_hash,
		# so we just let the player to disconnect the client and try again.
		if response_code != 404:
			if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
				if Application.DEBUG:
					print("WARNING: Failed to delete player [%d]: %s" % [response_code, body.get_string_from_utf8()])
				return
			
		Application.set_player_id("")
		Application.player_name = ""
		Application.save_config()
			
		consent_revoked.emit()
		
	elif operation == Operation.ChangeName:
		if result == HTTPRequest.RESULT_SUCCESS and response_code == 200:
			Application.player_name = player_name_edit.text
			Application.save_config()
			license_accepted.emit()
			
	elif operation == Operation.CheckName:
		var available: bool = result == HTTPRequest.RESULT_SUCCESS and response_code == 200
		player_name_available.visible = available
		player_name_unavailable.visible = not available
		change_name_button.disabled = player_name_unavailable.visible or player_name_edit.text.strip_edges() == Application.player_name

	operation = Operation.None
	

func set_next(next_: Callable) -> void:
	next = next_
	next_is_valid = true


func _on_hidden() -> void:
	next_is_valid = false


func _on_change_name_pressed() -> void:
	var query := {
		"player_hash": Application.player_hash,
		"player_name": player_name_edit.text.strip_edges(),
	}
	
	var qs := HTTPClient.new().query_string_from_dict(query)
	var url := "%s/change-player-name?%s" % [Application.api_base_url, qs]
	
	operation = Operation.ChangeName
	http_request.cancel_request()
	http_request.request(url, PackedStringArray(), HTTPClient.METHOD_POST)


func _on_player_name_edit_text_changed() -> void:
	var player_name = player_name_edit.text.strip_edges()
	if player_name == Application.player_name or not is_valid_player_name(player_name):
		player_name_available.visible = false
		player_name_unavailable.visible = true
		change_name_button.disabled = player_name_unavailable.visible
		return
	
	var query := {
		"player_hash": Application.player_hash,
		"player_name": player_name,
	}
	
	var qs := HTTPClient.new().query_string_from_dict(query)
	var url := "%s/check-player-name?%s" % [Application.api_base_url, qs]
	
	operation = Operation.CheckName
	http_request.cancel_request()
	http_request.request(url)
