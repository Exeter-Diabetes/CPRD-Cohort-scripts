# r_ref_urgency

CPRD RefUrgency lookup: urgency of a referral, e.g. routine, urgent (CPRD Aurum Lookups Specification, RefUrgency.txt).

Read in the scripts as `cprd$tables$refUrgency`. MySQL engine MyISAM, collation latin1_general_ci.

Sources for column meanings:
- CPRD Aurum Lookups Specification, version 1.0 (26 February 2021)
- aurum package table definitions (`data-raw/data-tables.yaml`, `data-raw/lookup-tables.yaml`, https://github.com/Exeter-Diabetes/CPRD-analysis-package)

Profile basis: full table. Rows: 5.

## Columns

| Column | MySQL type | Nullable | Meaning | NULLs | Distinct | Min to max | Basis |
|---|---|---|---|---|---|---|---|
| `refurgencyid` | tinyint | NO | Identifier for the urgency of the referral. | 0 | 5 |  | full |
| `description` | varchar(100) | YES | Description of the urgency. | 0 | 5 |  | full |

Ranges are shown for date and number columns only, never for identifier columns.

## Keys, indexes and joins

- Primary key: (refurgencyid).
- No other indexes.
- `referral.refurgencyid` = `refurgencyid`; the scripts keep `description == "Urgent"`. The RefUrgency lookup file supplied with this release has 1 "2 Week Wait", 2 "Urgent", 3 "Soon", 4 "Routine", 5 "Dated".

## Conventions and quirks

- The scripts match on the description text, so a change of wording in a new lookup release would change the result. Only "Urgent" is kept, so 2 Week Wait referrals are not included.

## Differences from the public specification and the aurum package

- Lookups specification allows a description of up to 255 characters; the server uses VARCHAR(100).
- Server matches the aurum package definition.
