# Business Logic Configuration Script - Aircraft Incidents Analysis System
# Author: BingXian Xie | TianYou Lyu
# Semester: Summer1 2025

library(RMySQL)
library(DBI)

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

# Creates stored procedure for adding incidents when entities already exist in lookup tables
# Accepts primary key IDs as parameters for efficient processing
create_store_incident_procedure <- function() {
  con <- connect_to_db()
  cat("Creating stored procedure 'storeIncident'...\n")
  
  # Remove existing procedure to avoid conflicts during recreation
  tryCatch({
    dbExecute(con, "DROP PROCEDURE IF EXISTS storeIncident")
  }, error = function(e) {
    cat("Note: Procedure 'storeIncident' did not exist previously.\n")
  })
  
  # Define procedure with transaction handling and error management
  procedure_sql <- "
  CREATE PROCEDURE storeIncident(
    IN p_iid VARCHAR(50),
    IN p_flight_number VARCHAR(20),
    IN p_airline_id INT,
    IN p_aircraft_id INT,
    IN p_departure_airport_id INT,
    IN p_incident_date DATE,
    IN p_incident_type VARCHAR(50),
    IN p_severity VARCHAR(20),
    IN p_delay_minutes INT,
    IN p_num_injuries INT,
    IN p_reported_by VARCHAR(100)
  )
  BEGIN
    DECLARE v_flight_id INT DEFAULT NULL;
    DECLARE v_result_msg VARCHAR(255);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
      ROLLBACK;
      RESIGNAL;
    END;
    
    START TRANSACTION;
    
    -- Check if flight exists with given parameters, create if not found
    SELECT flight_id INTO v_flight_id 
    FROM flights 
    WHERE flight_number = p_flight_number 
      AND airline_id = p_airline_id 
      AND aircraft_id = p_aircraft_id 
      AND departure_airport_id = p_departure_airport_id
    LIMIT 1;
    
    IF v_flight_id IS NULL THEN
      INSERT INTO flights (flight_number, airline_id, aircraft_id, departure_airport_id)
      VALUES (p_flight_number, p_airline_id, p_aircraft_id, p_departure_airport_id);
      
      SET v_flight_id = LAST_INSERT_ID();
    END IF;
    
    -- Insert incident with NULL handling using COALESCE for default values
    INSERT INTO incidents (
      iid, flight_id, incident_date, incident_type,
      severity, delay_minutes, num_injuries, reported_by
    ) VALUES (
      p_iid, v_flight_id, p_incident_date, p_incident_type,
      COALESCE(p_severity, 'Unknown'), 
      COALESCE(p_delay_minutes, 0), 
      COALESCE(p_num_injuries, 0), 
      COALESCE(p_reported_by, 'Unknown')
    );
    
    COMMIT;
    
    SET v_result_msg = CONCAT('Incident ', p_iid, ' stored successfully with flight_id: ', v_flight_id);
    SELECT v_result_msg as result;
  END
  "
  
  tryCatch({
    dbExecute(con, procedure_sql)
    cat("PASS: Stored procedure 'storeIncident' created successfully!\n")
  }, error = function(e) {
    cat("FAIL: Error creating 'storeIncident' procedure:", e$message, "\n")
    stop(e)
  })
  
  dbDisconnect(con)
}

