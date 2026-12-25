class_name WreckShelf
## Cut pieces that stay on the disk, so that only the first start of the game has to cut them: one
## file for each piece of the kit, in the player's own folder.
##
## A file says what it was made from (`sign_of`): the piece's mesh, boxes and stuff, and the text
## of the scripts that do the cutting. When any of that is another one now, or the file is damaged,
## the piece is cut again and the file is written over. Nobody has to throw anything away after a
## change, and nothing here is needed to play: with the folder gone the next start takes longer.

const FOLDER := "user://pieces"
const CUTTERS: Array[String] = ["res://destruction/wreck_piece.gd", "res://destruction/wreck_look.gd", "res://destruction/wreck_shelf.gd"]
const MARK := 0x4b484342                     ## The first four bytes of a file: "BCHK".
const HEAD := 24                             ## Bytes before what is packed.

static var folder := FOLDER
static var cutter := 0                       ## Which cutter this is: a number for its text.

## Call it on the main thread before the workers start.
static func open() -> void:
	if not DirAccess.dir_exists_absolute(folder):
		DirAccess.make_dir_absolute(folder)
	if cutter == 0:
		var all := PackedInt64Array()
		for path in CUTTERS:
			all.append(text_of(path))
		cutter = hash([all, Engine.get_version_info().hex])

## A number for a script's text. An exported game has it packed, under another name.
static func text_of(path: String) -> int:
	for p: String in [path, path.get_basename() + ".gdc"]:
		if FileAccess.file_exists(p):
			return hash(FileAccess.get_file_as_bytes(p))
	return 0

static func path_of(id: StringName) -> String:
	return folder.path_join(String(id).validate_filename() + ".cut")

## A number for everything a piece is cut from: the same number, the same chunks.
static func sign_of(w: WreckPiece) -> int:
	return hash([cutter, w.id, w.cut, w.stuff, w.box_size, w.box_xf, w._surf, WreckLook.inside(w.stuff), WreckLook.rod()])

## Fills a piece in from its file. False when there is none that fits. Any thread.
static func take(w: WreckPiece, sign_: int) -> bool:
	var f := FileAccess.open(path_of(w.id), FileAccess.READ)
	if f == null or f.get_length() <= HEAD:
		return false
	if f.get_32() != MARK or f.get_64() != sign_:
		return false
	var size := f.get_64()
	var sum := f.get_32()
	var packed := f.get_buffer(f.get_length() - HEAD)
	if hash(packed) != sum:
		return false
	var raw := packed.decompress(size, FileAccess.COMPRESSION_ZSTD)
	if raw.size() != size:
		return false
	var a: Array = bytes_to_var(raw)
	w.n = a[0]
	w.mid = a[1]
	w.half = a[2]
	w.share = a[3]
	w.near.assign(a[4])
	w.hulls.assign(a[5])
	w._out.assign(a[6])
	return true

## Writes a piece that was just cut. Where that does not work, the next start cuts it again.
static func put(w: WreckPiece, sign_: int) -> void:
	var raw := var_to_bytes([w.n, w.mid, w.half, w.share, w.near, w.hulls, w._out])
	var packed := raw.compress(FileAccess.COMPRESSION_ZSTD)
	# Under another name first: a game that is closed in the middle leaves no half file behind.
	var part := "%s.%d" % [path_of(w.id), OS.get_process_id()]
	var f := FileAccess.open(part, FileAccess.WRITE)
	if f == null:
		return
	f.store_32(MARK)
	f.store_64(sign_)
	f.store_64(raw.size())
	f.store_32(hash(packed))
	var whole := f.store_buffer(packed)
	f.close()
	if not whole or DirAccess.rename_absolute(part, path_of(w.id)) != OK:
		DirAccess.remove_absolute(part)
