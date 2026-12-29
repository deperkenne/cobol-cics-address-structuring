#!/bin/sh                                      
# mainframe_operations.sh                          
# Set up environment                               
export PATH=$PATH:/usr/lpp/java/J8.0_64/bin        
export JAVA_HOME=/usr/lpp/java/J8.0_64             
export PATH=$PATH:/usr/lpp/zowe/cli/node/bin       
                                                   
export ZOWE_USERNAME="Z85547"                            
# Check Java availability
java -version || { echo "Java not found (JAVA_HOME=$JAVA_HOME)"; exit 1; }

cd ~/cobolcheck || { echo "cobolcheck folder not found"; exit 1; }   # CHANGED: absolute path
echo "Changed to $(pwd)"

# Make cobolcheck executable
chmod +x cobolcheck
echo "Made cobolcheck executable"

run_cobolcheck() {
  program=$1
  member="${program}T"                        # CHANGED: test member, never the real program
  generated="testruns/CC##99.CBL"         # CHANGED: needs test.program.name = T.CBL

  echo "Running cobolcheck for $program"
  # Run cobolcheck, but don't exit if it fails
  ./cobolcheck -p "$program"
  echo "Cobolcheck execution completed for $program"

  # Check if the test program was created          # CHANGED: no more cd testruns / cd ..
  if [ -f "$generated" ]; then
    # Copy to the MVS dataset
    if cp "$generated" "//'${ZOWE_USERNAME}.CBL(${member})'"; then
      echo "Copied $generated to ${ZOWE_USERNAME}.CBL(${member})"
    else
      echo "Failed to copy $generated to ${ZOWE_USERNAME}.CBL(${member})"
    fi
  else
    echo "$generated not found for $program"
  fi

  # Copy the JCL file if it exists
  if [ -f "${member}.JCL" ]; then
    if cp "${member}.JCL" "//'${ZOWE_USERNAME}.JCL(${member})'"; then
      echo "Copied ${member}.JCL to ${ZOWE_USERNAME}.JCL(${member})"
    else
      echo "Failed to copy ${member}.JCL to ${ZOWE_USERNAME}.JCL(${member})"
    fi
  else
    echo "${member}.JCL not found"              # CHANGED: correct message
  fi
}

# Run for each program
for program in ADRLOAD; do
  run_cobolcheck "$program"
done
echo "Mainframe operations completed"                                                   