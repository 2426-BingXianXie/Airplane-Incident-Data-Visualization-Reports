# Aircraft Incidents Analysis System

A comprehensive database system for analyzing aircraft safety incidents with normalized 3NF schema, R-based ETL pipeline, and advanced stored procedures for incident management. Built as part of CS3200 Database Design coursework at Northeastern University.

**Authors**: BingXian Xie | TianYou Lyu  
**Course**: CS3200 - Database Design  
**Semester**: Summer 1 2025

## Overview

This project implements an enterprise-grade database solution for managing and analyzing aircraft incident data. The system features a fully normalized database schema, optimized batch processing for large datasets, comprehensive data validation, and business logic encapsulation through MySQL stored procedures.

### Key Features

- **Normalized 3NF Database Schema** - Eliminates data redundancy through proper table relationships
- **Optimized ETL Pipeline** - R-based data loading with batch processing (500 records/batch)
- **Advanced Stored Procedures** - Dynamic entity creation and transaction management
- **Comprehensive Testing Suite** - 10 automated validation tests ensuring data integrity
- **Cloud Deployment** - Hosted on Aiven MySQL infrastructure with SSL security
- **Efficient Foreign Key Resolution** - O(1) lookup performance using hash maps

---

## System Architecture

### Database Schema (3NF)

The system implements five interconnected tables following Third Normal Form:

#### Lookup Tables (Dimension Tables)
- **Airlines** - Unique airline information (airline_id, airline_name)
- **Airports** - Airport codes and metadata (airport_id, airport_code)
- **Aircraft** - Aircraft model specifications (aircraft_id, aircraft_model)

#### Operational Table
- **Flights** - Flight operations linking airlines, aircraft, and airports
  - Composite unique constraint prevents duplicate flight combinations
  - Foreign keys to Airlines, Aircraft, and Airports tables

#### Fact Table
- **Incidents** - Detailed incident records with severity, delays, injuries
  - Foreign key to Flights table
  - Indexed on date, type, and severity for query optimization

### Entity-Relationship Model

```
Airlines (1) ──< (M) Flights (M) >── (1) Aircraft
                      ↑
                      │ (M)
                      │
                   Airports (1)
                      
Flights (1) ──< (M) Incidents
```

---

## Technology Stack

### Database & Cloud Infrastructure
- **MySQL 8.0+** - Relational database management system
- **Aiven Cloud Platform** - Managed MySQL hosting with SSL
- **3NF Design** - Third Normal Form schema normalization

### Data Processing & ETL
- **R 4.0+** - Statistical computing and ETL orchestration
- **RMySQL** - Database connectivity and query execution
- **DBI** - Database interface abstraction
- **readr** - High-performance CSV parsing
- **dplyr** - Data transformation and manipulation

### Business Logic
- **MySQL Stored Procedures** - Encapsulated business logic with transaction management
- **SQL Triggers & Constraints** - Data integrity enforcement

---

## Project Structure

```
aircraft-incidents-system/
├── createDB.PractI.Xie(Lyu)B(T).R          # Schema creation script
├── deleteDB.PractI.Xie(Lyu)B(T).R          # Schema deletion script
├── loadDB.PractI.Xie(Lyu)B(T).R            # ETL data loading pipeline
├── testDBLoading.PractI.Xie(Lyu)B(T).R     # Data validation test suite
├── configBusinessLogic.PractI.Xie(Lyu)B(T).R  # Stored procedures
└── README.md                                # Project documentation
```

---

## Installation & Setup

### Prerequisites

- R (version 4.0 or higher)
- RStudio (recommended)
- Required R packages:
  ```r
  install.packages(c("RMySQL", "DBI", "readr", "dplyr", "curl"))
  ```

### Database Configuration

**Note**: The scripts are pre-configured with Aiven cloud database credentials. For production use, update connection parameters in each script:

```r
connect_to_db <- function() {
  con <- dbConnect(RMySQL::MySQL(),
                   host = "your-host.aivencloud.com",
                   port = 28046,
                   username = "your-username",
                   password = "your-password",
                   dbname = "your-database",
                   ssl.key = TRUE)
  return(con)
}
```

