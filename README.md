# GIFT City | Building Occupancy Intelligence

An end-to-end business intelligence project analysing commercial building occupancy, vacancy concentration and capacity changes across Gujarat International Finance Tec-City (GIFT City).

Built using Python, REST APIs, Microsoft SQL Server and Power BI.

![GIFT City Dashboard](./assets/final_dashboard_ss.png)

## Business Problem

Commercial real estate stakeholders require visibility into building utilisation, available inventory and changes in occupancy across different commercial zones.

This project consolidates publicly accessible GIFT City API data into a structured analytical environment, enabling building-level performance monitoring and historical occupancy comparisons.

## Project Objectives

- Monitor occupancy across DTA and SEZ buildings.
- Identify buildings contributing disproportionately to vacancy.
- Track changes in commercial unit capacity.
- Compare building performance against portfolio benchmarks.
- Investigate the underlying drivers of occupancy changes.

## Technology Stack

- **Python** — API extraction and data ingestion
- **REST APIs** — Data acquisition
- **Microsoft SQL Server** — Data storage and transformation
- **T-SQL** — Analytical queries and data validation
- **Power BI** — Interactive dashboard development
- **DAX** — Dynamic KPIs and comparative analysis

## Data Architecture

```mermaid
flowchart TD
    A[GIFT City REST APIs] --> B[Python Extraction]
    B --> C[SQL Server Raw Layer]
    C --> D[Staging Layer]
    D --> E[Analytical Views]
    E --> F[Power BI Dashboard]
    D --> G[Data Quality Checks]
```

### Database Design

The database follows a three-layer architecture comprising six project tables and six analytical views.

- **Raw Layer** — Stores original API responses, execution logs and historical records.
- **Staging Layer** — Structures and transforms building, occupancy, event and news data.
- **Analytics Layer** — Provides analytical views and aggregated performance metrics for reporting.

## Data Overview

The project integrates three API sources covering building occupancy, events and news, with a total of **1,430 raw records** collected across two extraction cycles.

The latest occupancy snapshot covers **13 commercial buildings and 1,304 units** across two commercial zones, Domestic Tariff Area (DTA) and Special Economic Zone (SEZ).

**Analysis Period:** 23 November 2026 – 17 December 2026

## Key Business Findings

### 1. Portfolio Occupancy Declined Despite Capacity Growth

Between November and December 2026, the number of buildings increased from 12 to 13, while total commercial capacity expanded from 1,293 to 1,304 units.

Despite this expansion, occupied units decreased from 1,152 to 1,149, while vacant units increased from 141 to 155.

Overall occupancy declined from **89.10% to 88.11%**, representing a decrease of 0.98 percentage points based on unrounded values.

### 2. Building-Level Capacity Changes

A building-level investigation using SQL window functions identified three buildings responsible for the net inventory movement.

- **Rajyash One** — Addition of 46 units.
- **FLEXONE** — Reduction of 29 units.
- **Brigade BIFC** — Reduction of 6 units.

These changes account for the net increase of 11 commercial units and reconcile the difference between newly reported inventory and overall portfolio capacity growth.

### 3. Portfolio Composition Influenced Occupancy

Occupancy across the 12 existing buildings increased from **89.10% to 89.90%**.

However, the inclusion of Rajyash One, with an occupancy rate of 39.13%, reduced overall portfolio occupancy to 88.11%.

Changes in reported capacity also contributed to the existing portfolio's occupancy improvement. This highlights the importance of evaluating like-for-like performance alongside aggregate occupancy metrics.

### 4. Vacancy Concentration

Vacancy was concentrated across four major buildings.

- **GIFT Two Tower** — 43 vacant units (27.74%)
- **Rajyash One** — 28 vacant units (18.06%)
- **Savvy Pragya 2** — 25 vacant units (16.13%)
- **Hiranandani Signature** — 21 vacant units (13.55%)

Together, these buildings accounted for **75.48% of total vacant units**, indicating opportunities for targeted leasing initiatives.

## Dashboard Features

- Dynamic KPIs with historical comparisons and interactive filters.
- Building-level occupancy rankings, vacancy concentration and capacity analysis.
- Zone-level performance comparisons with custom tooltips and dynamic benchmarks.

## Business Recommendations

- Prioritise leasing analysis for buildings with the highest absolute vacancy.
- Monitor newly introduced inventory separately from established buildings.
- Investigate significant changes in reported building capacity.
- Track both overall and like-for-like occupancy rates.
- Evaluate zone-level occupancy alongside individual building performance.

## Repository Structure

- `python/` — API extraction and SQL Server ingestion scripts.
- `sql/` — Database schemas, transformations and analytical views.
- `sql/validation/` — Data validation and integrity checks.
- `powerbi/` — Interactive Power BI dashboard.
- `assets/` — Dashboard screenshots.

## Project Setup

1. Create the `GIFT_City_Intelligence` database in SQL Server.
2. Install Python dependencies using `pip install -r requirements.txt`.
3. Copy `.env.example` to `.env` and configure local database credentials.
4. Execute `sql/01_raw_schema.sql`.
5. Run `python/00_test_connection.py`.
6. Run `python/02_extract_load.py`.
7. Execute the staging schema, staging load and analytical view scripts in sequence.
8. Run the SQL validation scripts.
9. Open the Power BI report, configure the SQL Server connection and refresh the data.

Data extraction and dashboard refresh are performed manually.

## Limitations

- Historical analysis is currently limited to two snapshots.
- Reported capacity changes cannot independently establish physical inventory changes.
- Occupancy is measured by unit count rather than commercial floor area.
- Data availability and accuracy depend on the source APIs.

## Data Source

Publicly accessible GIFT City API endpoints covering building occupancy, events and news.

Official website: [GIFT City](https://www.giftgujarat.in/)

## Author

**Amrita Kumari**  

[GitHub](https://github.com/amritasingh3045)
