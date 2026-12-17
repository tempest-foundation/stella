mod bind.raylib.fs;
import "../libc/types.sl";
import "./raylib.sl";

/// List of file paths returned by directory or drag-and-drop queries.
$mem.repr(c)
pub struct FilePathList {
	pub count u32,
	pub paths ?[*]mut [*]mut u8
}

$[fn.abi(c), link.name]
extern fn LoadFileData(file_name [*]u8, data_size *mut i32) ?[*]mut u8;

$[fn.abi(c), link.name]
extern fn UnloadFileData(data ?[*]mut u8);

$[fn.abi(c), link.name]
extern fn SaveFileData(file_name [*]u8, data *opaque, data_size i32) bool;

$[fn.abi(c), link.name]
extern fn ExportDataAsCode(data [*]u8, data_size i32, file_name [*]u8) bool;

$[fn.abi(c), link.name]
extern fn LoadFileText(file_name [*]u8) ?[*]mut u8;

$[fn.abi(c), link.name]
extern fn UnloadFileText(text ?[*]mut u8);

$[fn.abi(c), link.name]
extern fn SaveFileText(file_name [*]u8, text [*]u8) bool;

$[fn.abi(c), link.name]
extern fn SetLoadFileDataCallback(callback bind.raylib.LoadFileDataCallback);

$[fn.abi(c), link.name]
extern fn SetSaveFileDataCallback(callback bind.raylib.SaveFileDataCallback);

$[fn.abi(c), link.name]
extern fn SetLoadFileTextCallback(callback bind.raylib.LoadFileTextCallback);

$[fn.abi(c), link.name]
extern fn SetSaveFileTextCallback(callback bind.raylib.SaveFileTextCallback);

$[fn.abi(c), link.name]
extern fn FileRename(file_name [*]u8, file_rename [*]u8) i32;

$[fn.abi(c), link.name]
extern fn FileRemove(file_name [*]u8) i32;

$[fn.abi(c), link.name]
extern fn FileCopy(src_path [*]u8, dst_path [*]u8) i32;

$[fn.abi(c), link.name]
extern fn FileMove(src_path [*]u8, dst_path [*]u8) i32;

$[fn.abi(c), link.name]
extern fn FileTextReplace(file_name [*]u8, search [*]u8, replacement [*]u8) i32;

$[fn.abi(c), link.name]
extern fn FileTextFindIndex(file_name [*]u8, search [*]u8) i32;

$[fn.abi(c), link.name]
extern fn FileExists(file_name [*]u8) bool;

$[fn.abi(c), link.name]
extern fn DirectoryExists(dir_path [*]u8) bool;

$[fn.abi(c), link.name]
extern fn IsFileExtension(file_name [*]u8, ext [*]u8) bool;

$[fn.abi(c), link.name]
extern fn IsFileHidden(file_path [*]u8) bool;

$[fn.abi(c), link.name]
extern fn GetFileLength(file_name [*]u8) i32;

$[fn.abi(c), link.name]
extern fn GetFileModTime(file_name [*]u8) bind.libc.types.long;

$[fn.abi(c), link.name]
extern fn GetFileExtension(file_name [*]u8) ?[*]u8;

$[fn.abi(c), link.name]
extern fn GetFileName(file_path [*]u8) [*]u8;

$[fn.abi(c), link.name]
extern fn GetFileNameWithoutExt(file_path [*]u8) [*]u8;

$[fn.abi(c), link.name]
extern fn GetDirectoryPath(file_path [*]u8) [*]u8;

$[fn.abi(c), link.name]
extern fn GetPrevDirectoryPath(dir_path [*]u8) [*]u8;

$[fn.abi(c), link.name]
extern fn GetWorkingDirectory() [*]u8;

$[fn.abi(c), link.name]
extern fn GetApplicationDirectory() [*]u8;

$[fn.abi(c), link.name]
extern fn MakeDirectory(dir_path [*]u8) i32;

$[fn.abi(c), link.name]
extern fn ChangeDirectory(dir_path [*]u8) i32;

$[fn.abi(c), link.name]
extern fn IsPathFile(path [*]u8) bool;

$[fn.abi(c), link.name]
extern fn IsPathDirectory(path [*]u8) bool;

$[fn.abi(c), link.name]
extern fn IsPathAbsolute(path [*]u8) bool;

$[fn.abi(c), link.name]
extern fn IsFileNameValid(file_name [*]u8) bool;

$[fn.abi(c), link.name]
extern fn LoadDirectoryFiles(dir_path [*]u8) FilePathList;

$[fn.abi(c), link.name]
extern fn LoadDirectoryFilesEx(base_path [*]u8, filter ?[*]u8, scan_subdirs bool) FilePathList;

