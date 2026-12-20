class_name ModStore
extends RefCounted
## Where the launcher keeps the last mod version it downloaded: the package and
## the screenshot of the table that come with each release.

const DIR := "user://mod"
const PACKAGE := "package.zip"
const SCREENSHOT := "table.png"

var dir := DIR


func _init(store_dir := DIR) -> void:
	dir = store_dir


func package_path() -> String:
	return ProjectSettings.globalize_path(dir.path_join(PACKAGE))


func screenshot_path() -> String:
	return ProjectSettings.globalize_path(dir.path_join(SCREENSHOT))


## The downloaded package, or null if there is none.
func package() -> ModPackage:
	return ModPackage.open(package_path()) if FileAccess.file_exists(package_path()) else null


## The downloaded screenshot, or null.
func screenshot() -> Texture2D:
	var image := Image.load_from_file(screenshot_path()) if FileAccess.file_exists(screenshot_path()) else null
	return ImageTexture.create_from_image(image) if image != null else null
