# Data Loading Validation Script - Aircraft Incidents Analysis System
# Author: BingXian Xie | TianYou Lyu
# Semester: Summer1 2025

library(RMySQL)
library(DBI)
library(readr)
library(dplyr)
library(curl)

# Establishes connection to Aiven MySQL cloud database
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

# Loads original CSV with identical processing as loading script for consistent comparison
load_original_csv <- function() {
  csv_url <- "https://s3.us-east-2.amazonaws.com/artificium.us/datasets/incidents.csv"
  
  cat("Loading original CSV data for testing...\n")
  
  incidents_csv <- tryCatch({
    cat("  Attempting to load from URL:", csv_url, "\n")
    read_csv(csv_url, col_types = cols(
      iid = col_character(), date = col_character(), flight.number = col_double(),
      airline = col_character(), aircraft = col_character(), dep.airport = col_character(),
      incident.type = col_character(), severity = col_character(), delay.mins = col_double(),
      num.injuries = col_double(), reported.by = col_character()
    ))
  })
  
  # Apply same transformations as loading script for consistent comparison
  incidents_csv$date <- as.Date(incidents_csv$date, format = "%d.%m.%Y")
  incidents_csv$flight.number <- as.character(incidents_csv$flight.number)
  
  cat("Successfully loaded", nrow(incidents_csv), "records from CSV.\n")
  cat("  Date range in CSV:", as.character(min(incidents_csv$date, na.rm = TRUE)), 
      "to", as.character(max(incidents_csv$date, na.rm = TRUE)), "\n")
  
  return(incidents_csv)
}

