extends TestSuite
## Every text of the interface comes from the translation table.

const UI_SOURCES := ["res://src/launcher_ui.gd", "res://main.gd"]


func run() -> void:
	var en : Array = Strings.TABLE["en"].keys()
	var es : Array = Strings.TABLE["es"].keys()
	en.sort()
	es.sort()
	expect(en, es, "strings: English and Spanish have the same keys")
	var literal := RegEx.create_from_string("(text|title|_button_text)\\s*=\\s*\"[^\"]*(?<!\\\\)[A-Za-z]|_(label|button|link)\\(\"[^\"]*(?<!\\\\)[A-Za-z]")
	var used := RegEx.create_from_string("Strings\\.t\\(\"([a-z_]+)\"\\)")
	for source in UI_SOURCES:
		var code := FileAccess.get_file_as_string(source)
		var found := literal.search_all(code).map(func(m): return m.get_string())
		expect(found, [], "strings: no text outside the table in %s" % source.get_file())
		for m in used.search_all(code):
			expect(Strings.TABLE["en"].has(m.get_string(1)), true, "strings: key %s exists" % m.get_string(1))
	expect(Strings.TABLE["es"]["play_mod"], "Jugar con el mod", "strings: Spanish texts")
