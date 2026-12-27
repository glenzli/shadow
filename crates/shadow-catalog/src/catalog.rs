//! Catalog connection lifecycle, schema initialization, and aggregate statistics.

use std::{cell::RefCell, path::Path, time::Duration};

use rusqlite::Connection;
use shadow_domain::LocationStatus;

use crate::{
    CatalogError,
    recipe::decoded_cache::DecodedRecipeCache,
    review::count_cache::ReviewCountCache,
    row_codec::{count_rows, non_negative_count},
    schema,
};

#[derive(Debug)]
pub struct Catalog {
    pub(crate) connection: Connection,
    // Pure decoded values only; Recipe reads still consult all durable columns.
    pub(crate) decoded_recipes: RefCell<DecodedRecipeCache>,
    pub(crate) review_count: ReviewCountCache,
}

#[derive(Debug, Copy, Clone, Eq, PartialEq, Default)]
pub struct CatalogStats {
    pub photos: u64,
    pub representations: u64,
    pub locations: u64,
    pub locations_needing_revalidation: u64,
}

impl Catalog {
    /// Opens or creates a file-backed catalog using the current schema. Exact
    /// supported dated predecessors are migrated transactionally; unknown or
    /// structurally incompatible development shapes remain untouched and are
    /// rejected.
    ///
    /// # Errors
    ///
    /// Returns [`CatalogError`] when `SQLite` cannot open, configure, or initialize
    /// the catalog.
    pub fn open(path: &Path) -> Result<Self, CatalogError> {
        let mut connection = Connection::open(path)?;
        configure_connection(&connection, true)?;
        schema::initialize(&mut connection)?;
        Ok(Self {
            connection,
            decoded_recipes: RefCell::new(DecodedRecipeCache::default()),
            review_count: ReviewCountCache::default(),
        })
    }

    /// Opens an isolated in-memory catalog, primarily for tests.
    ///
    /// # Errors
    ///
    /// Returns [`CatalogError`] when `SQLite` cannot initialize the
    /// in-memory database.
    pub fn open_in_memory() -> Result<Self, CatalogError> {
        let mut connection = Connection::open_in_memory()?;
        configure_connection(&connection, false)?;
        schema::initialize(&mut connection)?;
        Ok(Self {
            connection,
            decoded_recipes: RefCell::new(DecodedRecipeCache::default()),
            review_count: ReviewCountCache::default(),
        })
    }

    /// Returns the active catalog schema version.
    ///
    /// # Errors
    ///
    /// Returns [`CatalogError`] if the schema state cannot be queried.
    pub fn schema_version(&self) -> Result<i64, CatalogError> {
        schema::current_version(&self.connection).map_err(Into::into)
    }

    /// Returns persisted entity counts and the revalidation backlog.
    ///
    /// # Errors
    ///
    /// Returns [`CatalogError`] if any count query fails or returns an invalid
    /// negative value.
    pub fn stats(&self) -> Result<CatalogStats, CatalogError> {
        let locations_needing_revalidation = self.connection.query_row(
            "SELECT COUNT(*) FROM locations WHERE status = ?1",
            [LocationStatus::NeedsRevalidation.as_str()],
            |row| row.get(0),
        )?;

        Ok(CatalogStats {
            photos: count_rows(&self.connection, "photos")?,
            representations: count_rows(&self.connection, "representations")?,
            locations: count_rows(&self.connection, "locations")?,
            locations_needing_revalidation: non_negative_count(locations_needing_revalidation)?,
        })
    }
}

pub(crate) fn configure_connection(
    connection: &Connection,
    file_backed: bool,
) -> rusqlite::Result<()> {
    connection.busy_timeout(Duration::from_secs(5))?;
    connection.execute_batch(
        "PRAGMA foreign_keys = ON;
         PRAGMA temp_store = MEMORY;",
    )?;

    if file_backed {
        connection.execute_batch(
            "PRAGMA journal_mode = WAL;
             PRAGMA synchronous = NORMAL;",
        )?;
    }

    Ok(())
}
