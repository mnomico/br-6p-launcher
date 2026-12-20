extends TestSuite
## The VCDIFF decoder against deltas written by xdelta3 (tests/fixtures).


func run() -> void:
	for name in ["text", "binary", "runs", "windows", "checksum", "appheader"]:
		var r := VCDiff.decode(FakeGame.fixture(name + ".src"), FakeGame.fixture(name + ".vcdiff"))
		expect(r["error"], "", "vcdiff: %s decodes without errors" % name)
		expect(r["data"] == FakeGame.fixture(name + ".tgt"), true, "vcdiff: %s gives the same bytes as xdelta3" % name)
	var secondary := VCDiff.decode(FakeGame.fixture("text.src"), FakeGame.fixture("secondary.vcdiff"))
	expect(secondary["error"], "secondary compression is not supported", "vcdiff: rejects secondary compression")
	var wrong_source := VCDiff.decode(FakeGame.fixture("binary.src"), FakeGame.fixture("checksum.vcdiff"))
	expect(wrong_source["error"] != "", true, "vcdiff: the checksum catches a wrong source")
	var truncated := FakeGame.fixture("text.vcdiff").slice(0, 100)
	expect(VCDiff.decode(FakeGame.fixture("text.src"), truncated)["error"] != "", true, "vcdiff: a truncated delta fails")
	expect(VCDiff.decode(PackedByteArray(), "garbage".to_utf8_buffer())["error"], "not a VCDIFF file", "vcdiff: rejects a file that isn't VCDIFF")
