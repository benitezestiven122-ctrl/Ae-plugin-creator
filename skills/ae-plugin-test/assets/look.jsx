// Applies one effect to one image, saves a frame as PNG and the project for a look at the panel.
// Copy it, change the block below and run it with run-ae.ps1.
(function () {
    var FOLDER = new File($.fileName).parent.fsName;  // where the frame, the project and the log go
    var IMAGE = FOLDER + "/input.png";
    var MATCH_NAME = "MY_EFFECT";
    var SET = [["Look", "Look", 2]];  // [group, control, value]; an empty group searches from the top
    var TIME = 0;
    var NAME = "look";

    var lines = [];
    function log(text) {
        lines.push(text);
        var file = new File(FOLDER + "/" + NAME + ".log");
        file.encoding = "UTF-8";
        if (file.open("w")) { file.write(lines.join("\n") + "\n"); file.close(); }
    }
    // Names repeat between groups, so a control is found by the group above it.
    function control(effect, group, name) {
        var inside = group === "";
        for (var i = 1; i <= effect.numProperties; ++i) {
            var property = effect.property(i);
            if (!inside) inside = property.name === group;
            else if (property.name === name) return property;
        }
        throw new Error("no control '" + name + "' in group '" + group + "'");
    }
    // saveFrameToPng returns before the file is complete: wait until its size stops changing.
    function save(comp, time, path) {
        var file = new File(path), size = -1;
        if (file.exists) file.remove();
        comp.saveFrameToPng(time, file);
        for (var i = 0; i < 300; ++i) {
            $.sleep(100);
            var now = new File(path);
            if (now.exists && now.length > 0 && now.length === size) { log("saved " + path); return; }
            size = now.exists ? now.length : -1;
        }
        throw new Error("no file after 30 s: " + path);
    }

    // Never work inside a project of the user's.
    if (app.project && (app.project.file || app.project.numItems > 0)) {
        log("REFUSED: the open project is not empty");
        return;
    }
    app.beginSuppressDialogs();
    try {
        log("After Effects " + app.version);
        var item = app.project.importFile(new ImportOptions(new File(IMAGE)));
        var comp = app.project.items.addComp(NAME, item.width, item.height, 1, 4, 25);
        var layer = comp.layers.add(item);
        var effect = layer.property("ADBE Effect Parade").addProperty(MATCH_NAME);
        for (var s = 0; s < SET.length; ++s) control(effect, SET[s][0], SET[s][1]).setValue(SET[s][2]);
        save(comp, TIME, FOLDER + "/" + NAME + ".png");
        comp.openInViewer();  // the project then opens showing it; the selection is not kept
        app.project.save(new File(FOLDER + "/" + NAME + ".aep"));
        log("finished");
    } catch (error) {
        log("ERROR " + error.toString() + " (line " + error.line + ")");
    }
    app.endSuppressDialogs(false);
})();
