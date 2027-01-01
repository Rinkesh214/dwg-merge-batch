"""Checks on the batch scripts. Running the merge itself needs AutoCAD."""
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parent.parent / "scripts"


def read(name):
    return (SCRIPTS / name).read_bytes()


def test_all_scripts_present():
    for name in ["Merge_DWGs_v3.bat", "Merge_DWGs_v2.bat", "Make_Merge_Script.bat", "MERGE_ALL.sample.scr"]:
        assert (SCRIPTS / name).is_file(), name


def test_scripts_are_ascii_with_crlf():
    for p in SCRIPTS.iterdir():
        data = p.read_bytes()
        data.decode("ascii")
        assert b"\r\n" in data, p.name
        assert b"\n" not in data.replace(b"\r\n", b""), f"{p.name} has bare LF line endings"


def test_v3_uses_core_console():
    text = read("Merge_DWGs_v3.bat").decode("ascii").lower()
    assert "accoreconsole.exe" in text
    assert "merge_log.txt" in text


def test_v3_has_settings_block():
    text = read("Merge_DWGs_v3.bat").decode("ascii")
    for setting in ["ACCORE", "FINALUNITS", "KEEPTEMP"]:
        assert f'set "{setting}=' in text, setting


def test_make_script_writes_scr():
    text = read("Make_Merge_Script.bat").decode("ascii")
    assert "MERGE_ALL.scr" in text
