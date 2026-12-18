# GIFT City | Building Occupancy Intelligence

An end-to-end business intelligence project analysing commercial building occupancy, vacancy concentration and capacity changes across Gujarat International Finance Tec-City (GIFT City).

Built using Python, REST APIs, Microsoft SQL Server and Power BI.

![GIFT City Dashboard](assets/final_dashboard_ss.png)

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

| Technology | Application |
|---|---|
| Python | API extraction and data ingestion |
| REST APIs | Data acquisition |
| SQL Server | Data storage and transformation |
| T-SQL | Analytical queries and data validation |
| Power BI | Interactive dashboard development |
| DAX | Dynamic KPIs and comparative analysis |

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

The database follows a three-layer architecture.

| Layer | Purpose |
|---|---|
| Raw | API responses, execution logs and historical records |
| Staging | Structured building, occupancy, event and news data |
| Analytics | Business-ready views and aggregated performance metrics |

The database contains six project tables and six analytical views.

## Data Overview

| Metric | Value |
|---|---:|
| API Sources | 3 |
| Raw Records | 1,430 |
| Occupancy Snapshots | 2 |
| Latest Building Count | 13 |
| Latest Commercial Units | 1,304 |
| Commercial Zones | 2 |

Analysis period: 23 November 2026 – 17 December 2026.

## Key Business Findings

### 1. Portfolio Occupancy Declined Despite Capacity Growth

| Metric | 23 Nov 2026 | 17 Dec 2026 | Change |
|---|---:|---:|---:|
| Buildings | 12 | 13 | +1 |
| Total Units | 1,293 | 1,304 | +11 |
| Occupied Units | 1,152 | 1,149 | -3 |
| Vacant Units | 141 | 155 | +14 |
| Occupancy Rate | 89.10% | 88.11% | -0.98 pp |

Changes in occupancy rates are calculated using unrounded values.

### 2. Building-Level Capacity Changes

SQL window functions identified three buildings responsible for the net inventory movement.

| Building | Capacity Change |
|---|---:|
| Rajyash One | +46 |
| FLEXONE | -29 |
| Brigade BIFC | -6 |
| **Net Change** | **+11** |

The investigation reconciled the difference between newly reported inventory and overall portfolio capacity growth.

### 3. Portfolio Composition Influenced Occupancy

Occupancy across the 12 existing buildings increased from 89.10% to 89.90%.

However, the inclusion of Rajyash One, with an occupancy rate of 39.13%, reduced overall portfolio occupancy to 88.11%.

Changes in reported capacity also contributed to the existing portfolio's occupancy improvement.

### 4. Vacancy Concentration

| Building | Vacant Units | Share of Vacancy |
|---|---:|---:|
| GIFT Two Tower | 43 | 27.74% |
| Rajyash One | 28 | 18.06% |
| Savvy Pragya 2 | 25 | 16.13% |
| Hiranandani Signature | 21 | 13.55% |

Four buildings accounted for approximately 75.48% of total vacant units, indicating opportunities for targeted leasing initiatives.

## Dashboard Features

- Dynamic KPI cards with historical comparisons
- Interactive zone, building and snapshot filters
- Building-level occupancy rankings
- Vacancy concentration treemap
- Capacity versus occupancy scatter plot
- DTA and SEZ occupancy comparisons
- Custom report-page tooltips
- Conditional formatting and dynamic benchmarks
- Reset filters functionality

## SQL Techniques Demonstrated

- Common Table Expressions (CTEs)
- Window functions and LAG()
- Multi-table joins
- Conditional aggregation
- Subqueries and NOT EXISTS
- JSON data transformation
- Analytical views
- Data quality and reconciliation checks

## Business Recommendations

- Prioritise leasing analysis for buildings with the highest absolute vacancy.
- Monitor newly introduced inventory separately from established buildings.
- Investigate significant changes in reported building capacity.
- Track both overall and like-for-like occupancy rates.
- Evaluate zone-level occupancy alongside individual building performance.

## Repository Structure

| Directory | Description |
|---|---|
| `python/` | API extraction and SQL Server ingestion |
| `sql/` | Database schemas, transformations and analytical views |
| `sql/validation/` | Data validation and integrity checks |
| `powerbi/` | Power BI dashboard |
| `assets/` | Dashboard screenshots |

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
- Occupancy is measured by unit count, rather than commercial floor area.
- Data availability and accuracy depend on the source APIs.

## Data Source

Publicly accessible GIFT City API endpoints covering building occupancy, events and news.

Official website: [GIFT City](https://www.giftgujarat.in/)

## Author

**Amrita Kumari**  
MSc Business Analytics  
Queen's University Belfast – GIFT City Campus

[GitHub](https://github.com/amritasingh3045)
