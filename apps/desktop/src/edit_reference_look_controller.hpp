#pragma once

#include "reference_look_library.hpp"

#include <QFutureWatcher>
#include <QObject>
#include <QTimer>
#include <QUrl>
#include <QVariantList>
#include <memory>
#include <optional>

class DesktopBackend;
class EditController;

// Owns the current audition. Only Apply mutates the editor's working Recipe.
class EditReferenceLookController final : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool active READ active NOTIFY changed)
    Q_PROPERTY(bool busy READ busy NOTIFY changed)
    Q_PROPERTY(bool hasLook READ hasLook NOTIFY changed)
    Q_PROPERTY(bool canApply READ canApply NOTIFY changed)
    Q_PROPERTY(bool canSaveSelected READ canSaveSelected NOTIFY changed)
    Q_PROPERTY(bool libraryAvailable READ libraryAvailable NOTIFY changed)
    Q_PROPERTY(double strength READ strength WRITE setStrength NOTIFY changed)
    Q_PROPERTY(QString status READ status NOTIFY changed)
    Q_PROPERTY(QString libraryStatus READ libraryStatus NOTIFY changed)
    Q_PROPERTY(QString originalSource READ originalSource NOTIFY changed)
    Q_PROPERTY(QString previewSource READ previewSource NOTIFY changed)
    Q_PROPERTY(QString referenceSource READ referenceSource NOTIFY changed)
    Q_PROPERTY(QVariantList styles READ styles NOTIFY stylesChanged)
public:
    EditReferenceLookController(EditController& editor, std::shared_ptr<DesktopBackend> backend,
                                const QString& profile_root);
    ~EditReferenceLookController() override;

    [[nodiscard]] bool active() const { return active_; }
    [[nodiscard]] bool busy() const { return worker_active_ || pending_; }
    [[nodiscard]] bool hasLook() const { return node_.has_value(); }
    [[nodiscard]] bool canApply() const;
    [[nodiscard]] bool canSaveSelected() const;
    [[nodiscard]] bool libraryAvailable() const { return library_.readable(); }
    [[nodiscard]] double strength() const { return strength_; }
    [[nodiscard]] QString status() const { return status_; }
    [[nodiscard]] QString libraryStatus() const { return library_status_; }
    [[nodiscard]] QString originalSource() const { return original_source_; }
    [[nodiscard]] QString previewSource() const { return preview_source_; }
    [[nodiscard]] QString referenceSource() const { return reference_source_; }
    [[nodiscard]] QVariantList styles() const;

    Q_INVOKABLE bool open();
    Q_INVOKABLE void close();
    Q_INVOKABLE void useReference(const QUrl& reference);
    Q_INVOKABLE void selectStyle(const QString& id);
    Q_INVOKABLE bool saveStyle(const QString& name, bool from_selected_node);
    Q_INVOKABLE void removeStyle(const QString& id);
    Q_INVOKABLE bool apply();
    void setStrength(double strength);

signals:
    void changed();
    void stylesChanged();

private:
    struct Target {
        QString photo, representation, source, variant, base;
        BackendGradeStack stack;
        std::uint64_t photo_generation = 0;
    };
    struct WorkResult {
        std::uint64_t proposal = 0, revision = 0;
        QByteArray original;
        QString original_source, preview_source, reference_source;
        ReferenceLook::FitResult fit;
        bool fitting = false, baseline_only = false, read_error = false, failed = false;
    };

    [[nodiscard]] bool current() const;
    [[nodiscard]] BackendGradeStack candidate() const;
    [[nodiscard]] QVector<ReferenceLook::Style> builtins() const;
    void invalidateProposal();
    void prepareNode(const QString& name, const ReferenceLook::Parameters&, double strength);
    void schedule();
    void start();
    void finish();

    EditController& editor_;
    std::shared_ptr<DesktopBackend> backend_;
    ReferenceLook::Library library_;
    Target target_;
    QFutureWatcher<WorkResult> watcher_;
    QTimer timer_;
    QString status_, library_status_, original_source_, preview_source_, reference_source_,
        reference_path_;
    QByteArray original_;
    std::optional<BackendGradeNode> node_;
    double strength_ = 1.0;
    std::uint64_t proposal_ = 0, revision_ = 0, presented_ = 0, token_ = 0;
    bool active_ = false, pending_ = false, worker_active_ = false, applying_ = false;
};
