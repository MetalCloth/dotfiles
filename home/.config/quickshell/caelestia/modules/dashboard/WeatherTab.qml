import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services

Item {
    id: root

    implicitWidth: 1040
    implicitHeight: 460

    property int selectedDayIndex: 0
    property int pendingDayIndex: 0
    property real orbitAngle: 0
    property real dayContentOpacity: 1
    property real dayContentScale: 1
    property real dayContentOffset: 0
    property real transitionSpin: 0
    property int transitionDirection: 1
    property real orbitBreath: 1
    property real scenePhase: 0

    readonly property var selectedDay: Weather.forecast && Weather.forecast.length > selectedDayIndex
        ? Weather.forecast[selectedDayIndex] : null
    readonly property var selectedHours: hourlySeriesForDay(selectedDayIndex)
    readonly property int selectedCurrentSlot: firstActiveSlot(selectedHours)
    readonly property var selectedMetricEntry: metricEntryForSeries(selectedHours)
    readonly property var displayedMetricEntry: selectedMetricEntry ? selectedMetricEntry
        : ((selectedDayIndex === 0 && Weather.cc)
            ? {
                windSpeed: Weather.cc.windSpeed,
                humidity: Weather.cc.humidity,
                feelsLikeC: Weather.cc.feelsLikeC,
                precipChance: Weather.hourlyForecast && Weather.hourlyForecast.length
                    ? Weather.hourlyForecast[0].precipChance : undefined
            }
            : null)
    readonly property real targetTempC: selectedDayIndex === 0
        ? (Weather.cc ? Number(Weather.cc.tempC) : 0)
        : (selectedDay ? Number(selectedDay.maxTempC) : 0)
    readonly property real targetDisplayTemp: GlobalConfig.services.useFahrenheit
        ? Weather.toFahrenheit(targetTempC) : targetTempC
    property real displayedTemp: targetDisplayTemp
    readonly property string animatedTemp: Weather.cc
        ? Math.round(displayedTemp) + (GlobalConfig.services.useFahrenheit ? "°F" : "°C") : "--"
    readonly property string weatherCode: Weather.cc ? String(Weather.cc.weatherCode) : ""
    readonly property string ambientCode: {
        if (!Weather.cc) return "";
        const code = String(Weather.cc.weatherCode);
        const currentWind = Number(Weather.cc.windSpeed || 0);
        const currentHumidity = Number(Weather.cc.humidity || 0);
        const currentPrecip = Weather.hourlyForecast && Weather.hourlyForecast.length
            ? Number(Weather.hourlyForecast[0].precipChance || 0) : 0;

        if (["45", "48"].includes(code)) return code;
        if (["71", "73", "75", "77", "85", "86"].includes(code)) return code;
        if (["95", "96", "99"].includes(code)) return code;
        if (["51", "53", "55", "56", "57", "61", "63", "65", "66", "67", "80", "81", "82"].includes(code))
            return code;

        if (currentPrecip >= 60 || (currentHumidity >= 88 && currentWind >= 20))
            return currentPrecip >= 75 || currentWind >= 26 ? "95" : "63";

        return code;
    }
    readonly property color accent: {
        if (!Weather.cc) return Colours.palette.m3primary;
        const code = String(root.ambientCode || Weather.cc.weatherCode);
        if (["0", "1"].includes(code)) return Colours.palette.m3tertiary;
        if (["2", "3", "45", "48"].includes(code)) return Colours.palette.m3secondary;
        if (["95", "96", "99"].includes(code)) return Colours.palette.m3tertiary;
        return Colours.palette.m3primary;
    }
    readonly property color softAccent: Qt.alpha(accent, 0.72)
    readonly property color temperatureColor: temperatureColorFor(targetTempC)
    readonly property color temperatureMood: temperatureColorFor(targetTempC)
    readonly property bool rainyScene: ["51", "53", "55", "56", "57", "61", "63", "65", "66", "67", "80", "81", "82"].includes(ambientCode)
    readonly property bool stormScene: ["95", "96", "99"].includes(ambientCode)
    readonly property bool fogScene: ["45", "48"].includes(ambientCode)
    readonly property bool snowScene: ["71", "73", "75", "77", "85", "86"].includes(ambientCode)
    readonly property bool clearScene: ["0", "1", "2"].includes(ambientCode)

    Behavior on displayedTemp {
        NumberAnimation { duration: 800; easing.type: Easing.OutQuart }
    }

    function dayLabel(index) {
        if (index === 0) return qsTr("TODAY");
        if (!Weather.forecast || !Weather.forecast[index]) return "";
        return new Date(Weather.forecast[index].date).toLocaleDateString(Qt.locale(), "dddd").toUpperCase();
    }

    function pad(value) {
        const number = Number(value);
        if (!Number.isFinite(number))
            return "--";
        return number < 10 ? "0" + number : String(number);
    }

    function temperatureColorFor(tempC) {
        return Colours.palette.m3primary;
    }

    function hourlySeriesForDay(index) {
        const slots = [];
        for (let slot = 0; slot < 8; slot++)
            slots.push({ slot: slot, active: false, entry: null });

        if (!Weather.hourlyForecast || !Weather.hourlyForecast.length)
            return slots;

        const now = new Date();
        const todayKey = Qt.formatDate(now, "yyyy-MM-dd");
        const wanted = index === 0
            ? todayKey
            : ((!Weather.forecast || !Weather.forecast[index])
                ? ""
                : String(Weather.forecast[index].date).split("/").join("-"));

        if (!wanted)
            return slots;

        for (const entry of Weather.hourlyForecast) {
            if (String(entry.timestamp).slice(0, 10) !== wanted)
                continue;

            const hour = Number(entry.hour);
            if (!Number.isFinite(hour) || hour < 0 || hour > 23 || hour % 3 !== 0)
                continue;

            if (index === 0) {
                const entryTime = new Date(entry.timestamp);
                if (!(entryTime > now))
                    continue;
            }

            const slotIndex = Math.floor(hour / 3);
            slots[slotIndex] = {
                slot: slotIndex,
                active: true,
                entry: entry
            };
        }

        return slots;
    }

    function firstActiveSlot(series) {
        if (!series || !series.length)
            return -1;
        for (let i = 0; i < series.length; i++) {
            if (series[i] && series[i].active)
                return series[i].slot;
        }
        return -1;
    }

    function metricEntryForSeries(series) {
        if (!series || !series.length)
            return null;

        for (let i = 0; i < series.length; i++) {
            if (series[i] && series[i].active && series[i].entry)
                return series[i].entry;
        }

        return null;
    }

    function selectDay(index) {
        const maximum = Weather.forecast ? Weather.forecast.length - 1 : 0;
        const next = Math.max(0, Math.min(maximum, index));
        if (next === selectedDayIndex || dayChange.running)
            return;
        transitionDirection = next > selectedDayIndex ? 1 : -1;
        pendingDayIndex = next;
        dayChange.start();
    }

    SequentialAnimation {
        id: dayChange
        ParallelAnimation {
            NumberAnimation { target: root; property: "dayContentOpacity"; to: 0; duration: 250; easing.type: Easing.InSine }
            NumberAnimation { target: root; property: "dayContentOffset"; to: -40 * root.transitionDirection; duration: 250; easing.type: Easing.InSine }
            NumberAnimation { target: root; property: "transitionSpin"; to: 180 * root.transitionDirection; duration: 300; easing.type: Easing.InBack }
            NumberAnimation { target: root; property: "dayContentScale"; to: 0.8; duration: 300; easing.type: Easing.InCubic }
        }
        ScriptAction {
            script: {
                root.selectedDayIndex = root.pendingDayIndex;
                root.dayContentOffset = 40 * root.transitionDirection;
                root.transitionSpin = -180 * root.transitionDirection;
            }
        }
        ParallelAnimation {
            NumberAnimation { target: root; property: "dayContentOpacity"; to: 1; duration: 450; easing.type: Easing.OutQuart }
            NumberAnimation { target: root; property: "dayContentOffset"; to: 0; duration: 450; easing.type: Easing.OutQuart }
            NumberAnimation { target: root; property: "transitionSpin"; to: 0; duration: 600; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
            NumberAnimation { target: root; property: "dayContentScale"; to: 1; duration: 500; easing.type: Easing.OutBack }
        }
    }

    function moodAlpha(base, amount) {
        return Qt.rgba(base.r, base.g, base.b, amount);
    }

    NumberAnimation on orbitAngle {
        from: 0
        to: Math.PI * 2
        duration: 76000
        loops: Animation.Infinite
        running: true
    }

    SequentialAnimation on orbitBreath {
        loops: Animation.Infinite; running: true
        NumberAnimation { to: 1.035; duration: 3500; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1; duration: 3500; easing.type: Easing.InOutSine }
    }

    NumberAnimation on scenePhase {
        from: 0
        to: 1
        duration: 18000
        loops: Animation.Infinite
        running: true
    }

    Component.onCompleted: Weather.reload()

    Rectangle {
        anchors.fill: parent
        radius: Tokens.radius.large
        color: Qt.alpha(Colours.palette.m3surfaceContainer, 0.22)
        border.width: 1
        border.color: Qt.alpha(Colours.palette.m3outline, 0.08)
    }

    // Quiet, oversized geometry borrowed from the media card's visual language.
    // Keeping this on its own layer lets the weather particles remain legible.
    Canvas {
        id: ambientShapes
        anchors.fill: parent
        opacity: 0.72

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()

        function alphaColor(base, amount) {
            return Qt.rgba(base.r, base.g, base.b, amount);
        }

        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            const phase = root.scenePhase * Math.PI * 2;
            const driftX = Math.sin(phase) * 10;
            const driftY = Math.cos(phase * 0.72) * 7;
            const primary = root.accent;
            const secondary = Colours.palette.m3secondary;
            const tertiary = Colours.palette.m3tertiary;

            // A cropped halo anchors the orbit without drawing a hard boundary.
            ctx.beginPath();
            ctx.arc(width * 0.16 + driftX, height * 0.18 + driftY,
                    Math.min(width, height) * 0.34, 0, Math.PI * 2);
            ctx.strokeStyle = alphaColor(primary, 0.075);
            ctx.lineWidth = 34;
            ctx.stroke();

            // Soft overlapping discs create the same layered depth as the media pane.
            ctx.save();
            ctx.translate(width * 0.83 - driftX * 0.45, height * 0.17 + driftY * 0.35);
            ctx.rotate(-0.22 + Math.sin(phase * 0.5) * 0.025);
            ctx.scale(1.65, 0.72);
            ctx.beginPath();
            ctx.arc(0, 0, 112, 0, Math.PI * 2);
            ctx.fillStyle = alphaColor(secondary, 0.055);
            ctx.fill();
            ctx.restore();

            ctx.save();
            ctx.translate(width * 0.71 + driftX * 0.3, height * 0.92 - driftY * 0.4);
            ctx.rotate(0.16);
            ctx.scale(1.9, 0.52);
            ctx.beginPath();
            ctx.arc(0, 0, 138, 0, Math.PI * 2);
            ctx.fillStyle = alphaColor(tertiary, 0.045);
            ctx.fill();
            ctx.restore();

        }
    }

    Canvas {
        id: weatherScene
        anchors.fill: parent
        opacity: 0.34
        visible: root.rainyScene || root.stormScene || root.fogScene || root.snowScene || root.clearScene

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()

        function alphaColor(base, amount) {
            return Qt.rgba(base.r, base.g, base.b, amount);
        }

        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            const mood = root.temperatureMood;
            const glow = ctx.createRadialGradient(width * 0.72, height * 0.22, 10, width * 0.72, height * 0.22, width * 0.42);
            glow.addColorStop(0, alphaColor(mood, root.clearScene ? 0.20 : 0.14));
            glow.addColorStop(1, alphaColor(mood, 0));
            ctx.fillStyle = glow;
            ctx.fillRect(0, 0, width, height);

            if (root.fogScene) {
                for (let i = 0; i < 5; i++) {
                    const drift = ((root.scenePhase * 0.22) + i * 0.17) % 1;
                    const x = drift * (width + 180) - 90;
                    const y = height * (0.18 + i * 0.14);
                    ctx.beginPath();
                    ctx.ellipse(x, y, 160, 34, 0, 0, Math.PI * 2);
                    ctx.fillStyle = alphaColor(mood, 0.045);
                    ctx.fill();
                }
            }

            if (root.rainyScene || root.stormScene) {
                const streaks = root.stormScene ? 18 : 14;
                for (let i = 0; i < streaks; i++) {
                    const drift = ((root.scenePhase * (root.stormScene ? 1.45 : 1.1)) + i * 0.071) % 1;
                    const x = drift * (width + 140) - 70;
                    const y = (i * 31 + root.scenePhase * height * 1.3) % (height + 50) - 25;
                    ctx.beginPath();
                    ctx.moveTo(x, y);
                    ctx.lineTo(x - 12, y + 24);
                    ctx.strokeStyle = alphaColor(mood, root.stormScene ? 0.18 : 0.13);
                    ctx.lineWidth = root.stormScene ? 1.4 : 1.1;
                    ctx.stroke();
                }

                if (root.stormScene) {
                    const flash = Math.max(0, Math.sin(root.scenePhase * Math.PI * 8));
                    if (flash > 0.82) {
                        ctx.fillStyle = alphaColor(Colours.palette.m3onSurface, (flash - 0.82) * 0.28);
                        ctx.fillRect(0, 0, width, height);
                    }
                }
            }

            if (root.snowScene) {
                for (let i = 0; i < 12; i++) {
                    const drift = ((root.scenePhase * 0.35) + i * 0.083) % 1;
                    const x = drift * width;
                    const y = (i * 37 + root.scenePhase * height * 0.75) % (height + 16) - 8;
                    ctx.beginPath();
                    ctx.arc(x + Math.sin(root.scenePhase * 12 + i) * 8, y, 2.2, 0, Math.PI * 2);
                    ctx.fillStyle = alphaColor(Colours.palette.m3onSurface, 0.18);
                    ctx.fill();
                }
            }

            if (root.clearScene) {
                const halo = ctx.createRadialGradient(width * 0.76, height * 0.24, 4, width * 0.76, height * 0.24, 88);
                halo.addColorStop(0, alphaColor(mood, 0.16));
                halo.addColorStop(1, alphaColor(mood, 0));
                ctx.fillStyle = halo;
                ctx.beginPath();
                ctx.arc(width * 0.76, height * 0.24, 88, 0, Math.PI * 2);
                ctx.fill();
            }
        }
    }

    Connections {
        target: root
        function onScenePhaseChanged() {
            ambientShapes.requestPaint();
            weatherScene.requestPaint();
        }
        function onAccentChanged() {
            ambientShapes.requestPaint();
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 14

        // Current/selected weather and its hourly orbit.
        Item {
            id: orbit
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 620

            Canvas {
                id: orbitRing
                anchors.fill: parent
                opacity: 0.82
                scale: root.orbitBreath

                Component.onCompleted: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);

                    // Canvas ellipse() is not reliable on every Qt build. This
                    // Bezier path uses the exact centre and radii of the cards.
                    const cx = width / 2 + 32;
                    const cy = height / 2 - 2;
                    const rx = width * 0.35 * root.orbitBreath;
                    const ry = height * 0.31 * root.orbitBreath;
                    const k = 0.5522847498;

                    ctx.beginPath();
                    ctx.moveTo(cx + rx, cy);
                    ctx.bezierCurveTo(cx + rx, cy + k * ry, cx + k * rx, cy + ry, cx, cy + ry);
                    ctx.bezierCurveTo(cx - k * rx, cy + ry, cx - rx, cy + k * ry, cx - rx, cy);
                    ctx.bezierCurveTo(cx - rx, cy - k * ry, cx - k * rx, cy - ry, cx, cy - ry);
                    ctx.bezierCurveTo(cx + k * rx, cy - ry, cx + rx, cy - k * ry, cx + rx, cy);
                    ctx.strokeStyle = Qt.alpha(Colours.palette.m3tertiary, 0.13);
                    ctx.lineWidth = 1;
                    ctx.stroke();

                    ctx.beginPath();
                    ctx.moveTo(cx + rx, cy);
                    ctx.bezierCurveTo(cx + rx, cy + k * ry, cx + k * rx, cy + ry, cx, cy + ry);
                    ctx.bezierCurveTo(cx - k * rx, cy + ry, cx - rx, cy + k * ry, cx - rx, cy);
                    ctx.bezierCurveTo(cx - rx, cy - k * ry, cx - k * rx, cy - ry, cx, cy - ry);
                    ctx.bezierCurveTo(cx + k * rx, cy - ry, cx + rx, cy - k * ry, cx + rx, cy);
                    ctx.strokeStyle = Qt.alpha(Colours.palette.m3tertiary, 0.52);
                    ctx.lineWidth = 1.35;
                    ctx.lineCap = "round";
                    ctx.setLineDash([1.5, 9]);
                    ctx.stroke();
                    ctx.setLineDash([]);
                }
            }

            ColumnLayout {
                id: orbitCentre
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: 28
                anchors.verticalCenterOffset: -6
                spacing: 0
                opacity: root.dayContentOpacity
                scale: root.dayContentScale
                transform: Translate { x: root.dayContentOffset * 1.5 }

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.selectedDayIndex === 0 ? (Weather.city || "") : root.dayLabel(root.selectedDayIndex)
                    font: Tokens.font.body.builders.medium.weight(Font.DemiBold).build()
                    color: Qt.alpha(Colours.palette.m3onSurface, 0.55)
                }

                MaterialIcon {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 3
                    Layout.bottomMargin: -5
                    text: root.selectedDayIndex === 0 ? Weather.icon : (root.selectedDay ? root.selectedDay.icon : "")
                    fontStyle: Tokens.font.icon.builders.extraLarge.scale(1.65).build()
                    color: root.softAccent
                    animate: true
                }

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.animatedTemp
                    font: Tokens.font.body.builders.large.size(54).weight(Font.DemiBold).build()
                    color: root.temperatureColor
                }

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.selectedDayIndex === 0 ? Weather.description
                        : (root.selectedDay ? Weather.getWeatherCondition(root.selectedDay.weatherCode) : "")
                    font: Tokens.font.body.small
                    color: Colours.palette.m3onSurfaceVariant
                }
            }

            Repeater {
                id: hourly
                model: root.selectedHours

                delegate: Item {
                    id: hourPoint
                    required property int index
                    required property var modelData

                    readonly property bool active: modelData && modelData.active
                    readonly property var entry: modelData ? modelData.entry : null
                    readonly property real targetAngle: -150 + modelData.slot * 45
                    readonly property real orbitOffset: root.orbitAngle * 180 / Math.PI * (today ? 0.22 : 0.45)
                    readonly property real oscillation: today ? Math.sin(root.orbitAngle * 2.5 + index * 0.45) * 0.8 : 0
                    readonly property real phase: (targetAngle + orbitOffset + oscillation + root.transitionSpin) * Math.PI / 180
                    readonly property real depth: (Math.sin(phase) + 1) / 2
                    readonly property bool today: root.selectedDayIndex === 0
                    readonly property bool current: today && active && modelData.slot === root.selectedCurrentSlot

                    width: current ? 68 : 60
                    height: current ? 88 : 78
                    x: orbit.width / 2 + 32 + Math.cos(phase) * orbit.width * 0.35 * root.orbitBreath - width / 2
                        + root.dayContentOffset * 1.5
                    y: orbit.height / 2 - 2 + Math.sin(phase) * orbit.height * 0.31 * root.orbitBreath - height / 2
                    z: depth * 10
                    scale: ((current ? 1.08 : 0.84 + depth * 0.16) * root.dayContentScale)
                    opacity: (active ? (current ? 1 : 0.48 + depth * 0.42) : 0) * root.dayContentOpacity
                    visible: opacity > 0.01

                    Rectangle {
                        anchors.fill: parent
                        radius: 22
                        color: hourPoint.current ? Qt.alpha(Colours.palette.m3tertiary, 0.24)
                              : (hourMouse.containsMouse ? Qt.alpha(Colours.palette.m3tertiary, 0.19)
                                                        : Qt.alpha(Colours.palette.m3tertiary, 0.105))
                        border.width: 1
                        border.color: hourPoint.current ? Qt.alpha(Colours.palette.m3tertiary, 0.62)
                                                       : Qt.alpha(Colours.palette.m3tertiary, 0.28)

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 3

                            StyledText {
                                Layout.alignment: Qt.AlignHCenter
                                text: hourPoint.entry ? root.pad(hourPoint.entry.hour) + ":00" : ""
                                font: Tokens.font.body.builders.small.size(12).weight(Font.DemiBold).build()
                                color: Qt.alpha(Colours.palette.m3onSurface, 0.88)
                            }
                            MaterialIcon {
                                Layout.alignment: Qt.AlignHCenter
                                text: hourPoint.entry ? hourPoint.entry.icon : ""
                                fontStyle: Tokens.font.icon.medium
                                color: Colours.palette.m3tertiary
                            }
                            StyledText {
                                Layout.alignment: Qt.AlignHCenter
                                text: hourPoint.entry ? Math.round(hourPoint.entry.tempC) + "°" : ""
                                font: Tokens.font.body.builders.small.size(15).weight(Font.Bold).build()
                                color: Colours.palette.m3onSurface
                            }
                        }
                    }

                    MouseArea {
                        id: hourMouse
                        anchors.fill: parent
                        hoverEnabled: true
                    }
                }
            }
        }

        // Selected-day summary and current measurements.
        ColumnLayout {
            id: detailPanel
            Layout.preferredWidth: 356
            Layout.maximumWidth: 356
            Layout.rightMargin: 18
            Layout.fillHeight: true
            spacing: 6
            opacity: root.dayContentOpacity
            transform: Translate { x: root.dayContentOffset }

            RowLayout {
                Layout.fillWidth: true

                Rectangle {
                    Layout.preferredWidth: 30
                    Layout.preferredHeight: 30
                    radius: 15
                    color: previousMouse.containsMouse ? Qt.alpha(root.accent, 0.14) : "transparent"

                    MaterialIcon {
                        anchors.centerIn: parent
                        text: "chevron_left"
                        fontStyle: Tokens.font.icon.medium
                        color: Colours.palette.m3onSurfaceVariant
                    }
                    MouseArea {
                        id: previousMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.selectDay(root.selectedDayIndex - 1)
                    }
                }

                Item { Layout.fillWidth: true }

                StyledText {
                    text: root.dayLabel(root.selectedDayIndex)
                    font: Tokens.font.body.builders.small.weight(Font.Bold).build()
                    color: Colours.palette.m3onSurfaceVariant
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    Layout.preferredWidth: 30
                    Layout.preferredHeight: 30
                    radius: 15
                    color: nextMouse.containsMouse ? Qt.alpha(root.accent, 0.14) : "transparent"

                    MaterialIcon {
                        anchors.centerIn: parent
                        text: "chevron_right"
                        fontStyle: Tokens.font.icon.medium
                        color: Colours.palette.m3onSurfaceVariant
                    }
                    MouseArea {
                        id: nextMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.selectDay(root.selectedDayIndex + 1)
                    }
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignRight
                Layout.rightMargin: 4
                spacing: 0

                StyledText {
                    text: root.animatedTemp
                    font: Tokens.font.body.builders.large.size(55).weight(Font.DemiBold).build()
                    color: root.temperatureColor
                }
            }

            StyledText {
                Layout.alignment: Qt.AlignRight
                Layout.rightMargin: 4
                text: root.selectedDayIndex === 0 ? Weather.description
                    : (root.selectedDay ? Weather.getWeatherCondition(root.selectedDay.weatherCode) : "")
                font: Tokens.font.body.medium
                color: Colours.palette.m3onSurfaceVariant
            }

            StyledText {
                Layout.alignment: Qt.AlignRight
                Layout.rightMargin: 4
                visible: root.selectedDay !== null
                text: root.selectedDay ? qsTr("Low %1°  ·  High %2°")
                    .arg(Math.round(root.selectedDay.minTempC)).arg(Math.round(root.selectedDay.maxTempC)) : ""
                font: Tokens.font.body.small
                color: Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.7)
            }

            Item {
                Layout.fillHeight: true
                Layout.maximumHeight: 110
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 6
                spacing: 6

                ProgressRing {
                    Layout.preferredWidth: 82
                    value: displayedMetricEntry && displayedMetricEntry.windSpeed !== undefined
                        ? Math.round(Number(displayedMetricEntry.windSpeed) * 10) / 10 : "--"
                    unit: "km/h"
                    label: qsTr("WIND")
                    icon: "air"
                    progress: displayedMetricEntry && displayedMetricEntry.windSpeed !== undefined
                        ? Math.min(1, Number(displayedMetricEntry.windSpeed) / 30) : 0
                }
                ProgressRing {
                    Layout.preferredWidth: 82
                    value: displayedMetricEntry && displayedMetricEntry.humidity !== undefined
                        ? Math.round(Number(displayedMetricEntry.humidity)) : "--"
                    unit: "%"
                    label: qsTr("HUMID")
                    icon: "water_drop"
                    progress: displayedMetricEntry && displayedMetricEntry.humidity !== undefined
                        ? Number(displayedMetricEntry.humidity) / 100 : 0
                }
                ProgressRing {
                    Layout.preferredWidth: 82
                    value: displayedMetricEntry && displayedMetricEntry.precipChance !== undefined
                        ? Math.round(Number(displayedMetricEntry.precipChance)) : "--"
                    unit: "%"
                    label: qsTr("RAIN")
                    icon: "umbrella"
                    progress: displayedMetricEntry && displayedMetricEntry.precipChance !== undefined
                        ? Number(displayedMetricEntry.precipChance) / 100 : 0
                }
                ProgressRing {
                    Layout.preferredWidth: 82
                    value: displayedMetricEntry && displayedMetricEntry.feelsLikeC !== undefined
                        ? Math.round(GlobalConfig.services.useFahrenheit
                            ? Weather.toFahrenheit(Number(displayedMetricEntry.feelsLikeC))
                            : Number(displayedMetricEntry.feelsLikeC)) : "--"
                    unit: GlobalConfig.services.useFahrenheit ? "°F" : "°C"
                    label: qsTr("FEELS")
                    icon: "thermostat"
                    progress: displayedMetricEntry && displayedMetricEntry.feelsLikeC !== undefined
                        ? Math.min(1, Math.max(0, Number(displayedMetricEntry.feelsLikeC)) / 50) : 0
                }
            }
        }
    }

    component ProgressRing: ColumnLayout {
        id: metric
        property string icon: ""
        property string label: ""
        property string value: ""
        property string unit: ""
        property real progress: 0
        property color valueColor: Colours.palette.m3onSurface

        spacing: 8
        Layout.minimumWidth: 82
        Layout.preferredHeight: 102

        Item {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 76
            Layout.preferredHeight: 76

            Canvas {
                anchors.fill: parent
                property real shownProgress: Math.max(0, Math.min(1, metric.progress))
                Behavior on shownProgress {
                    NumberAnimation { duration: 700; easing.type: Easing.OutCubic }
                }
                onShownProgressChanged: requestPaint()
                Component.onCompleted: requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    const cx = width / 2;
                    const cy = height / 2;
                    const radius = width / 2 - 4;
                    ctx.clearRect(0, 0, width, height);
                    ctx.lineWidth = 3;
                    ctx.beginPath();
                    ctx.arc(cx, cy, radius, 0, Math.PI * 2);
                    ctx.strokeStyle = Qt.alpha(Colours.palette.m3outline, 0.22);
                    ctx.stroke();
                    if (shownProgress > 0) {
                        ctx.beginPath();
                        ctx.arc(cx, cy, radius, -Math.PI / 2,
                                -Math.PI / 2 + Math.PI * 2 * Math.min(1, shownProgress));
                        ctx.strokeStyle = root.accent;
                        ctx.lineWidth = 3.5;
                        ctx.lineCap = "round";
                        ctx.stroke();
                    }
                }
            }

            Item {
                anchors.fill: parent
                anchors.margins: 12

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 2

                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        text: metric.value
                        font: Tokens.font.body.builders.small.size(15).weight(Font.Bold).build()
                        color: metric.valueColor
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignVCenter
                        text: metric.unit
                        font: Tokens.font.body.builders.small.size(12).build()
                        color: Colours.palette.m3onSurfaceVariant
                    }
                }
            }
        }

        Item {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredHeight: labelText.implicitHeight
            Layout.preferredWidth: labelText.implicitWidth

            StyledText {
                id: labelText
                anchors.centerIn: parent
                text: metric.label
                font: Tokens.font.body.builders.small.weight(Font.DemiBold).build()
                color: Colours.palette.m3onSurfaceVariant
                wrapMode: Text.NoWrap
            }
        }
    }
}
