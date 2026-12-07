import importlib.util
from pathlib import Path
import plistlib
import shutil

import pytest


ROOT = Path(__file__).resolve().parents[1]


def load_checker():
    spec = importlib.util.spec_from_file_location("check_app_bundle", ROOT / "script/check_app_bundle.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


@pytest.fixture
def bundle(tmp_path):
    app = tmp_path / "TTScc.app"
    contents = app / "Contents"
    executable = contents / "MacOS/TTScc"
    executable.parent.mkdir(parents=True)
    executable.write_bytes(b"test executable")
    executable.chmod(0o755)
    resources = contents / "Resources"
    scripts = resources / "TTScc_TTSccBackendResources.bundle/Contents/Resources"
    scripts.mkdir(parents=True)
    (resources / "TTScc.icns").write_bytes(b"test icon")
    (contents / "Info.plist").write_bytes(plistlib.dumps({
        "CFBundlePackageType": "APPL", "CFBundleExecutable": "TTScc", "CFBundleIconFile": "TTScc.icns",
    }))
    for name in load_checker().SCRIPT_NAMES:
        shutil.copy2(ROOT / "backend" / name, scripts / name)
    return app, scripts


def test_bundle_check_accepts_matching_packaged_scripts(bundle):
    app, scripts = bundle
    assert load_checker().validate_resources(app, ROOT) == scripts / "ttscc_backend.py"


def test_bundle_check_rejects_missing_adapter_even_when_source_exists(bundle):
    app, scripts = bundle
    (scripts / "ttscc_indextts_adapter.py").unlink()
    with pytest.raises(ValueError, match="Expected exactly one bundled"):
        load_checker().validate_resources(app, ROOT)


def test_bundle_check_rejects_stale_script(bundle):
    app, scripts = bundle
    (scripts / "ttscc_backend.py").write_text("# old build\n")
    with pytest.raises(ValueError, match="does not match source"):
        load_checker().validate_resources(app, ROOT)
