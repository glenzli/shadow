#include <QImage>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QQuickItem>
#include <QQuickWindow>
#include <QTest>
#include <QVariantList>

#include <algorithm>
#include <cstdlib>
#include <memory>

namespace {

struct BrushPoint {
    double x;
    double y;
    double radius;
    bool erase;
    quint32 stroke;
};

class BrushEditor final : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool imageCompletionActive MEMBER active NOTIFY imageCompletionChanged)
    Q_PROPERTY(bool imageCompletionBusy MEMBER busy NOTIFY imageCompletionChanged)
    Q_PROPERTY(bool imageCompletionHasCandidate MEMBER candidate NOTIFY imageCompletionChanged)
    Q_PROPERTY(QString imageCompletionCandidateSource MEMBER candidateSource CONSTANT)
    Q_PROPERTY(double imageCompletionBrushRadius MEMBER radius NOTIFY imageCompletionChanged)
    Q_PROPERTY(double imageCompletionSelectionExpansion MEMBER expansion NOTIFY imageCompletionChanged)
    Q_PROPERTY(bool imageCompletionEraseMode MEMBER erase NOTIFY imageCompletionChanged)

  public:
    Q_INVOKABLE quint32 beginImageCompletionStroke() { return ++stroke; }

    Q_INVOKABLE void addImageCompletionBrushPoint(double x, double y, quint32 stroke_id) {
        points.append({x, y, radius, erase, stroke_id});
        emit imageCompletionBrushPointAdded(x, y, effectiveRadius(points.constLast()), erase, stroke_id);
    }

    Q_INVOKABLE QVariantList imageCompletionBrushPoints() const {
        ++snapshots;
        QVariantList snapshot;
        snapshot.reserve(points.size());
        for (const auto& point : points) {
            snapshot.push_back(QVariantMap{
                {"x", point.x},
                {"y", point.y},
                {"radius", effectiveRadius(point)},
                {"erase", point.erase},
                {"strokeId", point.stroke},
            });
        }
        return snapshot;
    }

    void undo() {
        const auto id = points.constLast().stroke;
        while (!points.isEmpty() && points.constLast().stroke == id)
            points.removeLast();
        emit imageCompletionBrushReset();
    }

    void clear() {
        points.clear();
        emit imageCompletionBrushReset();
    }

    [[nodiscard]] double effectiveRadius(const BrushPoint& point) const {
        return point.erase ? point.radius : std::min(0.25, point.radius + expansion);
    }

    QList<BrushPoint> points;
    mutable int snapshots = 0;
    quint32 stroke = 0;
    double radius = 0.06;
    double expansion = 0.0;
    bool erase = false;
    bool active = true;
    bool busy = false;
    bool candidate = false;
    QString candidateSource;

  signals:
    void imageCompletionChanged();
    void imageCompletionBrushPointAdded(double x, double y, double radius, bool erase, quint32 strokeId);
    void imageCompletionBrushReset();
};

void require(bool condition, const char* message) {
    if (!condition)
        qFatal("AI Completion brush: %s", message);
}

[[nodiscard]] QImage capture(QQuickWindow& window) {
    QTest::qWait(55);
    QImage image = window.grabWindow();
    require(!image.isNull(), "the packaged overlay produces a window frame");
    return image;
}

[[nodiscard]] int redAt(const QImage& image, QPoint logical) {
    return image.pixelColor(QPointF(logical * image.devicePixelRatio()).toPoint()).red();
}

} // namespace