---

## Usage Guide

### 1. Create Database Schema

Creates all tables with proper constraints and indexes:

```r
source("createDB.PractI.Xie(Lyu)B(T).R")
```

**Output**:
- Airlines table created
- Airports table created  
- Aircraft table created
- Flights table created
- Incidents table created

### 2. Load Data

Executes complete ETL pipeline with CSV data:

```r
source("loadDB.PractI.Xie(Lyu)B(T).R")
```

**ETL Process**:
1. **Data Acquisition** - Loads CSV from AWS S3 with local fallback
2. **Data Cleaning** - Date format conversion, NULL handling, deduplication
3. **Database Preparation** - Clears existing data, resets auto-increments
4. **Lookup Table Population** - Batch inserts unique airlines, airports, aircraft
5. **Main Table Population** - Optimized batch processing with FK resolution
6. **Verification** - Final record counts and data integrity checks

**Performance**: Processes 10,000+ records with optimized batch operations

### 3. Validate Data Integrity

Runs comprehensive test suite (10 automated tests):

```r
source("testDBLoading.PractI.Xie(Lyu)B(T).R")
```

### 4. Configure Business Logic

Creates stored procedures for incident management:

```r
source("configBusinessLogic.PractI.Xie(Lyu)B(T).R")
```

### 5. Delete Database (Clean Slate)

Safely removes all tables:

```r
source("deleteDB.PractI.Xie(Lyu)B(T).R")
```

**Operation**: Drops tables in reverse dependency order with FK checks disabled

---

## Implementation Details

### Data Loading Optimization

#### Batch Processing Strategy
```r
batch_size <- 500  # Optimal balance: memory vs performance
```

**Benefits**:
- Reduces transaction overhead
- Manages memory consumption
- Enables progress tracking
- Facilitates error recovery

#### Foreign Key Resolution
```r
# Build O(1) lookup maps before processing
airlines_lookup <- setNames(airlines_map$airline_id, airlines_map$airline_name)
airports_lookup <- setNames(airports_map$airport_id, airports_map$airport_code)
aircraft_lookup <- setNames(aircraft_map$aircraft_id, aircraft_map$aircraft_model)

# Instant FK resolution
batch_prepared$airline_id <- airlines_lookup[batch_prepared$airline]
```

**Performance**: O(1) lookup instead of O(n) database queries per record

### Data Quality Measures

#### Input Validation
- **Date Format Handling** - Converts European format (dd.mm.yyyy) to ISO
- **NULL Replacement** - Default values for missing data
- **Whitespace Trimming** - Consistent text formatting
- **Case Normalization** - UPPERCASE for codes, preserves names
- **Duplicate Removal** - `distinct()` filtering

#### Database Constraints
- **UNIQUE constraints** - Prevents duplicate entries
- **FOREIGN KEY constraints** - Enforces referential integrity
- **NOT NULL constraints** - Ensures required fields
- **DEFAULT values** - Handles optional fields gracefully

### Transaction Management

All data modifications use ACID-compliant transactions:

```r
dbBegin(con)
tryCatch({
  # Data operations
  dbCommit(con)
}, error = function(e) {
  dbRollback(con)
  stop(e)
})
```

## Database Schema Details

### Airlines Table
```sql
CREATE TABLE airlines (
  airline_id INT AUTO_INCREMENT PRIMARY KEY,
  airline_name VARCHAR(100) NOT NULL UNIQUE,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
)
```

### Airports Table
```sql
CREATE TABLE airports (
  airport_id INT AUTO_INCREMENT PRIMARY KEY,
  airport_code VARCHAR(10) NOT NULL UNIQUE,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
)
```

### Aircraft Table
```sql
CREATE TABLE aircraft (
  aircraft_id INT AUTO_INCREMENT PRIMARY KEY,
  aircraft_model VARCHAR(100) NOT NULL UNIQUE,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_aircraft_model (aircraft_model)
)
```

### Flights Table
```sql
CREATE TABLE flights (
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
)
```

### Incidents Table
```sql
CREATE TABLE incidents (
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
)
```

