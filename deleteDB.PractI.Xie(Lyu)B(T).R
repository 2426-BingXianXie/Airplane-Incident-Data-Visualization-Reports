# Database Deletion Script - Aircraft Incidents Analysis System
# Safely removes all database tables to enable clean schema recreation
# Author: BingXian Xie | TianYou Lyu
# Course: CS3200 - Database Design
# Semester: Summer1 2025

# Load required libraries for MySQL database connectivity
library(RMySQL)
library(DBI)

# Establish secure connection to Aiven cloud MySQL database
# Returns active database connection object for table deletion operations
connect_to_db <- function() {
  con <- dbConnect(RMySQL::MySQL(),
                   host = "cs3200fp-cs3200fp.f.aivencloud.com",
                   port = 28046,
                   username = "avnadmin",
                   password = "AVNS_Fw6DSE1FCF0ST0HHKgZ", 
                   dbname = "defaultdb",
                   ssl.key = TRUE) 
  return(con)
}

# Drop all database tables in reverse dependency order
# Handles foreign key constraints by temporarily disabling checks
# Ensures complete cleanup for fresh schema installation
drop_all_tables <- function() {
  con <- connect_to_db()
  
  # Define tables in reverse dependency order to avoid foreign key constraint violations
  tables_to_drop <- c("incidents", "flights", "aircraft", "airports", "airlines")
  
  tryCatch({
    # Temporarily disable foreign key constraint checking
    # Allows dropping tables regardless of dependency relationships
    dbExecute(con, "SET FOREIGN_KEY_CHECKS = 0")
    
    # Drop each table if it exists using conditional DROP statement
    # IF EXISTS prevents errors when tables don't exist
    for (table in tables_to_drop) {
      drop_sql <- paste("DROP TABLE IF EXISTS", table)
      dbExecute(con, drop_sql)
    }
    
    # Re-enable foreign key checks
    dbExecute(con, "SET FOREIGN_KEY_CHECKS = 1")
    
    cat("All tables dropped successfully!\n")
  }, error = function(e) {
    cat("Error dropping tables:", e$message, "\n")
  }, finally = {
    # Ensure database connection is closed
    dbDisconnect(con)
  })
}

# Execute table deletion process
drop_all_tables()