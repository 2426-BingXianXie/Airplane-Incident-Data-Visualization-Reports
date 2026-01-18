Aircraft Incidents Analysis System
A comprehensive database solution for analyzing aircraft safety incidents with normalized 3NF schema design, optimized ETL pipelines, and advanced business logic implementation. Built as part of CS3200 Database Design coursework at Northeastern University.
Authors: BingXian Xie | TianYou Lyu
Semester: Summer 1 2025
Course: CS3200 - Database Design
Project Overview
This system processes and analyzes aircraft incident data from a dataset containing thousands of safety reports. The database architecture emphasizes data normalization, referential integrity, and efficient batch processing to handle large-scale aviation safety data for temporal trend analysis, airline performance evaluation, and severity classification.
Key Capabilities

Normalized Database Design: 3NF schema with five interconnected tables eliminating data redundancy
Optimized ETL Pipeline: Batch processing handling 10,000+ records with O(1) foreign key resolution
Advanced Business Logic: Stored procedures with transaction handling and dynamic entity creation
Comprehensive Testing: Automated validation suite ensuring data integrity and quality
Cloud Deployment: MySQL database hosted on Aiven cloud infrastructure

Technology Stack
Database & Infrastructure

MySQL - Relational database management system
Aiven Cloud - Managed MySQL cloud hosting with SSL security
3NF Normalization - Third Normal Form database design

Data Processing & Analysis

R (4.x) - Primary development language
RMySQL - MySQL database connectivity
DBI - Database interface standardization
dplyr - Data manipulation and transformation
readr - Fast CSV parsing and reading

Development Tools

R Studio - Integrated development environment
Git - Version control
curl - HTTP requests for remote data
