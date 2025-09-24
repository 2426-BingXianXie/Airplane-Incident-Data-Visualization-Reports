# Enhanced Data Loading Script - Aircraft Incidents Analysis System
# Author: BingXian Xie | TianYou Lyu
# Semester: Summer1 2025

library(RMySQL)
library(DBI)
library(readr)
library(dplyr)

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

# Loads CSV data from URL with fallback to local file, performs data cleaning and standardization
# Converts European date format and handles missing values with appropriate defaults
load_csv_data <- function() {
  csv_url <- "https://s3.us-east-2.amazonaws.com/artificium.us/datasets/incidents.csv"
  
  cat("Loading data from URL:", csv_url, "\n")
  
  # Primary load from URL with local file fallback
  incidents_data <- tryCatch({
    read_csv(csv_url, col_types = cols(
      iid = col_character(), date = col_character(), flight.number = col_double(),
      airline = col_character(), aircraft = col_character(), dep.airport = col_character(),
      incident.type = col_character(), severity = col_character(), delay.mins = col_double(),
      num.injuries = col_double(), reported.by = col_character()
    ))
  }, error = function(e) {
    cat("Error loading from URL:", e$message, "\n")
    cat("Falling back to local file 'incidents.csv'...\n")
    read_csv("incidents.csv", col_types = cols(
      iid = col_character(), date = col_character(), flight.number = col_double(),
      airline = col_character(), aircraft = col_character(), dep.airport = col_character(),
      incident.type = col_character(), severity = col_character(), delay.mins = col_double(),
      num.injuries = col_double(), reported.by = col_character()
    ))
  })
  
  # Convert European date format (dd.mm.yyyy) to R Date objects
  incidents_data$date <- as.Date(incidents_data$date, format = "%d.%m.%Y")
  incidents_data$flight.number <- as.character(incidents_data$flight.number)
  
  # Data cleaning pipeline: standardize text fields, handle NAs, remove duplicates
  incidents_data <- incidents_data %>%
    filter(!is.na(iid), !is.na(date)) %>%
    mutate(
      airline = trimws(toupper(airline)),
      aircraft = trimws(aircraft),
      dep.airport = trimws(toupper(dep.airport)),
      incident.type = trimws(incident.type),
      severity = ifelse(is.na(severity) | severity == "", "Unknown", trimws(severity)),
      reported.by = ifelse(is.na(reported.by) | reported.by == "",
                           "Unknown", trimws(reported.by)),
      delay.mins = ifelse(is.na(delay.mins), 0, delay.mins),
      num.injuries = ifelse(is.na(num.injuries), 0, num.injuries)
    ) %>%
    distinct()
  
  cat("Loaded and cleaned", nrow(incidents_data), "incidents.\n")
  cat("Unique values in cleaned CSV:\n")
  cat("  - Airlines:", length(unique(incidents_data$airline)), "\n")
  cat("  - Airports:", length(unique(incidents_data$dep.airport)), "\n")
  cat("  - Aircraft:", length(unique(incidents_data$aircraft)), "\n")
  
  return(incidents_data)
}

# Clears all data from tables while preserving schema structure
# Resets auto-increment counters for clean data insertion
clear_database <- function() {
  con <- connect_to_db()
  
  cat("Clearing existing data from tables...\n")
  
  tryCatch({
    dbBegin(con)
    
    # Delete in reverse FK dependency order to avoid constraint violations
    dbExecute(con, "DELETE FROM incidents")
    dbExecute(con, "DELETE FROM flights")
    dbExecute(con, "DELETE FROM aircraft")
    dbExecute(con, "DELETE FROM airports")
    dbExecute(con, "DELETE FROM airlines")
    
    # Reset auto-increment counters to start fresh
    dbExecute(con, "ALTER TABLE incidents AUTO_INCREMENT = 1")
    dbExecute(con, "ALTER TABLE flights AUTO_INCREMENT = 1")
    dbExecute(con, "ALTER TABLE aircraft AUTO_INCREMENT = 1")
    dbExecute(con, "ALTER TABLE airports AUTO_INCREMENT = 1")
    dbExecute(con, "ALTER TABLE airlines AUTO_INCREMENT = 1")
    
    dbCommit(con)
    cat("Database cleared successfully (data removed, schema intact)!\n")
  }, error = function(e) {
    dbRollback(con)
    cat("Error clearing database:", e$message, "\n")
    stop(e)
  }, finally = {
    dbDisconnect(con)
  })
}

