"""Operate on open inodes. Run before writers, with existing trees offline."""
import errno
import json
import os
import stat
import subprocess
import sys
from contextlib import contextmanager


@contextmanager
def opened(name, parent=None, directory=True):
    flags = os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK
    fd = os.open(name, flags | (os.O_DIRECTORY if directory else 0), dir_fd=parent)
    try:
        yield fd
    finally:
        os.close(fd)


def mount_id(fd):
    with open(f"/proc/self/fdinfo/{fd}") as info:
        return next(line for line in info if line.startswith("mnt_id:"))


def apply(fd, options, recursive, expected_mount):
    info = os.fstat(fd)
    directory = stat.S_ISDIR(info.st_mode)
    if mount_id(fd) != expected_mount:
        raise ValueError("nested mount in policy tree")
    if not directory and (not stat.S_ISREG(info.st_mode) or info.st_nlink != 1):
        raise ValueError("expected a regular file with one link")
    for key, value in options.items():
        wanted = str(value).encode()
        # Persist an explicit override even if today's inherited value matches.
        attr = "bcachefs." + key
        try:
            current = os.getxattr(fd, attr)
        except OSError as exc:
            if exc.errno != errno.ENODATA:
                raise
            current = None
        if current != wanted:
            os.setxattr(fd, attr, wanted)
        if os.getxattr(fd, "bcachefs_effective." + key) != wanted:
            raise ValueError(f"effective {key} differs from request")
    if directory and recursive:
        with os.scandir(fd) as entries:
            for entry in entries:
                if entry.is_symlink():
                    continue
                with opened(entry.name, fd, False) as child:
                    apply(child, options, True, expected_mount)


def visit(fd, parts, job, expected_mount):
    if not parts:
        apply(fd, job["options"], spec["existing"], expected_mount)
        return
    with opened(parts[0], fd, len(parts) > 1 or job["kind"] == "directory") as child:
        if mount_id(child) != expected_mount:
            raise ValueError("policy path crosses another mount")
        if len(parts) == 1 and job["kind"] == "file" and not stat.S_ISREG(os.fstat(child).st_mode):
            raise ValueError("file declaration requires a regular file")
        visit(child, parts[1:], job, expected_mount)


with open(sys.argv[1]) as source:
    spec = json.load(source)
mount = spec["mount"]
if os.path.realpath(mount) != mount:
    raise ValueError("mount must be canonical")
subprocess.run(["findmnt", "-rn", "-M", mount, "-t", "bcachefs"], check=True)
with opened(mount) as root:
    for job in spec["jobs"]:
        print("Verifying policy for", job["path"], flush=True)
        visit(root, job["path"][len(mount) + 1:].split("/"), job, mount_id(root))
