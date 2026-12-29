       PROCESS CODEPAGE(1047)                                                  
  
  
       IDENTIFICATION DIVISION.                                         
       PROGRAM-ID. ADRSEND.                                             
                                                                        
                                                                        
       DATA DIVISION.                                                   
       WORKING-STORAGE SECTION.                                         
       01  CLIENT-REC.                                                     
           05  CLI-ID              PIC X(8).                                                   
           05  CLI-NOM             PIC X(35).                                 
           05  CLI-ADR-LIGNE       PIC X(35) OCCURS 3.                              
           05  FILLER              PIC X(12).                           
                                                                                                                                                        
       01  WS-CLE                  PIC X(8)  VALUE LOW-VALUES.          
          
      * Area that receives the value of "from" or "count" read from
      * the web address, and its length.   
       01  WS-PARAM                PIC X(8).                            
       01  WS-PARAM-LEN            PIC S9(8) COMP.                         
       01  WS-MAX                  PIC S9(4) COMP VALUE 100.                
       01  WS-RESP                 PIC S9(8) COMP.                        
       01  WS-SANS-CONVERSION      PIC S9(8) COMP.                                                    
       01  WS-JSON-LEN             PIC S9(8) COMP.                      
                                                                        
      *----------------------------------------------------------------*
      * WEB RESPONSE SETTINGS                                          *
      *----------------------------------------------------------------*
      * Type of the returned content: JSON.
      
       01  WS-MEDIA                PIC X(56) VALUE 'application/json'.                     
       01  WS-STATUS               PIC S9(4) COMP VALUE 200.                        
       01  WS-STATUS-TXT           PIC X(2)  VALUE 'V7'.                
       01  WS-STATUS-LEN           PIC S9(8) COMP VALUE 2.              
                                                                        
                                                                        
      * THE RESPONSE, BEFORE IT IS TURNED INTO JSON TEXT               *
       01  REPONSE.                                                     
           05  R-NEXT              PIC X(8)  VALUE SPACES.              
           05  R-COUNT             PIC 9(4)  VALUE 0.                   
           05  R-CUSTOMER OCCURS 0 TO 100 DEPENDING ON R-COUNT.         
               10  R-ID            PIC X(8).                            
               10  R-NAME          PIC X(35).                           
               10  R-LINE1         PIC X(35).                           
               10  R-LINE2         PIC X(35).                           
               10  R-LINE3         PIC X(35).                                        
       01  JSON-OUT                PIC X(50000).                        
                                                                        
                                                                        
       PROCEDURE DIVISION.                                                                                                                                                                                        
      * Read "from": which customer to start with?
      * If it is missing or empty, LOW-VALUES is kept,
      * so reading starts at the very beginning of the file.     
           MOVE LENGTH OF WS-PARAM TO WS-PARAM-LEN                      
           EXEC CICS WEB READ QUERYPARM('from') NAMELENGTH(4)           
                VALUE(WS-PARAM) VALUELENGTH(WS-PARAM-LEN)               
                RESP(WS-RESP) END-EXEC                                  
           IF WS-RESP = DFHRESP(NORMAL) AND WS-PARAM-LEN > 0            
               MOVE WS-PARAM TO WS-CLE                                  
           END-IF                                                       
                                                                        
      * Read "count": how many customers to return?
      * The text "3" is turned into the number 3.
      * If the value is missing, or outside 1 to 100,
      * 100 is kept, so the response is never huge.                                                                 
           MOVE LENGTH OF WS-PARAM TO WS-PARAM-LEN                      
           MOVE SPACES TO WS-PARAM                                      
           EXEC CICS WEB READ QUERYPARM('count') NAMELENGTH(5)          
                VALUE(WS-PARAM) VALUELENGTH(WS-PARAM-LEN)               
                RESP(WS-RESP) END-EXEC                                  
           IF WS-RESP = DFHRESP(NORMAL) AND WS-PARAM-LEN > 0            
               COMPUTE WS-MAX =                                         
                       FUNCTION NUMVAL(WS-PARAM(1:WS-PARAM-LEN))        
               IF WS-MAX < 1 OR WS-MAX > 100                            
                   MOVE 100 TO WS-MAX                                   
               END-IF                                                   
           END-IF                                                       
                                                                        
                                                                                                                                      
      *  STARTBR = "open the binder at the right page".
      *  Positions on the customer given in "from", or on the
      *  next one if it does not exist (that is what GTEQ means:
      *  "greater than or equal"). Nothing is read yet.
           EXEC CICS STARTBR FILE('CLIENT') RIDFLD(WS-CLE) GTEQ         
                RESP(WS-RESP) END-EXEC                                  
                                                                        
                                                                        
      *    If positioning fails (for example "from" is beyond     
      *    the last customer), reading is skipped: the response     
      *    simply contains an empty list.     
           IF WS-RESP = DFHRESP(NORMAL)                                                                                                                                                                                            
               PERFORM UNTIL R-COUNT >= WS-MAX                          
                   EXEC CICS READNEXT FILE('CLIENT') INTO(CLIENT-REC)   
                        RIDFLD(WS-CLE) RESP(WS-RESP) END-EXEC             
                   IF WS-RESP NOT = DFHRESP(NORMAL)                     
                       EXIT PERFORM                                     
                   END-IF                                               
      *            This customer is added to the response list.     
                   ADD 1 TO R-COUNT                                     
                   MOVE CLI-ID           TO R-ID(R-COUNT)               
                   MOVE CLI-NOM          TO R-NAME(R-COUNT)             
                   MOVE CLI-ADR-LIGNE(1) TO R-LINE1(R-COUNT)            
                   MOVE CLI-ADR-LIGNE(2) TO R-LINE2(R-COUNT)            
                   MOVE CLI-ADR-LIGNE(3) TO R-LINE3(R-COUNT)            
               END-PERFORM                                              
                                                                        
                                                                        
           
      * Find the starting point of the next page.
      * If the page is full, ONE more record is read,
      * without adding it to the list: its id goes into
      * "next". Spring Boot sends it back in "from" on
      * the next call. If there is no record left, "next"
      * stays empty: this was the last page.     
           
               IF R-COUNT = WS-MAX                                      
                   EXEC CICS READNEXT FILE('CLIENT') INTO(CLIENT-REC)   
                        RIDFLD(WS-CLE) RESP(WS-RESP) END-EXEC           
                   IF WS-RESP = DFHRESP(NORMAL)                         
                       MOVE CLI-ID TO R-NEXT                            
                   END-IF                                               
               END-IF                                                   
                                                                        
                                                                        
      * ENDBR = "close the binder".                   
      * The browse of the file ends here.                   
               EXEC CICS ENDBR FILE('CLIENT') RESP(WS-RESP) END-EXEC    
           END-IF                                                       
                                                                        
     
      * BUILD THE JSON TEXT                                    
      * JSON GENERATE turns REPONSE into {"next":...,"count":...}:     
      * NAME OF sets the JSON keys, REPONSE IS OMITTED drops the root. 
      * Output is UTF-8 (from code page 1047): never convert it again. 
                                                                      
           JSON GENERATE JSON-OUT FROM REPONSE COUNT IN WS-JSON-LEN     
               NAME OF REPONSE    IS OMITTED                            
                       R-NEXT     IS 'next'                             
                       R-COUNT    IS 'count'                            
                       R-CUSTOMER IS 'customers'                        
                       R-ID       IS 'id'                               
                       R-NAME     IS 'name'                             
                       R-LINE1    IS 'line1'                            
                       R-LINE2    IS 'line2'                            
                       R-LINE3    IS 'line3'                                                  
               ON EXCEPTION                                             
                   MOVE 500 TO WS-STATUS                                
                   MOVE 0   TO WS-JSON-LEN                              
           END-JSON                                                     
                                                                        
                                                                       
      * STEP 4: SEND THE RESPONSE TO SPRING BOOT                       *
      * WEB SEND returns the JSON text, already in UTF-8 (step 3).     *
      * SERVERCONV(NOSRVCONVERT): CICS sends the bytes unchanged.      *
           MOVE DFHVALUE(NOSRVCONVERT) TO WS-SANS-CONVERSION            
           EXEC CICS WEB SEND FROM(JSON-OUT) FROMLENGTH(WS-JSON-LEN)    
                MEDIATYPE(WS-MEDIA)                                     
                SERVERCONV(WS-SANS-CONVERSION)                          
                STATUSCODE(WS-STATUS)                                   
                STATUSTEXT(WS-STATUS-TXT) STATUSLEN(WS-STATUS-LEN)      
                RESP(WS-RESP) END-EXEC                                  
                                                                        
                                                                        
      * End of program                 
           EXEC CICS RETURN END-EXEC.                                   