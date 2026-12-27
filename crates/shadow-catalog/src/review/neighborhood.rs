//! Bounded path-order lookup around an exact Review selection.

use std::sync::LazyLock;

use rusqlite::{params, types::Null};
use shadow_domain::{EntityId, PhotoId, RepresentationId};

use crate::{Catalog, CatalogError};

use super::{
    ReviewItemRecord,
    page::{LATEST_REVIEW_LOCATION, PREFERRED_REVIEW_REPRESENTATION, REVIEW_ITEM_PROJECTION},
    projection::{read_review_item, review_item_from_stored},
};

static REVIEW_NEIGHBORHOOD_SQL: LazyLock<String> = LazyLock::new(|| {
    let preceding = neighbor_ids("<", "DESC");
    let following = neighbor_ids(">", "ASC");
    format!(
        "WITH anchor AS MATERIALIZED (
             SELECT l.display_path, r.id AS representation_id
             FROM representations r
             JOIN photos p ON p.id = r.photo_id AND p.lifecycle_state = 'active'
             JOIN locations l ON l.id = ({LATEST_REVIEW_LOCATION})
             WHERE r.photo_id = ?1 AND r.id = ?2
               AND r.id = ({PREFERRED_REVIEW_REPRESENTATION})
         ),
         preceding AS ({preceding}),
         following AS ({following})
         {}
         WHERE r.id IN (
             SELECT representation_id FROM anchor
             UNION ALL SELECT representation_id FROM preceding
             UNION ALL SELECT representation_id FROM following
         )
         ORDER BY l.display_path, r.id",
        REVIEW_ITEM_PROJECTION.as_str(),
    )
});

// Seek on each side of the anchor before loading visuals and metadata. The range and the sort
// both use the location index; checking the preferred source removes old paths and companions.
fn neighbor_ids(comparison: &str, direction: &str) -> String {
    format!(
        "SELECT l.representation_id
         FROM locations l INDEXED BY locations_review_path_idx
         CROSS JOIN representations r ON r.id = l.representation_id
         JOIN photos p ON p.id = r.photo_id AND p.lifecycle_state = 'active'
         WHERE l.status = 'online'
           AND (l.display_path, l.representation_id) {comparison} (
               SELECT display_path, representation_id FROM anchor
           )
           AND l.id = ({LATEST_REVIEW_LOCATION})
           AND r.id = ({PREFERRED_REVIEW_REPRESENTATION})
         ORDER BY l.display_path {direction}, l.representation_id {direction}
         LIMIT ?3"
    )
}

impl Catalog {
    /// Returns the exact selected Review row and up to `neighbors_each_side` rows on either
    /// side, in Review path/representation order, without counting other photos. Returns an
    /// empty vector when the pair is no longer a current Review row.
    ///
    /// # Errors
    /// Returns [`CatalogError`] for unknown persisted values or a failed query.
    pub fn review_neighborhood(
        &self,
        photo_id: PhotoId,
        representation_id: RepresentationId,
        neighbors_each_side: u8,
    ) -> Result<Vec<ReviewItemRecord>, CatalogError> {
        let mut statement = self.connection.prepare_cached(&REVIEW_NEIGHBORHOOD_SQL)?;
        let rows = statement.query_map(
            params![
                photo_id.as_bytes().as_slice(),
                representation_id.as_bytes().as_slice(),
                i64::from(neighbors_each_side),
                Null,
                Null,
                Null,
                Null,
                Null,
                Null,
            ],
            read_review_item,
        )?;
        rows.map(|row| review_item_from_stored(row?, None))
            .collect()
    }
}
