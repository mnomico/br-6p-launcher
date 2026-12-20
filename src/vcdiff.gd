class_name VCDiff
extends RefCounted
## VCDIFF decoder (RFC 3284) for the deltas that xdelta3 writes. Supports the
## default code table and the address cache, source and target windows, and the
## xdelta3 extensions it can meet: an application header (skipped) and a
## per-window Adler-32 checksum (verified). Secondary compression and custom code
## tables are rejected: the mod packages are built without them
## (xdelta3 -e -A -S none -n).

const HEADER := [0xD6, 0xC3, 0xC4]
const VCD_DECOMPRESS := 0x01
const VCD_CODETABLE := 0x02
const VCD_APPHEADER := 0x04
const VCD_SOURCE := 0x01
const VCD_TARGET := 0x02
const VCD_ADLER32 := 0x04

const NOOP := 0
const ADD := 1
const RUN := 2
const COPY := 3

const NEAR_SIZE := 4
const SAME_SIZE := 3

## Default code table: 256 entries of [type1, size1, mode1, type2, size2, mode2].
static var _table := _build_default_table()


## Applies a delta to source. Returns {"data": PackedByteArray, "error": ""}; on
## failure "error" says why and "data" is empty.
static func decode(source : PackedByteArray, delta : PackedByteArray) -> Dictionary:
	var d := _Decoder.new(source, delta)
	var err := d.run()
	if err != "":
		return {"data": PackedByteArray(), "error": err}
	return {"data": d.output, "error": ""}


static func _build_default_table() -> Array:
	var t := []
	t.append([RUN, 0, 0, NOOP, 0, 0])
	for size in range(0, 18):
		t.append([ADD, size, 0, NOOP, 0, 0])
	for mode in range(0, 9):
		t.append([COPY, 0, mode, NOOP, 0, 0])
		for size in range(4, 19):
			t.append([COPY, size, mode, NOOP, 0, 0])
	for mode in range(0, 6):
		for add_size in range(1, 5):
			for copy_size in range(4, 7):
				t.append([ADD, add_size, 0, COPY, copy_size, mode])
	for mode in range(6, 9):
		for add_size in range(1, 5):
			t.append([ADD, add_size, 0, COPY, 4, mode])
	for mode in range(0, 9):
		t.append([COPY, 4, mode, ADD, 1, 0])
	assert(t.size() == 256)
	return t


class _Decoder:
	var source : PackedByteArray
	var delta : PackedByteArray
	var pos := 0
	var output := PackedByteArray()
	var error := ""

	func _init(src : PackedByteArray, dlt : PackedByteArray) -> void:
		source = src
		delta = dlt

	func run() -> String:
		if delta.size() < 5 or delta[0] != HEADER[0] or delta[1] != HEADER[1] or delta[2] != HEADER[2]:
			return "not a VCDIFF file"
		if delta[3] != 0:
			return "unsupported VCDIFF version %d" % delta[3]
		var indicator := delta[4]
		pos = 5
		if indicator & VCD_DECOMPRESS:
			return "secondary compression is not supported"
		if indicator & VCD_CODETABLE:
			return "custom code tables are not supported"
		if indicator & VCD_APPHEADER:
			pos += read_int()
		while error == "" and pos < delta.size():
			decode_window()
		return error

	func fail(message : String) -> void:
		if error == "":
			error = message

	func read_byte() -> int:
		if pos >= delta.size():
			fail("truncated delta")
			return 0
		pos += 1
		return delta[pos - 1]

	func read_int() -> int:
		var value := 0
		for i in 10:
			var b := read_byte()
			value = (value << 7) | (b & 0x7F)
			if b & 0x80 == 0:
				return value
		fail("invalid integer")
		return 0

	func decode_window() -> void:
		var win_indicator := read_byte()
		var segment := PackedByteArray()
		if win_indicator & (VCD_SOURCE | VCD_TARGET):
			var seg_len := read_int()
			var seg_pos := read_int()
			var from := source if win_indicator & VCD_SOURCE else output
			if seg_pos + seg_len > from.size():
				fail("source segment out of range")
				return
			segment = from.slice(seg_pos, seg_pos + seg_len)
		read_int()  # length of the delta encoding
		var target_len := read_int()
		if read_byte() != 0:
			fail("compressed sections are not supported")
			return
		var data_len := read_int()
		var inst_len := read_int()
		var addr_len := read_int()
		var checksum := -1
		if win_indicator & VCD_ADLER32:
			checksum = (read_byte() << 24) | (read_byte() << 16) | (read_byte() << 8) | read_byte()
		if error != "" or pos + data_len + inst_len + addr_len > delta.size():
			fail("truncated delta")
			return
		var data := pos
		var inst := data + data_len
		var addr := inst + inst_len
		var inst_end := addr
		var addr_end := addr + addr_len
		pos = addr_end

		var near := [0, 0, 0, 0]
		var next_slot := 0
		var same := []
		same.resize(SAME_SIZE * 256)
		same.fill(0)
		var seg_len := segment.size()
		var target := PackedByteArray()

		while inst < inst_end and error == "":
			var entry : Array = VCDiff._table[delta[inst]]
			inst += 1
			for half in 2:
				var type : int = entry[half * 3]
				if type == NOOP:
					continue
				var size : int = entry[half * 3 + 1]
				var mode : int = entry[half * 3 + 2]
				if size == 0:
					var saved := pos
					pos = inst
					size = read_int()
					inst = pos
					pos = saved
				match type:
					ADD:
						if data + size > inst:
							fail("data section overrun")
							break
						target.append_array(delta.slice(data, data + size))
						data += size
					RUN:
						var start := target.size()
						target.resize(start + size)
						for i in size:
							target[start + i] = delta[data]
						data += 1
					COPY:
						var here := seg_len + target.size()
						var saved := pos
						pos = addr
						var address := 0
						if mode == 0:
							address = read_int()
						elif mode == 1:
							address = here - read_int()
						elif mode < 2 + NEAR_SIZE:
							address = near[mode - 2] + read_int()
						else:
							address = same[(mode - 2 - NEAR_SIZE) * 256 + read_byte()]
						addr = pos
						pos = saved
						near[next_slot] = address
						next_slot = (next_slot + 1) % NEAR_SIZE
						same[address % (SAME_SIZE * 256)] = address
						if address < 0 or address >= here:
							fail("copy address out of range")
							break
						copy_into(target, segment, address, size)
		if error != "":
			return
		if addr > addr_end:
			fail("address section overrun")
			return
		if target.size() != target_len:
			fail("window length mismatch")
			return
		if checksum >= 0 and adler32(target) != checksum:
			fail("window checksum mismatch")
			return
		output.append_array(target)

	## Copies size bytes from the address space [segment | target] into target.
	## A copy from the target can overlap what it writes: then it goes byte by byte.
	func copy_into(target : PackedByteArray, segment : PackedByteArray, address : int, size : int) -> void:
		var seg_len := segment.size()
		if address < seg_len:
			var n := mini(size, seg_len - address)
			target.append_array(segment.slice(address, address + n))
			size -= n
			address = seg_len
		var t := address - seg_len
		if size <= 0:
			return
		if t + size <= target.size():
			target.append_array(target.slice(t, t + size))
			return
		var start := target.size()
		target.resize(start + size)
		for i in size:
			target[start + i] = target[t + i]

	static func adler32(bytes : PackedByteArray) -> int:
		var a := 1
		var b := 0
		for v in bytes:
			a = (a + v) % 65521
			b = (b + a) % 65521
		return (b << 16) | a
