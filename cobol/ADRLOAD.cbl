       IDENTIFICATION DIVISION.
       PROGRAM-ID. ADRLOAD.
      
      * LOADS THE LEGACY ADDRESSES (CSV) INTO THE CLIENT KSDS          *
      *   INPUT  : Z85547.LEGACY.CUSTOMER.CSV   (FB 120)               *
      *            id;name;line1;line2;line3                           *
      *   OUTPUT : Z85547.ADR.CLIENT.KSDS       (160 BYTES, KEY 1-8)   *
       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT CUST-CSV ASSIGN TO CUSTCSV
               FILE STATUS IS WS-FS-CSV.
           SELECT CLIENT-FILE ASSIGN TO ADRVSAM
               ORGANIZATION IS INDEXED
               ACCESS MODE IS SEQUENTIAL
               RECORD KEY IS CLI-ID
               FILE STATUS IS WS-FS-VSAM.

       DATA DIVISION.
       FILE SECTION.
       FD  CUST-CSV
           RECORDING MODE IS F
           RECORD CONTAINS 120 CHARACTERS.
       01  CSV-LIGNE                   PIC X(120).

       FD  CLIENT-FILE.
       01  CLIENT-REC.
           05  CLI-ID                  PIC X(8).
           05  CLI-NOM                 PIC X(35).
           05  CLI-ADR-LIGNE           PIC X(35) OCCURS 3.
           05  FILLER                  PIC X(12).

       WORKING-STORAGE SECTION.
       01  WS-FS-CSV                   PIC XX.
           88  CSV-OK                          VALUE '00'.
           88  CSV-FIN                         VALUE '10'.
       01  WS-FS-VSAM                  PIC XX.
           88  VSAM-OUVERT                     VALUE '00' '97'.
           88  VSAM-OK                         VALUE '00'.
       01  WS-NB-CHAMPS                PIC S9(4) COMP.
       01  WS-LUS                      PIC 9(7) VALUE 0.
       01  WS-INSERES                  PIC 9(7) VALUE 0.
       01  WS-REJETES                  PIC 9(7) VALUE 0.
       01  WS-ARRET                    PIC X    VALUE 'N'.
           88  ARRET                           VALUE 'O'.

       01  WS-LINE                    PIC X    VALUE 'O'.
           88  LINE-VALID                   VALUE 'O'.
           88  LINE-INVALID                 VALUE 'N'.

       PROCEDURE DIVISION.
       0000-PRINCIPAL.
           PERFORM 1000-OUVRIR
           EVALUATE TRUE
               WHEN CSV-OK
                  PERFORM 2000-TRAITER-LIGNE
               WHEN CSV-FIN
                  SET ARRET TO TRUE
               WHEN OTHER
                  CONTINUE
           END-EVALUATE

           PERFORM 9000-FERMER
           STOP RUN.

       1000-OUVRIR.
           OPEN INPUT CUST-CSV
           IF NOT CSV-OK
               DISPLAY 'ERREUR OPEN CSV, FS=' WS-FS-CSV
               MOVE 16 TO RETURN-CODE
               STOP RUN
           END-IF
           OPEN OUTPUT CLIENT-FILE
           IF NOT VSAM-OUVERT
               DISPLAY 'ERREUR OPEN VSAM, FS=' WS-FS-VSAM
               CLOSE CUST-CSV
               MOVE 16 TO RETURN-CODE
               STOP RUN
           END-IF.

       2000-TRAITER-LIGNE.
           ADD 1 TO WS-LUS
           IF NOT CSV-OK
               DISPLAY 'ERREUR READ CSV LIGNE ' WS-LUS
                       ' FS=' WS-FS-CSV
               MOVE 16 TO RETURN-CODE
               SET ARRET TO TRUE
               EXIT PARAGRAPH
           END-IF.
           PERFORM 2100-CUT-LINE

           IF LINE-INVALID
               ADD 1 TO WS-REJETES
               DISPLAY 'LIGNE ' WS-LUS ' REJETEE : ' CSV-LIGNE(1:60)
               EXIT PARAGRAPH
           END-IF.

           WRITE CLIENT-REC
           IF VSAM-OK
               ADD 1 TO WS-INSERES
           ELSE
               DISPLAY 'ERREUR WRITE CLE=' CLI-ID ' FS=' WS-FS-VSAM
               MOVE 16 TO RETURN-CODE
               SET ARRET TO TRUE
           END-IF.


       2100-CUT-LINE.
           MOVE SPACES TO CLIENT-REC
           MOVE 0 TO WS-NB-CHAMPS
           UNSTRING CSV-LIGNE DELIMITED BY ';'
                INTO CLI-ID
                     CLI-NOM
                     CLI-ADR-LIGNE(1)
                     CLI-ADR-LIGNE(2)
                     CLI-ADR-LIGNE(3)
               TALLYING IN WS-NB-CHAMPS
           END-UNSTRING
           IF WS-NB-CHAMPS < 5 OR CLI-ID = SPACES
               SET LINE-INVALID TO TRUE
           ELSE
               SET LINE-VALID TO TRUE
           END-IF.

       9000-FERMER.
           CLOSE CUST-CSV
           CLOSE CLIENT-FILE
           DISPLAY 'LIGNES LUES      : ' WS-LUS
           DISPLAY 'CLIENTS INSERES  : ' WS-INSERES
           DISPLAY 'LIGNES REJETEES  : ' WS-REJETES
           IF WS-REJETES > 0 AND RETURN-CODE = 0
               MOVE 4 TO RETURN-CODE
           END-IF.




































































































































































































