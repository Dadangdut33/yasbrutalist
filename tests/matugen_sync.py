"""Focused wallpaper and theme integration checks for smoke.py --matugen-sync."""
import base64
import json

from PySide6.QtGui import QImage


def exercise(base, host, evaluate, create, wait):
    setup = create(b"""import QtQuick
import "shell/BrutShell"
import "shell/BrutShell/Model.js" as Model
QtObject {
    function configure(engine, limit, sync = true, preview = true) {
        const cfg = Model.parse(Shell.source)
        cfg.wallpaper = {engine: engine, cachePreview: preview}
        cfg.matugen = {enabled: true, cacheLimit: limit, syncTransitions: sync}
        Shell.source = Model.render(cfg)
    }
}""")
    def read(expr):
        return evaluate(host, expr).toVariant()

    def select(path):
        step = dict(screen=0, path=path, transition="circle", duration=720)
        assert read(f"wallpapers.enqueueSteps([{json.dumps(step)}])")

    def complete(path):
        result = dict(ok=True, image=path, mode="dark", matugen={"colors": {}})
        read(f"matugen.complete({json.dumps(result)})")

    evaluate(setup, 'configure("shell", 2)')
    read("matugen.runner.deferPalette = true")
    files = [str(base / f"東京 {n}.png") for n in range(3)]
    first, second, third = files
    for path, rgb in zip(files, (0xFF225588, 0xFFCC5511, 0xFF336644)):
        img = QImage(32, 32, QImage.Format_RGB32)
        img.fill(rgb)
        assert img.save(path)
    surface = "wallpaperLayer.surfaces.objectAt(0)."
    assert read(f"wallpaperLayer.applyStep(0, {json.dumps(first)}, '', 0)")
    wait(lambda: read(surface + "currentPath") == first)
    select(second)
    wait(lambda: read("wallpapers.paletteSync.preparing?.imageReady"))
    assert not read(surface + "animating")
    assert base64.b64decode(read("matugen.runner.command.slice(-1)[0]")).decode() == second
    complete(second)
    wait(lambda: 0.1 < read("skin.reveal") < 0.9)
    assert read("skin._duration") == 720
    assert abs(read("skin.reveal") - read(surface + "progress")) < 0.02
    wait(lambda: read(surface + "currentPath") == second)
    assert read("skin.current.source") == second
    assert read("matugen.cache.sizeBytes") > 0
    read("matugen.cache.entries = []")
    read("matugen.cache.restore()")
    assert read("matugen.cache.entries.length") == 1
    assert not read(f'matugen.cache.lookup({json.dumps(second)}, "scheme-vibrant", "dark")')
    assert not read(f'matugen.cache.lookup({json.dumps(second)}, "scheme-tonal-spot", "light")')

    select(first)
    complete(first)
    wait(lambda: read(surface + "currentPath") == first)
    select(second)
    assert not read("matugen.activeRun")
    wait(lambda: 0.1 < read("skin.reveal") < 0.9)
    assert abs(read("skin.reveal") - read(surface + "progress")) < 0.02
    assert read("matugen.status.startsWith('Cached')")
    wait(lambda: read(surface + "currentPath") == second)

    # An already decoded wallpaper waiting for its colors can be superseded.
    select(third)
    wait(lambda: read("wallpapers.paletteSync.preparing?.imageReady"))
    select(first)
    complete(third)
    wait(lambda: read(surface + "currentPath") == first)
    assert read("skin.current.source") == first
    read("matugen.cache.clear()")
    select(second)
    complete(second)
    wait(lambda: read(surface + "currentPath") == second)
    select(third)
    wait(lambda: read("wallpapers.paletteSync.preparing?.imageReady"))
    read("wallpapers.paletteSync.paletteTimeout.triggered()")
    wait(lambda: read(surface + "currentPath") == third)
    complete(third)
    assert read("skin.current.source") == second
    assert read("matugen.cache.entries.map(e => e.theme.source)") == [third, second]
    evaluate(setup, 'configure("windows", 1)')
    assert read("matugen.cache.entries.length") == 1
    assert read(f"wallpapers.applyToScreens(subject.wallpapers.sharedLib, {json.dumps(first)}, [], 600, 'fade')")
    assert read("wallpapers.sharedLib.lastSetPath") != first
    complete(first)
    assert read("wallpapers.sharedLib.lastSetPath") == first
    assert read("skin.current.source") == first
    read("matugen.cache.clear()")
    assert read("matugen.cache.sizeBytes") == 0
    evaluate(setup, 'configure("windows", 0)')
    read("matugen.generate(" + json.dumps(second) + ")")
    complete(second)
    assert read("matugen.cache.entries.length") == 0

    # Fast mode never holds the wallpaper for a delayed generator.
    evaluate(setup, 'configure("windows", 0, false)')
    read("wallpapers.queueTimer.stop()")
    assert read(f"wallpapers.applyToScreens(subject.wallpapers.sharedLib, {json.dumps(third)}, [], 600, 'fade')")
    assert read("wallpapers.sharedLib.lastSetPath") == third
    assert read("skin.current.source") == second
    complete(third)
    assert read("skin.current.source") == third
    evaluate(setup, 'configure("shell", 0, false)')
    wait(lambda: read(surface + "currentPath") == third)
    select(first)
    wait(lambda: read(surface + "currentPath") == first)
    assert not read("wallpapers.paletteSync.paletteTimeout.running")
    assert read("skin.current.source") == third
    complete(first)
    assert read("skin.current.source") == first
    assert read("skin._duration") == read("skin.transitionMs")

    # Save the last successfully rendered image, one thumbnail per screen.
    count = read("wallpaperLayer.surfaces.count")
    if count > 1:
        assert read(f"wallpaperLayer.applyStep(1, {json.dumps(second)}, '', 0)")
    for i, expected in enumerate(files[:count]):
        thumb = base / f"wallpaper-preview-{i}.jpg"
        def ready():
            image = QImage(str(thumb))
            return (not image.isNull() and max(image.width(), image.height()) <= 640
                    and abs(image.pixelColor(image.width() // 2, image.height() // 2).red()
                            - QImage(expected).pixelColor(0, 0).red()) < 5)
        wait(ready, 2.5)

    evaluate(setup, 'configure("windows", 0, false)')
    evaluate(setup, 'configure("shell", 0, false)')
    for i in range(count):
        slot = f"wallpaperLayer.surfaces.objectAt({i})."
        assert read(slot + "previewReady") and read(slot + "visible")
        assert not read(slot + "frontReady")
    for i, expected in enumerate(files[:count]):
        slot = f"wallpaperLayer.surfaces.objectAt({i})."
        wait(lambda: read(slot + "currentPath") == expected)
        assert not read(slot + "previewReady") and read(slot + "visible")
    evaluate(setup, 'configure("shell", 0, false, false)')
    evaluate(setup, 'configure("windows", 0, false, false)')
    evaluate(setup, 'configure("shell", 0, false, false)')
    assert not read(surface + "previewReady")
    assert not read(surface + "visible"), "An empty startup window must not cover the desktop"
    wait(lambda: read(surface + "frontReady") and read(surface + "visible"))