# Populates lookup tables (Airlines, Airports, Aircraft) with unique values from CSV
# Uses batch INSERT IGNORE for efficiency and to handle potential duplicates
populate_lookup_tables <- function(incidents_data) {
  con <- connect_to_db()
  
  tryCatch({
    dbBegin(con)
    
    # Extract and clean unique values for each lookup table
    unique_airlines <- sort(unique(incidents_data$airline))
    unique_airports <- sort(unique(incidents_data$dep.airport))
    unique_aircraft <- sort(unique(incidents_data$aircraft))
    
    # Filter out NAs and empty strings
    unique_airlines <- unique_airlines[!is.na(unique_airlines) & unique_airlines != ""]
    unique_airports <- unique_airports[!is.na(unique_airports) & unique_airports != ""]
    unique_aircraft <- unique_aircraft[!is.na(unique_aircraft) & unique_aircraft != ""]
    
    cat("Inserting lookup table data...\n")
    cat("  Airlines to insert:", length(unique_airlines), "\n")
    cat("  Airports to insert:", length(unique_airports), "\n")
    cat("  Aircraft to insert:", length(unique_aircraft), "\n")
    
    # Batch insert airlines with quote escaping for SQL safety
    if (length(unique_airlines) > 0) {
      airline_values <- paste0("('", gsub("'", "''", unique_airlines), "')", collapse = ", ")
      airline_sql <- paste("INSERT IGNORE INTO airlines (airline_name) VALUES", airline_values)
      dbExecute(con, airline_sql)
      cat("  Inserted/Ignored", length(unique_airlines), "airlines.\n")
    }
    
    # Batch insert airports
    if (length(unique_airports) > 0) {
      airport_values <- paste0("('", gsub("'", "''", unique_airports), "')", collapse = ", ")
      airport_sql <- paste("INSERT IGNORE INTO airports (airport_code) VALUES", airport_values)
      dbExecute(con, airport_sql)
      cat("  Inserted/Ignored", length(unique_airports), "airports.\n")
    }
    
    # Batch insert aircraft
    if (length(unique_aircraft) > 0) {
      aircraft_values <- paste0("('", gsub("'", "''", unique_aircraft), "')", collapse = ", ")
      aircraft_sql <- paste("INSERT IGNORE INTO aircraft (aircraft_model) VALUES", aircraft_values)
      dbExecute(con, aircraft_sql)
      cat("  Inserted/Ignored", length(unique_aircraft), "aircraft.\n")
    }
    
    dbCommit(con)
    cat("Lookup tables populated successfully!\n")
    
  }, error = function(e) {
    dbRollback(con)
    cat("Error populating lookup tables:", e$message, "\n")
    stop(e)
  }, finally = {
    dbDisconnect(con)
  })
}

