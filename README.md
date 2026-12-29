# Legacy Address Structuring — COBOL · CICS · Spring Boot

A German bank stores customer addresses as **free text**: three 35-character lines in a VSAM file on z/OS.
ISO 20022 payments (pacs.008) require **structured** addresses: street, building number, postcode, town, country.
This project reads the legacy addresses from the mainframe through a CICS API, splits them into ISO 20022 fields, and gives each one a confidence score.
Reliable addresses are migrated automatically, and doubtful ones go to human review.

> **Environment:** the mainframe part ran on an IBM Z Xplore learning system (z/OS, CICS TS 6.2). This access is temporary, so the API is not online permanently: the outputs shown below are recorded from real runs.
>
> **Data:** all customer data is **synthetic**. No real customer data is used. The generator deliberately injects the pitfalls found in real legacy files (abbreviations, upper case, swapped lines, missing postcodes, foreign addresses…).

## Architecture

```mermaid
flowchart LR
    A[(VSAM KSDS<br/>legacy addresses)] --> B[ADRSEND<br/>COBOL · CICS<br/>JSON API, pages of 100]
    B -->|HTTP / JSON| C[Spring Boot<br/>parse + score]
    C -->|score ≥ 80| D[AUTO CSV<br/>→ new VSAM KSDS]
    C -->|score < 80| E[REVISION CSV<br/>→ human check]
```



| Layer | What it does |
|---|---|
| `ADRLOAD` (COBOL batch) | Loads `LEGACY_CUSTOMERS_10K.csv` (10,000 generated customers) into the VSAM KSDS (key = customer id) |
| `ADRSEND` (COBOL, CICS) | HTTP API: browses the KSDS (`STARTBR`/`READNEXT`) and returns pages of 100 customers as JSON (`JSON GENERATE`) |
| Spring Boot | Reads the API page by page, parses each address, scores it, writes the result |


## CICS terminal: the `CLIENT` file is open (`Ope`), read-only with browse, after a call to the API.*
![CICS: the CLIENT file is open, read-only with browse, after an API call](docs/images/cics-cemt-file.png)

## Before / after

*Input: `LEGACY_CUSTOMERS_10K.csv`, the legacy addresses (id; name; line 1; line 2; line 3) loaded into the VSAM file by `ADRLOAD`.*

 ![Input file LEGACY_CUSTOMERS_10K.csv: legacy addresses as three free-text lines](docs/images/legacy-customer.png)



*Output: `adresses-structurees.csv`. Each address gets its structured fields, a confidence score and a status: AUTO (score ≥ 80, ready for the new VSAM file) or REVISION (score < 80, human check, with the detected issues).*

![Output file adresses-structurees.csv: ISO 20022 fields, score and status for each address](docs/images/structured-addresses.png)


## Business rules

- **Street:** `Str.`, `Str` and `Strasse` are normalised to `Straße`. Streets are recognised by their shape, not by a suffix (`Weg`, `Gasse`, `Am Markt`…).
- **Building number:** `12`, `12a`, `12 a`, `12-14` and `7/1` are all supported.
- **Other fields:** `c/o` and `Postfach` get their own fields. `D-`/`DE-` prefixes and country words (`Deutschland`, `BRD`…) are handled.
- **Layout:** lines can be in any order, all on one line, or in upper case.
- **Score:** 100 minus a penalty per issue (foreign country 50, missing postcode 40, unknown town 30, missing number 25…). **AUTO if the score is 80 or more**, otherwise REVISION.

## Encoding bug: before / after

German characters were corrupted in the API response: `Nürnberg` became `N}rnberg` and `Straße` became `Stra~e`.

**Before:** the program was compiled with code page 1141 (German EBCDIC), but the VSAM data is stored in IBM-1047.
The byte `X'DC'` (`ü` in 1047) was read as `}`, and `X'59'` (`ß` in 1047) as `~`.

![API response before the fix: N}rnberg and Stra~e](docs/images/encoding-before.png)

**After:** `PROCESS CODEPAGE(1047)` aligns the compiler with the data. `JSON GENERATE` outputs UTF-8, and `SERVERCONV(NOSRVCONVERT)` stops CICS from converting it again.

![API response after the fix: Nürnberg and Straße](docs/images/encoding-after.png)

*After: build `V7`, compiled with code page 1047.*



## Tests

### COBOL unit tests (COBOL Check, on z/OS)

The CSV-splitting logic of `ADRLOAD` was extracted into one paragraph, `2100-CUT-LINE`, with no file access, so that it can be tested in isolation.

| Test case | Input | Expected |
|---|---|---|
| Normal line | `C0000001;Max Fuchs;Burggasse 14;90402 Essen;` | valid, each field in place |
| Whole address on one line | `...;Hafenweg 2, 20095 Hamburg;;` | valid, comma kept in line 1 |
| Missing fields | `C0000002;Sophie Krause` | invalid |
| Empty key | `;Sophie Krause;...` | invalid |
| Address line over 35 characters | 40-character line | invalid, not silently truncated |

COBOL Check merges the tests into a copy of the program (`ADRLOADT`). A JCL then compiles and runs that copy, so the real program and load module are never overwritten.

![COBOL Check results in the job SYSOUT](docs/images/cobol-check-results.png)

**What the tests found:**
- **An inverted validity flag:** valid lines were flagged invalid, and invalid lines valid.
- **A silent truncation risk:** `UNSTRING` cuts any address line longer than 35 characters without warning.
- **A COBOL Check limitation:** it cannot rewrite `READ ... AT END / NOT AT END`. The read loop was rewritten to test the `FILE STATUS` instead, which is also clearer.

### Java unit tests (JUnit 5)

One parameterised case per German address pitfall: `Str.`, `12 a`, `12-14`, `7/1`, `c/o`, `Postfach`, `D-` prefix, country words, foreign address, swapped lines, one-line address, upper case.

## Engineering highlights

- **EBCDIC encoding bug** traced to the byte level and fixed: see [Encoding bug: before / after](#encoding-bug-before--after).
- **Clean code:** the Spring Boot code follows SOLID. The domain depends only on interfaces (`LegacyCustomerSource`, `ResultSink`, `CityDirectory`), so neither HTTP, CICS nor files leak into the business logic.
- **Tests on both sides:** COBOL Check on the mainframe, JUnit 5 in Java.

## Repository layout

```
mainframe/   COBOL (ADRLOAD, ADRSEND), JCL, CICS definitions, COBOL Check tests
backend/     Spring Boot application and JUnit tests
tools/       gen_legacy_1m.py: reproducible test data generator (fixed seed)
docs/        encoding diagnosis, recorded outputs, screenshots (docs/images/)
```

## Run it

```bash
# Spring Boot (Java 21)
cd backend && mvn test && mvn spring-boot:run

# COBOL unit tests (z/OS UNIX)
./deploy.sh        # generates the test program with COBOL Check
                   # then submit JCL member ADRLOADT; results are in SYSOUT
```

## Status

- **Done:**
  - VSAM load;
  - CICS JSON API with paging;
  - Spring Boot parser and scoring;
  - separate AUTO and REVISION output files;
  - unit tests on both sides.
- **Next:**
  - batch-load the AUTO file into a new KSDS;
  - check postcode/town consistency against the full list of German municipalities.

## Tech stack

Enterprise COBOL 6.5 · CICS TS 6.2 · VSAM · JCL · z/OS UNIX · Zowe CLI · COBOL Check · Java 21 · Spring Boot 3 · JUnit 5