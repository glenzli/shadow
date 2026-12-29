#include "group_culling.hpp"

#include "../review_controller.hpp"

#include <QAbstractItemModel>
#include <QApplication>
#include <QElapsedTimer>
#include <QJSValue>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QKeyEvent>
#include <QMetaObject>
#include <QMouseEvent>
#include <QQmlApplicationEngine>
#include <QQuickItem>
#include <QQuickWindow>
#include <QTimer>
#include <QVariantMap>

#include <cstdlib>
#include <memory>

namespace DesktopSmoke {
namespace {

enum class Step {
    Library,
    Group,
    NextPage,
    Marking,
    Pair,
    Zoom,
    CreateAlbum,
    StoreAlbum,
    AlbumStored,
    FirstChoice,
    LeaveDuel,
    ResumeDuel,
    SecondChoice,
    Skip,
    Refine,
    Finish,
};

struct Acceptance {
    Step step = Step::Library;
    Step observed_step = Step::Library;
    QElapsedTimer progress, interval;
    QStringList picks;
    QString album_id;
    QString lead, pending;
    QString next_page_photo;
    int group_size = 0;
    qint64 group_ms = -1;
    qint64 pair_ms = -1;
    bool opened_by_shortcut = false;
    bool checked_next_page = false;
    bool marking = false;
};

QVariant value(const QVariant& property) {
    if (property.metaType() == QMetaType::fromType<QJSValue>())
        return property.value<QJSValue>().toVariant();
    return property;
}

QString photo(const QVariant& property) {
    return value(property).toMap().value(QStringLiteral("photoId")).toString();
}

QQuickItem* visibleItem(QQuickItem* item, const QString& name) {
    if (!item || !item->isVisible())
        return nullptr;
    if (item->objectName() == name)
        return item;
    for (auto* child : item->childItems()) {
        if (auto* match = visibleItem(child, name))
            return match;
    }
    return nullptr;
}

void key(QQuickWindow& window, Qt::Key code) {
    const QString text =
        code >= Qt::Key_A && code <= Qt::Key_Z ? QString(QChar(code - Qt::Key_A + 'a')) : QString{};
    QKeyEvent press(QEvent::KeyPress, code, Qt::NoModifier, text);
    QKeyEvent release(QEvent::KeyRelease, code, Qt::NoModifier, text);
    QApplication::sendEvent(&window, &press);
    QApplication::sendEvent(&window, &release);
}

bool click(QQuickWindow& window, QQuickItem* item, Qt::KeyboardModifiers modifiers = {}) {
    if (item == nullptr || !item->isVisible() || !item->isEnabled())
        return false;
    const auto point = item->mapToScene(item->boundingRect().center());
    const auto global = window.mapToGlobal(point);
    QMouseEvent
        press(QEvent::MouseButtonPress, point, global, Qt::LeftButton, Qt::LeftButton, modifiers);
    QMouseEvent
        release(QEvent::MouseButtonRelease, point, global, Qt::LeftButton, Qt::NoButton, modifiers);
    QApplication::sendEvent(&window, &press);
    QApplication::sendEvent(&window, &release);
    return true;
}

QVariantMap modelSnapshot(const QAbstractItemModel& model, int row) {
    QVariantMap snapshot;
    const auto roles = model.roleNames();
    const auto index = model.index(row, 0);
    for (auto role = roles.cbegin(); role != roles.cend(); ++role) {
        snapshot.insert(QString::fromUtf8(role.value()), model.data(index, role.key()));
    }
    return snapshot;
}

void selectGalleryPhoto(
    QObject& workspace,
    const QVariantMap& snapshot,
    Qt::KeyboardModifiers modifiers
) {
    QMetaObject::invokeMethod(
        &workspace,
        "selectPhoto",
        Q_ARG(QVariant, QVariant(snapshot)),
        Q_ARG(QVariant, QVariant(modifiers.toInt()))
    );
}

} // namespace

void startGroupCulling(
    QApplication& application,
    QQmlApplicationEngine& engine,
    ReviewController& controller
) {
    auto* timer = new QTimer(&application);
    timer->setInterval(20);
    const bool demo = qEnvironmentVariableIsSet("SHADOW_DESKTOP_GROUP_CULL_DEMO");
    const int expected_count = qEnvironmentVariableIntValue("SHADOW_DESKTOP_GROUP_CULL_EXPECTED");
    auto state = std::make_shared<Acceptance>();
    state->progress.start();
    const auto launch = [&, timer, state, demo, expected_count] {
        auto fail = [&](const char* message) {
            qCritical() << "Group culling acceptance failed" << static_cast<int>(state->step)
                        << message;
            timer->stop();
            application.exit(EXIT_FAILURE);
        };
        if (engine.rootObjects().isEmpty())
            return;
        auto* window = qobject_cast<QQuickWindow*>(engine.rootObjects().front());
        if (!window)
            return;
        auto* workspace = window->findChild<QObject*>(QStringLiteral("reviewWorkspace"));
        if (!workspace)
            return;
        const auto find = [window](const char* name) {
            return visibleItem(window->contentItem(), QString::fromLatin1(name));
        };
        auto* view = find("reviewGroupComparison");
        auto* arena = find("reviewCullingArena");
        auto* comparison = workspace->property("comparison").value<QObject*>();
        auto* duel = workspace->property("culling").value<QObject*>();
        if (!comparison || !duel) {
            fail("Review workspace has no comparison or duel state");
            return;
        }
        if (state->observed_step != state->step) {
            state->observed_step = state->step;
            state->progress.restart();
        }
        if (state->progress.elapsed() > 18'000) {
            qInfo() << "Group culling state" << window->isActive()
                    << comparison->property("groupCount") << bool(view)
                    << (view && view->property("activeImageReady").toBool()) << bool(arena)
                    << (arena && arena->property("canJudge").toBool());
            fail("Timed out waiting for the expected UI state");
            return;
        }
        const auto picked = [&] {
            QStringList ids;
            for (const auto& target : value(comparison->property("pickedTargets")).toList())
                ids.push_back(photo(target));
            return ids;
        };
        const auto identity = [duel](const char* slot) { return photo(duel->property(slot)); };
        const auto ready = [](QObject* item, const char* property) {
            return item && item->property(property).toBool();
        };
        switch (state->step) {
        case Step::Library: {
            if (controller.scanning() || controller.refreshing())
                return;
            const auto* model = controller.model();
            const int rows = model->rowCount();
            if (rows < 5 || rows < expected_count)
                return;
            if (expected_count > 0 && rows != expected_count) {
                fail("The isolated gallery contains unexpected photos");
                return;
            }
            const int page_size = comparison->property("pageSize").toInt();
            if (rows > page_size)
                state->next_page_photo = photo(modelSnapshot(*model, page_size));
            QMetaObject::invokeMethod(workspace, "focusGallery");
            selectGalleryPhoto(*workspace, modelSnapshot(*model, 0), Qt::NoModifier);
            selectGalleryPhoto(*workspace, modelSnapshot(*model, rows - 1), Qt::ShiftModifier);
            state->group_size = workspace->property("selectedPhotoCount").toInt();
            if (state->group_size != rows) {
                qInfo() << "Burst selection count" << state->group_size << "imported rows" << rows;
                fail("Gallery range selection did not select the full RAW burst");
                return;
            }
            state->interval.start();
            state->opened_by_shortcut = window->isActive();
            if (state->opened_by_shortcut) {
                key(*window, Qt::Key_C);
            } else if (!click(*window, find("reviewComparePhotosButton"))) {
                fail("The Library comparison action is unavailable");
                return;
            }
            state->step = Step::Group;
            return;
        }
        case Step::Group:
            if (!ready(view, "activeImageReady"))
                return;
            if (comparison->property("groupCount").toInt() != state->group_size
                || !find("groupCullingTile4")) {
                fail("Multiselection did not open the group contact sheet");
                return;
            }
            if (state->group_size > comparison->property("pageSize").toInt()
                && find("groupCullingDuelButton")) {
                fail("A full group was offered as a final duel before shortlisting");
                return;
            }
            state->group_ms = state->interval.elapsed();
            if (demo) {
                timer->stop();
                qInfo() << "Group culling demo ready" << state->group_ms << "group members"
                        << state->group_size;
                return;
            }
            if (!state->next_page_photo.isEmpty()) {
                const int page_size = comparison->property("pageSize").toInt();
                for (int index = 0; index < page_size; ++index)
                    key(*window, Qt::Key_Right);
                state->step = Step::NextPage;
                return;
            }
            state->step = Step::Marking;
            return;
        case Step::NextPage: {
            const int page_size = comparison->property("pageSize").toInt();
            if (!ready(view, "activeImageReady"))
                return;
            if (comparison->property("pageStart").toInt() != page_size
                || photo(view->property("activePhoto")) != state->next_page_photo) {
                fail("The next page did not show the next photo in the selected range");
                return;
            }
            state->checked_next_page = true;
            for (int index = 0; index < page_size; ++index)
                key(*window, Qt::Key_Left);
            state->step = Step::Marking;
            return;
        }
        case Step::Marking:
            if (!ready(view, "activeImageReady") || controller.decisionBusy())
                return;
            if (state->marking) {
                if (picked().size() != state->picks.size())
                    return;
                if (!picked().contains(state->picks.back())) {
                    fail("Shortcut marked a photo other than the active tile");
                    return;
                }
                state->marking = false;
                if (state->picks.size() == 4) {
                    state->interval.restart();
                    if (!click(*window, find("groupCullingToggleView"))) {
                        fail("The group cannot enter the linked pair");
                        return;
                    }
                    state->step = Step::Pair;
                } else {
                    key(*window, Qt::Key_Right);
                }
                return;
            }
            state->picks.push_back(photo(view->property("activePhoto")));
            state->marking = true;
            key(*window, Qt::Key_P);
            return;
        case Step::Pair: {
            auto* left = find("ordinaryComparisonLeftImage");
            auto* right = find("ordinaryComparisonRightImage");
            if (!ready(left, "detailedImageReady") || !ready(right, "detailedImageReady"))
                return;
            state->pair_ms = state->interval.elapsed();
            if (!click(*window, visibleItem(left, QStringLiteral("reviewPreviewZoomIn")))) {
                fail("The left zoom control is unavailable");
                return;
            }
            state->step = Step::Zoom;
            return;
        }
        case Step::Zoom: {
            auto* left = find("ordinaryComparisonLeftImage");
            auto* right = find("ordinaryComparisonRightImage");
            if (!left || !right || ready(left, "fitView") || ready(right, "fitView"))
                return;
            if (qAbs(left->property("zoomFactor").toReal() - right->property("zoomFactor").toReal())
                > 0.001) {
                fail("The panes did not keep the same linked zoom");
                return;
            }
            if (click(*window, find("groupCullingAlbumButton")))
                state->step = Step::CreateAlbum;
            return;
        }
        case Step::CreateAlbum:
            if (click(*window, find("membershipCreateAlbumButton")))
                state->step = Step::StoreAlbum;
            return;
        case Step::StoreAlbum:
            if (auto* name = find("createLibraryAlbumName")) {
                name->setProperty("text", QStringLiteral("RAW Burst Picks"));
                if (click(*window, find("createLibraryAlbumConfirm")))
                    state->step = Step::AlbumStored;
            }
            return;
        case Step::AlbumStored:
            if (controller.libraryAlbumsBusy())
                return;
            for (const auto& album : controller.libraryAlbums()) {
                const auto record = album.toMap();
                if (record.value(QStringLiteral("name")).toString()
                    == QStringLiteral("RAW Burst Picks"))
                    state->album_id = record.value(QStringLiteral("id")).toString();
            }
            if (!state->album_id.isEmpty() && click(*window, find("membershipAlbumChoice")))
                state->step = Step::FirstChoice;
            return;
        case Step::FirstChoice:
            if (controller.libraryAlbumsBusy())
                return;
            if (!arena) {
                click(*window, find("groupCullingDuelButton"));
                return;
            }
            if (ready(arena, "canJudge")) {
                key(*window, Qt::Key_Left);
                state->lead = identity("currentLeft");
                state->pending = identity("currentRight");
                state->step = Step::LeaveDuel;
            }
            return;
        case Step::LeaveDuel:
            key(*window, Qt::Key_Escape);
            state->step = Step::ResumeDuel;
            return;
        case Step::ResumeDuel:
            if (!arena) {
                click(*window, find("groupCullingDuelButton"));
                return;
            }
            if (state->lead.isEmpty() || state->pending.isEmpty()
                || state->lead != identity("currentLeft")
                || state->pending != identity("currentRight")) {
                fail("A resumed duel lost or substituted its current pair");
                return;
            }
            state->step = Step::SecondChoice;
            return;
        case Step::SecondChoice:
            if (ready(arena, "canJudge") && click(*window, find("cullingArenaChooseLeftButton")))
                state->step = Step::Skip;
            return;
        case Step::Skip:
            if (click(*window, find("cullingArenaSkipButton"))) {
                state->step = Step::Refine;
            }
            return;
        case Step::Refine:
            if (click(*window, find("cullingArenaRefineButton")))
                state->step = Step::Finish;
            return;
        case Step::Finish:
            if (!ready(arena, "canJudge"))
                return;
            key(*window, Qt::Key_Right);
            if (!duel->property("arenaComplete").toBool()
                || photo(value(duel->property("topResults")).toList().value(0)) != state->lead
                || value(duel->property("unresolvedCandidates")).toList().size() != 1) {
                fail("The backup round replaced the winner or the deferred photo");
                return;
            }
            qInfo().noquote()
                << "SHADOW_GROUP_CULL "
                       + QString::fromUtf8(
                           QJsonDocument(
                               QJsonObject{
                                   {QStringLiteral("group_first_preview_ms"), state->group_ms},
                                   {QStringLiteral("opened_by_shortcut"),
                                    state->opened_by_shortcut},
                                   {QStringLiteral("group_members"), state->group_size},
                                   {QStringLiteral("checked_next_page"), state->checked_next_page},
                                   {QStringLiteral("pair_detail_ms"), state->pair_ms},
                                   {QStringLiteral("album_id"), state->album_id},
                                   {QStringLiteral("picks"),
                                    QJsonArray::fromStringList(state->picks)},
                                   {QStringLiteral("leader"), state->lead},
                                   {QStringLiteral("linked_zoom"), true},
                                   {QStringLiteral("resumed"), true},
                                   {QStringLiteral("retained_deferred"), true},
                               }
                           )
                               .toJson(QJsonDocument::Compact)
                       );
            timer->stop();
            application.quit();
            return;
        }
    };
    QObject::connect(timer, &QTimer::timeout, &application, launch);
    timer->start();
}

} // namespace DesktopSmoke
