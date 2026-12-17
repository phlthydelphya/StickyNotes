# SPDX-License-Identifier: GPL-3.0-or-later
"""The data, config and cache dirs move from the name used before 1.0.2."""
import os

from stickynotes import names
from stickynotes.names import NAME, OLD_NAME, app_dir


def test_fresh_dir_is_not_created(tmp_path):
    assert app_dir(tmp_path) == tmp_path / NAME
    assert not (tmp_path / NAME).exists()


def test_old_dir_moves_with_its_contents(tmp_path):
    old = tmp_path / OLD_NAME
    (old / "images").mkdir(parents=True)
    (old / "images" / "a.png").write_bytes(b"png")
    (old / "notes.json").write_text("notes")
    new = app_dir(tmp_path)
    assert new == tmp_path / NAME
    assert (new / "notes.json").read_text() == "notes"
    assert (new / "images" / "a.png").read_bytes() == b"png"
    assert not os.path.lexists(old)
    assert app_dir(tmp_path) == new  # second call: nothing left to move


def test_existing_new_dir_is_never_merged_or_replaced(tmp_path):
    for name, text in ((OLD_NAME, "old"), (NAME, "new")):
        (tmp_path / name).mkdir()
        (tmp_path / name / "notes.json").write_text(text)
    assert app_dir(tmp_path) == tmp_path / NAME
    assert (tmp_path / NAME / "notes.json").read_text() == "new"
    assert (tmp_path / OLD_NAME / "notes.json").read_text() == "old"


def test_old_dir_stays_in_use_when_it_cannot_move(tmp_path, monkeypatch):
    (tmp_path / OLD_NAME).mkdir()

    def refuse(*_):
        raise PermissionError("read-only")
    monkeypatch.setattr(names.os, "rename", refuse)
    assert app_dir(tmp_path) == tmp_path / OLD_NAME


def test_a_file_under_the_old_name_is_left_alone(tmp_path):
    (tmp_path / OLD_NAME).write_text("not a dir")
    assert app_dir(tmp_path) == tmp_path / NAME
    assert (tmp_path / OLD_NAME).read_text() == "not a dir"
