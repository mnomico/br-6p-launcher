class_name Updater
extends Node
## Keeps the mod up to date from this repo's releases: the latest mod-v* release
## brings the package and the screenshot of the table; a newer launcher-v* release
## only shows a notice (the launcher never replaces itself).
## The query has a short timeout: without internet, or if GitHub doesn't answer,
## the launcher goes on with the last version it downloaded.

const RELEASES_API := "https://api.github.com/repos/mnomico/br-6p-launcher/releases"
## Version of this launcher; the tag of its release is launcher-v + this.
const LAUNCHER_VERSION := "0.1.0"
const MOD_TAG := "mod-v"
const LAUNCHER_TAG := "launcher-v"

## Seconds to wait for the list of releases.
var query_timeout := 1.5
## Seconds to wait for each download.
var download_timeout := 60.0
var api_url := RELEASES_API

## status: what happened (STATUS_*). version: the mod version it left in the store.
## release_url: the notes of that version. launcher_url: the newer launcher's
## release, "" if there is none. detail: free text for the log.
class Result:
	var status := ""
	var version := ""
	var release_url := ""
	var launcher_url := ""
	var detail := ""

const STATUS_UPDATED := "updated"
const STATUS_UP_TO_DATE := "up_to_date"
const STATUS_OFFLINE := "offline"
const STATUS_LAUNCHER_OUTDATED := "launcher_outdated"


## Checks the releases and downloads a newer mod version into store. config keeps
## the version it downloaded.
func update(store : ModStore, config : LauncherConfig) -> Result:
	var r := Result.new()
	r.version = config.mod_version
	var response := await _fetch(api_url, query_timeout, {"Accept": "application/vnd.github+json"})
	var releases = JSON.parse_string(response["body"].get_string_from_utf8()) if response["ok"] else null
	if not releases is Array:
		r.status = STATUS_OFFLINE
		r.detail = response["detail"] if not response["ok"] else "unexpected answer"
		return r
	var mod := latest(releases, MOD_TAG)
	var launcher := latest(releases, LAUNCHER_TAG)
	if not launcher.is_empty() and newer(version_of(launcher, LAUNCHER_TAG), LAUNCHER_VERSION):
		r.launcher_url = launcher.get("html_url", "")
	if mod.is_empty():
		r.status = STATUS_UP_TO_DATE
		return r
	var version := version_of(mod, MOD_TAG)
	if version == config.mod_version and store.package() != null:
		r.status = STATUS_UP_TO_DATE
		r.release_url = mod.get("html_url", "")
		return r
	var package_url := ""
	var screenshot_url := ""
	for asset in mod.get("assets", []):
		var name : String = asset.get("name", "")
		if name.ends_with(".zip"):
			package_url = asset.get("browser_download_url", "")
		elif name == ModStore.SCREENSHOT:
			screenshot_url = asset.get("browser_download_url", "")
	if package_url == "":
		r.status = STATUS_OFFLINE
		r.detail = "release %s has no package" % mod.get("tag_name", "")
		return r
	DirAccess.make_dir_recursive_absolute(store.dir)
	var staged := store.package_path() + ".download"
	var download := await _fetch(package_url, download_timeout, {}, staged)
	if not download["ok"]:
		r.status = STATUS_OFFLINE
		r.detail = download["detail"]
		return r
	var package := ModPackage.open(staged)
	if package == null:
		DirAccess.remove_absolute(staged)
		r.status = STATUS_OFFLINE
		r.detail = "the downloaded package can't be read"
		return r
	if not package.is_supported():
		# The new version needs a newer launcher: the old package stays as it was.
		DirAccess.remove_absolute(staged)
		r.status = STATUS_LAUNCHER_OUTDATED
		r.version = version
		r.launcher_url = launcher.get("html_url", RELEASES_API.replace("api.github.com/repos", "github.com"))
		return r
	package = null
	DirAccess.rename_absolute(staged, store.package_path())
	if screenshot_url != "":
		var shot := await _fetch(screenshot_url, download_timeout, {}, store.screenshot_path() + ".download")
		if shot["ok"]:
			DirAccess.rename_absolute(store.screenshot_path() + ".download", store.screenshot_path())
	config.mod_version = version
	config.save()
	r.status = STATUS_UPDATED
	r.version = version
	r.release_url = mod.get("html_url", "")
	return r


## The published release with the highest version among those whose tag starts
## with prefix, or {}.
static func latest(releases : Array, prefix : String) -> Dictionary:
	var best := {}
	for release in releases:
		if not release is Dictionary or release.get("draft", false):
			continue
		var tag : String = release.get("tag_name", "")
		if tag.begins_with(prefix) and (best.is_empty() or newer(version_of(release, prefix), version_of(best, prefix))):
			best = release
	return best


static func version_of(release : Dictionary, prefix : String) -> String:
	return str(release.get("tag_name", "")).trim_prefix(prefix)


## Whether version a (X.Y.Z) is newer than b.
static func newer(a : String, b : String) -> bool:
	var pa := a.split(".")
	var pb := b.split(".")
	for i in maxi(pa.size(), pb.size()):
		var x := pa[i].to_int() if i < pa.size() else 0
		var y := pb[i].to_int() if i < pb.size() else 0
		if x != y:
			return x > y
	return false


## GET url. With file, writes the body there. Returns {ok, body, detail}.
func _fetch(url : String, timeout : float, headers : Dictionary, file := "") -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = timeout
	http.download_file = file
	add_child(http)
	var header_list := PackedStringArray(["User-Agent: br-6p-launcher"])
	for key in headers:
		header_list.append("%s: %s" % [key, headers[key]])
	var err := http.request(url, header_list)
	if err != OK:
		http.queue_free()
		return {"ok": false, "body": PackedByteArray(), "detail": error_string(err)}
	var answer : Array = await http.request_completed
	http.queue_free()
	var ok : bool = answer[0] == HTTPRequest.RESULT_SUCCESS and answer[1] == 200
	if not ok and file != "":
		DirAccess.remove_absolute(file)
	return {"ok": ok, "body": answer[3], "detail": "result %d, HTTP %d" % [answer[0], answer[1]]}