$[fn.abi(c), link.name]
extern fn UnloadDirectoryFiles(files FilePathList);

$[fn.abi(c), link.name]
extern fn IsFileDropped() bool;

$[fn.abi(c), link.name]
extern fn LoadDroppedFiles() FilePathList;

$[fn.abi(c), link.name]
extern fn UnloadDroppedFiles(files FilePathList);

$[fn.abi(c), link.name]
extern fn GetDirectoryFileCount(dir_path [*]u8) u32;

$[fn.abi(c), link.name]
extern fn GetDirectoryFileCountEx(base_path [*]u8, filter ?[*]u8, scan_subdirs bool) u32;

impl FilePathList {
	/// Unloads a path list returned by `dir.load_files` or `dir.load_files_ex`.
	pub fn unload_directory(self Self) {
		UnloadDirectoryFiles(self);
	}

	/// Unloads a path list returned by `dropped.load`.
	pub fn unload_dropped(self Self) {
		UnloadDroppedFiles(self);
	}
}

/// Loads binary file contents into a newly allocated buffer; free with `unload_data`.
$!diag.discard("unload returned data with fs.unload_data")
pub fn load_data(file_name [*]u8, data_size *mut i32) ?[*]mut u8 {
	LoadFileData(file_name, data_size)
}

/// Frees binary file data previously returned by `load_data`.
pub fn unload_data(data ?[*]mut u8) {
	UnloadFileData(data);
}

/// Writes `data_size` bytes from `data` to `file_name`.
pub fn save_data(file_name [*]u8, data *opaque, data_size i32) bool {
	SaveFileData(file_name, data, data_size)
}

/// Exports raw bytes as a C header file defining a byte array.
pub fn export_data_as_code(data [*]u8, data_size i32, file_name [*]u8) bool {
	ExportDataAsCode(data, data_size, file_name)
}

/// Loads a NUL-terminated text file; free with `unload_text`.
$!diag.discard("unload returned text with fs.unload_text")
pub fn load_text(file_name [*]u8) ?[*]mut u8 {
	LoadFileText(file_name)
}

/// Frees text previously returned by `load_text`.
pub fn unload_text(text ?[*]mut u8) {
	UnloadFileText(text);
}

/// Writes a NUL-terminated text string to `file_name`.
pub fn save_text(file_name [*]u8, text [*]u8) bool {
	SaveFileText(file_name, text)
}

/// Renames `file_name` to `file_rename`; returns 0 on success.
pub fn rename(file_name [*]u8, file_rename [*]u8) i32 {
	FileRename(file_name, file_rename)
}

/// Removes `file_name`; returns 0 on success.
pub fn remove(file_name [*]u8) i32 {
	FileRemove(file_name)
}

/// Copies `src_path` to `dst_path`; returns 0 on success.
pub fn copy(src_path [*]u8, dst_path [*]u8) i32 {
	FileCopy(src_path, dst_path)
}

/// Moves `src_path` to `dst_path`; returns 0 on success.
pub fn move_file(src_path [*]u8, dst_path [*]u8) i32 {
	FileMove(src_path, dst_path)
}

/// Replaces occurrences of `search` with `replacement` in `file_name`; returns 0 on success.
pub fn replace_text(file_name [*]u8, search [*]u8, replacement [*]u8) i32 {
	FileTextReplace(file_name, search, replacement)
}

/// Finds the first index of `search` in `file_name`, or returns -1 if absent.
pub fn find_text_index(file_name [*]u8, search [*]u8) i32 {
	FileTextFindIndex(file_name, search)
}

/// Reports whether `file_name` exists.
pub fn exists(file_name [*]u8) bool {
	FileExists(file_name)
}

/// Reports whether `file_name` has the given extension (including leading `.`).
pub fn is_extension(file_name [*]u8, ext [*]u8) bool {
	IsFileExtension(file_name, ext)
}

/// Reports whether `file_path` is marked hidden by the operating system.
pub fn is_hidden(file_path [*]u8) bool {
	IsFileHidden(file_path)
}

/// Returns the size of `file_name` in bytes.
pub fn length(file_name [*]u8) i32 {
	GetFileLength(file_name)
}

/// Returns the last modification timestamp of `file_name`.
pub fn mod_time(file_name [*]u8) bind.libc.types.long {
	GetFileModTime(file_name)
}

/// Reports whether `file_name` is valid for the host operating system.
pub fn is_name_valid(file_name [*]u8) bool {
	IsFileNameValid(file_name)
}

