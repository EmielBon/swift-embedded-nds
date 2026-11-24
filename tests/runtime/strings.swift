// Tests of String in Embedded Swift on armv5te.
//
// With -Osize, the compiler of snapshot 2026-11-01 compiles string appends
// incorrectly: a string that got the text of an integer loses the text that
// is appended after it. These tests find that defect.

@_silgen_name("put_string") func putString(_ s: UnsafePointer<CChar>)
@_silgen_name("put_bytes") func putBytes(_ s: UnsafePointer<UInt8>, _ n: Int32)

var failureCount = 0

func putLine(_ label: UnsafePointer<CChar>, _ text: String) {
	putString(label)
	var copy = text
	copy.withUTF8 { putBytes($0.baseAddress!, Int32($0.count)) }
	putString("]\n")
}

func expect(_ name: UnsafePointer<CChar>, _ actual: String, _ expected: String) {
	// Compare the bytes. The == of String needs the Unicode tables.
	if actual.utf8.elementsEqual(expected.utf8) {
		putString("ok    "); putString(name); putString("\n")
	} else {
		failureCount += 1
		putString("FAIL  "); putString(name); putString("\n")
		putLine("      expected [", expected)
		putLine("      actual   [", actual)
	}
}

// The optimizer must not know these values.
@inline(never) func eleven() -> Int { 11 }
@inline(never) func frame() -> UInt32 { 12345 }
@inline(never) func word() -> String { "eleven" }

@inline(never) func runTests() {
	expect("String(Int)", String(eleven()), "11")
	expect("Int.description", eleven().description, "11")
	expect("String(Int, radix: 16)", String(eleven(), radix: 16), "b")

	var twoLiterals = "aaaaaaaaaaaaaaaaaaaa"
	twoLiterals += "bbbbbbbbbbbbbbbbbbbb"
	expect("long += long", twoLiterals, "aaaaaaaaaaaaaaaaaaaabbbbbbbbbbbbbbbbbbbb")

	var shortAppend = "L "
	shortAppend += String(eleven())
	shortAppend += " x"
	expect("short += Int += short", shortAppend, "L 11 x")

	var longAppend = "Line "
	longAppend += String(eleven())
	longAppend += " is a long line"
	expect("short += Int += long", longAppend, "Line 11 is a long line")

	var intFirst = String(eleven())
	intFirst += " is a long line"
	expect("Int += long", intFirst, "11 is a long line")

	var reserved = String()
	reserved.reserveCapacity(40)
	reserved += "Line "
	reserved += String(eleven())
	reserved += " is a long line"
	expect("reserved += Int += long", reserved, "Line 11 is a long line")

	let n = eleven()
	expect("interpolation, short", "L \(n) x", "L 11 x")
	expect("interpolation, 10 bytes", "Li \(n) is a", "Li 11 is a")
	expect("interpolation, 11 bytes", "Li \(n) is aa", "Li 11 is aa")
	expect("interpolation, Int in middle", "Line \(n) is a long line", "Line 11 is a long line")
	expect("interpolation, Int at end", "This is a long line \(n)", "This is a long line 11")
	expect("interpolation, Int and UInt32", "Line \(n) at frame \(frame())", "Line 11 at frame 12345")
	expect("interpolation, String in middle", "Line \(word()) is a long line", "Line eleven is a long line")

	var lines: [String] = []
	for index in 0..<12 { lines.append("entry number \(index) in the list") }
	expect("array of interpolated strings", lines[11], "entry number 11 in the list")
}

runTests()
putString(failureCount == 0 ? "all tests passed\n" : "SOME TESTS FAILED\n")
