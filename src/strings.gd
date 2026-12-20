class_name Strings
extends RefCounted
## Every text the interface shows, in English and Spanish. English by default;
## Spanish when the system language is Spanish.

const TABLE := {
	"en": {
		"title": "BUCKSHOT ROULETTE 6 PLAYER MOD",
		"game": "Game",
		"mod": "Mod",
		"checking": "…",
		"play_mod": "Play with the mod",
		"play_original": "Open the original",
		"steam_folder": "Steam folder",
		"game_folder": "Game folder",
		"pick_steam": "Pick the Steam folder",
		"pick_game": "Pick the game folder",
		"uninstall": "Uninstall the mod",
		"cancel": "Cancel",
		"uninstall_confirm": "Remove the mod from the game folder? The game stays as it was.",
		"release_notes": "What's new",
		"repo": "Help and bug reports",
		"launcher_update": "A new launcher is available",
		"game_found": "Found.",
		"game_not_found": "Not found: pick the Steam folder or the game folder.",
		"steam_not_found": "Steam not found: pick the Steam folder.",
		"mod_ready": "Ready: version %s.",
		"mod_no_package": "No mod version downloaded yet.",
		"mod_game_changed": "The game was updated: wait for the new version of the mod.",
		"mod_engine": "The game was updated to another engine version: wait for the new version of the mod.",
		"mod_launcher_outdated": "The launcher needs an update.",
		"mod_foreign_override": "The game folder has an override.cfg from something else: the mod won't touch it.",
		"mod_broken": "The downloaded mod is damaged: open the launcher again to download it again.",
		"mod_write": "Can't write in the game folder.",
		"mod_no_game": "Waiting for the game.",
		"mod_uninstalled": "Uninstalled.",
		"mod_uninstall_left": "Uninstalled, but some files were left because they changed: %s.",
		"launch_failed": "Steam couldn't be started.",
	},
	"es": {
		"title": "BUCKSHOT ROULETTE 6 PLAYER MOD",
		"game": "Juego",
		"mod": "Mod",
		"checking": "…",
		"play_mod": "Jugar con el mod",
		"play_original": "Abrir el original",
		"steam_folder": "Carpeta de Steam",
		"game_folder": "Carpeta del juego",
		"pick_steam": "Elegí la carpeta de Steam",
		"pick_game": "Elegí la carpeta del juego",
		"uninstall": "Desinstalar el mod",
		"cancel": "Cancelar",
		"uninstall_confirm": "¿Sacar el mod de la carpeta del juego? El juego queda como estaba.",
		"release_notes": "Novedades",
		"repo": "Ayuda y reporte de errores",
		"launcher_update": "Hay un launcher nuevo",
		"game_found": "Encontrado.",
		"game_not_found": "No se encontró: elegí la carpeta de Steam o la del juego.",
		"steam_not_found": "No se encontró Steam: elegí su carpeta.",
		"mod_ready": "Listo: versión %s.",
		"mod_no_package": "Todavía no se bajó ninguna versión del mod.",
		"mod_game_changed": "El juego se actualizó: esperá la versión nueva del mod.",
		"mod_engine": "El juego se actualizó a otra versión del motor: esperá la versión nueva del mod.",
		"mod_launcher_outdated": "Hace falta actualizar el launcher.",
		"mod_foreign_override": "La carpeta del juego tiene un override.cfg de otra cosa: el mod no lo toca.",
		"mod_broken": "El mod bajado está dañado: volvé a abrir el launcher para bajarlo de nuevo.",
		"mod_write": "No se puede escribir en la carpeta del juego.",
		"mod_no_game": "Esperando al juego.",
		"mod_uninstalled": "Desinstalado.",
		"mod_uninstall_left": "Desinstalado, pero quedaron archivos que cambiaron: %s.",
		"launch_failed": "No se pudo abrir Steam.",
	},
}

static var language := "es" if OS.get_locale_language() == "es" else "en"


static func t(key : String) -> String:
	return TABLE[language][key]