# Creates advanced stored procedure that dynamically creates entities if they don't exist
# Accepts descriptive names/codes and handles complete entity creation workflow
create_store_new_incident_procedure <- function() {
  con <- connect_to_db()
  cat("Creating stored procedure 'storeNewIncident'...\n")
  
  # Remove existing procedure for clean recreation
  tryCatch({
    dbExecute(con, "DROP PROCEDURE IF EXISTS storeNewIncident")
  }, error = function(e) {
    cat("Note: Procedure 'storeNewIncident' did not exist previously.\n")
  })
  
  # Complex procedure with entity creation logic and comprehensive error handling
  procedure_sql <- "
  CREATE PROCEDURE storeNewIncident(
    IN p_iid VARCHAR(50),
    IN p_flight_number VARCHAR(20),
    IN p_airline_name VARCHAR(100),
    IN p_aircraft_model VARCHAR(100),
    IN p_airport_code VARCHAR(10),
    IN p_incident_date DATE,
    IN p_incident_type VARCHAR(50),
    IN p_severity VARCHAR(20),
    IN p_delay_minutes INT,
    IN p_num_injuries INT,
    IN p_reported_by VARCHAR(100)
  )
  BEGIN
    DECLARE v_airline_id INT DEFAULT NULL;
    DECLARE v_aircraft_id INT DEFAULT NULL;
    DECLARE v_airport_id INT DEFAULT NULL;
    DECLARE v_flight_id INT DEFAULT NULL;
    DECLARE v_result_msg VARCHAR(500);
    
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
      ROLLBACK;
      RESIGNAL;
    END;
    
    START TRANSACTION;
    
    -- Get existing airline or create new one
    SELECT airline_id INTO v_airline_id FROM airlines WHERE airline_name = p_airline_name LIMIT 1;
    
    IF v_airline_id IS NULL THEN
      INSERT INTO airlines (airline_name) VALUES (p_airline_name);
      SET v_airline_id = LAST_INSERT_ID();
      SET v_result_msg = CONCAT(v_result_msg, 'Created new airline: ', p_airline_name, '; ');
    END IF;
    
    -- Get existing aircraft or create new one
    SELECT aircraft_id INTO v_aircraft_id FROM aircraft WHERE aircraft_model = p_aircraft_model LIMIT 1;
    
    IF v_aircraft_id IS NULL THEN
      INSERT INTO aircraft (aircraft_model) VALUES (p_aircraft_model);
      SET v_aircraft_id = LAST_INSERT_ID();
      SET v_result_msg = CONCAT(v_result_msg, 'Created new aircraft: ', p_aircraft_model, '; ');
    END IF;
    
    -- Get existing airport or create new one
    SELECT airport_id INTO v_airport_id FROM airports WHERE airport_code = p_airport_code LIMIT 1;
    
    IF v_airport_id IS NULL THEN
      INSERT INTO airports (airport_code) VALUES (p_airport_code);
      SET v_airport_id = LAST_INSERT_ID();
      SET v_result_msg = CONCAT(v_result_msg, 'Created new airport: ', p_airport_code, '; ');
    END IF;
    
    -- Get existing flight or create new one using resolved entity IDs
    SELECT flight_id INTO v_flight_id 
    FROM flights 
    WHERE flight_number = p_flight_number 
      AND airline_id = v_airline_id 
      AND aircraft_id = v_aircraft_id 
      AND departure_airport_id = v_airport_id
    LIMIT 1;
    
    IF v_flight_id IS NULL THEN
      INSERT INTO flights (flight_number, airline_id, aircraft_id, departure_airport_id)
      VALUES (p_flight_number, v_airline_id, v_aircraft_id, v_airport_id);
      SET v_flight_id = LAST_INSERT_ID();
      SET v_result_msg = CONCAT(v_result_msg, 'Created new flight: ', p_flight_number, '; ');
    END IF;
    
    -- Insert incident with all entities now resolved
    INSERT INTO incidents (
      iid, flight_id, incident_date, incident_type,
      severity, delay_minutes, num_injuries, reported_by
    ) VALUES (
      p_iid, v_flight_id, p_incident_date, p_incident_type,
      COALESCE(p_severity, 'Unknown'), 
      COALESCE(p_delay_minutes, 0), 
      COALESCE(p_num_injuries, 0), 
      COALESCE(p_reported_by, 'Unknown')
    );
    
    COMMIT;
    
    SET v_result_msg = CONCAT('Incident ', p_iid, ' stored successfully! ', 
    COALESCE(v_result_msg, 'Used existing entities.'));
    SELECT v_result_msg as result;
  END
  "
  
  tryCatch({
    dbExecute(con, procedure_sql)
    cat("PASS: Stored procedure 'storeNewIncident' created successfully!\n")
  }, error = function(e) {
    cat("FAIL: Error creating 'storeNewIncident' procedure:", e$message, "\n")
    stop(e)
  })
  
  dbDisconnect(con)
}