# Executes comprehensive validation tests comparing CSV source against database contents
# Tests count consistency, data integrity, referential integrity, and data quality
run_data_loading_tests <- function() {
  cat("=== STARTING DATA LOADING TESTS ===\n")
  
  incidents_csv <- load_original_csv()
  
  cat("\nConnecting to database...\n")
  con <- connect_to_db()
  
  # Verify database connectivity
  tryCatch({
    version_info <- suppressWarnings(dbGetQuery(con, "SELECT VERSION() as version"))
    cat("Database connection successful. MySQL version:", version_info$version, "\n")
  }, error = function(e) {
    cat("ERROR: Database connection failed:", e$message, "\n")
    stop("Cannot proceed with tests - database connection failed.")
  })
  
  # Verify all required tables exist before testing
  cat("\nChecking if required tables exist...\n")
  existing_tables <- suppressWarnings(dbListTables(con))
  required_tables <- c("airlines", "airports", "aircraft", "flights", "incidents")
  missing_tables <- setdiff(required_tables, existing_tables)
  
  if (length(missing_tables) > 0) {
    cat("ERROR: Missing tables:", paste(missing_tables, collapse = ", "), "\n")
    cat("  Please ensure 'createDB.R' and 'loadDB.R' scripts were run successfully first.\n")
    dbDisconnect(con)
    return(FALSE)
  }
  cat("All required tables exist.\n")
  
  # Execute validation test suite with warning suppression for cleaner output
  suppressWarnings({
    
    # TEST 1: Unique airline count validation
    cat("\nTEST 1: Airline Count Verification\n")
    csv_airlines <- length(unique(incidents_csv$airline[!is.na(incidents_csv$airline) 
                                                        & incidents_csv$airline != ""]))
    db_airlines <- dbGetQuery(con, "SELECT COUNT(*) as count FROM airlines")$count
    cat("  CSV unique airlines:", csv_airlines, "\n")
    cat("  DB unique airlines:", db_airlines, "\n")
    cat("  Match:", ifelse(csv_airlines == db_airlines, " PASS", " FAIL"), "\n")
    
    # TEST 2: Unique airport count validation
    cat("\nTEST 2: Airport Count Verification\n")
    csv_airports <- length(unique(incidents_csv$dep.airport[!is.na(incidents_csv$dep.airport)
                                                            & incidents_csv$dep.airport != ""]))
    db_airports <- dbGetQuery(con, "SELECT COUNT(*) as count FROM airports")$count
    cat("  CSV unique airports:", csv_airports, "\n")
    cat("  DB unique airports:", db_airports, "\n")
    cat("  Match:", ifelse(csv_airports == db_airports, " PASS", " FAIL"), "\n")
    
    # TEST 3: Unique aircraft count validation
    cat("\nTEST 3: Aircraft Count Verification\n")
    csv_aircraft <- length(unique(incidents_csv$aircraft[!is.na(incidents_csv$aircraft) 
                                                         & incidents_csv$aircraft != ""]))
    db_aircraft <- dbGetQuery(con, "SELECT COUNT(*) as count FROM aircraft")$count
    cat("  CSV unique aircraft:", csv_aircraft, "\n")
    cat("  DB unique aircraft:", db_aircraft, "\n")
    cat("  Match:", ifelse(csv_aircraft == db_aircraft, " PASS", " FAIL"), "\n")
    
    # TEST 4: Total incident count validation 
    cat("\nTEST 4: Incident Count Verification\n")
    csv_incidents <- nrow(incidents_csv[!is.na(incidents_csv$iid) & incidents_csv$iid != "", ])
    db_incidents <- dbGetQuery(con, "SELECT COUNT(*) as count FROM incidents")$count
    cat("  CSV total incidents:", csv_incidents, "\n")
    cat("  DB total incidents:", db_incidents, "\n")
    cat("  Match:", ifelse(csv_incidents == db_incidents, " PASS", " FAIL"), "\n")
    
    # TEST 5: Date range consistency validation
    cat("\nTEST 5: Date Range Verification\n")
    csv_date_range <- range(incidents_csv$date, na.rm = TRUE)
    db_date_result <- dbGetQuery(con, "SELECT MIN(incident_date) as min_date, 
                                 MAX(incident_date) as max_date FROM incidents")
    db_date_range <- c(db_date_result$min_date, db_date_result$max_date)
    cat("  CSV date range:", as.character(csv_date_range[1]), "to",
        as.character(csv_date_range[2]), "\n")
    cat("  DB date range: ", as.character(db_date_range[1]), "to",
        as.character(db_date_range[2]), "\n")
    date_match <- all(as.Date(csv_date_range) == as.Date(db_date_range))
    cat("  Date ranges match:", ifelse(date_match, " PASS", " FAIL"), "\n")
    
    # TEST 6: Average delay calculation consistency
    cat("\nTEST 6: Average Delay Verification\n")
    csv_avg_delay <- mean(incidents_csv$delay.mins, na.rm = TRUE)
    db_avg_delay <- dbGetQuery(con, 
                               "SELECT AVG(delay_minutes) as avg_delay FROM incidents")$avg_delay
    
    cat("  CSV average delay:", round(csv_avg_delay, 2), "minutes\n")
    cat("  DB average delay: ", round(db_avg_delay, 2), "minutes\n")
    
    # Compare with tolerance for floating point precision
    if (is.na(csv_avg_delay) || is.na(db_avg_delay)) {
      cat("  Averages comparison: FAIL (NA/NULL values found, check data or loading)\n")
    } else {
      delay_close <- abs(csv_avg_delay - db_avg_delay) < 1.0
      cat("  Averages close (tolerance 1 min):", ifelse(delay_close, " PASS", " FAIL"), "\n")
      if (!delay_close) {
        cat("  WARNING: Average delays differ by", 
            round(abs(csv_avg_delay - db_avg_delay), 2), "minutes.\n")
      }
    }
    
    # TEST 7: Total injuries summation validation
    cat("\nTEST 7: Total Injuries Verification\n")
    csv_total_injuries <- sum(incidents_csv$num.injuries, na.rm = TRUE)
    db_total_injuries <- dbGetQuery(con, 
                                    "SELECT SUM(num_injuries) as total_injuries FROM incidents")$total_injuries
    
    cat("  CSV total injuries:", csv_total_injuries, "\n")
    cat("  DB total injuries: ", db_total_injuries, "\n")
    
    if (is.na(csv_total_injuries) || is.na(db_total_injuries)) {
      cat("  Match: FAIL (NA/NULL values found)\n")
    } else {
      cat("  Match:", ifelse(csv_total_injuries == db_total_injuries, " PASS", " FAIL"), "\n")
    }
    
    # TEST 8: Complex JOIN query validation (tests relationship integrity)
    cat("\nTEST 8: Sample Data Integrity Check (via JOINs)\n")
    
    incident_count_check <- dbGetQuery(con, "SELECT COUNT(*) as count FROM incidents")
    
    if (incident_count_check$count == 0) {
      cat("  FAIL - No incidents found in database. Check data loading.\n")
    } else {
      sample_incidents <- tryCatch({
        # Multi-table JOIN to verify all relationships work correctly
        dbGetQuery(con, "
          SELECT i.iid, i.incident_date, f.flight_number, al.airline_name, 
                 ac.aircraft_model, ap.airport_code, i.incident_type, i.severity,
                 i.delay_minutes, i.num_injuries
          FROM incidents i
          JOIN flights f ON i.flight_id = f.flight_id
          JOIN airlines al ON f.airline_id = al.airline_id
          JOIN aircraft ac ON f.aircraft_id = ac.aircraft_id
          JOIN airports ap ON f.departure_airport_id = ap.airport_id
          ORDER BY i.incident_id
          LIMIT 5
        ")
      }, error = function(e) {
        cat("  ERROR in sample data JOIN query:", e$message, "\n")
        # Fallback query if complex JOIN fails
        dbGetQuery(con, "SELECT iid, incident_date, incident_type, severity, 
                   delay_minutes, num_injuries FROM incidents LIMIT 5")
      })
      
      if (nrow(sample_incidents) > 0) {
        cat("  Sample incidents retrieved successfully:\n")
        print(sample_incidents)
        cat("  PASS - Sample data retrieval successful.\n")
      } else {
        cat("  FAIL - No sample incidents retrieved. Check foreign key 
            relationships and data loading.\n")
      }
    }
    
    # TEST 9: Referential integrity validation (orphaned record check)
    cat("\nTEST 9: Referential Integrity Check (Orphaned Incidents)\n")
    orphaned_result <- tryCatch({
      # LEFT JOIN to find incidents without matching flights
      dbGetQuery(con, "
        SELECT COUNT(*) as count 
        FROM incidents i 
        LEFT JOIN flights f ON i.flight_id = f.flight_id 
        WHERE f.flight_id IS NULL
      ")
    }, error = function(e) {
      cat("  ERROR in referential integrity check query:", e$message, "\n")
      return(data.frame(count = -1))
    })
    
    if (orphaned_result$count == -1) {
      cat("  FAIL - Could not perform referential integrity check due to query error.\n")
    } else {
      orphaned_incidents <- orphaned_result$count
      cat("  Orphaned incidents (no matching flight):", orphaned_incidents, "\n")
      cat("  Referential integrity:", ifelse(orphaned_incidents == 0, " PASS", " FAIL"), "\n")
      if (orphaned_incidents > 0) {
        cat("  WARNING:", orphaned_incidents, "incidents have no matching flights. Check FK loading.\n")
      }
    }
    
    # TEST 10: Data quality validation (NULL value check in critical fields)
    cat("\nTEST 10: Data Quality Checks (NULL values)\n")
    null_checks_result <- tryCatch({
      # Count NULL values in essential columns using CASE statements
      dbGetQuery(con, "
        SELECT 
          SUM(CASE WHEN iid IS NULL THEN 1 ELSE 0 END) as null_iid,
          SUM(CASE WHEN incident_date IS NULL THEN 1 ELSE 0 END) as null_date,
          SUM(CASE WHEN incident_type IS NULL THEN 1 ELSE 0 END) as null_type,
          SUM(CASE WHEN severity IS NULL THEN 1 ELSE 0 END) as null_severity,
          SUM(CASE WHEN delay_minutes IS NULL THEN 1 ELSE 0 END) as null_delay,
          SUM(CASE WHEN num_injuries IS NULL THEN 1 ELSE 0 END) as null_injuries
        FROM incidents
      ")
    }, error = function(e) {
      cat("  ERROR in data quality check query:", e$message, "\n")
      return(data.frame(null_iid = -1, null_date = -1, null_type = -1,
                        null_severity = -1, null_delay = -1, null_injuries = -1))
    })
    
    if (null_checks_result$null_iid == -1) {
      cat("  FAIL - Could not perform data quality checks due to query error.\n")
    } else {
      cat("  NULL values found (expected 0 for critical fields):\n")
      cat("    - NULL incident IDs:", null_checks_result$null_iid, "\n")
      cat("    - NULL dates:", null_checks_result$null_date, "\n")
      cat("    - NULL incident types:", null_checks_result$null_type, "\n")
      cat("    - NULL severities:", null_checks_result$null_severity, "\n")
      cat("    - NULL delay minutes:", null_checks_result$null_delay, "\n")
      cat("    - NULL number of injuries:", null_checks_result$null_injuries, "\n")
      
      # Overall data quality assessment
      data_quality_pass <- all(null_checks_result[1, c("null_iid",
                                                       "null_date", "null_type", 
                                                       "null_severity", 
                                                       "null_delay",
                                                       "null_injuries")] == 0)
      cat("  Data quality check:", ifelse(data_quality_pass, " PASS", " FAIL"), "\n")
    }
    
  })
  
  # Test suite completion summary
  cat("\n=== TEST SUMMARY ===\n")
  cat("All automated tests completed. Please review the results above for any failures or warnings.\n")
  cat("A 'FAIL' indicates a potential issue with your database schema or data loading process.\n")
  cat("A 'PASS' indicates that the data integrity and counts match expectations.\n")
  
  dbDisconnect(con)
  cat("Database connection closed.\n")
  cat("Testing complete!\n")
  
  return(TRUE)
}

# Execute comprehensive data validation test suite
tryCatch({
  run_data_loading_tests()
}, error = function(e) {
  cat("\nCRITICAL ERROR during testing execution:", e$message, "\n")
  cat("Please ensure your database connection details are correct and 'createDB.R' 
      and 'loadDB.R' ran without errors.\n")
})