"""Exercise the packaged desk while two test clients play on loopback."""

from pathlib import Path
import subprocess
import sys
import time


def serve(folder, build):
    records = folder / "records"

    def desk(*args):
        return subprocess.check_output(
            [sys.executable, "-B", str(build / "club_desk.py"), "--records", str(records), *args],
            text=True,
            timeout=6,
        )

    def wait(name):
        for _ in range(8000):
            if (folder / name).is_file():
                return True
            if (folder / "end").exists():
                return False
            if server.poll() is not None:
                raise RuntimeError("Local server exited")
            time.sleep(.1)
        raise TimeoutError(name)

    server = subprocess.Popen(
        [sys.executable, "-B", str(build / "orison_club.py"), "--records", str(records)],
        stdout=subprocess.PIPE,
        text=True,
    )
    try:
        code = server.stdout.readline().strip().split()[-1]
        assert len(code) == 8 and code.isdecimal()
        (folder / "invite").write_text(code)
        if not wait("review"):
            return
        assert "No cases" in desk("list", "--all")
        (folder / "clean").touch()
        if not wait("check"):
            return
        initial_list = desk("list", "--all")
        assert initial_list.count(" reported seat ") == 1
        first = desk("inspect", "1")
        assert "Open  /  Disruptive play  /  Orison Roof" in first
        assert "Seat 1 reported seat 2" in first
        assert "Awaiting review" in first
        (folder / "opened.txt").write_text(first)
        if not wait("bar"):
            return
        assert desk("list", "--all") == initial_list
        assert desk("inspect", "1") == first
        decision = desk("suspend", "1", "5")
        assert "Suspended" in decision
        (folder / "suspended.txt").write_text(decision)
        if not wait("lift"):
            return
        result = desk("lift", "1")
        assert "Lifted" in result and "No cases" in desk()
        (folder / "cleared.txt").write_text(result)
        wait("end")
    finally:
        if server.poll() is None:
            server.terminate()
        server.wait(timeout=4)
        server.stdout.close()


if __name__ == "__main__":
    serve(Path(sys.argv[1]), Path(sys.argv[2]))
