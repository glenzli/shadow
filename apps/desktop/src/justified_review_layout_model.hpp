#pragma once

#include <QAbstractListModel>
#include <QMetaObject>
#include <QPointer>
#include <QSet>
#include <QStringList>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>
#include <QVector>

/// Presents a flat photo model as virtualized, Lightroom-style justified rows.
///
/// The source model stays authoritative for photo data and filtering. This
/// adapter only calculates row geometry from cached visual dimensions, so it
/// never waits for an Image element to load before placing a photo. A ListView
/// can therefore virtualize whole rows even in a large catalog.
class JustifiedReviewLayoutModel final : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(
        QAbstractItemModel* sourceModel READ sourceModel WRITE setSourceModel NOTIFY
            sourceModelChanged
    )
    Q_PROPERTY(int availableWidth READ availableWidth WRITE setAvailableWidth NOTIFY layoutChanged)
    Q_PROPERTY(
        int targetRowHeight READ targetRowHeight WRITE setTargetRowHeight NOTIFY layoutChanged
    )
    Q_PROPERTY(int spacing READ spacing WRITE setSpacing NOTIFY layoutChanged)
    Q_PROPERTY(QVariantList sections READ sections WRITE setSections NOTIFY sectionsChanged)
    Q_PROPERTY(QVariantList sectionAnchors READ sectionAnchors NOTIFY sectionAnchorsChanged)
    Q_PROPERTY(
        bool streamingImport READ streamingImport WRITE setStreamingImport NOTIFY streamingImportChanged
    )

  public:
    enum Role {
        ItemsRole = Qt::UserRole + 1,
        RowHeightRole,
        UsedWidthRole,
        RowKindRole,
        SectionKeyRole,
        SectionTitleRole,
        SectionSubtitleRole,
        SectionItemCountRole,
        SectionOrdinalRole,
        MemberKeysRole,
    };
    Q_ENUM(Role)

    explicit JustifiedReviewLayoutModel(QObject* parent = nullptr);
    ~JustifiedReviewLayoutModel() override;

    [[nodiscard]] int rowCount(const QModelIndex& parent = QModelIndex()) const override;
    [[nodiscard]] QVariant data(const QModelIndex& index, int role) const override;
    [[nodiscard]] QHash<int, QByteArray> roleNames() const override;

    [[nodiscard]] QAbstractItemModel* sourceModel() const noexcept;
    void setSourceModel(QAbstractItemModel* source_model);

    [[nodiscard]] int availableWidth() const noexcept;
    void setAvailableWidth(int width);

    [[nodiscard]] int targetRowHeight() const noexcept;
    void setTargetRowHeight(int height);

    [[nodiscard]] int spacing() const noexcept;
    void setSpacing(int spacing);

    [[nodiscard]] bool streamingImport() const noexcept;
    void setStreamingImport(bool streaming);

    /// Applies an ordered presentation-only partition to the already filtered
    /// source model. Each descriptor accepts `key`, `title`, `subtitle`,
    /// optional navigation labels, and exact `{photo, representation}`
    /// identities in `representationKeys`.
    /// Unassigned photos remain visible after the named sections, so grouping
    /// can never silently widen or narrow the active Library filters.
    [[nodiscard]] QVariantList sections() const;
    void setSections(const QVariantList& sections);

    /// Exposes the concrete layout-row index for every visible section header.
    /// Grouping semantics remain upstream; this projection only translates
    /// ordered section descriptors into ListView jump anchors.
    [[nodiscard]] QVariantList sectionAnchors() const;

    /// Resolves spatial keyboard navigation against the virtualized justified
    /// rows. Horizontal movement follows catalog order; vertical movement
    /// chooses the nearest photo center in the adjacent visual row.
    Q_INVOKABLE QVariantMap navigationTarget(
        const QString& photo_id,
        const QString& representation_id,
        int horizontal_delta,
        int vertical_delta
    ) const;

    /// Resolves buffered forward input from an exact existing photo, materializing only
    /// the last reachable item. The returned step count can be smaller than requested.
    Q_INVOKABLE QVariantMap forwardNavigationTarget(
        const QString& photo_id, const QString& representation_id, int steps
    ) const;
    Q_INVOKABLE bool navigationProjectionPending() const noexcept;

    Q_INVOKABLE QVariantList browsingWindow(int visible_first, int visible_last, int nearby_rows,
                                            bool forward) const;
    Q_INVOKABLE QVariantList browsingNeighbors(const QString& photo_id,
                                               const QString& representation_id) const;

  signals:
    void sourceModelChanged();
    void layoutChanged();
    void sectionsChanged();
    void sectionAnchorsChanged();
    void streamingImportChanged();

  private:
    struct Row final {
        QString kind = QStringLiteral("photos");
        // Geometry, identity and source-row hints only. Card roles are read
        // when a visible ListView row requests ItemsRole.
        QVariantList items;
        int height = 0;
        int used_width = 0;
        QString section_key;
        QString section_title;
        QString section_subtitle;
        QString navigation_label;
        QString navigation_short_label;
        QString navigation_major_label;
        int section_item_count = 0;
        int section_ordinal = -1;
        bool justified = false;
    };

    struct Section final {
        QString key;
        QString title;
        QString subtitle;
        QString navigation_label;
        QString navigation_short_label;
        QString navigation_major_label;
        QStringList representation_keys;
    };

    struct ProjectionRoles final {
        int photo_id = -1;
        int representation_id = -1;
        int visual_width = -1;
        int visual_height = -1;
    };

    struct ItemPosition final {
        int row = -1;
        int column = -1;
        // Grouped rows are stored relative to their section header so an
        // insertion in an earlier section never rewrites every photo index.
        int section_ordinal = -1;
    };

    [[nodiscard]] static ProjectionRoles projectionRoles(const QHash<int, QByteArray>& roles);
    [[nodiscard]] QVariantMap sourceItem(int row, const ProjectionRoles& roles) const;
    [[nodiscard]] QVariantMap
    materializeItem(const QVariantMap& geometry, const QHash<int, QByteArray>& roles) const;
    [[nodiscard]] static qreal aspectRatio(const QVariantMap& item);
    [[nodiscard]] int absoluteRow(const ItemPosition& position) const;
    void disconnectSourceModel();
    void requestRebuild();
    void requestAppend(int first);
    void flushSourceUpdates();
    void flushItemUpdates();
    void appendSourceRows();
    [[nodiscard]] bool appendGroupedSourceRows(const QVector<Section>& next_sections);
    void
    updateSourceItems(const QModelIndex& first, const QModelIndex& last, const QList<int>& roles);
    void rebuild();
    void appendPhotoRows(
        QVector<Row>& rows,
        QVariantList items,
        const QString& section_key = {},
        bool first_section_row = true
    ) const;

    QPointer<QAbstractItemModel> source_model_;
    QVector<QMetaObject::Connection> source_connections_;
    QTimer rebuild_timer_;
    QVector<Row> rows_;
    // Persistent row indices follow grouped tail insertions before publication.
    QSet<QPersistentModelIndex> pending_item_rows_;
    bool all_items_dirty_ = false;
    QHash<QString, ItemPosition> item_positions_;
    QVector<int> section_header_rows_;
    QVariantList section_variants_;
    QVector<Section> sections_;
    int available_width_ = 0;
    int target_row_height_ = 188;
    int spacing_ = 8;
    int projected_source_count_ = 0;
    bool full_rebuild_pending_ = false;
    bool append_pending_ = false;
    bool streaming_import_ = false;
    bool visual_reflow_deferred_ = false;
};