/// Custom file I/O hook registration helpers.
pub mod callback {
	/// Registers a custom binary file loader callback.
	pub fn set_load_data(cb bind.raylib.LoadFileDataCallback) {
		SetLoadFileDataCallback(cb);
	}

	/// Registers a custom binary file saver callback.
	pub fn set_save_data(cb bind.raylib.SaveFileDataCallback) {
		SetSaveFileDataCallback(cb);
	}

	/// Registers a custom text file loader callback.
	pub fn set_load_text(cb bind.raylib.LoadFileTextCallback) {
		SetLoadFileTextCallback(cb);
	}

	/// Registers a custom text file saver callback.
	pub fn set_save_text(cb bind.raylib.SaveFileTextCallback) {
		SetSaveFileTextCallback(cb);
	}
}

/// Path inspection and query helpers.
pub mod path {
	/// Returns a pointer to the extension of `file_name` (including `.`), or null.
	pub fn extension(file_name [*]u8) ?[*]u8 {
		GetFileExtension(file_name)
	}

	/// Returns a pointer to the filename portion of `file_path`.
	pub fn file_name(file_path [*]u8) [*]u8 {
		GetFileName(file_path)
	}

	/// Returns the filename without its extension (static buffer).
	pub fn file_name_without_ext(file_path [*]u8) [*]u8 {
		GetFileNameWithoutExt(file_path)
	}

	/// Returns the directory portion of `file_path` (static buffer).
	pub fn directory(file_path [*]u8) [*]u8 {
		GetDirectoryPath(file_path)
	}

	/// Returns the parent directory of `dir_path` (static buffer).
	pub fn prev_directory(dir_path [*]u8) [*]u8 {
		GetPrevDirectoryPath(dir_path)
	}

	/// Returns the current working directory (static buffer).
	pub fn working_dir() [*]u8 {
		GetWorkingDirectory()
	}

	/// Returns the directory containing the running executable (static buffer).
	pub fn app_dir() [*]u8 {
		GetApplicationDirectory()
	}

	/// Reports whether `target` points to a regular file.
	pub fn is_file(target [*]u8) bool {
		IsPathFile(target)
	}

	/// Reports whether `target` points to a directory.
	pub fn is_directory(target [*]u8) bool {
		IsPathDirectory(target)
	}

	/// Reports whether `target` is an absolute path.
	pub fn is_absolute(target [*]u8) bool {
		IsPathAbsolute(target)
	}
}

/// Directory manipulation and enumeration helpers.
pub mod dir {
	/// Reports whether directory `dir_path` exists.
	pub fn exists(dir_path [*]u8) bool {
		DirectoryExists(dir_path)
	}

	/// Creates directory `dir_path` including parents; returns 0 on success.
	pub fn make(dir_path [*]u8) i32 {
		MakeDirectory(dir_path)
	}

	/// Changes the current working directory to `dir_path`; returns 0 on success.
	pub fn change(dir_path [*]u8) i32 {
		ChangeDirectory(dir_path)
	}

	/// Lists immediate entries in `dir_path`; unload with `unload_files`.
	$!diag.discard("unload directory listing with fs.dir.unload_files")
	pub fn load_files(dir_path [*]u8) FilePathList {
		LoadDirectoryFiles(dir_path)
	}

	/// Lists entries in `base_path` with optional filter and recursive traversal.
	$!diag.discard("unload directory listing with fs.dir.unload_files")
	pub fn load_files_ex(base_path [*]u8, filter ?[*]u8, scan_subdirs bool) FilePathList {
		LoadDirectoryFilesEx(base_path, filter, scan_subdirs)
	}

	/// Frees a `FilePathList` returned by `load_files` or `load_files_ex`.
	pub fn unload_files(files FilePathList) {
		UnloadDirectoryFiles(files);
	}

	/// Returns the number of files in `dir_path`.
	pub fn file_count(dir_path [*]u8) u32 {
		GetDirectoryFileCount(dir_path)
	}

	/// Returns the number of matching files in `base_path`.
	pub fn file_count_ex(base_path [*]u8, filter ?[*]u8, scan_subdirs bool) u32 {
		GetDirectoryFileCountEx(base_path, filter, scan_subdirs)
	}
}

/// Drag-and-drop file helpers.
pub mod dropped {
	/// Reports whether files were dropped onto the window.
	pub fn is_dropped() bool {
		IsFileDropped()
	}

	/// Loads the list of dropped file paths; unload with `unload`.
	$!diag.discard("unload dropped files with fs.dropped.unload")
	pub fn load() FilePathList {
		LoadDroppedFiles()
	}

	/// Frees a `FilePathList` returned by `load`.
	pub fn unload(files FilePathList) {
		UnloadDroppedFiles(files);
	}
}
