class_name SaveNamePolicy
extends RefCounted
## Single source of truth for turning user-typed save / world / character names into
## file-system- and localStorage-safe keys (shared by SaveManager & ProfileStore).
## ASCII behaviour is unchanged from V7 (letters, digits, `_`, `-`, spaces -> `_`), and
## non-ASCII letters (e.g. Traditional Chinese 「米德加德」) are now preserved so localized
## players can name their worlds in their own language.

const MAX_LENGTH: int = 32
const FORBIDDEN: String = "/\\:*?\"<>|.%#&'`~^{}[];,=+!@$()"


static func sanitize(raw: String, fallback: String = "Midgard") -> String:
	var cleaned: String = raw.strip_edges()
	var out: String = ""
	for i: int in range(cleaned.length()):
		var code: int = cleaned.unicode_at(i)
		var ch: String = cleaned.substr(i, 1)
		if _is_allowed(code, ch):
			out += ch
	out = out.strip_edges().replace(" ", "_")
	return fallback if out.is_empty() else out.left(MAX_LENGTH)


static func _is_allowed(code: int, ch: String) -> bool:
	if code < 32 or code == 127:
		return false
	if code > 127:
		# Keep any printable non-ASCII glyph (CJK, accented Latin, Cyrillic...), drop
		# full-width / ideographic spaces and invisible format characters.
		return code != 0x3000 and code != 0x00A0 and not (code >= 0x2000 and code <= 0x200F) and code != 0xFEFF
	if FORBIDDEN.contains(ch):
		return false
	return ch == "_" or ch == "-" or ch == " " or (code >= 48 and code <= 57) or (code >= 65 and code <= 90) or (code >= 97 and code <= 122)
