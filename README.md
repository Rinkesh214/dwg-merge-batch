# dwg-merge-batch

Combining many DWG files into one drawing by opening each file and copy-pasting is slow, and a
wrong base point or insertion scale quietly moves objects away from their real coordinates. dwg-merge-batch
merges every DWG in a folder into one new drawing with AutoCAD Core Console, keeping each object at
its original coordinates. The source files are only read, never changed, and a log shows what
happened to every file.

## Features

- Merges all `.dwg` files in a folder, or a folder dropped onto the script.
- Keeps coordinates: every drawing goes in at 0,0,0, scale 1, rotation 0, with its base point handled.
- Works on copies in a temp folder, so the original DWGs are never opened for write.
- Writes `MERGED_<folder>_<date_time>.dwg` next to the source files and never overwrites an earlier merge.
- `merge_log.txt` lists OK / WARN / FAIL per file; `merge_console_log.txt` keeps AutoCAD's own messages.
- Checks entity counts and extents and reports VERIFIED when they match.
- Finds `accoreconsole.exe` automatically for AutoCAD 2018 and newer, or uses the path set at the top of the script.
- `Make_Merge_Script.bat` writes a `MERGE_ALL.scr` script to run the same merge inside an open AutoCAD.

## Requirements

- Windows
- AutoCAD 2018 or newer (or Plant 3D / Civil 3D), which includes `accoreconsole.exe`

## Use

1. Copy `scripts/Merge_DWGs_v3.bat` into the folder with the DWG files.
2. Double-click it, or drag the folder onto it.
3. Open `MERGED_<folder>_<date_time>.dwg` and check `merge_log.txt`.

If Windows warns about the downloaded file: right-click it, choose **Properties**, tick **Unblock**, then **OK**.

To merge inside an open AutoCAD instead, run `scripts/Make_Merge_Script.bat` in the folder, open a new
blank drawing and run the generated `MERGE_ALL.scr` with the SCRIPT command.

## Example

A folder `Unit-10-Layouts` with `layout-01.dwg` ... `layout-12.dwg`:

```
MERGE ALL DWG FILES IN A FOLDER INTO ONE DWG
Folder         : D:\Drawings\Unit-10-Layouts\
...
SAVED: D:\Drawings\Unit-10-Layouts\MERGED_Unit-10-Layouts_20270101_1045.dwg
```

See [docs/log-example.md](docs/log-example.md) for a sample log, and [docs/how-it-works.md](docs/how-it-works.md)
for the merge steps and settings.

## Files

| File | Purpose |
|---|---|
| `scripts/Merge_DWGs_v3.bat` | Current version: merges with Core Console and verifies the result |
| `scripts/Merge_DWGs_v2.bat` | Earlier version, kept for reference |
| `scripts/Make_Merge_Script.bat` | Writes `MERGE_ALL.scr` for merging inside AutoCAD |
| `scripts/MERGE_ALL.sample.scr` | Example of the generated AutoLISP merge script |

## Tests

```bash
python -m pytest tests
```

The tests check the script files themselves: required settings, that the merge works on copies,
and that the scripts are plain ASCII with Windows line endings. The merge itself needs AutoCAD and
is checked by the log of each run.

## Roadmap

- Choose which DWG files to include with a file list
- Optional layer prefix per source file
- Summary report in CSV

## Tech

Windows batch, AutoLISP, AutoCAD Core Console.

## License

MIT. See [LICENSE](LICENSE).
