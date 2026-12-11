# Data source
National Highway Traffic Safety Administration (NHTSA), Office of Defects Investigation, consumer complaints.
- Download: http://www-odi.nhtsa.dot.gov/downloads/folders/Complaints/FLAT_CMPL.zip
- Field list: https://static.nhtsa.gov/odi/ffdd/cmpl/CMPL.txt
- Dataset page: https://catalog.data.gov/dataset/nhtsas-office-of-defects-investigation-odi-complaints

| NHTSA field | Used as |
|---|---|
| CMPLID | fault_report.source_ref |
| MAKETXT, MODELTXT, YEARTXT, VIN | car brand, model, year, vin |
| FAILDATE, COMPDESC, CDESCR | date_reported, component, fault_desc |
| CRASH, FIRE | severity: CRITICAL if either is Y, else MAJOR |

Limits: United States data, not Rwandan. VINs are partial (11 characters), so two cars can share one.
Severity is our own rule. Users, mechanics, inspections and dealer cars are test data.