# Validates that lookup table counts match CSV unique values
# Provides detailed mismatch reporting for troubleshooting
verify_lookup_tables <- function(incidents_data) {
  con <- connect_to_db()
  cat("\n=== LOOKUP TABLE VERIFICATION ===\n")
  
  # Get counts from database
  db_airlines <- dbGetQuery(con, "SELECT COUNT(*) as count FROM airlines")$count
  db_airports <- dbGetQuery(con, "SELECT COUNT(*) as count FROM airports")$count
  db_aircraft <- dbGetQuery(con, "SELECT COUNT(*) as count FROM aircraft")$count
  
  # Calculate expected counts from CSV
  csv_airlines <- length(unique(incidents_data$airline[!is.na(incidents_data$airline) 
                                                       & incidents_data$airline != ""]))
  csv_airports <- length(unique(incidents_data$dep.airport[!is.na(incidents_data$dep.airport)
                                                           & incidents_data$dep.airport != ""]))
  csv_aircraft <- length(unique(incidents_data$aircraft[!is.na(incidents_data$aircraft) 
                                                        & incidents_data$aircraft != ""]))
  
  cat("  Airlines - CSV:", csv_airlines, "DB:", db_airlines, 
      ifelse(csv_airlines == db_airlines, " PASS", " FAIL"), "\n")
  cat("  Airports - CSV:", csv_airports, "DB:", db_airports, 
      ifelse(csv_airports == db_airports, " PASS", " FAIL"), "\n")
  cat("  Aircraft - CSV:", csv_aircraft, "DB:", db_aircraft, 
      ifelse(csv_aircraft == db_aircraft, " PASS", " FAIL"), "\n")
  
  # Report detailed mismatches for airlines if counts don't match
  if (csv_airlines != db_airlines) {
    cat("  WARNING: Airline counts don't match.\n")
    csv_airline_list <- sort(unique(incidents_data$airline[!is.na(incidents_data$airline) 
                                                           & incidents_data$airline != ""]))
    db_airline_list <- sort(dbGetQuery(con, "SELECT airline_name FROM airlines")$airline_name)
    cat("    Extra in DB:", paste(setdiff(db_airline_list, csv_airline_list),
                                  collapse = ", "), "\n")
    cat("    Missing in DB:", paste(setdiff(csv_airline_list, db_airline_list),
                                    collapse = ", "), "\n")
  }
  
  dbDisconnect(con)
}

