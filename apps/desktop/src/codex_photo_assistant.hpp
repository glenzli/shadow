#pragma once

#include "codex_photo_coverage.hpp"
#include "codex_photo_session.hpp"
#include "codex_photo_workset.hpp"

#include <QFutureWatcher>
#include <QHash>
#include <QQueue>
#include <QSet>
#include <QThreadPool>
#include <QUrl>
#include <atomic>
#include <optional>

class EditController;
class ReviewController;

class CodexPhotoAssistant final : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool authorized READ authorized NOTIFY changed)
    Q_PROPERTY(bool busy READ busy NOTIFY changed)
    Q_PROPERTY(bool preparing READ preparing NOTIFY changed)
    Q_PROPERTY(bool applying READ applying NOTIFY changed)
    Q_PROPERTY(int photoCount READ photoCount NOTIFY changed)
    Q_PROPERTY(int unavailableCount READ unavailableCount NOTIFY changed)
    Q_PROPERTY(int sharedPhotoCount READ sharedPhotoCount NOTIFY changed)
    Q_PROPERTY(int unavailablePreviewCount READ unavailablePreviewCount NOTIFY changed)
    Q_PROPERTY(int unviewedPhotoCount READ unviewedPhotoCount NOTIFY changed)
    Q_PROPERTY(int deniedRequests READ deniedRequests NOTIFY changed)
    Q_PROPERTY(int markCount READ markCount NOTIFY changed)
    Q_PROPERTY(int outdatedMarkCount READ outdatedMarkCount NOTIFY organizationChanged)
    Q_PROPERTY(int albumCount READ albumCount NOTIFY changed)
    Q_PROPERTY(QString albumName READ albumName NOTIFY changed)
    Q_PROPERTY(QString resultAlbumId READ resultAlbumId NOTIFY changed)
    Q_PROPERTY(QString undoBatchId READ undoBatchId NOTIFY changed)
    Q_PROPERTY(QString worksetName READ worksetName NOTIFY changed)
    Q_PROPERTY(QString modelName READ modelName NOTIFY changed)
    Q_PROPERTY(QString status READ status NOTIFY changed)
    Q_PROPERTY(QString reply READ reply NOTIFY replyChanged)
    Q_PROPERTY(QVariantList grades READ grades NOTIFY gradesChanged)

  public:
    CodexPhotoAssistant(
        std::shared_ptr<DesktopBackend> backend,
        ReviewController& review,
        EditController& editor,
        QObject* parent = nullptr
    );
    ~CodexPhotoAssistant() override;

    bool authorized() const noexcept;
    bool busy() const noexcept;
    bool preparing() const noexcept;
    bool applying() const noexcept;
    int photoCount() const noexcept;
    int unavailableCount() const noexcept;
    int sharedPhotoCount() const noexcept;
    int unavailablePreviewCount() const noexcept;
    int unviewedPhotoCount() const noexcept;
    int deniedRequests() const noexcept;
    int markCount() const noexcept;
    int outdatedMarkCount() const noexcept;
    int albumCount() const noexcept;
    QString albumName() const;
    QString resultAlbumId() const;
    QString undoBatchId() const;
    QString worksetName() const;
    QString modelName() const;
    QString status() const;
    QString reply() const;
    QVariantList grades() const;

    Q_INVOKABLE void prepareWorkset(
        int source,
        const QString& name,
        const QVariantList& selection,
        const QUrl& folder
    );
    Q_INVOKABLE void authorize(bool allow_organization, bool allow_grading);
    Q_INVOKABLE QString worksetTitle(int index) const;
    Q_INVOKABLE void ask(const QString& prompt);
    Q_INVOKABLE bool continueReview(bool retry_unavailable);
    Q_INVOKABLE void revoke();
    Q_INVOKABLE QVariantList organizationRows() const;
    Q_INVOKABLE void clearOrganization();
    Q_INVOKABLE void removeOutdatedMarks();
    Q_INVOKABLE void acceptOrganization();
    Q_INVOKABLE QString undoBatchDescription() const;
    Q_INVOKABLE void undoOrganization(const QString& batch_id);
    Q_INVOKABLE void acceptGrade(const QString& key);

  signals:
    void changed();
    void replyChanged();
    void gradesChanged();
    void organizationChanged();
    void photosChanged();

  private:
    struct Adjustment final {
        double exposure;
        double contrast;
        double saturation;
        QString reason;
    };
    struct GradeDraft final {
        BackendGradeStack stack;
        QByteArray jpeg;
        QString reason;
    };
    struct EditDraft final {
        BackendPhotoEditState observed;
        QByteArray preview;
        std::optional<GradeDraft> grade;
    };
    struct RenderJob final {
        CodexPhotoSession::Call call;
        int index;
        QList<int> sheet_indices;
        std::optional<Adjustment> adjustment;
    };
    struct RenderResult final {
        QString error;
        QByteArray jpeg;
        QList<int> pictured;
        std::optional<BackendPhotoEditState> observed;
        std::optional<GradeDraft> grade;
    };
    struct SaveResult final {
        std::optional<BackendPhotoEditState> saved;
    };
    struct OrganizationResult final {
        std::optional<BackendReviewBatchReceipt> receipt;
        QVector<BackendReviewDecisionState> conflicting_decisions;
    };
    struct AcceptedBatch final {
        QString album_id;
        QString album_name;
        QString undo_id;
        int decision_count = 0;
    };

    int photoIndex(const QString& key) const;
    void beginTurn(const QString& prompt);
    void handleTool(const CodexPhotoSession::Call& call);
    void listPhotos(const CodexPhotoSession::Call& call);
    void stageOrganization(const CodexPhotoSession::Call& call);
    void queueRender(RenderJob job);
    void startRender();
    void finishRender();
    void finishWorkset();
    void finishOrganization();
    void finishUndoOrganization();
    void publishReviewBatch(
        const QVector<BackendReviewDecisionState>& decisions,
        bool album_changed
    );
    void finishSave();
    void replyError(const CodexPhotoSession::Call& call, const QString& code);
    void invalidateGrant();
    void resetOrganization();
    bool updateObservedDecision(const BackendReviewDecisionState& state);
    const BackendReviewDecisionState& turnDecision(int index) const;
    bool isOutdatedMark(int index, const BackendReviewBatchDecision& mark) const;
    static RenderResult render(
        DesktopBackend& backend,
        const codex_workset::Entry& photo,
        const std::optional<EditDraft>& draft,
        const std::optional<Adjustment>& adjustment,
        std::uint64_t token,
        const std::atomic_bool& cancelled
    );

    std::shared_ptr<DesktopBackend> backend_;
    ReviewController& review_;
    EditController& editor_;
    CodexPhotoSession session_;
    QThreadPool workers_;
    QFutureWatcher<codex_workset::Prepared> prepare_;
    QFutureWatcher<RenderResult> preview_;
    QFutureWatcher<OrganizationResult> organization_;
    QFutureWatcher<BackendReviewBatchUndoReceipt> undo_organization_;
    QFutureWatcher<SaveResult> save_;
    QQueue<RenderJob> render_queue_;
    std::optional<RenderJob> rendering_;
    std::optional<BackendPhotoEditState> accepting_grade_;
    std::shared_ptr<std::atomic_bool> render_cancelled_;
    codex_workset::Prepared workset_;
    codex_workset::PreviewCoverage coverage_;
    QHash<int, EditDraft> drafts_;
    QHash<int, BackendReviewBatchDecision> marks_;
    QHash<int, BackendReviewDecisionState> decisions_changed_this_turn_;
    QSet<int> album_members_;
    QTimer expiry_;
    QString album_name_, status_, reply_, model_;
    AcceptedBatch accepted_batch_;
    std::uint64_t grant_ = 0, render_grant_ = 0, save_grant_ = 0, render_token_ = 0;
    int denied_ = 0, grade_index_ = -1;
    bool authorized_ = false, busy_ = false, preparing_ = false, applying_batch_ = false;
    bool allow_organization_ = false, allow_grading_ = false;
    bool has_review_context_ = false;
};
