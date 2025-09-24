# Database Creation Script - Aircraft Incidents Analysis System
# Creates normalized 3NF database schema with proper constraints and relationships
# Author: BingXian Xie | TianYou Lyu
# Course: CS3200 - Database Design
# Semester: Summer1 2025

# Load required libraries for MySQL database connectivity
library(RMySQL)
library(DBI)

# Establish secure connection to Aiven cloud MySQL database
# Returns active database connection object for subsequent operations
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

# Create complete normalized database schema following 3NF design principles
# Implements lookup tables (Airlines, Airports, Aircraft), operational table (Flights),
# and fact table (Incidents) with proper foreign key relationships
create_database_schema <- function() {
  con <- connect_to_db()
  
  # Create Airlines lookup table - stores unique airline information
  # Prevents airline data redundancy across multiple incidents
  airlines_sql <- "
  CREATE TABLE IF NOT EXISTS airlines (
    airline_id INT AUTO_INCREMENT PRIMARY KEY,
    airline_name VARCHAR(100) NOT NULL UNIQUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
  )"
  
  # Create Airports lookup table - stores unique airport information
  # Centralizes airport data to eliminate duplication
  airports_sql <- "
  CREATE TABLE IF NOT EXISTS airports (
    airport_id INT AUTO_INCREMENT PRIMARY KEY,
    airport_code VARCHAR(10) NOT NULL UNIQUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
  )"
  
  # Create Aircraft lookup table - stores unique aircraft model information
  # Includes index on aircraft_model for faster search operations
  aircraft_sql <- "
  CREATE TABLE IF NOT EXISTS aircraft (
    aircraft_id INT AUTO_INCREMENT PRIMARY KEY,
    aircraft_model VARCHAR(100) NOT NULL UNIQUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_aircraft_model (aircraft_model)
  )"
  
  # Create Flights operational table - represents unique flight operations
  # Links airlines, aircraft, and airports through foreign key relationships
  # Unique constraint prevents duplicate flight combinations
  flights_sql <- "
  CREATE TABLE IF NOT EXISTS flights (
    flight_id INT AUTO_INCREMENT PRIMARY KEY,
    flight_number VARCHAR(20) NOT NULL,
    airline_id INT NOT NULL,
    aircraft_id INT NOT NULL,
    departure_airport_id INT NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (airline_id) REFERENCES airlines(airline_id) ON DELETE CASCADE,
    FOREIGN KEY (aircraft_id) REFERENCES aircraft(aircraft_id) ON DELETE CASCADE,
    FOREIGN KEY (departure_airport_id) REFERENCES airports(airport_id) ON DELETE CASCADE,
    INDEX idx_flight_number (flight_number),
    INDEX idx_airline (airline_id),
    UNIQUE KEY unique_flight (flight_number, airline_id, aircraft_id, departure_airport_id)
  )"
  
  # Create Incidents fact table - stores all incident-specific information
  # References flights through foreign key to maintain data normalization
  # Includes indexes on frequently queried columns for performance
  incidents_sql <- "
  CREATE TABLE IF NOT EXISTS incidents (
    incident_id INT AUTO_INCREMENT PRIMARY KEY,
    iid VARCHAR(50) NOT NULL UNIQUE,
    flight_id INT NOT NULL,
    incident_date DATE NOT NULL,
    incident_type VARCHAR(50) NOT NULL,
    severity VARCHAR(20) NOT NULL DEFAULT 'Unknown',
    delay_minutes INT DEFAULT 0,
    num_injuries INT DEFAULT 0,
    reported_by VARCHAR(100),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (flight_id) REFERENCES flights(flight_id) ON DELETE CASCADE,
    INDEX idx_incident_date (incident_date),
    INDEX idx_incident_type (incident_type),
    INDEX idx_severity (severity)
  )"
  
  # Execute table creation statements with comprehensive error handling
  # Creates tables in dependency order: lookup tables first, then referencing tables
  tryCatch({
    dbExecute(con, airlines_sql)
    cat("  Created 'airlines' table.\n")
    
    dbExecute(con, airports_sql)
    cat("  Created 'airports' table.\n")
    
    dbExecute(con, aircraft_sql)
    cat("  Created 'aircraft' table.\n")
    
    dbExecute(con, flights_sql)
    cat("  Created 'flights' table.\n")
    
    dbExecute(con, incidents_sql)
    cat("  Created 'incidents' table.\n")
    
    cat("Database schema created successfully!\n")
  }, error = function(e) {
    cat("Error creating schema:", e$message, "\n")
  }, finally = {
    # Ensure database connection is closed
    dbDisconnect(con)
  })
}

# Execute schema creation process
create_database_schema()