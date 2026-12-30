extends TestSuite
## The updater against a fake local server: a new version, no network, a server
## that doesn't answer, an unknown package format and a newer launcher.

var tree : SceneTree


func run() -> void:
	var server := FakeServer.new()
	tree.root.add_child(server)
	server.start()
	FakeGame.write_package(path("v123.zip"))
	FakeGame.write_package(path("v200.zip"), {"format": 2, "mod_version": "2.0.0"})
	var image := Image.create(4, 4, false, Image.FORMAT_RGB8)
	image.fill(Color.DARK_GREEN)
	server.routes["/dl/v123.zip"] = FileAccess.get_file_as_bytes(path("v123.zip"))
	server.routes["/dl/v200.zip"] = FileAccess.get_file_as_bytes(path("v200.zip"))
	server.routes["/dl/table.png"] = image.save_png_to_buffer()
	var releases := [
		release("mod-v1.2.3", [["br6p-mod-1.2.3.zip", server.url("/dl/v123.zip")], ["table.png", server.url("/dl/table.png")]]),
		release("mod-v1.0.0", [["br6p-mod-1.0.0.zip", server.url("/dl/missing.zip")]]),
		release("mod-v9.9.9", [["br6p-mod-9.9.9.zip", server.url("/dl/missing.zip")]], true),
		release("launcher-v99.0.0", []),
	]
	server.routes["/releases"] = JSON.stringify(releases).to_utf8_buffer()

	var store := ModStore.new(path("store"))
	var config := LauncherConfig.load_from(path("config.cfg"))
	var updater := Updater.new()
	tree.root.add_child(updater)
	updater.api_url = server.url("/releases")

	var r : Updater.Result = await updater.update(store, config)
	expect(r.status, Updater.STATUS_UPDATED, "update: downloads a new version")
	expect(r.version, "1.2.3", "update: the highest published mod version, drafts left out")
	expect(store.package() != null and store.package().version() == "1.2.3", true, "update: the package is in the store")
	expect(store.screenshot() != null, true, "update: and the screenshot of the table")
	expect(LauncherConfig.load_from(path("config.cfg")).mod_version, "1.2.3", "update: remembers the downloaded version")
	expect(r.release_url, "https://example.com/mod-v1.2.3", "update: links to the notes of the version")
	expect(r.launcher_url, "https://example.com/launcher-v99.0.0", "update: notices a newer launcher")

	server.routes.erase("/dl/v123.zip")
	r = await updater.update(store, config)
	expect(r.status, Updater.STATUS_UP_TO_DATE, "update: with the same version it downloads nothing")

	updater.api_url = "http://127.0.0.1:9/releases"
	var start := Time.get_ticks_msec()
	r = await updater.update(store, config)
	expect(r.status, Updater.STATUS_OFFLINE, "update: without network it goes on")
	expect(Time.get_ticks_msec() - start < updater.query_timeout * 1000 + 500, true, "update: without network it doesn't wait more than the timeout")
	expect(store.package() != null and store.package().version() == "1.2.3", true, "update: without network the last version stays")

	updater.api_url = server.url("/releases")
	server.silent = true
	start = Time.get_ticks_msec()
	r = await updater.update(store, config)
	var elapsed := Time.get_ticks_msec() - start
	expect(r.status, Updater.STATUS_OFFLINE, "update: a server that doesn't answer counts as offline")
	expect(elapsed >= updater.query_timeout * 1000 - 100 and elapsed < updater.query_timeout * 1000 + 1000, true, "update: it gives up at the timeout (%d ms)" % elapsed)
	server.silent = false

	releases.append(release("mod-v2.0.0", [["br6p-mod-2.0.0.zip", server.url("/dl/v200.zip")]]))
	server.routes["/releases"] = JSON.stringify(releases).to_utf8_buffer()
	r = await updater.update(store, config)
	expect(r.status, Updater.STATUS_LAUNCHER_OUTDATED, "update: an unknown package format asks for a newer launcher")
	expect(r.launcher_url, "https://example.com/launcher-v99.0.0", "update: with a link to the launcher release")
	expect(store.package() != null and store.package().version() == "1.2.3", true, "update: and keeps the package it had")

	expect([Updater.newer("1.10.0", "1.9.9"), Updater.newer("1.0.0", "1.0.0"), Updater.newer("0.9.0", "1.0.0")], [true, false, false], "update: compares versions as numbers")
	updater.queue_free()
	server.queue_free()


func release(tag : String, assets : Array, draft := false) -> Dictionary:
	return {
		"tag_name": tag,
		"draft": draft,
		"html_url": "https://example.com/" + tag,
		"assets": assets.map(func(a): return {"name": a[0], "browser_download_url": a[1]}),
	}
