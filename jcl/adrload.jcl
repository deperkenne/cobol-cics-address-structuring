//ADRLOADJ JOB (ACCT#),'LOAD ADR',CLASS=A,MSGCLASS=X,
//             NOTIFY=&SYSUID
//*--------------------------------------------------------------------
//*  RECREATE THE KSDS: a load always starts from an empty KSDS
//*    (symbols such as &SYSUID are not replaced inside SYSIN, so the
//*    full data set name is written out)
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
//*  COMPILATION DU PROGRAMME DE CHARGEMENT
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
