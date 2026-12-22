       PROCESS CODEPAGE(1047)                                                  
      *----------------------------------------------------------------*
      * La ligne PROCESS ci-dessus dit au compilateur que les          *
      * donnees du programme sont en EBCDIC 1047, comme les adresses   *
      * du fichier VSAM (le u-trema y est l'octet X'DC').              *
      * JSON GENERATE s'en sert pour traduire ces donnees en UTF-8.    *
      * Elle doit rester la toute premiere ligne.                      *
      *----------------------------------------------------------------*
      *================================================================*
      * PROGRAMME ADRSEND                                              *
      *                                                                *
      * A QUOI IL SERT                                                 *
      *   Il donne a Spring Boot les anciennes adresses des clients,   *
      *   stockees dans le fichier VSAM CLIENT.                        *
      *                                                                *
      * COMMENT ON L'APPELLE                                           *
      *   Par une adresse web, comme une page internet :               *
      *     GET /customers?from=C0000004&count=3                       *
      *   - from  = le numero du client par lequel commencer           *
      *             (absent = depuis le tout premier client)           *
      *   - count = combien de clients renvoyer (de 1 a 100)           *
      *                                                                *
      * CE QU'IL REPOND                                                *
      *   Un texte JSON avec :                                         *
      *   - next      = le numero du client suivant, a donner dans     *
      *                 "from" pour obtenir la page d'apres            *
      *                 (vide = il n'y a plus de clients)              *
      *   - count     = combien de clients sont dans la reponse        *
      *   - customers = la liste des clients avec leur adresse         *
      *                                                                *
      * IMAGE                                                          *
      *   Le fichier est un gros classeur trie par numero de client.   *
      *   Ce programme ouvre le classeur a la bonne page, recopie      *
      *   quelques fiches, note ou il s'est arrete, et referme.        *
      *================================================================*
       IDENTIFICATION DIVISION.                                         
       PROGRAM-ID. ADRSEND.                                             
                                                                        
                                                                        
       DATA DIVISION.                                                   
       WORKING-STORAGE SECTION.                                         
      *----------------------------------------------------------------*
      * LA FICHE D'UN CLIENT, TELLE QU'ELLE EST DANS LE FICHIER VSAM   *
      * Chaque fiche fait 160 caracteres, toujours decoupes pareil.    *
      *----------------------------------------------------------------*
       01  CLIENT-REC.                                                  
      *        Numero du client, par exemple C0000001 (8 caracteres)    
           05  CLI-ID              PIC X(8).                            
      *        Nom du client (35 caracteres)                            
           05  CLI-NOM             PIC X(35).                           
      *        Les 3 lignes de l'ancienne adresse, en texte libre       
           05  CLI-ADR-LIGNE       PIC X(35) OCCURS 3.                  
      *        Place reservee, inutilisee pour l'instant                
           05  FILLER              PIC X(12).                           
                                                                        
                                                                        
      *----------------------------------------------------------------*
      * ZONES DE TRAVAIL                                               *
      *----------------------------------------------------------------*
      * Le numero du client ou l'on commence a lire.                    
      * LOW-VALUES = "plus petit que tout" = debut du fichier.          
       01  WS-CLE                  PIC X(8)  VALUE LOW-VALUES.          
      * Zone qui recoit la valeur de "from" ou de "count" lue dans      
      * l'adresse web, et sa longueur.                                  
       01  WS-PARAM                PIC X(8).                            
       01  WS-PARAM-LEN            PIC S9(8) COMP.                      
      * Nombre maximum de clients a renvoyer (100 si rien n'est dit).   
       01  WS-MAX                  PIC S9(4) COMP VALUE 100.            
      * Code retour de chaque commande CICS : dit si elle a reussi.     
       01  WS-RESP                 PIC S9(8) COMP.                      
      * Valeur qui interdit a CICS toute conversion du texte envoye.    
       01  WS-SANS-CONVERSION      PIC S9(8) COMP.                      
      * Longueur du texte JSON fabrique.                                
       01  WS-JSON-LEN             PIC S9(8) COMP.                      
                                                                        
                                                                        
      *----------------------------------------------------------------*
      * REGLAGES DE LA REPONSE WEB                                     *
      *----------------------------------------------------------------*
      * Type du contenu renvoye : du JSON.                              
       01  WS-MEDIA                PIC X(56) VALUE 'application/json'.  
      * Code de reponse HTTP : 200 = "tout va bien".                    
       01  WS-STATUS               PIC S9(4) COMP VALUE 200.            
      * V7 = numero de version, visible dans la reponse HTTP :          
      * curl -i affiche "HTTP/1.1 200 V7" si cette version tourne.      
       01  WS-STATUS-TXT           PIC X(2)  VALUE 'V7'.                
       01  WS-STATUS-LEN           PIC S9(8) COMP VALUE 2.              
                                                                        
                                                                        
      *----------------------------------------------------------------*
      * LA REPONSE, AVANT D'ETRE TRANSFORMEE EN TEXTE JSON             *
      * Sa forme est celle du JSON : un "next", un "count", et une     *
      * liste de 0 a 100 clients. La liste a exactement R-COUNT        *
      * elements : c'est ce que veut dire "DEPENDING ON R-COUNT".      *
      *----------------------------------------------------------------*
       01  REPONSE.                                                     
           05  R-NEXT              PIC X(8)  VALUE SPACES.              
           05  R-COUNT             PIC 9(4)  VALUE 0.                   
           05  R-CUSTOMER OCCURS 0 TO 100 DEPENDING ON R-COUNT.         
               10  R-ID            PIC X(8).                            
               10  R-NAME          PIC X(35).                           
               10  R-LINE1         PIC X(35).                           
               10  R-LINE2         PIC X(35).                           
               10  R-LINE3         PIC X(35).                           
      * Le texte JSON final. JSON GENERATE l'ecrit directement en       
      * UTF-8 (une zone PIC X recoit toujours de l'UTF-8). Une lettre   
      * comme u-trema y prend 2 octets : la zone est donc large.        
       01  JSON-OUT                PIC X(50000).                        
                                                                        
                                                                        
       PROCEDURE DIVISION.                                              
      *================================================================*
      * ETAPE 1 : LIRE LA DEMANDE                                      *
      * On regarde ce que Spring Boot a mis apres le "?" de l'adresse  *
      * web : /customers?from=C0000004&count=3                         *
      *================================================================*
                                                                        
                                                                        
      *    1a. Lire "from" : par quel client commencer ?                
      *        S'il est absent ou vide, on garde LOW-VALUES,            
      *        donc on part du tout debut du fichier.                   
           MOVE LENGTH OF WS-PARAM TO WS-PARAM-LEN                      
           EXEC CICS WEB READ QUERYPARM('from') NAMELENGTH(4)           
                VALUE(WS-PARAM) VALUELENGTH(WS-PARAM-LEN)               
                RESP(WS-RESP) END-EXEC                                  
           IF WS-RESP = DFHRESP(NORMAL) AND WS-PARAM-LEN > 0            
               MOVE WS-PARAM TO WS-CLE                                  
           END-IF                                                       
                                                                        
                                                                        
      *    1b. Lire "count" : combien de clients renvoyer ?             
      *        On transforme le texte "3" en nombre 3.                  
      *        Si la valeur est absente, ou hors de 1 a 100, on         
      *        garde 100, pour ne jamais envoyer une reponse geante.    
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
                                                                        
                                                                        
      *================================================================*
      * ETAPE 2 : LIRE LE FICHIER VSAM                                 *
      * C'est ici que les donnees sont reellement lues.                *
      * FILE('CLIENT') est le nom du fichier dans CICS. La definition  *
      * CICS du fichier CLIENT dit ou il est sur le disque :           *
      * Z85547.ADR.CLIENT.KSDS. Pas besoin de l'ouvrir ou de le        *
      * fermer : CICS s'en occupe.                                     *
      *================================================================*
                                                                        
                                                                        
      *    2a. STARTBR = "ouvrir le classeur a la bonne page".          
      *        On se place sur le client demande dans "from", ou sur    
      *        le suivant s'il n'existe pas (c'est le sens de GTEQ :    
      *        "egal ou plus grand"). Rien n'est encore lu.             
           EXEC CICS STARTBR FILE('CLIENT') RIDFLD(WS-CLE) GTEQ         
                RESP(WS-RESP) END-EXEC                                  
                                                                        
                                                                        
      *    Si le positionnement echoue (par exemple "from" est plus     
      *    loin que le dernier client), on saute la lecture : la        
      *    reponse contiendra simplement une liste vide.                
           IF WS-RESP = DFHRESP(NORMAL)                                 
                                                                        
                                                                        
      *        2b. READNEXT = "lire la fiche suivante".                 
      *            Chaque READNEXT copie une fiche du fichier dans      
      *            CLIENT-REC, puis avance d'une fiche.                 
      *            On recommence jusqu'a avoir "count" clients,         
      *            ou jusqu'a la fin du fichier.                        
               PERFORM UNTIL R-COUNT >= WS-MAX                          
                   EXEC CICS READNEXT FILE('CLIENT') INTO(CLIENT-REC)   
                        RIDFLD(WS-CLE) RESP(WS-RESP) END-EXEC           
      *            Plus de fiche a lire (fin du fichier) : on arrete.   
                   IF WS-RESP NOT = DFHRESP(NORMAL)                     
                       EXIT PERFORM                                     
                   END-IF                                               
      *            On ajoute ce client a la liste de la reponse.        
                   ADD 1 TO R-COUNT                                     
                   MOVE CLI-ID           TO R-ID(R-COUNT)               
                   MOVE CLI-NOM          TO R-NAME(R-COUNT)             
                   MOVE CLI-ADR-LIGNE(1) TO R-LINE1(R-COUNT)            
                   MOVE CLI-ADR-LIGNE(2) TO R-LINE2(R-COUNT)            
                   MOVE CLI-ADR-LIGNE(3) TO R-LINE3(R-COUNT)            
               END-PERFORM                                              
                                                                        
                                                                        
      *        2c. Trouver le point de depart de la page suivante.      
      *            Si la page est pleine, on lit UNE fiche de plus,     
      *            sans l'ajouter a la liste : son numero va dans       
      *            "next". Spring Boot le renverra dans "from" au       
      *            prochain appel. S'il n'y a plus de fiche, "next"     
      *            reste vide : c'etait la derniere page.               
               IF R-COUNT = WS-MAX                                      
                   EXEC CICS READNEXT FILE('CLIENT') INTO(CLIENT-REC)   
                        RIDFLD(WS-CLE) RESP(WS-RESP) END-EXEC           
                   IF WS-RESP = DFHRESP(NORMAL)                         
                       MOVE CLI-ID TO R-NEXT                            
                   END-IF                                               
               END-IF                                                   
                                                                        
                                                                        
      *        2d. ENDBR = "refermer le classeur".                      
      *            On termine le parcours du fichier.                   
               EXEC CICS ENDBR FILE('CLIENT') RESP(WS-RESP) END-EXEC    
           END-IF                                                       
                                                                        
                                                                        
      *================================================================*
      * ETAPE 3 : FABRIQUER LE TEXTE JSON                              *
      * JSON GENERATE transforme la zone REPONSE en texte JSON.        *
      * Les lignes "NAME OF ... IS" donnent aux champs leur nom dans   *
      * le JSON : R-NEXT devient "next", R-ID devient "id", etc.       *
      * "REPONSE IS OMITTED" : sans cette ligne, tout le JSON serait   *
      * enveloppe dans {"REPONSE": ...}, ce que Spring Boot n'attend   *
      * pas. On obtient directement {"next":...,"count":...}.          *
      *                                                                *
      * ENCODAGE : selon la documentation IBM, JSON GENERATE ecrit     *
      * le texte en UTF-8 (CCSID 1208) quand la zone de reception      *
      * est PIC X. Il traduit lui-meme les donnees, en partant de la   *
      * page de codes du programme (ligne PROCESS : 1047). Le texte    *
      * est donc deja pret pour Internet : AUCUNE autre traduction     *
      * ne doit etre faite, sinon il serait traduit deux fois.         *
      *================================================================*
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
      *        En cas de probleme, on repondra "erreur 500"             
      *        (erreur du serveur) avec un texte vide.                  
               ON EXCEPTION                                             
                   MOVE 500 TO WS-STATUS                                
                   MOVE 0   TO WS-JSON-LEN                              
           END-JSON                                                     
                                                                        
                                                                        
      *================================================================*
      * ETAPE 4 : ENVOYER LA REPONSE A SPRING BOOT                     *
      * WEB SEND renvoie le texte JSON comme une page web.             *
      * Le texte est deja en UTF-8 (voir etape 3).                     *
      * SERVERCONV(NOSRVCONVERT) interdit a CICS de le convertir :     *
      * CICS envoie les octets tels quels.                             *
      *================================================================*
           MOVE DFHVALUE(NOSRVCONVERT) TO WS-SANS-CONVERSION            
           EXEC CICS WEB SEND FROM(JSON-OUT) FROMLENGTH(WS-JSON-LEN)    
                MEDIATYPE(WS-MEDIA)                                     
                SERVERCONV(WS-SANS-CONVERSION)                          
                STATUSCODE(WS-STATUS)                                   
                STATUSTEXT(WS-STATUS-TXT) STATUSLEN(WS-STATUS-LEN)      
                RESP(WS-RESP) END-EXEC                                  
                                                                        
                                                                        
      *    Fin du programme : on rend la main a CICS.                   
           EXEC CICS RETURN END-EXEC.                                   