//ADRLOADJ JOB (ACCT#),'LOAD ADR',CLASS=A,MSGCLASS=X,
//             NOTIFY=&SYSUID
//*--------------------------------------------------------------------
//* 1. RECREATION DU KSDS : un chargement part toujours d'un KSDS vide
//*    (les symboles &SYSUID ne sont pas remplaces dans SYSIN : le
//*    nom complet est ecrit en clair)
//*--------------------------------------------------------------------
//DEFINE   EXEC PGM=IDCAMS
//SYSPRINT DD SYSOUT=*
//SYSIN    DD *
  DELETE Z85547.ADR.CLIENT.KSDS CLUSTER PURGE
  SET MAXCC = 0
  DEFINE CLUSTER (NAME(Z85547.ADR.CLIENT.KSDS)       -
                  INDEXED                            -
                  RECORDS(10000 1000)                -
                  RECORDSIZE(160 160)                -
                  KEYS(8 0))                         -
         DATA    (NAME(Z85547.ADR.CLIENT.KSDS.DATA)) -
         INDEX   (NAME(Z85547.ADR.CLIENT.KSDS.INDEX))
/*
//*--------------------------------------------------------------------
//* 2. COMPILATION DU PROGRAMME DE CHARGEMENT
//*--------------------------------------------------------------------
//COMPILE  EXEC IGYWCL
//COBOL.SYSIN  DD DSN=&SYSUID..CBL(ADRLOAD),DISP=SHR
//*COBOL.SYSLIB DD DSN=&SYSUID..COPYLIB,DISP=SHR
//LKED.SYSLMOD DD DSN=&SYSUID..LOAD(ADRLOAD),DISP=SHR
//*--------------------------------------------------------------------
//* 3. CHARGEMENT (CSV : datasets FB, LRECL 1024)
//*--------------------------------------------------------------------
// IF (DEFINE.RC = 0 & COMPILE.LKED.RC = 0) THEN
//LOAD     EXEC PGM=ADRLOAD
//STEPLIB  DD DSN=&SYSUID..LOAD,DISP=SHR
//CUSTCSV  DD DSN=&SYSUID..LEGACY.CUSTOMER.CSV,DISP=SHR
//ADRVSAM  DD DSN=&SYSUID..ADR.CLIENT.KSDS,DISP=OLD
//SYSOUT   DD SYSOUT=*
//CEEDUMP  DD SYSOUT=*
// ENDIF
//
