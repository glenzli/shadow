//! Exact Review totals reused only while this connection observes the same database revision.

use std::cell::Cell;

use rusqlite::Connection;

use crate::CatalogError;

#[derive(Debug, Default)]
pub(crate) struct ReviewCountCache {
    snapshot: Cell<Option<CountSnapshot>>,
}

#[derive(Debug, Copy, Clone)]
struct CountSnapshot {
    revision: DatabaseRevision,
    total: u64,
}

#[derive(Debug, Copy, Clone, Eq, PartialEq)]
struct DatabaseRevision {
    local_changes: u64,
    data_version: i64,
    schema_version: i64,
}

impl ReviewCountCache {
    pub(super) fn count(&self, connection: &Connection) -> Result<u64, CatalogError> {
        // Never carry a count across an explicit transaction boundary: a rolled-back write can
        // leave total_changes unchanged between the last transactional count and the next read.
        // Likewise, an explicit WAL read snapshot may predate a newer external commit.
        if !connection.is_autocommit() {
            self.snapshot.set(None);
            return query_count(connection);
        }
        let revision = database_revision(connection)?;
        if let Some(snapshot) = self.snapshot.get()
            && snapshot.revision == revision
        {
            return Ok(snapshot.total);
        }
        self.snapshot.set(None);
        let total = query_count(connection)?;
        // data_version detects writes by other connections; total_changes detects our own writes
        // (including trigger/cascade effects); schema_version also covers same-connection DDL.
        // A commit racing the aggregate must not bless an older count with a newer revision.
        if database_revision(connection)? == revision {
            self.snapshot.set(Some(CountSnapshot { revision, total }));
        }
        Ok(total)
    }
}

fn database_revision(connection: &Connection) -> rusqlite::Result<DatabaseRevision> {
    let (data_version, schema_version) = connection
        .prepare_cached(
            "SELECT data_version, schema_version FROM pragma_data_version, pragma_schema_version",
        )?
        .query_row([], |row| Ok((row.get(0)?, row.get(1)?)))?;
    Ok(DatabaseRevision {
        local_changes: connection.total_changes(),
        data_version,
        schema_version,
    })
}

fn query_count(connection: &rusqlite::Connection) -> Result<u64, CatalogError> {
    let count = connection.query_row(
        "SELECT COUNT(*)
         FROM photos p
         WHERE p.lifecycle_state = 'active' AND EXISTS (
             SELECT 1 FROM representations r
             WHERE r.photo_id = p.id
               AND r.kind IN ('original_raw', 'original_raster')
               AND EXISTS (
                   SELECT 1 FROM locations l
                   WHERE l.representation_id = r.id AND l.status = 'online'
               )
         )",
        [],
        |row| row.get::<_, i64>(0),
    )?;
    u64::try_from(count).map_err(|error| {
        rusqlite::Error::FromSqlConversionFailure(
            0,
            rusqlite::types::Type::Integer,
            Box::new(error),
        )
        .into()
    })
}

#[cfg(test)]
mod tests;