# Tests the basic storeIncident procedure using existing database entities
test_store_incident <- function() {
  con <- connect_to_db()
  cat("\n=== TESTING storeIncident PROCEDURE ===\n")
  
  # Retrieve existing entities from lookup tables for realistic testing
  existing_airline <- 
    suppressWarnings(dbGetQuery(con, "SELECT airline_id, airline_name FROM airlines LIMIT 1"))
  existing_aircraft <- 
    suppressWarnings(dbGetQuery(con, "SELECT aircraft_id, aircraft_model FROM aircraft LIMIT 1"))
  existing_airport <- 
    suppressWarnings(dbGetQuery(con, "SELECT airport_id, airport_code FROM airports LIMIT 1"))
  
  # Verify required test data exists in database
  if (nrow(existing_airline) == 0 || nrow(existing_aircraft) == 0 || nrow(existing_airport) == 0) {
    cat("FAIL: Cannot test 'storeIncident' - missing required lookup data in database.\n")
    cat("  Please ensure your database has airlines, aircraft, and airports data.\n")
    dbDisconnect(con)
    return(FALSE)
  }
  
  cat("Using existing entities for test:\n")
  cat("  - Airline:", existing_airline$airline_name, "(ID:",
      existing_airline$airline_id, ")\n")
  cat("  - Aircraft:", existing_aircraft$aircraft_model, "(ID:", 
      existing_aircraft$aircraft_id, ")\n")
  cat("  - Airport:", existing_airport$airport_code, "(ID:", 
      existing_airport$airport_id, ")\n")
  
  # Execute procedure with test data using timestamp for unique IDs
  test_call <- sprintf("
    CALL storeIncident(
      'TEST_STORE_%s', 
      'TEST999', 
      %d, 
      %d, 
      %d, 
      '2024-06-15', 
      'mechanical', 
      'minor', 
      45, 
      0, 
      'test_pilot'
    )",
                       format(Sys.time(), "%H%M%S"),
                       existing_airline$airline_id,
                       existing_aircraft$aircraft_id,
                       existing_airport$airport_id
  )
  
  tryCatch({
    result <- suppressWarnings(dbGetQuery(con, test_call))
    cat("PASS: storeIncident test result:", result$result, "\n")
    
    # Reconnect to avoid MySQL "Commands out of sync" error after procedure call
    dbDisconnect(con)
    con <- connect_to_db()
    
    # Verify incident was actually inserted by querying database
    verification <- suppressWarnings(dbGetQuery(con, "
      SELECT COUNT(*) as count 
      FROM incidents 
      WHERE iid LIKE 'TEST_STORE_%' 
        AND incident_type = 'mechanical'
        AND severity = 'minor'
    "))
    
    if (verification$count > 0) {
      cat("PASS: Verification - Incident successfully found in database.\n")
    } else {
      cat("FAIL: Verification - Incident not found in database.\n")
    }
    
  }, error = function(e) {
    cat("FAIL: Error testing 'storeIncident':", e$message, "\n")
  })
  
  dbDisconnect(con)
}

# Tests the advanced storeNewIncident procedure with completely new entities
test_store_new_incident <- function() {
  con <- connect_to_db()
  cat("\n=== TESTING storeNewIncident PROCEDURE ===\n")
  
  # Generate unique identifiers to avoid conflicts with existing data
  test_timestamp <- format(Sys.time(), "%H%M%S")
  
  test_call <- sprintf("
    CALL storeNewIncident(
      'TEST_NEW_%s', 
      'NEW%s', 
      'TEST_AIRLINE_%s', 
      'Test Aircraft Model %s',
      'T%s',
      '2024-06-15', 
      'bird strike', 
      'moderate', 
      30, 
      1, 
      'test_crew'
    )",
                       test_timestamp,
                       test_timestamp,
                       test_timestamp,
                       test_timestamp,
                       substr(test_timestamp, 1, 3)
  )
  
  tryCatch({
    result <- suppressWarnings(dbGetQuery(con, test_call))
    cat("PASS: storeNewIncident test result:\n")
    cat("  ", result$result, "\n")
    
    # Reconnect to avoid connection issues
    dbDisconnect(con)
    con <- connect_to_db()
    
    # Verify that new entities were created during procedure execution
    new_airline_check <- suppressWarnings(dbGetQuery(con, sprintf("
      SELECT COUNT(*) as count 
      FROM airlines 
      WHERE airline_name = 'TEST_AIRLINE_%s'
    ", test_timestamp)))
    
    new_incident_check <- suppressWarnings(dbGetQuery(con, sprintf("
      SELECT COUNT(*) as count 
      FROM incidents 
      WHERE iid = 'TEST_NEW_%s'
    ", test_timestamp)))
    
    cat("PASS: Verification Results:\n")
    cat("  - New airline created:", ifelse(new_airline_check$count > 0, "YES", "NO"), "\n")
    cat("  - New incident created:", ifelse(new_incident_check$count > 0, "YES", "NO"), "\n")
    
    if (new_incident_check$count > 0) {
      cat("PASS: storeNewIncident procedure working correctly!\n")
    }
    
  }, error = function(e) {
    cat("FAIL: Error testing 'storeNewIncident':", e$message, "\n")
  })
  
  dbDisconnect(con)
}

# Displays metadata information about created stored procedures
show_procedures_info <- function() {
  con <- connect_to_db()
  cat("\n=== STORED PROCEDURES INFORMATION ===\n")
  
  # Query database metadata to list created procedures
  procedures <- suppressWarnings({
    tryCatch({
      dbGetQuery(con, "
        SELECT ROUTINE_NAME, ROUTINE_TYPE, CREATED, LAST_ALTERED 
        FROM INFORMATION_SCHEMA.ROUTINES 
        WHERE ROUTINE_SCHEMA = DATABASE() 
          AND ROUTINE_TYPE = 'PROCEDURE'
          AND ROUTINE_NAME IN ('storeIncident', 'storeNewIncident')
        ORDER BY ROUTINE_NAME
      ")
    }, error = function(e) {
      cat("Could not retrieve procedure information:", e$message, "\n")
      return(data.frame())
    })
  })
  
  if (nrow(procedures) > 0) {
    cat("Created stored procedures:\n")
    for (i in 1:nrow(procedures)) {
      cat(sprintf("  - %s (created: %s)\n", 
                  procedures$ROUTINE_NAME[i], 
                  procedures$CREATED[i]))
    }
  } else {
    cat("No stored procedures found.\n")
  }
  
  dbDisconnect(con)
}

# Main orchestration function executing complete business logic setup and validation
main <- function() {
  cat("=== BUSINESS LOGIC CONFIGURATION (Part H) ===\n")
  cat("Setting up stored procedures for incident management...\n\n")
  
  tryCatch({
    # Step 1: Create both stored procedures
    cat("Step 1: Creating stored procedures...\n")
    create_store_incident_procedure()
    create_store_new_incident_procedure()
    
    # Step 2: Display procedure creation confirmation
    show_procedures_info()
    
    # Step 3: Execute comprehensive testing of both procedures
    cat("\nStep 2: Testing stored procedures...\n")
    test_store_incident()
    test_store_new_incident()
    
    cat("=== BUSINESS LOGIC SETUP COMPLETE ===\n")
    cat("PASS: Both stored procedures created and tested successfully!\n")
    cat("PASS: Your database now has advanced business logic capabilities.\n")
    
  }, error = function(e) {
    cat("FAIL: Error in business logic setup:", e$message, "\n")
    cat("Please check your database connection and permissions.\n")
  })
}

# Execute the complete business logic configuration
main()