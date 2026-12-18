class_name Loc
extends RefCounted
## Language choice and translated text. Strings live in localization/strings.csv (keys,en,th),
## registered in Project Settings. The chosen language is saved as general/language in
## the menu settings file. Missing or invalid language = first-launch picker.

const LANGUAGES := ["en", "th"]
## Shown on the language buttons, each written in its own language on purpose.
const LANGUAGE_NAMES := {"en": "English", "th": "ภาษาไทย"}
const SECTION := "general"
const KEY := "language"


## Saved language code, or "" when none is saved (or the value is invalid).
static func saved_language() -> String:
	var config := ConfigFile.new()
	if config.load(M55UiKit.settings_file()) != OK:
		return ""
	var value := String(config.get_value(SECTION, KEY, ""))
	return value if value in LANGUAGES else ""


static func needs_picker() -> bool:
	return saved_language() == ""


## Applies the saved language (English until the player picks one).
static func apply_saved() -> void:
	var code := saved_language()
	TranslationServer.set_locale(code if code != "" else "en")


static func current() -> String:
	var locale := TranslationServer.get_locale()
	return "th" if locale.begins_with("th") else "en"


## Saves the language and switches at once. Nodes get NOTIFICATION_TRANSLATION_CHANGED.
static func set_language(code: String) -> bool:
	if not code in LANGUAGES:
		return false
	var config := ConfigFile.new()
	config.load(M55UiKit.settings_file())
	config.set_value(SECTION, KEY, code)
	config.save(M55UiKit.settings_file())
	TranslationServer.set_locale(code)
	return true


## Translated text with {name} placeholders filled from `params`.
static func t(key: String, params := {}) -> String:
	var text := String(TranslationServer.translate(key))
	return text.format(params) if not params.is_empty() else text


static func has_key(key: String) -> bool:
	return String(TranslationServer.translate(key)) != key
