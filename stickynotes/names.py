# SPDX-License-Identifier: GPL-3.0-or-later
"""The app's command and directory name, and the move from the name used before 1.0.2."""

import os
from pathlib import Path

NAME = "clocheos-sticky-notes"
# Releases before 1.0.2 used this name for the command and for the data, config
# and cache dirs. Kept for one release so those move over by themselves.
OLD_NAME = "dusk-sticky-notes"


def app_dir(base):
    """base/NAME. A dir that an earlier release left under the old name moves
    there the first time it is asked for."""
    new = Path(base) / NAME
    old = Path(base) / OLD_NAME
    if os.path.lexists(new) or not old.is_dir():
        return new
    try:
        os.rename(old, new)
    except OSError:
        # Another process may have just moved it; otherwise keep reading the
        # old dir rather than start with no notes.
        return new if os.path.lexists(new) else old
    return new