# Populates main tables (Flights, Incidents) using optimized batch processing
# Resolves foreign key relationships and handles large datasets efficiently
populate_main_tables <- function(incidents_data) {
  con <- connect_to_db()
  
  # Build lookup maps for O(1) foreign key resolution
  airlines_map <- dbGetQuery(con, "SELECT airline_id, airline_name FROM airlines")
  airports_map <- dbGetQuery(con, "SELECT airport_id, airport_code FROM airports")
  aircraft_map <- dbGetQuery(con, "SELECT aircraft_id, aircraft_model FROM aircraft")
  
  airlines_lookup <- setNames(airlines_map$airline_id, airlines_map$airline_name)
  airports_lookup <- setNames(airports_map$airport_id, airports_map$airport_code)
  aircraft_lookup <- setNames(aircraft_map$aircraft_id, aircraft_map$aircraft_model)
  
  tryCatch({
    dbBegin(con)
    
    cat("Processing incidents with optimized batch loading...\n")
    
    batch_size <- 500  # Optimal balance between memory usage and performance
    n_rows <- nrow(incidents_data)
    total_flights_inserted <- 0
    total_incidents_inserted <- 0
    
    # Process data in batches to manage memory and transaction size
    for (i in seq(1, n_rows, batch_size)) {
      end_idx <- min(i + batch_size - 1, n_rows)
      batch_data <- incidents_data[i:end_idx, ]
      
      # Map CSV values to foreign key IDs using pre-built lookup vectors
      batch_prepared <- batch_data %>%
        mutate(
          airline_id = airlines_lookup[airline],
          airport_id = airports_lookup[dep.airport],
          aircraft_id = aircraft_lookup[aircraft]
        ) %>%
        filter(!is.na(airline_id) & !is.na(airport_id) & !is.na(aircraft_id))
      
      if (nrow(batch_prepared) == 0) {
        cat("  Skipping batch", i, "- no valid foreign key matches after lookup.\n")
        next
      }
      
      # Extract unique flight combinations to avoid duplicates
      unique_flights <- batch_prepared %>%
        select(flight.number, airline_id, aircraft_id, airport_id) %>%
        distinct()
      
      # Batch insert flights using INSERT IGNORE to handle duplicates
      if (nrow(unique_flights) > 0) {
        flight_values <- paste0(
          sprintf("('%s', %d, %d, %d)",
                  gsub("'", "''", unique_flights$flight.number),
                  unique_flights$airline_id,
                  unique_flights$aircraft_id,
                  unique_flights$airport_id),
          collapse = ", "
        )
        
        flight_batch_sql <- paste(
          "INSERT IGNORE INTO flights (flight_number, airline_id, aircraft_id, 
          departure_airport_id) VALUES",
          flight_values
        )
        
        result <- dbExecute(con, flight_batch_sql)
        total_flights_inserted <- total_flights_inserted + result
      }
      
      # Retrieve flight_ids for current batch using compound WHERE conditions
      flight_lookup_conditions <- paste0(
        sprintf("(flight_number = '%s' AND airline_id = %d AND aircraft_id = %d AND departure_airport_id = %d)",
                gsub("'", "''", batch_prepared$flight.number),
                batch_prepared$airline_id,
                batch_prepared$aircraft_id,
                batch_prepared$airport_id),
        collapse = " OR "
      )
      
      if (flight_lookup_conditions == "") {
        cat("  Skipping flight ID lookup for batch", i, "- no valid conditions.\n")
        next
      }
      
      flight_lookup_sql <- sprintf(
        "SELECT flight_id, flight_number, airline_id, aircraft_id, 
        departure_airport_id FROM flights WHERE %s",
        flight_lookup_conditions
      )
      
      flight_ids_from_db <- dbGetQuery(con, flight_lookup_sql)
      
      # Join incident data with retrieved flight_ids
      batch_with_flight_ids <- batch_prepared %>%
        left_join(flight_ids_from_db, 
                  by = c("flight.number" = "flight_number", 
                         "airline_id" = "airline_id",
                         "aircraft_id" = "aircraft_id", 
                         "airport_id" = "departure_airport_id")) %>%
        filter(!is.na(flight_id))
      
      # Batch insert incidents with proper data type conversion
      if (nrow(batch_with_flight_ids) > 0) {
        incident_values <- paste0(
          sprintf("('%s', %d, '%s', '%s', '%s', %d, %d, '%s')",
                  gsub("'", "''", batch_with_flight_ids$iid),
                  batch_with_flight_ids$flight_id,
                  as.character(batch_with_flight_ids$date),
                  gsub("'", "''", batch_with_flight_ids$incident.type),
                  gsub("'", "''", batch_with_flight_ids$severity),
                  as.integer(batch_with_flight_ids$delay.mins),
                  as.integer(batch_with_flight_ids$num.injuries),
                  gsub("'", "''", batch_with_flight_ids$reported.by)),
          collapse = ", "
        )
        
        incident_batch_sql <- paste(
          "INSERT IGNORE INTO incidents (iid, flight_id, incident_date, 
          incident_type, severity, delay_minutes, num_injuries, 
          reported_by) VALUES",
          incident_values
        )
        
        result <- dbExecute(con, incident_batch_sql)
        total_incidents_inserted <- total_incidents_inserted + result
      }
      
      # Progress reporting every 1000 rows
      if (i %% 1000 == 1) {
        cat("  Progress: Processed", end_idx, "of", n_rows, "rows.\n")
      }
    }
    
    dbCommit(con)
    cat("OPTIMIZED BATCH LOADING COMPLETE!\n")
    cat("  Total new flights inserted:", total_flights_inserted, "\n")
    cat("  Total new incidents inserted:", total_incidents_inserted, "\n")
    
  }, error = function(e) {
    dbRollback(con)
    cat("Error in optimized batch loading:", e$message, "\n")
    stop(e)
  }, finally = {
    dbDisconnect(con)
  })
}

# Main orchestration function executing the complete data loading pipeline
main <- function() {
  cat("Starting ENHANCED data loading process...\n")
  
  cat("\nStep 1: Loading and cleaning CSV data...\n")
  incidents_data <- load_csv_data()
  
  cat("\nStep 2: Clearing existing database data...\n")
  clear_database()
  
  cat("\nStep 3: Populating lookup tables...\n")
  populate_lookup_tables(incidents_data)
  
  cat("\nStep 4: Verifying lookup tables...\n")
  verify_lookup_tables(incidents_data)
  
  cat("\nStep 5: Populating main tables (Flights and Incidents)...\n")
  populate_main_tables(incidents_data)
  
  cat("\nData loading complete!\n")
  
  # Final verification with record counts
  con <- connect_to_db()
  flight_count <- dbGetQuery(con, "SELECT COUNT(*) as count FROM flights")$count
  incident_count <- dbGetQuery(con, "SELECT COUNT(*) as count FROM incidents")$count
  dbDisconnect(con)
  
  cat("Final record counts in database:\n")
  cat("  - Total flights:", flight_count, "\n")
  cat("  - Total incidents:", incident_count, "\n")
}

# Execute the data loading pipeline
main()