void checkCompletionBrush() {
    BrushEditor editor;
    QQuickWindow window;
    window.setColor(Qt::black);
    window.resize(480, 320);
    QQmlEngine engine;
    QQmlComponent component(&engine);
    component.loadFromModule("Shadow.CompletionContract", "PrecisionAiCompletionOverlay");
    std::unique_ptr<QObject> overlay(component.createWithInitialProperties({
        {"editor", QVariant::fromValue(&editor)},
        {"interactionEnabled", true},
        {"width", 480},
        {"height", 320},
    }));
    if (!overlay)
        qWarning() << component.errors();
    auto* item = qobject_cast<QQuickItem*>(overlay.get());
    require(item != nullptr, "the authoring overlay loads from its packaged QML module");
    item->setParentItem(window.contentItem());
    window.show();
    require(QTest::qWaitForWindowExposed(&window), "the gesture window is exposed");
    (void)capture(window);
    const int snapshot_before_drag = editor.snapshots;

    QTest::mousePress(&window, Qt::LeftButton, Qt::NoModifier, {64, 120});
    for (int x = 65; x <= 248; ++x)
        QTest::mouseMove(&window, {x, 120}, 0);
    const QImage dragging = capture(window);
    const int colour = redAt(dragging, {160, 120});
    require(colour >= 96 && colour <= 114, "a long drag displays a single-strength continuous region");
    require(redAt(dragging, {100, 120}) == colour, "dense samples do not build up opacity");
    require(editor.snapshots == snapshot_before_drag, "steady input does not fetch the prior brush points");
    QTest::mouseRelease(&window, Qt::LeftButton, Qt::NoModifier, {372, 120});
    require(editor.points.constLast().x == 372.0 / 480.0, "release retains the final pointer position");
    const QImage released = capture(window);
    require(redAt(released, {338, 120}) == colour, "a sparse final segment is connected");

    QTest::mousePress(&window, Qt::LeftButton, Qt::NoModifier, {240, 120});
    QTest::mouseMove(&window, {106, 120}, 0);
    QTest::mouseRelease(&window, Qt::LeftButton, Qt::NoModifier, {106, 120});
    QTest::mouseClick(&window, Qt::LeftButton, Qt::NoModifier, {62, 250});
    const QImage retraced = capture(window);
    require(redAt(retraced, {160, 120}) == colour, "retracing keeps coverage opacity uniform");
    require(redAt(retraced, {62, 250}) == colour, "a click paints one disc");
    require(redAt(retraced, {84, 185}) == 0, "separate strokes are not joined");

    editor.setProperty("imageCompletionEraseMode", true);
    editor.setProperty("imageCompletionBrushRadius", 0.04);
    QTest::mousePress(&window, Qt::LeftButton, Qt::NoModifier, {205, 83});
    QTest::mouseRelease(&window, Qt::LeftButton, Qt::NoModifier, {205, 156});
    const QImage erased = capture(window);
    require(redAt(erased, {205, 120}) == 0, "one erase sweep removes the underlying tint");
    require(redAt(erased, {160, 120}) == colour, "erasing does not affect coverage outside the swept area");
    editor.undo();
    require(redAt(capture(window), {205, 120}) == colour, "undo restores the original coverage");

    editor.expansion = 0.03;
    emit editor.imageCompletionBrushReset();
    require(redAt(capture(window), {160, 95}) == colour, "expansion rebuilds the painted region");

    editor.setProperty("imageCompletionHasCandidate", true);
    require(redAt(capture(window), {160, 120}) == 0, "the candidate hides the brush coverage");
    editor.setProperty("imageCompletionHasCandidate", false);
    require(redAt(capture(window), {160, 120}) == colour, "returning to the selection replays the current mask");

    auto* canvas = item->findChild<QQuickItem*>(QStringLiteral("imageCompletionSelectionCanvas"));
    require(canvas != nullptr, "the authoring canvas is reachable");
    item->setSize({7200, 4800});
    require(canvas->width() <= 1536 && canvas->height() <= 1536, "the backing size stays bounded at high zoom");
    item->setSize({480, 320});
    require(redAt(capture(window), {160, 120}) == colour, "resizing preserves the registered selection");

    editor.clear();
    require(redAt(capture(window), {160, 120}) == 0, "clearing removes committed and queued coverage");
}

#include "precision_ai_completion_brush_contract.moc"
