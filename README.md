# Restaurant Analytics — Power BI (End-to-End BI Project)

End-to-end Power BI solution on real operational data from a multi-branch UK
restaurant (anonymised for confidentiality). 10 raw CSVs → star-schema model →
18+ DAX measures → 3-page interactive report. Includes a SQL reference
implementation of the model and KPIs.

## Tech
Power BI Desktop · Power Query (M) · DAX · SQL (PostgreSQL) · Python (pandas)

## Structure
- `python/`      – Phase 0 data-quality audit (profiling script)
- `powerquery/`  – ETL transformations (M) for each table
- `dax/`         – calendar table, measures, calculated columns, What-If parameter
- `sql/`         – reference schema + KPI queries (ANSI/PostgreSQL)

## Model (star schema)
Facts: FactDailySales, FactShifts, FactAttendance, FactReceipts, FactInventory
Dims:  DimDate, DimStores, DimProfiles, DimSuppliers
14 relationships, all many-to-one, single-direction.

## Key insights
- Revenue split between delivery aggregators and in-store channels
- Labour cost as a percentage of revenue, benchmarked against sector norms
- Punctuality, derived by joining clock-in records against rostered shift starts