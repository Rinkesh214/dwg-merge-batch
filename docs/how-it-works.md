# How it works

1. The script picks the folder: the folder dropped onto it, or the folder it is in.
2. It finds `accoreconsole.exe` (setting `ACCORE`, then the Autodesk install folders, then PATH).
3. Each DWG is copied to a temp work folder.
4. A new merged drawing is built by inserting each copy at its true coordinates.
5. The result is saved as `MERGED_<folder>_<date_time>.dwg` in the source folder.
6. Entity counts and extents are compared and written to `merge_log.txt`.
7. The temp folder is removed unless `KEEPTEMP=1`.

## Settings at the top of Merge_DWGs_v3.bat

| Setting | Meaning |
|---|---|
| `ACCORE` | Full path to `accoreconsole.exe`. Empty = find it automatically |
| `FINALUNITS` | Unit code to stamp on the merged file (INSUNITS). Empty = leave unitless. Does not move or scale anything |
| `KEEPTEMP` | 1 keeps the temp work folder for troubleshooting |

## Log files

- `merge_log.txt`: one line per file with OK, WARN or FAIL and the reason.
- `merge_console_log.txt`: AutoCAD Core Console output for every file and every try.
